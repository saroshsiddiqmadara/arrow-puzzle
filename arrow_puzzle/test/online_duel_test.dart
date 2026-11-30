import 'package:arrow_puzzle/screens/duel_hub_screen.dart';
import 'package:arrow_puzzle/screens/online_duel_screen.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:arrow_puzzle/services/online/duel_transport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_duel_transport.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest();
  });

  test('two clients pair on the same board', () async {
    final server = MemoryDuelServer();
    final a = server.client('player-a');
    final b = server.client('player-b');

    final waiting = await a.quickMatch();
    expect(waiting.isWaiting, isTrue);
    expect(waiting.guestId, isNull);
    expect(waiting.code.length, 6);

    final joined = await b.quickMatch();
    expect(joined.isPlaying, isTrue);
    expect(joined.id, waiting.id);
    expect(joined.seed, waiting.seed, reason: 'both play the same board');
    expect(joined.hostId, 'player-a');
    expect(joined.guestId, 'player-b');

    await b.reportProgress(joined.id, cleared: 4, hearts: 3);
    final seen = await a.fetch(joined.id);
    expect(seen!.clearedBy('player-b'), 4);
    expect(seen.clearedBy('player-a'), 0);

    await b.finish(joined.id, timeMs: 21000);
    final finished = await a.fetch(joined.id);
    expect(finished!.isFinished, isTrue);
    expect(finished.winnerId, 'player-b');
  });

  test('a friend room is joined by its code, once', () async {
    final server = MemoryDuelServer();
    final host = server.client('host');
    final guest = server.client('guest');
    final lateGuest = server.client('late');

    final room = await host.createRoom();
    expect(room.code.length, 6);

    final joined = await guest.joinRoom(room.code);
    expect(joined!.isPlaying, isTrue);
    expect(joined.guestId, 'guest');

    expect(await lateGuest.joinRoom(room.code), isNull);
    expect(await lateGuest.joinRoom('000000'), isNull);
  });

  test('the first finish claim wins, the second is ignored', () async {
    final server = MemoryDuelServer();
    final a = server.client('a');
    final b = server.client('b');
    await a.quickMatch();
    final room = await b.quickMatch();

    await a.finish(room.id, timeMs: 20000);
    await b.finish(room.id, timeMs: 19000);
    final finished = server.rooms[room.id];
    expect(finished!.winnerId, 'a');
  });

  test('leaving hands the win to the other player', () async {
    final server = MemoryDuelServer();
    final a = server.client('a');
    final b = server.client('b');
    await a.quickMatch();
    final room = await b.quickMatch();

    await a.resign(room.id);
    final finished = server.rooms[room.id];
    expect(finished!.isFinished, isTrue);
    expect(finished.winnerId, 'b');
  });

  test('online results pay coins and count in the record', () async {
    final state = AppState.instance;
    final win = await state.recordOnlineDuel(won: true, timeMs: 31000);
    expect(win.coins, 30);
    expect(state.onlineWins, 1);
    expect(state.bestOnlineMs, 31000);

    final loss = await state.recordOnlineDuel(won: false, timeMs: 12000);
    expect(loss.coins, 0);
    expect(state.onlineLosses, 1);
    expect(state.onlineWins, 1);
  });

  testWidgets('the lobby offers matchmaking, a room and a code', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: OnlineDuelScreen(transport: const OfflineDuelTransport())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Two boards.\nOne winner.'), findsOneWidget);
    expect(find.text('Find an opponent'), findsOneWidget);
    expect(find.text('Create a room'), findsOneWidget);
    expect(find.text('Enter a code'), findsOneWidget);
    expect(find.textContaining('not configured'), findsOneWidget);
  });

  testWidgets('quick match waits, then races when someone joins', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final server = MemoryDuelServer();
    final a = server.client('player-a');
    final b = server.client('player-b');

    await tester.pumpWidget(MaterialApp(home: OnlineDuelScreen(transport: a)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Find an opponent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    final room = await b.quickMatch();
    await tester.pump(const Duration(milliseconds: 50));

    // Now in the race, counting down.
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Them'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 30));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // The room is still live, so the host did not resign on unmount.
    final still = server.rooms[room.id];
    expect(still!.isPlaying, isTrue);
  });

  testWidgets('a finished room shows the result', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final server = MemoryDuelServer();
    final a = server.client('player-a');
    final b = server.client('player-b');

    await tester.pumpWidget(MaterialApp(home: OnlineDuelScreen(transport: a)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find an opponent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    final room = await b.quickMatch();
    await tester.pump(const Duration(milliseconds: 50));

    await b.finish(room.id, timeMs: 15000);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('Opponent got there first'), findsOneWidget);
    expect(find.text('New match'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('duel hub shows both races and the online record', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: DuelHubScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Play a real opponent'), findsOneWidget);
    expect(find.text('Race the bot'), findsOneWidget);
    expect(find.text('ONLINE WINS'), findsOneWidget);
  });
}

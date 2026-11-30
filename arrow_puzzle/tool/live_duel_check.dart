// Live check of the shipping client against the deployed duel server.
//
//   dart run tool/live_duel_check.dart
//   dart run tool/live_duel_check.dart ws://127.0.0.1:8080/ws
//
// It drives two real WsDuelTransport clients through create -> join ->
// progress -> finish, which is exactly what the app does in a race.
// ignore_for_file: avoid_print

import 'dart:async';

import 'package:arrow_puzzle/services/online/duel_transport.dart';
import 'package:arrow_puzzle/services/online/ws_duel_transport.dart';

const defaultUrl = 'wss://arrow-duel-server-production.up.railway.app/ws';

Future<void> main(List<String> args) async {
  final url = args.isNotEmpty ? args.first : defaultUrl;
  final a = WsDuelTransport(url);
  final b = WsDuelTransport(url);
  try {
    final aId = await a.signIn();
    final bId = await b.signIn();
    print('signed in: ${aId.substring(0, 8)}… and ${bId.substring(0, 8)}…');
    if (aId == bId) throw 'both clients got the same player id';

    final created = await a.createRoom();
    print('room ${created.code} created, waiting: ${created.isWaiting}');
    if (!created.isWaiting) throw 'a new room should be waiting';

    final roomWatch = b.watch(created.id);
    final joined = await b.joinRoom(created.code);
    if (joined == null) throw 'the second player could not join by code';
    if (!joined.isPlaying) throw 'the room should start when the guest joins';
    if (joined.seed != created.seed) throw 'both players must get one seed';
    print('joined: playing, same seed ${joined.seed}, size ${joined.size}');

    final startedForHost = await a
        .watch(created.id)
        .firstWhere((room) => room.isPlaying)
        .timeout(const Duration(seconds: 6));
    print('host sees the race start: ${startedForHost.isPlaying}');

    await a.reportProgress(created.id, cleared: 5, hearts: 2);
    final progressSeen = await roomWatch
        .firstWhere((room) => room.hostCleared == 5 && room.hostHearts == 2)
        .timeout(const Duration(seconds: 6));
    print('guest sees progress: ${progressSeen.hostCleared}/36, '
        '${progressSeen.hostHearts} hearts');

    final guestSawFinish = roomWatch
        .firstWhere((room) => room.isFinished)
        .timeout(const Duration(seconds: 6));
    await b.finish(created.id, timeMs: 31000);
    final finished = await guestSawFinish;
    print('winner is the guest: ${finished.winnerId == bId}');
    if (finished.winnerId != bId) throw 'first claim should win';

    final hostSawFinish = await a
        .watch(created.id)
        .firstWhere((room) => room.isFinished)
        .timeout(const Duration(seconds: 6));
    print('host sees the result: winner ${hostSawFinish.winnerId == bId}');

    print('LIVE CLIENT CHECK PASSED');
  } on DuelTransportException catch (error) {
    print('FAILED (transport): ${error.message}');
    rethrow;
  } finally {
    await a.dispose();
    await b.dispose();
  }
}

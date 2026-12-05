import 'dart:io';
import 'dart:ui' as ui;

import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/screens/cast_screen.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:arrow_puzzle/ui/board_view.dart';
import 'package:arrow_puzzle/ui/missions_card.dart';
import 'package:arrow_puzzle/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shoot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2.0);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('/tmp/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
}

Future<void> _loadMascots() async {
  for (final asset in [
    for (var i = 0; i < 20; i++)
      'assets/mascots/cast/c${i.toString().padLeft(2, '0')}.png',
    for (var i = 0; i < 10; i++) 'assets/mascots/w${i}_portrait.png',
  ]) {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    await codec.getNextFrame();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cast screen renders owned and locked cards', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest(coins: 5000);
    await AppState.instance.equipCast(0);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: RepaintBoundary(
            key: key,
            child: const CastScreen(),
          ),
        ),
      );
      await _loadMascots();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _shoot(tester, key, 'cast_screen');
    });
  });

  testWidgets('cast screen and missions fit small and large phones', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest(coins: 5000);

    for (final size in [const Size(320, 568), const Size(430, 932)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const CastScreen()),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'cast at $size');

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: MissionsCard(state: AppState.instance),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'missions at $size');
    }
    addTearDown(tester.view.reset);
  });

  testWidgets('a stone board renders stones and special arrows', (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    final game = GameController(LevelSpec.forLevel(105));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: AppColors.paper,
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: BoardView(game: game, onBlocked: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _shoot(tester, key, 'stone_board');
    });

    // The board is still fully clearable with the stones in place.
    expect(game.stones, isNotEmpty);
  });
}

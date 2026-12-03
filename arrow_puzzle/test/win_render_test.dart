import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/ui/theme.dart';
import 'package:arrow_puzzle/ui/win_screen.dart';

void main() {
  testWidgets('win screen with cast avatar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    final spec = LevelSpec.forLevel(25);
    final game = GameController(spec);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: AppColors.paper,
              body: WinScreen(
                game: game,
                accent: spec.worldInfo.accent,
                onNext: () {},
                nextLabel: 'Next level',
                nextSubtitle: 'Level 26',
                onReplay: () {},
                onMain: () {},
              ),
            ),
          ),
        ),
      );

      for (final asset in [
        for (var i = 0; i < 20; i++)
          'assets/mascots/cast/c${i.toString().padLeft(2, '0')}.png',
      ]) {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        await codec.getNextFrame();
      }

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('/tmp/win_cast.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}

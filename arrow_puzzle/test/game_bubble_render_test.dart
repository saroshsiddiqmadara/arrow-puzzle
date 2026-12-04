import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/screens/game_screen.dart';
import 'package:arrow_puzzle/services/sound_service.dart';

void main() {
  setUp(() => SoundService.muted = true);
  tearDown(() => SoundService.muted = false);

  testWidgets('game screen with mascot bubble', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: GameScreen(spec: LevelSpec.forLevel(32)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 13));
    await tester.pump(const Duration(milliseconds: 900));

    await tester.runAsync(() async {
      for (var i = 0; i < 10; i++) {
        final data = await rootBundle.load('assets/mascots/w0_portrait.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        await codec.getNextFrame();
      }

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('/tmp/game_bubble.png').writeAsBytes(bytes!.buffer.asUint8List());
    });

    await tester.pump(const Duration(seconds: 5));
  });
}

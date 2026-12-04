import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_puzzle/services/sound_service.dart';
import 'package:arrow_puzzle/ui/theme.dart';
import 'package:arrow_puzzle/ui/tutorial_sheet.dart';

void main() {
  setUp(() => SoundService.muted = true);
  tearDown(() => SoundService.muted = false);

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    testWidgets('tutorial fits ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: AppColors.surface,
            body: TutorialSheet(onClose: () {}),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('Try it yourself'), findsOneWidget);
      expect(find.text('Got it'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tutorial render', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.surface,
          body: RepaintBoundary(
            key: key,
            child: TutorialSheet(onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        final data = await rootBundle.load(
          'assets/mascots/cast/c${i.toString().padLeft(2, '0')}.png',
        );
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        await codec.getNextFrame();
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('/tmp/tutorial.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}

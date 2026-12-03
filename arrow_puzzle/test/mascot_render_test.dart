import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_puzzle/ui/world_medallion.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/ui/theme.dart';

void main() {
  testWidgets('world medallions with mascots', (tester) async {
    tester.view.physicalSize = const Size(760, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: AppColors.paper,
              body: Center(
                child: Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (var i = 0; i < LevelSpec.worldCount; i++)
                      WorldMedallion(
                        world: LevelSpec.worlds[i],
                        cleared: i < 3 ? 100 : 42,
                        unlocked: i < 6,
                        size: 92,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // let every asset image decode
      for (final asset in [
        for (var i = 0; i < LevelSpec.worldCount; i++)
          'assets/mascots/w${i}_portrait.png',
      ]) {
        final data = await rootBundleLoad(asset);
        final codec = await ui.instantiateImageCodec(data);
        await codec.getNextFrame();
      }

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('/tmp/medallions_mascot.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}

Future<Uint8List> rootBundleLoad(String key) async {
  final data = await rootBundle.load(key);
  return data.buffer.asUint8List();
}

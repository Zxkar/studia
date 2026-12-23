import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studia/data.dart';
import 'package:studia/motion.dart';
import 'package:studia/room.dart';

class PreviewDatabase extends Fake implements Database {}

void main() {
  testWidgets('Export Flutter component previews', (w) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = Planner('demo', PreviewDatabase(), prefs);
    await p.load();
    final key = GlobalKey();
    Future<void> export(Widget child, String name) async {
      await w.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: p),
            ChangeNotifierProvider(create: (_) => Settings(prefs)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(
                    color: const Color(0xfff9f6ef),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await w.pump(const Duration(milliseconds: 600));
      await w.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1.4);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await Directory('../QA/render13').create(recursive: true);
        await File('../QA/render13/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }

    await export(
      SizedBox(
        width: 720,
        height: 540,
        child: Wrap(
          children: [
            for (int i = 0; i < 12; i++)
              LiveMoka(
                height: 180,
                pose: i + 1,
                outfit: i + 1,
                stage: 1 + i % 5,
              ),
          ],
        ),
      ),
      'poses',
    );
    for (int r = 1; r <= 6; r++) {
      await w.runAsync(() async {
        await precacheImage(
          AssetImage('assets/08_$r.jpg'),
          key.currentContext!,
        );
      });
      await export(
        SizedBox(
          width: 355,
          height: 192,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: 600,
              child: StudyScene(room: r, pose: r % 4 + 2, locked: true),
            ),
          ),
        ),
        'room$r',
      );
    }
    await w.pumpWidget(const SizedBox.shrink());
    p.dispose();
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studia/data.dart';
import 'package:studia/motion.dart';
import 'package:studia/room.dart';
import 'package:studia/play.dart';

class NoStore extends Fake implements Database {}

void main() {
  test('day boundaries including midnight', () {
    expect([0, 4, 5, 10, 11, 15, 16, 18, 19, 23].map(lightPhase), [
      4,
      4,
      1,
      1,
      2,
      2,
      3,
      3,
      4,
      4,
    ]);
  });
  test('evolution rewards unlock in ascending order', () {
    expect([1, 9, 10, 19, 20, 29, 30, 49, 50].map(stage), [
      1,
      1,
      2,
      2,
      3,
      3,
      4,
      4,
      5,
    ]);
  });
  test('focus gesture recovery', () {
    expect(expressionFor(9, .2), 4);
    expect(expressionFor(9, 1), 16);
    expect(expressionFor(7, 0), 8);
  });
  testWidgets(
    'draw all expressions, outfits, poses and stages with no ticker leak',
    (w) async {
      for (int i = 0; i < 16; i++) {
        await w.pumpWidget(
          MaterialApp(
            home: Center(
              child: LiveMoka(
                pose: i % 12 + 1,
                face: i + 1,
                outfit: i % 12 + 1,
                stage: i % 5 + 1,
              ),
            ),
          ),
        );
        await w.pump(const Duration(milliseconds: 620));
        expect(w.takeException(), isNull);
      }
      await w.pumpWidget(const SizedBox.shrink());
      expect(w.binding.transientCallbackCount, 0);
    },
  );
  testWidgets('6 rooms during 3 phases, reduced motion and teardown', (
    w,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = Planner('demo', NoStore(), prefs);
    await p.load();
    for (int r = 1; r <= 6; r++) {
      for (final pose in [1, 3, 7]) {
        await w.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: p),
              ChangeNotifierProvider(create: (_) => Settings(prefs)),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: StudyScene(room: r, pose: pose, locked: pose == 3),
                ),
              ),
            ),
          ),
        );
        await w.pump(const Duration(seconds: 1));
        expect(
          w.widget<FilterChip>(find.byType(FilterChip)).onSelected == null,
          pose == 3,
        );
        expect(w.takeException(), isNull);
      }
    }
    await p.setProfile({'reduce': true});
    await w.pumpAndSettle();
    expect(w.binding.transientCallbackCount, 0);
    await w.pumpWidget(const SizedBox.shrink());
    p.dispose();
  });
  testWidgets('companion gestures and selected pose', (w) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = Planner('demo', NoStore(), prefs);
    await p.load();
    await w.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: p),
          ChangeNotifierProvider(create: (_) => Settings(prefs)),
        ],
        child: const MaterialApp(home: Companion()),
      ),
    );
    await w.pump();
    await w.tap(find.byType(LiveMoka));
    await w.pump(const Duration(milliseconds: 350));
    await w.pump(const Duration(milliseconds: 230));
    expect(w.widget<LiveMoka>(find.byType(LiveMoka).last).pose, 9);
    await w.pump(const Duration(seconds: 3));
    await w.pump(const Duration(milliseconds: 300));
    expect(w.widget<LiveMoka>(find.byType(LiveMoka).last).pose, 1);
    await w.pumpWidget(const SizedBox.shrink());
    p.dispose();
  });
}

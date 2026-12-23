import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studia/ui.dart';
import 'package:studia/data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

void main() {
  test(
    'JSON model',
    () => expect(
      Todo.fromJson({'id': 3, 'title': 'A', 'completed': false}).title,
      'A',
    ),
  );
  test(
    'POST contains synthetic uid',
    () => expect(Todo(0, 'A').toJson()['userId'], 1),
  );
  test('24h clock', () => expect(hm(485), '08:05'));
  test(
    'date on month boundary',
    () => expect(day(DateTime(2026, 3, 0)), '2026-02-28'),
  );
  const a = {'id': 'a', 'day': 1, 'start': 60, 'end': 120};
  test('overlap', () => expect(clash(a, {...a, 'id': 'b', 'start': 90}), true));
  test('no self collision', () => expect(clash(a, a), false));
  test(
    'adjacent allowed',
    () => expect(clash(a, {...a, 'id': 'b', 'start': 120, 'end': 150}), false),
  );
  test(
    'urgent first',
    () => expect(
      score({'due': 100}, 0),
      greaterThan(score({'due': 500000000}, 0)),
    ),
  );
  test(
    'streak duplicate ignored',
    () => expect(
      streak(['2026-12-01', '2026-12-02', '2026-12-02'], DateTime(2026, 12, 3)),
      2,
    ),
  );
  test(
    'level 30 unlock',
    () => expect([stage(29), stage(30), stage(50)], [3, 4, 5]),
  );
  testWidgets('input title', (w) async {
    final c = TextEditingController();
    await w.pumpWidget(MaterialApp(home: Scaffold(body: field(c, 'Title'))));
    await w.enterText(find.byType(TextField), 'Lab');
    expect(c.text, 'Lab');
  });
  testWidgets('password hidden', (w) async {
    await w.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: field(TextEditingController(), 'Password', secure: true),
        ),
      ),
    );
    expect(w.widget<TextField>(find.byType(TextField)).obscureText, true);
  });
  for (final en in [true, false]) {
    testWidgets('localized task $en', (w) async {
      SharedPreferences.setMockInitialValues({'en': en});
      final p = await SharedPreferences.getInstance();
      await w.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => Settings(p),
          child: MaterialApp(
            home: Builder(
              builder: (c) =>
                  sheet(kindName(c, 'task'), [heading(weekday(c, 1))]),
            ),
          ),
        ),
      );
      expect(find.text(en ? 'Task' : 'Tugas'), findsOneWidget);
      expect(find.text(en ? 'Mon' : 'Sen'), findsOneWidget);
    });
  }
}

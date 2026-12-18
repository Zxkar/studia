import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studia/data.dart';
import 'package:studia/planner.dart';
import 'package:studia/play.dart';
import 'package:studia/ui.dart';

class ReadOnlyDb extends Fake implements Database {}

void main() {
  for (final en in [false, true]) {
    testWidgets('Compact phone planner, notes and activity ($en)', (w) async {
      SharedPreferences.setMockInitialValues({'en': en});
      final prefs = await SharedPreferences.getInstance(),
          p = Planner(
            'local',
            ReadOnlyDb(),
            await SharedPreferences.getInstance(),
          );
      w.view.physicalSize = const Size(320, 640);
      w.view.devicePixelRatio = 1;
      addTearDown(w.view.resetPhysicalSize);
      addTearDown(w.view.resetDevicePixelRatio);
      p.data['profile'] = {'name': 'Alex', 'pet': 'Moka', 'kind': 'profile'};
      p.data['task'] = {
        'kind': 'task',
        'title': 'Presentasi perancangan sistem',
        'due': now + 60000,
        'minutes': 25,
        'done': false,
        'id': 'task',
        'updated': now,
      };
      for (final page in [
        const Home(),
        const Agenda(),
        const Browse(),
        const Review(),
        const Editor({'kind': 'note'}),
      ]) {
        await w.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: p),
              ChangeNotifierProvider(create: (_) => Settings(prefs)),
            ],
            child: MaterialApp(home: page),
          ),
        );
        await w.pumpAndSettle();
        if (page is Agenda) {
          await w.tap(find.text(en ? 'Month' : 'Bulan'));
          await w.pumpAndSettle();
          expect(find.textContaining(en ? 'Orange' : 'Jingga'), findsOneWidget);
        }
        if (page is Editor) {
          await w.enterText(find.byType(TextField).last, '☐ Uji');
          await w.pump(const Duration(milliseconds: 500));
          await w.ensureVisible(find.text('Uji'));
          await w.tap(find.text('Uji'));
          await w.pump(const Duration(milliseconds: 500));
          expect(find.text('☑ Uji'), findsOneWidget);
        }
        expect(w.takeException(), isNull, reason: page.runtimeType.toString());
      }
    });
  }
}

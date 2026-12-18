import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studia/data.dart';

class NoDisk extends Fake implements Database {}

void main() {
  late Planner p;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    p = Planner('demo', NoDisk(), await SharedPreferences.getInstance());
    await p.load();
  });
  tearDown(() => p.dispose());
  test('01 course archive retains linked notes and focus', () async {
    final c = p.data['mobile']!;
    await p.save({...c, 'archive': true});
    expect(p.list('note').where((n) => n['course'] == 'mobile'), hasLength(1));
    expect(p.sum('minutes'), 175);
  });
  test(
    '02 14 completed late task awards 30 only once even after undo',
    () async {
      final id = await p.save({
        'kind': 'task',
        'title': 'Late',
        'due': now - 1,
      });
      final before = p.sum('xp');
      for (int i = 0; i < 3; i++) {
        await p.complete(p.data[id]!);
      }
      expect(p.active.any((x) => x['id'] == id), false);
      expect(p.sum('xp'), before + 30);
    },
  );
  test(
    '03 24 edits preserve note identity and removal leaves a tombstone',
    () async {
      final n = p.list('note').first;
      await p.save({...n, 'title': 'Revised'});
      expect(p.list('note'), hasLength(2));
      await p.remove(n);
      expect(p.list('note'), hasLength(1));
      expect(p.data[n['id']]!['deleted'], true);
    },
  );
  test('04 07 09 same weekday and overlapping slot, not adjacent classes', () {
    final a = p.list('schedule').first;
    expect(clash(a, {...a, 'id': 'other', 'start': a['end']}), false);
    expect(clash(a, {...a, 'id': 'other', 'start': a['end'] - 1}), true);
    expect(clash(a, a), false);
  });
  test('06 priority ties use nearest due first', () async {
    final a = now;
    for (final offset in [180, 60]) {
      await p.save({
        'kind': 'task',
        'title': 'tie',
        'due': a + offset,
        'minutes': 90,
        'priority': 2,
      });
    }
    expect(p.active.first['due'], a + 60);
  });
  test(
    '11 14 expired session settles once with the correct duration',
    () async {
      final before = p.sum('minutes');
      await p.save({
        'id': 'timer',
        'kind': 'timer',
        'session': 123,
        'mins': 25,
        'end': 10,
      });
      expect(await p.settleFocus(9), false);
      expect(await Future.wait([p.settleFocus(10), p.settleFocus(10)]), [
        true,
        false,
      ]);
      expect(p.sum('minutes'), before + 25);
      expect(p.timer['end'], isNull);
    },
  );
  test('11 paused session survives expiry and a break awards no XP', () async {
    final before = p.sum('xp');
    await p.save({
      'id': 'timer',
      'kind': 'timer',
      'session': 555,
      'mins': 5,
      'end': 10,
      'left': 4,
      'break': true,
    });
    expect(await p.settleFocus(1000), false);
    await p.save({...p.timer, 'left': null});
    expect(await p.settleFocus(1000), true);
    expect(p.sum('xp'), before);
  });
  test('15 16 18 shop and claim IDs are idempotent', () async {
    final before = p.sum('sparks');
    for (int i = 0; i < 2; i++) {
      await p.award('buyoutfit2', 0, -20);
      await p.award('claim0today', 20, 10);
    }
    expect(p.sum('sparks'), before - 10);
  });
  test('19 21 22 preferences preserve timer and companion identity', () async {
    await p.save({'id': 'timer', 'kind': 'timer', 'end': 123});
    await p.setProfile({'room': 4, 'frame': 9, 'outfit': 6, 'reduce': true});
    expect(p.timer['end'], 123);
    expect(p.profile['pet'], 'Moka');
    expect(p.profile['room'], 4);
  });
  test('27 stale server snapshot does not overwrite newer edits', () async {
    final n = p.list('note').first;
    await p.merge([
      {...n, 'updated': 1, 'title': 'older'},
    ]);
    expect(p.data[n['id']]!['title'], n['title']);
  });
}

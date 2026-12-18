import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

typedef RowData = Map<String, dynamic>;
int get now => DateTime.now().millisecondsSinceEpoch;
DateTime date(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
String day(DateTime d) => d.toIso8601String().substring(0, 10);
String hm(int n) =>
    '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
bool clash(RowData a, RowData b) =>
    a['id'] != b['id'] &&
    a['day'] == b['day'] &&
    a['start'] < b['end'] &&
    b['start'] < a['end'];
num score(RowData a, int t) {
  final h = (a['due'] - t) / 3600000;
  final steps = a['steps'] as List? ?? [];
  return (h <= 0
          ? 50
          : h <= 24
          ? 45
          : h <= 72
          ? 35
          : 15) +
      (a['priority'] ?? 1) * 12.5 +
      ((a['minutes'] ?? 25) >= 60 ? 15 : 8) +
      (steps.isEmpty
          ? 10.0
          : 10 * (1 - (a['checked'] ?? []).length / steps.length));
}

int streak(Iterable<String> days, DateTime d) {
  final set = days.toSet();
  if (!set.contains(day(d))) d = d.subtract(const Duration(days: 1));
  int n = 0;
  while (set.contains(day(d))) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

int stage(int level) => level >= 50
    ? 5
    : level >= 30
    ? 4
    : level >= 20
    ? 3
    : level >= 10
    ? 2
    : 1;

class Todo {
  final int id;
  final String title;
  final bool completed;
  Todo(this.id, this.title, [this.completed = false]);
  factory Todo.fromJson(RowData j) => Todo(j['id'], j['title'], j['completed']);
  RowData toJson() => {'title': title, 'completed': completed, 'userId': 1};
}

class ApiService {
  final http.Client client;
  ApiService(this.client);
  static final endpoint = Uri.https('jsonplaceholder.typicode.com', '/todos');
  Future<List<Todo>> fetch() async {
    final r = await client.get(endpoint).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception(r.statusCode);
    return (jsonDecode(r.body) as List).map((j) => Todo.fromJson(j)).toList();
  }

  Future<Todo> post() async {
    final r = await client
        .post(
          endpoint,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(Todo(0, 'Studia demo').toJson()),
        )
        .timeout(const Duration(seconds: 12));
    if (r.statusCode != 201) throw Exception(r.statusCode);
    return Todo.fromJson(jsonDecode(r.body));
  }
}

class Settings extends ChangeNotifier {
  final SharedPreferences prefs;
  Settings(this.prefs);
  bool get en => prefs.getBool('en') ?? false;
  bool get dark => prefs.getBool('dark') ?? false;
  String tr(String id, String english) => en ? english : id;
  Future<void> toggle(String k) async {
    await prefs.setBool(k, !(prefs.getBool(k) ?? false));
    notifyListeners();
  }
}

Future<Database> openStore() => openDatabase(
  'studia.db',
  version: 1,
  onCreate: (db, _) async {
    for (final t in ['tasks', 'schedules', 'records']) {
      await db.execute(
        'CREATE TABLE $t(uid TEXT,id TEXT,payload TEXT,updated INTEGER,pending INTEGER,PRIMARY KEY(uid,id))',
      );
    }
  },
);

class Planner extends ChangeNotifier {
  final String uid;
  final Database db;
  final SharedPreferences prefs;
  Planner(this.uid, this.db, this.prefs);
  bool get demo => uid == 'demo';
  bool get local => uid == 'local' || demo;
  final Map<String, RowData> data = {};
  final pending = <String>{};
  bool alive = true, working = false, failed = false;
  int get synced => prefs.getInt('sync:$uid') ?? 0;
  CollectionReference<RowData> get items => FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('items');
  String table(RowData x) => switch (x['kind']) {
    'task' => 'tasks',
    'schedule' => 'schedules',
    _ => 'records',
  };
  List<RowData> list(String kind) => data.values
      .where((x) => x['kind'] == kind && x['deleted'] != true)
      .toList();
  RowData get profile =>
      data['profile'] ?? {'id': 'profile', 'kind': 'profile'};
  RowData get timer => data['timer'] ?? {};
  Future<void> setProfile(RowData fields) => save({...profile, ...fields});
  List<RowData> get events => list('event');
  int sum(String key, [List<RowData>? rows]) =>
      (rows ?? events).fold<int>(0, (v, x) => v + (x[key] as int? ?? 0));
  int get level => 1 + sum('xp') ~/ 500;
  String course(RowData x) => data[x['course']]?['title'] ?? '';
  List<RowData> get active {
    final t = now;
    return list('task').where((x) => x['done'] != true).toList()..sort((a, b) {
      final c = score(b, t).compareTo(score(a, t));
      return c != 0 ? c : (a['due'] as int).compareTo(b['due']);
    });
  }

  void redraw() {
    if (alive) notifyListeners();
  }

  Future<void> load() async {
    if (demo) {
      final dt = DateTime.now();
      await setProfile({'name': 'Alex', 'pet': 'Moka'});
      for (final c in [
        ('mobile', 'Pemrograman Mobile', 'IF305', 0xff7650bd),
        ('data', 'Basis Data', 'IF203', 0xff157866),
      ]) {
        await save({
          'kind': 'course',
          'id': c.$1,
          'title': c.$2,
          'code': c.$3,
          'color': c.$4,
          'lecturer': 'Dosen contoh',
          'credits': 3,
        });
      }
      await save({
        'kind': 'schedule',
        'title': 'Praktikum Flutter',
        'day': dt.weekday,
        'room': 'Lab 2',
        'start': 900,
        'end': 990,
        'course': 'mobile',
      });
      await save({
        'kind': 'schedule',
        'title': 'Kelas SQL',
        'day': dt.weekday % 7 + 1,
        'room': 'B.03',
        'start': 480,
        'end': 580,
        'course': 'data',
      });
      for (final a in [
        ('Laporan praktikum', 'mobile', 0, 45),
        ('Latihan kueri SQL', 'data', 2, 25),
        ('Presentasi kelompok', 'mobile', 4, 50),
      ]) {
        await save({
          'kind': 'task',
          'title': a.$1,
          'course': a.$2,
          'done': false,
          'minutes': a.$4,
          'due': DateTime(
            dt.year,
            dt.month,
            dt.day + a.$3,
            23,
            59,
          ).millisecondsSinceEpoch,
          'priority': 1,
          'detail': '',
          'steps': ['Draf', 'Revisi'],
          'lines': 'Draf\nRevisi',
          'checked': [0],
        });
      }
      await save({
        'kind': 'note',
        'title': 'State di Flutter',
        'detail': 'Gunakan watch untuk memperbarui tampilan saat data berubah.',
        'course': 'mobile',
        'pinned': true,
      });
      await save({
        'kind': 'note',
        'title': 'Catatan SQL',
        'detail': 'JOIN menghubungkan baris dari dua tabel berdasarkan kolom yang sesuai.',
        'course': 'data',
      });
      for (final i in [1, 1, 2, 3, 3, 3, 6]) {
        await save({
          'kind': 'event',
          'minutes': 25,
          'time': dt.subtract(Duration(days: i)).millisecondsSinceEpoch,
          'course': 'mobile',
          'sparks': 5,
          'xp': 25,
        });
      }
      return;
    }

    for (final t in ['tasks', 'schedules', 'records']) {
      for (final r in await db.query(t, where: 'uid=?', whereArgs: [uid])) {
        final x = jsonDecode(r['payload'] as String) as RowData;
        data[x['id']] = x;
        if (r['pending'] == 1) pending.add(x['id']);
      }
    }
    await settleFocus(now);
    redraw();
    unawaited(sync());
  }

  Future<void> persist(RowData x, bool dirty) async {
    if (demo) return;
    await db.insert(table(x), {
      'uid': uid,
      'id': x['id'],
      'payload': jsonEncode(x),
      'updated': x['updated'],
      'pending': dirty ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String> save(RowData input) async {
    final id = input['id'] ?? const Uuid().v4();
    final x = <String, dynamic>{
      ...input,
      'id': id,
      'updated': DateTime.now().microsecondsSinceEpoch,
    };
    data[id] = x;
    if (!local) pending.add(id);
    await persist(x, !local);
    redraw();
    unawaited(sync());
    return id;
  }

  Future<void> remove(RowData x) async {
    await save({'id': x['id'], 'kind': x['kind'], 'deleted': true});
  }

  Future<void> award(
    String key,
    int xp,
    int sparks, {
    int mins = 0,
    String? course,
  }) async {
    if (data.containsKey('e$key')) return;
    await save({
      'kind': 'event',
      'id': 'e$key',
      'xp': xp,
      'sparks': sparks,
      'time': now,
      'minutes': mins,
      'course': course,
    });
  }

  bool settling = false;
  Future<bool> settleFocus(int instant) async {
    final x = timer;
    if (settling ||
        x['end'] == null ||
        x['left'] != null ||
        x['end'] > instant) {
      return false;
    }
    settling = true;
    try {
      if (x['break'] != true) {
        await award(
          'focus${x['session']}',
          x['mins'],
          5,
          mins: x['mins'],
          course: x['course'],
        );
      }
      if (timer['session'] == x['session']) {
        await save({'id': 'timer', 'kind': 'timer'});
      }
      return true;
    } finally {
      settling = false;
    }
  }

  Future<void> complete(RowData x) async {
    final done = x['done'] != true;
    await save({...x, 'done': done, 'finished': done ? now : null});
    if (done) {
      await award(
        'task${x['id']}',
        x['due'] >= now ? 40 : 30,
        10,
        course: x['course'],
      );
    }
  }

  Future<void> merge(Iterable<RowData> incoming) async {
    for (final x in incoming) {
      final id = x['id'];
      if (id is! String || x['updated'] is! int || x['kind'] == null) continue;
      if ((data[id]?['updated'] ?? 0) >= x['updated']) continue;
      data[id] = x;
      pending.remove(id);
      await persist(x, false);
    }
    redraw();
  }

  Future<void> sync() async {
    if (local || working || !alive) return;
    working = true;
    failed = false;
    redraw();
    try {
      for (final id in pending.toList()) {
        if (!alive) return;
        final x = data[id]!;
        final ref = items.doc(id);
        final remote = await ref.firestore
            .runTransaction<RowData?>((tx) async {
              final existing = (await tx.get(ref)).data();
              if (existing != null &&
                  (existing['updated'] ?? 0) > x['updated']) {
                return existing;
              }
              tx.set(ref, x);
              return null;
            })
            .timeout(const Duration(seconds: 15));
        if (remote != null) await merge([remote]);
        if (data[id]?['updated'] == x['updated']) {
          await db.update(
            table(x),
            {'pending': 0},
            where: 'uid=? AND id=? AND updated=?',
            whereArgs: [uid, id, x['updated']],
          );
          if (data[id]?['updated'] == x['updated']) pending.remove(id);
        }
      }
      await prefs.setInt('sync:$uid', now);
    } catch (_) {
      failed = true;
    } finally {
      working = false;
      redraw();
      if (!failed && pending.isNotEmpty && alive) unawaited(sync());
    }
  }

  @override
  void dispose() {
    alive = false;
    super.dispose();
  }
}

import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:http/http.dart' as http;
import 'package:studia/data.dart';
import 'package:studia/play.dart';
import 'package:studia/main.dart' show WorkspaceTabs;
import 'package:flutter_localizations/flutter_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory('/data/user/0/id.studia.studia.qa/files');
  if (!root.existsSync()) return;
  final db = await openDatabase(
    'qa-timer.db',
    version: 1,
    onCreate: (db, v) async {
      for (final t in ['records', 'tasks', 'schedules']) {
        await db.execute(
          'CREATE TABLE $t(uid TEXT,id TEXT,payload TEXT,updated INTEGER,pending INTEGER,PRIMARY KEY(uid,id))',
        );
      }
    },
  );
  final pref = await SharedPreferences.getInstance();
  final p = Planner('local', db, pref);
  await p.load();
  await p.setProfile({'name': 'Studia QA', 'pet': 'Moka', 'room': 1});
  final minutes = p.sum('minutes'), xp = p.sum('xp');
  final frames = <int>[], raster = <int>[];
  final sw = Stopwatch();
  void mark(String label) {
    final s = 'STUDIA_QA ${DateTime.now().toIso8601String()} $label';
    dev.log(s, name: 'Studia');
    debugPrint(s);
    File('${root.path}/session.log')
        .writeAsStringSync('$s\n', mode: FileMode.append, flush: true);
  }

  void report() {
    int percentile(List<int> l, double k) {
      if (l.isEmpty) return 0;
      final a = l.toList()..sort();
      return a[((a.length - 1) * k).floor()];
    }

    mark(
      jsonEncode({
        'elapsed_ms': sw.elapsedMilliseconds,
        'frames': frames.length,
        'build_p95_us': percentile(frames, .95),
        'raster_p95_us': percentile(raster, .95),
        'slow': List.generate(
          frames.length,
          (i) => i,
        ).where((i) => frames[i] > 16667 || raster[i] > 16667).length,
        'rss_mb': ProcessInfo.currentRss ~/ 1048576,
        'xp': p.sum('xp') - xp,
        'minutes': p.sum('minutes') - minutes,
        'lifecycle': WidgetsBinding.instance.lifecycleState?.name,
      }),
    );
    frames.clear();
    raster.clear();
  }

  SchedulerBinding.instance.addTimingsCallback((batch) {
    if (sw.isRunning) {
      for (final f in batch) {
        frames.add(f.buildDuration.inMicroseconds);
        raster.add(f.rasterDuration.inMicroseconds);
      }
    }
  });
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: p),
        ChangeNotifierProvider(create: (_) => Settings(pref)),
        ChangeNotifierProvider(create: (_) => WorkspaceTabs()),
      ],
      child: const MaterialApp(
        locale: Locale('id'),
        supportedLocales: [Locale('id')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: FocusPage(task: {'title': 'Uji fokus 25 menit'}),
      ),
    ),
  );
  await Future.delayed(const Duration(seconds: 2));
  if (p.timer['end'] != null) {
    mark('Session already active');
    return;
  }
  sw.start();
  final t = now;
  await p.save({
    'id': 'timer',
    'kind': 'timer',
    'session': t,
    'title': 'Uji fokus 25 menit',
    'mins': 25,
    'activity': 2,
    'break': false,
    'end': t + 1500000,
  });
  mark('BEGIN deadline=${t + 1500000}');
  Timer.periodic(const Duration(minutes: 1), (timer) {
    if (sw.isRunning) {
      report();
    } else {
      timer.cancel();
    }
  });
  Timer.periodic(const Duration(seconds: 1), (timer) async {
    if (p.timer['end'] == null && sw.isRunning) {
      sw.stop();
      timer.cancel();
      report();
      final rows = await db.query(
        'records',
        where: 'uid=? AND id=?',
        whereArgs: ['local', 'efocus$t'],
      );
      mark(
        '${rows.length == 1 && p.sum("xp") - xp == 25 && p.sum("minutes") - minutes == 25 && sw.elapsedMilliseconds >= 1500000 ? "PASS" : "FAIL"} rows=${rows.length}',
      );
    }
  });
  Timer.periodic(const Duration(minutes: 3), (timer) async {
    if (!sw.isRunning) {
      timer.cancel();
      return;
    }
    final client = http.Client();
    try {
      final svc = ApiService(client);
      final n = (await svc.fetch()).length;
      mark('GET count=$n');
      if (timer.tick == 2) {
        await svc.post();
        mark('POST synthetic OK');
      }
    } catch (e) {
      mark('API ${e.runtimeType}');
    } finally {
      client.close();
    }
  });
}

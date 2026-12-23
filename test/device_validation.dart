import 'package:flutter/widgets.dart';

import 'dart:io';
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:studia/data.dart';
import 'package:studia/main.dart' as app;

final root = Directory('/data/user/0/id.studia.studia.qa/files');
void mark(String s) =>
    File('${root.path}/evidence')
        .writeAsStringSync('$s\n', mode: FileMode.append);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  if (!root.existsSync()) return;
  await app.main();
  final f = FirebaseMessaging.instance;
  FirebaseMessaging.onMessage.listen((m) {
    if (m.data['qa'] == 'foreground') mark('PASS FCM foreground callback');
  });
  try {
    // ignore: deprecated_member_use
    final token = await f.getToken();
    if (token != null) {
      File('${root.path}/qa-token').writeAsStringSync(token);
      mark('PASS FCM token');
    }
  } catch (e) {
    mark('Token error ${e.runtimeType}');
  }
  if (File('${root.path}/once').existsSync()) return;
  File('${root.path}/once').createSync();
  try {
    await probe().timeout(const Duration(minutes: 3));
  } catch (e) {
    mark('FAIL ${e is FirebaseException ? e.code : e.runtimeType}');
  }
}

void check(bool b, String msg) {
  if (!b) throw StateError(msg);
  mark('PASS $msg');
}

Future<void> probe() async {
  final a = await Firebase.initializeApp(
    name: 'clientOne',
    options: Firebase.app().options,
  );
  final b = await Firebase.initializeApp(
    name: 'clientTwo',
    options: Firebase.app().options,
  );
  final auth = FirebaseAuth.instanceFor(app: a),
      other = FirebaseAuth.instanceFor(app: b);
  final fa = FirebaseFirestore.instanceFor(app: a),
      fb = FirebaseFirestore.instanceFor(app: b);
  final prefs = await SharedPreferences.getInstance();
  final email = 'studia-${const Uuid().v4()}@example.com',
      pw = const Uuid().v4();
  final u = (await auth.createUserWithEmailAndPassword(
    email: email,
    password: pw,
  )).user!;
  final id = u.uid;
  final items = fa.collection('users').doc(id).collection('items');
  final remote = fb.collection('users').doc(id).collection('items');
  final p = ProbePlanner(id, prefs, fa);
  Planner? restored;
  try {
    await other.signInWithEmailAndPassword(email: email, password: pw);
    await p.save({'kind': 'note', 'id': 'edit', 'title': 'original'});
    await p.save({'kind': 'note', 'id': 'trash', 'title': 'delete'});
    await drain(p);
    const server = GetOptions(source: Source.server);
    check(
      (await remote.doc('edit').get(server)).data()?['title'] == 'original',
      'second client read',
    );
    await fa.disableNetwork();
    await p.save({'id': 'edit', 'kind': 'note', 'title': 'revised'});
    await p.remove(p.data['trash']!);
    await p.save({
      'id': 'new',
      'kind': 'task',
      'title': 'Offline',
      'due': now + 600000,
      'done': false,
    });
    await p.complete(p.data['new']!);
    check(
      p.pending.length == 4,
      'offline edits, tombstone, task and XP pending',
    );
    p.dispose();
    final q = ProbePlanner(id, prefs, fa);
    restored = q;
    await q.load();
    check(
      q.pending.length == 4 && q.data['trash']?['deleted'] == true,
      'SQLite reload while offline',
    );
    await fa.enableNetwork();
    await drain(q);
    final docs = (await remote.get(server)).docs;
    check(
      docs.length == 4 &&
          docs.firstWhere((d) => d.id == 'edit').data()['title'] == 'revised' &&
          docs.firstWhere((d) => d.id == 'trash').data()['deleted'] == true,
      'offline create edit delete on second client',
    );
    await q.complete(q.data['new']!);
    await q.complete(q.data['new']!);
    await drain(q);
    check(
      q.sum('xp') == 40 && q.events.length == 1,
      'repeat completion does not duplicate XP',
    );
    final future = items
        .doc('edit')
        .snapshots()
        .firstWhere((s) => s.data()?['title'] == 'From B')
        .timeout(const Duration(seconds: 18));
    await remote.doc('edit').update({
      'title': 'From B',
      'updated': DateTime.now().microsecondsSinceEpoch + 1,
    });
    await q.merge([(await future).data()!]);
    check(q.data['edit']?['title'] == 'From B', 'real-time reverse sync');
    await other.signOut();
    final alt = (await other.createUserWithEmailAndPassword(
      email: 'studia-${const Uuid().v4()}@example.com',
      password: pw,
    )).user!;
    try {
      final r = ProbePlanner(alt.uid, prefs, fb);
      await r.load();
      check(r.data.isEmpty, 'SQLite account isolation');
      r.dispose();
      bool denied = false;
      try {
        await remote.doc('edit').get(server);
      } on FirebaseException catch (e) {
        denied = e.code == 'permission-denied';
      }
      check(denied, 'account switch denied on server');
    } finally {
      await alt.delete();
    }
  } finally {
    await fa.enableNetwork();
    restored?.dispose();
    for (final d in (await items.get()).docs) {
      await d.reference.delete();
    }
    for (final t in ['records', 'tasks', 'schedules']) {
      await app.store.delete(t, where: 'uid=?', whereArgs: [id]);
    }
    await u.delete();
    mark('PASS cleanup');
  }
}

Future<void> drain(Planner p) async {
  for (int i = 0; i < 300; i++) {
    if (!p.working && p.pending.isEmpty) return;
    if (!p.working) await p.sync();
    await Future.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('sync');
}

class ProbePlanner extends Planner {
  ProbePlanner(String id, SharedPreferences prefs, this.fire)
    : super(id, app.store, prefs);
  final FirebaseFirestore fire;
  @override
  CollectionReference<RowData> get items =>
      fire.collection('users').doc(uid).collection('items');
}

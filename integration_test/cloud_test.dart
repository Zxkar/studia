import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:studia/main.dart' as app;

import 'package:studia/ui.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Isolated Studia email UI + offline SQLite + server read', (
    w,
  ) async {
    await app.main();
    await w.pumpAndSettle();
    final auth = FirebaseAuth.instance, fire = FirebaseFirestore.instance;
    expect(auth.currentUser, isNull);
    final email = 'studia-${const Uuid().v4()}@example.com',
        pass = const Uuid().v4();
    Future<void> until(bool Function() ready) async {
      for (int i = 0; i < 160 && !ready(); i++) {
        await w.pump(const Duration(milliseconds: 150));
      }
      expect(ready(), isTrue);
    }

    Future<void> login(String button) async {
      await w.enterText(find.byType(TextField).first, email);
      await w.enterText(find.byType(TextField).last, pass);
      FocusManager.instance.primaryFocus?.unfocus();
      await w.pumpAndSettle();
      await Scrollable.ensureVisible(
        w.element(find.text(button)),
        alignment: .5,
      );
      await w.pumpAndSettle();
      await w.tap(find.text(button));
      await until(() => auth.currentUser?.email == email);
      await w.pumpAndSettle();
    }

    try {
      await w.ensureVisible(find.text('Daftar'));
      await w.tap(find.text('Daftar'));
      await w.pumpAndSettle();
      await login('Daftar');
      debugPrint('PASS register via form');
      await auth.signOut();
      await until(() => find.text('Masuk').evaluate().isNotEmpty);
      await w.pumpAndSettle();
      await login('Masuk');
      debugPrint('PASS login via form');
      await until(() => find.text('Nama kamu').evaluate().isNotEmpty);
      final p = w.element(find.text('Nama kamu')).p;
      await fire.disableNetwork();
      final id = await p.save({
        'kind': 'note',
        'title': 'Offline',
        'detail': 'SQLite',
      });
      final rows = await app.store.query(
        'records',
        where: 'uid=? AND id=? AND pending=1',
        whereArgs: [p.uid, id],
      );
      expect(rows.length, 1);
      debugPrint('PASS SQLite pending offline');
      await fire.enableNetwork();
      await until(() => !p.working);
      await p.sync();
      final snap = await p.items
          .doc(id)
          .get(const GetOptions(source: Source.server));
      expect(snap.data()?['detail'], 'SQLite');
      expect(p.pending, isEmpty);
      debugPrint('PASS server read after reconnect');
    } finally {
      await fire.enableNetwork();
      if (auth.currentUser == null) {
        try {
          await auth.signInWithEmailAndPassword(email: email, password: pass);
        } on FirebaseAuthException catch (_) {}
      }
      final u = auth.currentUser;
      if (u != null && u.email == email) {
        for (final d
            in (await fire
                    .collection('users')
                    .doc(u.uid)
                    .collection('items')
                    .get())
                .docs) {
          await d.reference.delete();
        }
        await u.delete();
        debugPrint('PASS cleaned temporary user');
      }
    }
  });
}

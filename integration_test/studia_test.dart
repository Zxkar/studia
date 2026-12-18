import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:studia/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Studia local onboarding, task, persisted read and navigation', (
    w,
  ) async {
    await app.main();
    await w.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      FocusManager.instance.primaryFocus?.unfocus();
      await w.pumpAndSettle();
      await Scrollable.ensureVisible(w.element(f), alignment: 0.5);
      await w.pumpAndSettle();
      await w.tap(f.hitTestable());
      await w.pumpAndSettle();
    }

    if (find.text('Gunakan profil lokal').evaluate().isNotEmpty) {
      await tap('Gunakan profil lokal');
    }
    if (find.text('Nama kamu').evaluate().isNotEmpty) {
      await w.enterText(find.byType(TextField).first, 'Alex');
      await w.enterText(find.byType(TextField).last, 'Moka');
      await tap('Simpan');
    }
    expect(find.text('Beranda'), findsOneWidget);
    await tap('Buat');
    await tap('Tugas');
    final title = 'Laporan Mobile ${DateTime.now().second}';
    await w.enterText(find.byType(TextField).first, title);
    await w.testTextInput.receiveAction(TextInputAction.done);
    await w.dragUntilVisible(
      find.text('Simpan'),
      find.byType(ListView).last,
      const Offset(0, -240),
    );
    await tap('Simpan');
    await w.pumpAndSettle();
    final rows = await app.store.query(
      'tasks',
      where: 'uid=?',
      whereArgs: ['local'],
    );
    expect(rows.any((r) => r['payload'].toString().contains(title)), isTrue);
    await tap('Agenda');
    expect(find.text('Kotak masuk tugas'), findsOneWidget);
    await tap('Catatan');
    await tap('Saya');
    await tap('Beranda');
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data.dart';

extension Local on BuildContext {
  String t(String a, String b) => read<Settings>().tr(a, b);
  Planner get p => read<Planner>();
  void msg(Object s) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$s')));
  Future<T?> go<T>(Widget page) => Navigator.push<T>(
    this,
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(value: p, child: page),
    ),
  );
}

Widget art(String group, int n, {double? width, double? height}) => ClipRRect(
  borderRadius: BorderRadius.circular(22),
  child: Image.asset(
    'assets/${group}_$n.jpg',
    width: width,
    height: height,
    fit: BoxFit.cover,
    semanticLabel: 'Studia',
  ),
);
Widget heading(String text) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 10),
  child: Text(
    text,
    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
  ),
);
Widget field(
  TextEditingController c,
  String label, {
  int lines = 1,
  bool secure = false,
  TextInputType? type,
  ValueChanged<String>? change,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: TextField(
    controller: c,
    onChanged: change,
    keyboardType: type,
    obscureText: secure,
    maxLines: lines,
    decoration: InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
);
Widget sheet(String title, List<Widget> children, {List<Widget>? actions}) =>
    Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
            fontSize: 24,
          ),
        ),
        actions: actions,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 64),
              children: children,
            ),
          ),
        ),
      ),
    );
Future<bool> confirm(BuildContext c, String question) async =>
    await showDialog<bool>(
      context: c,
      builder: (_) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.t('Batal', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.t('Ya', 'Yes')),
          ),
        ],
      ),
    ) ??
    false;
String kindName(BuildContext c, String k) => switch (k) {
  'course' => c.t('Mata kuliah', 'Course'),
  'task' => c.t('Tugas', 'Task'),
  'note' => c.t('Catatan', 'Note'),
  'schedule' => c.t('Jadwal', 'Class'),
  _ => c.t('Fokus', 'Focus'),
};
String weekday(BuildContext c, int d) => (c.read<Settings>().en
    ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
    : ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])[d - 1];

class Editor extends StatefulWidget {
  final RowData item;
  const Editor(this.item, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final x = Map<String, dynamic>.from(widget.item);
  late final String k = x['kind'];
  final fields = <String, TextEditingController>{};
  TextEditingController ctrl(String name, [String value = '']) =>
      fields.putIfAbsent(
        name,
        () => TextEditingController(text: x[name]?.toString() ?? value),
      );
  late DateTime due = date(x['due'] ?? now + 86400000);
  late int start = x['start'] ?? 480,
      end = x['end'] ?? 570,
      d = x['day'] ?? DateTime.now().weekday,
      priority = x['priority'] ?? 1,
      remind = x['remind'] ?? 60;
  late String course = x['course'] ?? '';
  late final checks = List<int>.from(x['checked'] ?? []);
  bool busy = false;
  Timer? draft;
  void updateDraft(String value) {
    draft?.cancel();
    if (k != 'note') return;
    draft = Timer(const Duration(milliseconds: 320), () {
      pref.setString(draftId, value);
      pref.setString('$draftId:title', ctrl('title').text);
    });
  }

  late final pref = context.p.prefs;
  late final draftId = 'draft:${context.p.uid}:${x['id'] ?? 'new'}';
  @override
  void dispose() {
    draft?.cancel();
    for (final v in fields.values) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> clock(int time, void Function(int) apply) async {
    final choice = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: time ~/ 60, minute: time % 60),
    );
    if (choice != null && mounted) {
      setState(() => apply(choice.hour * 60 + choice.minute));
    }
  }

  Future<void> save() async {
    if (busy) return;
    final p = context.p, t = context.t;
    for (final e in fields.entries) {
      x[e.key] = e.value.text.trim();
    }
    if (ctrl('title').text.trim().isEmpty ||
        (k == 'note' && ctrl('detail').text.trim().isEmpty)) {
      context.msg(t('Lengkapi judul dan isi', 'Complete required fields'));
      return;
    }
    if (k == 'schedule') {
      x.addAll({'day': d, 'start': start, 'end': end});
      if (end <= start || ctrl('room').text.trim().isEmpty) {
        context.msg(t('Periksa jam dan ruang', 'Check time and room'));
        return;
      }
      if (p.list(k).any((b) => clash(x, b)) &&
          !await confirm(
            context,
            t('Jadwal bentrok. Tetap simpan?', 'Class overlaps. Save anyway?'),
          )) {
        return;
      }
    }
    if (!mounted) return;
    if (k == 'task') {
      if (x['source'] != null &&
          x['id'] == null &&
          p.list('task').any((a) => a['source'] == x['source'])) {
        context.msg(t('Tugas sudah diimpor', 'Already imported'));
        return;
      }
      final min = int.tryParse(ctrl('minutes').text);
      if (min == null || min < 1) {
        context.msg(t('Durasi minimal satu menit', 'Use a positive duration'));
        return;
      }
      final steps = ctrl('lines').text
          .split('\n')
          .where((s) => s.trim().isNotEmpty)
          .toList();
      x.addAll({
        'due': due.millisecondsSinceEpoch,
        'minutes': min,
        'priority': priority,
        'steps': steps,
        'checked': checks.where((i) => i < steps.length).toList(),
        'remind': remind,
        'done': x['done'] ?? false,
      });
    }
    if (k == 'course' && (int.tryParse(ctrl('credits').text) ?? 0) < 1) {
      context.msg(t('SKS minimal satu', 'Use at least one credit'));
      return;
    }
    if (k != 'course') x['course'] = course;
    setState(() => busy = true);
    try {
      final id = await p.save(x);
      if (k == 'note') {
        draft?.cancel();
        await pref.remove(draftId);
        await pref.remove('$draftId:title');
        await p.award('note$id', 5, 2);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        context.msg(t('Gagal menyimpan', 'Save failed'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t, p = context.watch<Planner>();
    final courses = p.list('course');
    return sheet(kindName(context, k), [
      field(
        ctrl('title'),
        k == 'course' ? t('Nama', 'Name') : t('Judul', 'Title'),
        change: k == 'note' ? (_) => updateDraft(ctrl('detail').text) : null,
      ),
      if (k != 'course')
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: courses.any((e) => e['id'] == course) ? course : '',
          items: [
            DropdownMenuItem(value: '', child: Text(t('Umum', 'General'))),
            for (final c in courses)
              DropdownMenuItem<String>(value: c['id'], child: Text(c['title'])),
          ],
          onChanged: (v) => course = v!,
        ),
      if (k == 'course') ...[
        field(ctrl('code'), t('Kode', 'Code')),
        field(ctrl('lecturer'), t('Dosen', 'Lecturer')),
        field(
          ctrl('credits', '3'),
          t('SKS', 'Credits'),
          type: TextInputType.number,
        ),
        Wrap(
          children: [
            for (final i in Colors.primaries.take(12))
              IconButton(
                onPressed: () => setState(() => x['color'] = i.toARGB32()),
                icon: Icon(
                  x['color'] == i.toARGB32()
                      ? Icons.check_circle
                      : Icons.circle,
                  color: i,
                ),
              ),
          ],
        ),
        SwitchListTile(
          title: Text(t('Arsip', 'Archived')),
          value: x['archive'] == true,
          onChanged: (v) => setState(() => x['archive'] = v),
        ),
      ],
      if (k == 'note' || k == 'task')
        field(
          ctrl('detail'),
          t('Isi', 'Details'),
          lines: 5,
          change: (s) {
            if (k == 'note') {
              updateDraft(s);
              setState(() {});
            }
          },
        ),
      if (k == 'note') ...[
        if (pref.containsKey(draftId))
          TextButton(
            onPressed: () => setState(() {
              ctrl('detail').text = pref.getString(draftId)!;
              ctrl('title').text =
                  pref.getString('$draftId:title') ?? ctrl('title').text;
            }),
            child: Text(t('Pulihkan draf', 'Restore draft')),
          ),
        SwitchListTile(
          title: Text(t('Penting', 'Pinned')),
          value: x['pinned'] == true,
          onChanged: (v) => setState(() => x['pinned'] = v),
        ),
        TextButton(
          onPressed: () => setState(() {
            final v = ctrl('detail');
            v.text += v.text.isEmpty ? '☐ ' : '\n☐ ';
            updateDraft(v.text);
          }),
          child: Text(t('Tambah checklist', 'Add checklist')),
        ),
        for (final entry in ctrl('detail').text.split('\n').indexed)
          if (entry.$2.startsWith('☐ ') || entry.$2.startsWith('☑ '))
            CheckboxListTile(
              title: Text(entry.$2.substring(2)),
              value: entry.$2.startsWith('☑'),
              onChanged: (b) => setState(() {
                final v = ctrl('detail'), lines = v.text.split('\n');
                lines[entry.$1] =
                    (b == true ? '☑ ' : '☐ ') + entry.$2.substring(2);
                v.text = lines.join('\n');
                updateDraft(v.text);
              }),
            ),
        if (x['id'] != null)
          TextButton(
            onPressed: () => context.go(
              Editor({
                'kind': 'task',
                'title': ctrl('title').text,
                'detail': ctrl('detail').text,
                'course': course,
              }),
            ),
            child: Text(t('Jadikan tugas', 'Convert to task')),
          ),
      ],
      if (k == 'schedule') ...[
        field(ctrl('room'), t('Ruangan', 'Room')),
        Wrap(
          spacing: 5,
          children: [
            for (int i = 1; i <= 7; i++)
              ChoiceChip(
                label: Text(weekday(context, i)),
                selected: i == d,
                onSelected: (_) => setState(() => d = i),
              ),
          ],
        ),
        ListTile(
          title: Text(t('Mulai', 'Start')),
          trailing: Text(hm(start)),
          onTap: () => clock(start, (v) => start = v),
        ),
        ListTile(
          title: Text(t('Selesai', 'End')),
          trailing: Text(hm(end)),
          onTap: () => clock(end, (v) => end = v),
        ),
      ],
      if (k == 'task') ...[
        ListTile(
          leading: const Icon(Icons.calendar_month),
          title: Text(MaterialLocalizations.of(context).formatMediumDate(due)),
          onTap: () async {
            final v = await showDatePicker(
              context: context,
              initialDate: due,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (v != null && mounted) {
              setState(
                () => due = DateTime(
                  v.year,
                  v.month,
                  v.day,
                  due.hour,
                  due.minute,
                ),
              );
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: Text(hm(due.hour * 60 + due.minute)),
          onTap: () => clock(
            due.hour * 60 + due.minute,
            (v) =>
                due = DateTime(due.year, due.month, due.day, v ~/ 60, v % 60),
          ),
        ),
        field(
          ctrl('minutes', '25'),
          t('Durasi (menit)', 'Duration (min)'),
          type: TextInputType.number,
        ),
        Wrap(
          children: [
            for (int i = 0; i < 3; i++)
              ChoiceChip(
                label: Text(
                  [
                    t('Rendah', 'Low'),
                    t('Sedang', 'Medium'),
                    t('Tinggi', 'High'),
                  ][i],
                ),
                selected: i == priority,
                onSelected: (_) => setState(() => priority = i),
              ),
          ],
        ),
        DropdownButtonFormField<int>(
          initialValue: remind,
          items: [
            for (final n in [0, 15, 60, 1440])
              DropdownMenuItem(
                value: n,
                child: Text(
                  n == 0 ? t('Tanpa pengingat', 'No reminder') : 'FCM · $n min',
                ),
              ),
          ],
          onChanged: (v) => remind = v!,
        ),
        field(
          ctrl('lines'),
          t('Langkah per baris', 'One step per line'),
          lines: 3,
          change: (_) => setState(() {}),
        ),
        for (final e in ctrl(
          'lines',
        ).text.split('\n').where((s) => s.trim().isNotEmpty).indexed)
          CheckboxListTile(
            title: Text(e.$2),
            value: checks.contains(e.$1),
            onChanged: (v) => setState(() {
              if (v == true) {
                checks.add(e.$1);
              } else {
                checks.remove(e.$1);
              }
            }),
          ),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(t('Simpan', 'Save')),
      ),
      if (x['id'] != null)
        TextButton(
          onPressed: () async {
            if (await confirm(
              context,
              t('Hapus data ini?', 'Delete this item?'),
            )) {
              await p.remove(x);
              if (context.mounted) Navigator.pop(context, true);
            }
          },
          child: Text(t('Hapus', 'Delete')),
        ),
    ]);
  }
}

class StudyCover extends StatelessWidget {
  const StudyCover({
    super.key,
    required this.title,
    required this.detail,
    this.action,
  });
  final String title, detail;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        colors: [Color(0xff352953), Color(0xff594289)],
        end: Alignment.bottomRight,
      ),
    ),
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: Color(0xffeee6ff),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const ExcludeSemantics(
              child: CustomPaint(size: Size(82, 94), painter: Notebook()),
            ),
          ],
        ),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class Notebook extends CustomPainter {
  const Notebook();
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()..strokeCap = StrokeCap.round;
    void box(
      double x,
      double y,
      double w,
      double h,
      int color, [
      double r = 3,
    ]) => c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      p..color = Color(color),
    );
    c.save();
    c.translate(42, 47);
    c.rotate(.17);
    box(-28, -31, 60, 76, 0xff241936, 9);
    box(-30, -34, 60, 75, 0xffffb277, 9);
    box(-29, -34, 57, 70, 0xffffefd7, 8);
    box(-30, -38, 58, 70, 0xffffbf83, 8);
    box(-22, -38, 3, 70, 0xffdb764b);
    box(-11, -23, 31, 21, 0xfffff7eb);
    for (int i = 0; i < 5; i++) {
      box(-34, -29 + 12.0 * i, 11, 4, 0xffdcd0ff);
    }
    box(-7, -17, 21, 2, 0xff52396d);
    box(-7, -12, 13, 2, 0xff52396d);
    box(4, 20, 8, 21, 0xffb8ddbf, 1);
    c.restore();
    for (final d in [const Offset(8, 12), const Offset(76, 69)]) {
      c.save();
      c.translate(d.dx, d.dy);
      c.rotate(.25);
      box(-6, -1, 12, 2, 0xffffdf91);
      box(-1, -6, 2, 12, 0xffffdf91);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(Notebook oldDelegate) => false;
}

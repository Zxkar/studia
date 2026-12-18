import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;

import 'data.dart';
import 'ui.dart';
import 'play.dart';

Widget tile(BuildContext c, RowData x) {
  final t = c.t, p = c.p, k = x['kind'], done = x['done'] == true;
  final info = <String>[
    if (p.course(x) != '') p.course(x),
    if (k == 'task') ...[
      if (!done && x['due'] < now) t('Terlambat', 'Overdue'),
      '${MaterialLocalizations.of(c).formatMediumDate(date(x['due']))} · ${date(x['due']).toString().substring(11, 16)}',
      if ((x['steps'] ?? []).isNotEmpty)
        '${x['checked'].length}/${x['steps'].length}',
    ],
    if (k == 'schedule' &&
        x['day'] == DateTime.now().weekday &&
        x['start'] <= DateTime.now().hour * 60 + DateTime.now().minute &&
        x['end'] > DateTime.now().hour * 60 + DateTime.now().minute)
      t('Berlangsung', 'In progress'),
    if (k == 'schedule')
      '${weekday(c, x['day'])} · ${hm(x['start'])} – ${hm(x['end'])} · ${x['room']}',
    if (k == 'course' && x['archive'] == true) t('Diarsipkan', 'Archived'),
    if (k == 'course')
      '${x['code']} · ${x['lecturer']} · ${x['credits']} ${t("SKS", "credits")}',
    if (k == 'note') x['detail'],
  ];
  return ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    tileColor: Theme.of(c).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(c).scaffoldBackgroundColor, width: 3),
    ),

    leading: k == 'task'
        ? Checkbox(
            value: done,
            onChanged: (_) async {
              await p.complete(x);
              if (c.mounted && !done) {
                reward(c, 9, t('Tugas selesai!', 'Task complete!'));
              }
            },
          )
        : Icon(
            k == 'note'
                ? x['pinned'] == true
                      ? Icons.push_pin
                      : Icons.description_outlined
                : k == 'schedule'
                ? Icons.access_time
                : Icons.school_outlined,
            color: Color(
              x['color'] ?? p.data[x['course']]?['color'] ?? 0xffc56b36,
            ),
          ),
    title: Text(
      x['title'],
      style: TextStyle(
        fontWeight: FontWeight.w600,
        decoration: done ? TextDecoration.lineThrough : null,
      ),
    ),
    subtitle: Text(
      info.join(' · '),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    ),
    onTap: () => c.go(k == 'course' ? Course(x['id']) : Editor(x)),
    trailing: k == 'task' && !done
        ? IconButton(
            tooltip: t('Fokus', 'Focus'),
            icon: const Icon(Icons.play_circle_outline),
            onPressed: () => c.go(FocusPage(task: x)),
          )
        : null,
  );
}

class Course extends StatelessWidget {
  final String id;
  const Course(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Planner>(), x = p.data[id]!, t = context.t;
    if (x['deleted'] == true) return sheet(t('Dihapus', 'Removed'), []);
    final tasks = p.list('task').where((a) => a['course'] == id);
    return sheet(
      x['title'],
      [
        Text("${x['code']}  ·  ${x['lecturer']}"),
        heading(
          '${tasks.where((a) => a['done'] == true).length}/${tasks.length}  ·  ${p.sum('minutes', p.events.where((a) => a['course'] == id).toList())} min',
        ),
        for (final k in ['task', 'schedule', 'note']) ...[
          ListTile(
            title: Text(kindName(context, k)),
            trailing: const Icon(Icons.add),
            onTap: () => context.go(Editor({'kind': k, 'course': id})),
          ),
          for (final a in p.list(k).where((a) => a['course'] == id))
            tile(context, a),
        ],
      ],
      actions: [
        IconButton(
          onPressed: () => context.go(Editor(x)),
          icon: const Icon(Icons.edit),
        ),
      ],
    );
  }
}

class Inbox extends StatefulWidget {
  const Inbox({super.key});
  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  final client = http.Client();
  late final api = ApiService(client);
  late Future<List<Todo>> future = api.fetch();
  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t, p = context.watch<Planner>();
    return sheet(t('Simulasi tugas dosen', 'Assignment simulation'), [
      OutlinedButton(
        onPressed: () async {
          try {
            final a = await api.post();
            if (context.mounted) context.msg('POST 201 · ${a.title} #${a.id}');
          } catch (_) {
            if (context.mounted) context.msg(t('POST gagal', 'POST failed'));
          }
        },
        child: Text(t('Kirim contoh (POST)', 'Send example (POST)')),
      ),
      FutureBuilder<List<Todo>>(
        future: future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (s.hasError || s.data!.isEmpty) {
            return TextButton(
              onPressed: () => setState(() => future = api.fetch()),
              child: Text(
                '${s.error is TimeoutException
                    ? 'Timeout'
                    : s.hasError
                    ? t('Gagal', 'Error')
                    : t('Kosong', 'Empty')} · ${t('Coba lagi', 'Retry')}',
              ),
            );
          }
          return Column(
            children: [
              for (final a in s.data!)
                ListTile(
                  title: Text(a.title),
                  trailing: const Icon(Icons.download),
                  enabled: !p.list('task').any((x) => x['source'] == a.id),
                  onTap: () => c.go(
                    Editor({'kind': 'task', 'title': a.title, 'source': a.id}),
                  ),
                ),
            ],
          );
        },
      ),
    ]);
  }
}

class Browse extends StatefulWidget {
  final bool all;
  const Browse({super.key, this.all = false});
  @override
  State<Browse> createState() => _BrowseState();
}

class _BrowseState extends State<Browse> {
  String q = '';
  bool grid = false, reverse = false;
  @override
  Widget build(BuildContext context) {
    final t = context.t, p = context.watch<Planner>(), key = 'last:${p.uid}';
    final courses = p.list('course');
    final last = p.prefs.getString(key);
    final filter = courses.any((x) => x['id'] == last) ? last : '';
    final rows =
        p.data.values
            .where(
              (x) =>
                  (widget.all
                      ? [
                          'task',
                          'note',
                          'schedule',
                          'course',
                        ].contains(x['kind'])
                      : x['kind'] == 'note' &&
                            (filter == '' || filter == x['course'])) &&
                  x['deleted'] != true &&
                  ('${x.values.join(' ')} ${p.course(x)}')
                      .toLowerCase()
                      .contains(q.toLowerCase()),
            )
            .toList()
          ..sort((a, b) {
            if ((a['pinned'] == true) != (b['pinned'] == true)) {
              return a['pinned'] == true ? -1 : 1;
            }
            return (reverse ? 1 : -1) *
                (a['updated'] as int).compareTo(b['updated']);
          });
    return sheet(
      widget.all ? t('Cari', 'Search') : t('Catatan', 'Notes'),
      [
        TextField(
          onChanged: (s) => setState(() => q = s),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: t('Cari di Studia', 'Search Studia'),
          ),
        ),
        if (!widget.all)
          Wrap(
            spacing: 6,
            children: [
              for (final x in [
                {'id': '', 'title': t('Semua', 'All')},
                ...courses,
              ])
                ChoiceChip(
                  label: Text(x['title']),
                  selected: filter == x['id'],
                  onSelected: (_) async {
                    await p.prefs.setString(key, x['id']);
                    if (mounted) setState(() {});
                  },
                ),
            ],
          ),
        if (rows.isEmpty) ...[
          const SizedBox(height: 48),
          Icon(
            Icons.auto_stories_outlined,
            size: 58,
            color: Theme.of(context).colorScheme.primary,
          ),
          Center(
            child: heading(
              q.isEmpty && !widget.all
                  ? t('Mulai catatan pertama', 'Start your first note')
                  : t('Belum ada hasil', 'No results'),
            ),
          ),
          if (!widget.all)
            Center(
              child: FilledButton.icon(
                onPressed: () =>
                    context.go(Editor({'kind': 'note', 'course': filter})),
                icon: const Icon(Icons.add),
                label: Text(t('Tulis catatan', 'Write a note')),
              ),
            ),
        ],
        if (grid)
          LayoutBuilder(
            builder: (c, size) => Wrap(
              spacing: 8,
              children: [
                for (final x in rows)
                  SizedBox(
                    width: (size.maxWidth - 8) / 2,
                    child: Card(
                      child: ListTile(
                        title: Text(x['title']),
                        subtitle: Text(
                          x['detail'] ?? '',
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => c.go(Editor(x)),
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          for (final x in rows) tile(context, x),
      ],
      actions: [
        if (!widget.all) ...[
          IconButton(
            onPressed: () => setState(() => reverse = !reverse),
            icon: const Icon(Icons.sort),
          ),
          IconButton(
            onPressed: () => setState(() => grid = !grid),
            tooltip: t('Ubah tampilan', 'Switch layout'),
            icon: Icon(grid ? Icons.view_list_rounded : Icons.grid_view),
          ),
          IconButton(
            onPressed: () =>
                context.go(Editor({'kind': 'note', 'course': filter})),
            icon: const Icon(Icons.add),
          ),
        ],
      ],
    );
  }
}

class Agenda extends StatefulWidget {
  const Agenda({super.key});
  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> {
  DateTime selected = DateTime.now();
  int mode = 0, filter = 0;
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Planner>(), t = context.t;
    final start = selected.subtract(Duration(days: selected.weekday - 1));
    final classes = p.list('schedule')
      ..sort((a, b) => a['start'].compareTo(b['start']));
    final tasks = p.list('task')..sort((a, b) => a['due'].compareTo(b['due']));
    return sheet(t('Agenda', 'Planner'), [
      OutlinedButton.icon(
        onPressed: () => context.go(const Inbox()),
        icon: const Icon(Icons.inbox_outlined),
        label: Text(t('Kotak masuk tugas', 'Assignment inbox')),
      ),
      Wrap(
        spacing: 5,
        children: [
          for (final e in [
            t('Agenda', 'Agenda'),
            t('Minggu', 'Week'),
            t('Bulan', 'Month'),
          ].indexed)
            ChoiceChip(
              label: Text(e.$2),
              selected: mode == e.$1,
              onSelected: (_) => setState(() => mode = e.$1),
            ),
        ],
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (int i = -1; i <= 1; i++)
            if (i == 0)
              Expanded(
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(selected),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              )
            else
              IconButton(
                icon: Icon(i < 0 ? Icons.chevron_left : Icons.chevron_right),
                onPressed: () => setState(
                  () => selected = mode == 2
                      ? DateTime(selected.year, selected.month + i, 1)
                      : selected.add(Duration(days: i * (mode == 1 ? 7 : 1))),
                ),
              ),
        ],
      ),
      if (mode == 2)
        LayoutBuilder(
          builder: (c, b) {
            final offset = DateTime(selected.year, selected.month).weekday - 1,
                count = DateUtils.getDaysInMonth(selected.year, selected.month);
            final cs = Theme.of(c).colorScheme;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: b.maxWidth.clamp(336.0, 700.0),
                child: Table(
                  children: [
                    TableRow(
                      children: [
                        for (int i = 1; i <= 7; i++)
                          Center(
                            child: Text(
                              weekday(c, i),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (int row = 0; row < (count + offset + 6) ~/ 7; row++)
                      TableRow(
                        children: [
                          for (int col = 0; col < 7; col++)
                            Builder(
                              builder: (c) {
                                final n = row * 7 + col - offset + 1;
                                if (n < 1 || n > count) {
                                  return const SizedBox.shrink();
                                }
                                final d = DateTime(
                                      selected.year,
                                      selected.month,
                                      n,
                                    ),
                                    sel = n == selected.day;
                                final hasClass = classes.any(
                                      (x) => x['day'] == d.weekday,
                                    ),
                                    hasTask = tasks.any(
                                      (x) => day(date(x['due'])) == day(d),
                                    );
                                return Semantics(
                                  selected: sel,
                                  label: MaterialLocalizations.of(c)
                                      .formatFullDate(d),
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(48, 48),
                                      backgroundColor: sel ? cs.primary : null,
                                      foregroundColor: sel
                                          ? cs.onPrimary
                                          : cs.onSurface,
                                    ),
                                    onPressed: () =>
                                        setState(() => selected = d),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('$n'),
                                        const SizedBox(height: 3),
                                        SizedBox(
                                          height: 6,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (hasClass)
                                                const CircleAvatar(
                                                  radius: 3,
                                                  backgroundColor: Color(
                                                    0xff409984,
                                                  ),
                                                ),
                                              if (hasTask)
                                                const CircleAvatar(
                                                  radius: 3,
                                                  backgroundColor: Color(
                                                    0xffed944e,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      if (mode == 2)
        Text(
          t(
            'Hijau · kelas     Jingga · tugas',
            'Green · classes     Orange · tasks',
          ),
        ),
      if (mode != 2)
        LayoutBuilder(
          builder: (c, b) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final d in List.generate(
                  7,
                  (i) => start.add(Duration(days: i)),
                ))
                  Builder(
                    builder: (c) {
                      final sel = day(d) == day(selected),
                          cs = Theme.of(c).colorScheme;
                      final has =
                          classes.any((x) => x['day'] == d.weekday) ||
                          tasks.any((x) => day(date(x['due'])) == day(d));
                      return SizedBox(
                        width: (b.maxWidth / 7).clamp(48.0, 90.0),
                        child: Semantics(
                          selected: sel,
                          label: MaterialLocalizations.of(c).formatFullDate(d),
                          child: Material(
                            color: sel ? cs.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => setState(() {
                                selected = d;
                                mode = 0;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: DefaultTextStyle(
                                  style: TextStyle(
                                    color: sel ? cs.onPrimary : cs.onSurface,
                                    fontSize: 12,
                                  ),
                                  child: Column(
                                    children: [
                                      Text(weekday(c, d.weekday)),
                                      const SizedBox(height: 5),
                                      Text(
                                        '${d.day}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      CircleAvatar(
                                        radius: 3,
                                        backgroundColor: !has
                                            ? Colors.transparent
                                            : sel
                                            ? cs.onPrimary
                                            : cs.primary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      for (final v
          in mode == 1
              ? List.generate(7, (i) => start.add(Duration(days: i)))
              : [selected]) ...[
        Row(
          children: [
            Expanded(
              child: heading(
                MaterialLocalizations.of(context).formatMediumDate(v),
              ),
            ),
            IconButton(
              tooltip: t('Tambah tugas', 'Add task'),
              onPressed: () => context.go(
                Editor({
                  'kind': 'task',
                  'due': DateTime(
                    v.year,
                    v.month,
                    v.day,
                    23,
                    59,
                  ).millisecondsSinceEpoch,
                }),
              ),
              icon: const Icon(Icons.add_task),
            ),
            IconButton(
              tooltip: t('Tambah jadwal', 'Add class'),
              onPressed: () =>
                  context.go(Editor({'kind': 'schedule', 'day': v.weekday})),
              icon: const Icon(Icons.more_time),
            ),
          ],
        ),
        for (final x in classes.where((x) => v.weekday == x['day']))
          tile(context, x),
        for (final x in tasks.where((x) => day(date(x['due'])) == day(v)))
          tile(context, x),
      ],
      heading(t('Semua tugas', 'All tasks')),
      Wrap(
        spacing: 5,
        children: [
          for (final e in [
            t('Aktif', 'Open'),
            t('Lewat', 'Late'),
            t('Selesai', 'Done'),
            t('3 hari', '3 days'),
          ].indexed)
            ChoiceChip(
              label: Text(e.$2),
              selected: filter == e.$1,
              onSelected: (_) => setState(() => filter = e.$1),
            ),
        ],
      ),
      for (final x in tasks.where(
        (x) => filter == 2
            ? x['done'] == true
            : x['done'] != true &&
                  (filter == 0 ||
                      (filter == 1
                          ? x['due'] < now
                          : x['due'] >= now && x['due'] <= now + 259200000)),
      ))
        tile(context, x),
      heading(t('Jadwal mingguan', 'Weekly classes')),
      for (final x in classes) tile(context, x),
    ]);
  }
}

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<Planner>(), t = context.t, dt = DateTime.now();
    final active = p.active;
    final classes =
        p.list('schedule').where((x) => x['day'] == dt.weekday).toList()
          ..sort((a, b) => a['start'].compareTo(b['start']));
    int minute = dt.hour * 60 + dt.minute, free = 0;
    for (final x in classes) {
      if (x['start'] > minute) {
        free = x['start'] - minute - 15;
        break;
      }
      if (x['end'] > minute) minute = x['end'];
    }
    final timeline = [
      ...classes,
      ...p.list('task').where((x) => day(date(x['due'])) == day(dt)),
    ];
    int time(RowData x) =>
        x['start'] ?? (date(x['due']).hour * 60 + date(x['due']).minute);
    timeline.sort((a, b) => time(a).compareTo(time(b)));
    final a = active.firstOrNull;
    final l = MaterialLocalizations.of(context);
    final minutes = p.sum(
      'minutes',
      p.events.where((x) => day(date(x['time'])) == day(dt)).toList(),
    );

    return sheet(
      'studia ✦',
      [
        Text(
          l.formatFullDate(dt),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 3, bottom: 18),
          child: Text(
            '${t("Halo", "Hi")}, ${p.profile["name"]}!',
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
        ),
        StudyCover(
          title: a?['title'] ?? t('Waktunya belajar', 'Time to study'),
          detail: a == null
              ? t(
                  'Pilih durasi dan mulai sesi fokus.',
                  'Choose a duration and start a session.',
                )
              : '${t("Prioritas", "Priority")}  ·  ${a["minutes"]} min\n${l.formatMediumDate(date(a["due"]))}  ·  ${hm(date(a["due"]).hour * 60 + date(a["due"]).minute)}',
          action: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffffcb96),
              foregroundColor: const Color(0xff31223f),
            ),
            onPressed: () => context.go(FocusPage(task: a)),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              p.timer['end'] != null
                  ? t('Lanjut fokus', 'Resume focus')
                  : t('Mulai fokus', 'Start focus'),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (final e in [
              ('${active.length}', t('Tugas aktif', 'Open tasks')),
              ('${classes.length}', t('Kelas', 'Classes')),
              ('$minutes min', t('Fokus', 'Focus')),
            ].indexed) ...[
              if (e.$1 > 0)
                const SizedBox(height: 34, child: VerticalDivider()),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      e.$2.$1,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(e.$2.$2, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ],
          ],
        ),
        if (a != null) ...[
          heading(t('Prioritas', 'Priority')),
          tile(context, a),
          Text(
            '${t("Skor", "Score")} ${score(a, now).round()} · ${t("Urgensi, durasi dan langkah tersisa", "Urgency, duration and remaining steps")}',
          ),
        ],
        if (minute == dt.hour * 60 + dt.minute &&
            free > 0 &&
            active.any((x) => x['minutes'] <= free))
          Card(
            child: ListTile(
              leading: const Icon(Icons.hourglass_bottom),
              title: Text('${t("Waktu luang", "Free time")} · $free min'),
              subtitle: Text(
                active.firstWhere((x) => x['minutes'] <= free)['title'],
              ),
            ),
          ),
        heading(t('Hari ini', 'Today')),
        if (classes.any((x) => x['start'] > dt.hour * 60 + dt.minute))
          Builder(
            builder: (c) {
              final next = classes.firstWhere(
                (x) => x['start'] > dt.hour * 60 + dt.minute,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${t("Kelas berikutnya", "Next class")}  ·  ${hm(next["start"])}  ·  ${next["title"]}',
                  style: TextStyle(
                    color: Theme.of(c).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        if (timeline.isEmpty)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            tileColor: Theme.of(context).colorScheme.surface,
            leading: const Icon(Icons.event_available_outlined),
            title: Text(t('Jadwal kosong', 'No events')),
            subtitle: Text(t('Tambahkan kelas hari ini', 'Add a class today')),
            trailing: const Icon(Icons.add),
            onTap: () =>
                context.go(Editor({'kind': 'schedule', 'day': dt.weekday})),
          ),
        for (final x in timeline) tile(context, x),
        heading(t('Mata kuliah', 'Courses')),
        for (final x
            in p.list('course')..sort(
              (a, b) =>
                  (a['archive'] == true ? 1 : 0) -
                  (b['archive'] == true ? 1 : 0),
            ))
          tile(context, x),
        TextButton.icon(
          onPressed: () => context.go(const Editor({'kind': 'course'})),
          icon: const Icon(Icons.add),
          label: Text(t('Tambah mata kuliah', 'Add course')),
        ),
        for (final x in p.list('note').where((x) => x['pinned'] == true))
          tile(context, x),
      ],
      actions: [
        IconButton(
          onPressed: () => context.go(const Browse(all: true)),
          tooltip: t('Cari', 'Search'),
          icon: const Icon(Icons.search),
        ),
      ],
    );
  }
}

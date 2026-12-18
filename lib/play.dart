import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'ui.dart';
import 'motion.dart';
import 'room.dart';

const rooms = [
  'Cozy Dorm',
  'Midnight Coder',
  'Japanese Study Room',
  'Rainy Café',
  'Grand Library',
  'Celestial Observatory',
];
const outfits = [
  'Classic Scholar',
  'Campus Hoodie',
  'Varsity Jacket',
  'Midnight Coder',
  'Library Nerd',
  'Coffee Enthusiast',
  'Cozy Pajamas',
  'Lo-Fi Listener',
  'Lab Researcher',
  'Academic Wizard',
  'Graduation Day',
  'Legendary Scholar',
];
const forms = [
  'Little Learner',
  'Curious Scholar',
  'Dedicated Student',
  'Academic Guardian',
  'Legendary Companion',
];
void reward(BuildContext c, int n, String s) {
  showModalBottomSheet<void>(
    context: c,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: LiveMoka(
                pose: n,
                height: 160,
                motion: c.p.profile['reduce'] != true,
                outfit: c.p.profile['outfit'] ?? 1,
                stage: stage(c.p.level),
              ),
            ),
            heading(s),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    ),
  );
}

class Companion extends StatefulWidget {
  final int initialTab;
  const Companion({super.key, this.initialTab = 0});
  @override
  State<Companion> createState() => _CompanionState();
}

class _CompanionState extends State<Companion> {
  late int tab = widget.initialTab;
  int pose = 0, face = 0;
  bool illustration = false;
  Timer? timer;
  bool paying = false;
  void react(int n) {
    timer?.cancel();
    setState(() => pose = n);
    timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => pose = 0);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Planner>(), t = context.t;
    final key = ['outfit', 'room', 'stage'][tab],
        group = ['06', '08', '07'][tab],
        names = [outfits, rooms, forms][tab];
    final equipped = p.profile[key] ?? (tab == 2 ? stage(p.level) : 1);
    return sheet(p.profile['pet'] ?? 'Moka', [
      Center(
        child: GestureDetector(
          onTap: () => react(pose == 7 ? 1 : 9),
          onDoubleTap: () => react(10),
          onLongPress: () => react(7),
          onHorizontalDragEnd: (_) => react(8),
          child: AnimatedSwitcher(
            duration:
                MediaQuery.disableAnimationsOf(context) ||
                    p.profile['reduce'] == true
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: KeyedSubtree(
              key: ValueKey('$tab-$pose-$equipped'),
              child: pose == 0 && (illustration || tab == 1)
                  ? art(group, equipped, height: 200)
                  : LiveMoka(
                      pose: pose == 0 ? 1 : pose,
                      face: pose == 0 ? face : 0,
                      outfit: p.profile['outfit'] ?? 1,
                      stage: p.profile['stage'] ?? stage(p.level),
                      motion: p.profile['reduce'] != true,
                    ),
            ),
          ),
        ),
      ),
      if (tab != 1)
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => setState(() => illustration = !illustration),
              icon: Icon(illustration ? Icons.animation : Icons.image_outlined),
              label: Text(
                illustration
                    ? t('Animasi', 'Animation')
                    : t('Ilustrasi asli', 'Original artwork'),
              ),
            ),
            if (!illustration)
              PopupMenuButton<int>(
                tooltip: t('Ekspresi', 'Expression'),
                icon: const Icon(Icons.mood),
                onSelected: (v) => setState(() => face = v),
                itemBuilder: (c) => [
                  for (final e in [
                    t('Otomatis', 'Auto'),
                    'Smug',
                    'Curious',
                    'Focused',
                    'Wink',
                    'Cozy',
                    'Drowsy',
                    'Yawn',
                    'Asleep',
                    'Alert',
                    'Excited',
                    'Laughing',
                    'Proud',
                    'Surprised',
                    'Confused',
                    'Concerned',
                    'Encouraging',
                  ].indexed)
                    PopupMenuItem(value: e.$1, child: Text(e.$2)),
                ],
              ),
          ],
        ),
      Center(
        child: Text(
          'Lv ${p.level}     ✦ ${p.sum("sparks")}     Bond ${1 + (p.events.where((x) => x['xp'] > 0).length ~/ 5).clamp(0, 6)}',
        ),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (final e in [
            t('Kostum', 'Outfits'),
            t('Ruang', 'Rooms'),
            t('Evolusi', 'Evolution'),
          ].indexed)
            ChoiceChip(
              label: Text(e.$2),
              selected: tab == e.$1,
              onSelected: (_) => setState(() => tab = e.$1),
            ),
        ],
      ),
      for (final e in names.indexed)
        Builder(
          builder: (c) {
            final n = e.$1 + 1;
            final cost = tab == 2
                ? 0
                : tab == 1
                ? [0, 500, 750, 1000, 0, 0][e.$1]
                : [0, 150, 400, 750, 0, 200, 250, 0, 0, 0, 0, 0][e.$1];
            final req = tab == 2
                ? [1, 10, 20, 30, 50][e.$1]
                : tab == 1
                ? (n == 6 ? 50 : 1)
                : {10: 25, 12: 50}[n] ?? 1;
            final id = 'buy$key$n';
            final owned = p.data['e$id'] != null;
            String? lock;
            if (req > p.level) lock = 'Lv $req';
            if (tab == 1 && n == 5 && p.sum('minutes') < 3000) {
              lock = '3000 min';
            }
            if (tab == 0) {
              if (n == 5 && p.list('note').length < 25) {
                lock = t('25 catatan', '25 notes');
              }
              if (n == 8 &&
                  p.events.where((x) => x['minutes'] > 0).length < 20) {
                lock = t('20 sesi', '20 sessions');
              }
              if (n == 9 &&
                  p.list('task').where((x) => x['done'] == true).length < 50) {
                lock = t('50 tugas selesai', '50 tasks completed');
              }
              if (n == 11 &&
                  !p.list('course').any((x) => x['archive'] == true)) {
                lock = t('Arsip mata kuliah', 'Archive a course');
              }
            }
            final price = owned ? 0 : cost;
            return ListTile(
              leading: art(group, n, width: 54, height: 54),
              title: Text(e.$2),
              subtitle: Text(
                equipped == n
                    ? t('Aktif', 'Equipped')
                    : lock ??
                          (price > 0 ? '✦ $price' : t('Tersedia', 'Available')),
              ),
              onTap: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(e.$2),
                    content: SingleChildScrollView(child: art(group, n)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: Text(t('Tutup', 'Close')),
                      ),
                      FilledButton(
                        onPressed: lock != null || p.sum('sparks') < price
                            ? null
                            : () => Navigator.pop(d, true),
                        child: Text(
                          lock ??
                              (price > 0
                                  ? '${t("Beli", "Buy")} ✦ $price'
                                  : t('Pasang', 'Equip')),
                        ),
                      ),
                    ],
                  ),
                );
                if (yes == true &&
                    !paying &&
                    mounted &&
                    p.sum('sparks') >= price) {
                  paying = true;
                  try {
                    if (price > 0) await p.award(id, 0, -price);
                    await p.setProfile({key: n});
                    if (context.mounted && key == 'stage' && n != equipped) {
                      reward(context, 10, e.$2);
                    }
                  } finally {
                    paying = false;
                  }
                }
              },
            );
          },
        ),
    ]);
  }
}

class Review extends StatelessWidget {
  const Review({super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.t, p = context.watch<Planner>(), d = DateTime.now();
    final acts = p.events
        .where((x) => x['xp'] > 0 && !x['id'].startsWith('eclaim'))
        .toList();
    final days = List.generate(
      7,
      (i) => day(d.subtract(Duration(days: 6 - i))),
    );
    final counts = days
        .map((s) => acts.where((x) => day(date(x['time'])) == s).length)
        .toList();
    final week = counts.fold(0, (a, b) => a + b);
    final best = counts.reduce((a, b) => a > b ? a : b);
    final done = p.list('task').where((x) => x['done'] == true);
    final streaks = streak(acts.map((x) => day(date(x['time']))), d);
    final monday = day(d.subtract(Duration(days: d.weekday - 1)));
    final quests = [
      (t('Aktif hari ini', 'Active today'), counts.last, 1, days.last),
      (
        t('Aktivitas pekan ini', 'Activities this week'),
        acts.where((x) => day(date(x['time'])).compareTo(monday) >= 0).length,
        7,
        monday,
      ),
      ('First Step', done.length, 1, 'first'),
      ('Note Taker', p.list('note').length, 10, 'notes'),
      ('Deep Focus', p.sum('minutes'), 600, 'focus'),
      ('On Fire', streaks, 7, 'streak'),
      ('Scholar', done.length, 50, 'scholar'),
    ];
    return sheet(t('Progres', 'Insights'), [
      heading('🔥 $streaks  ·  ${p.sum("minutes")} min  ·  ${p.sum("xp")} XP'),
      Text(
        '${t("Tepat waktu", "On time")}  ${done.where((x) => x['finished'] <= x['due']).length}/${done.length}',
      ),
      heading(t('7 hari terakhir', 'Last 7 days')),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final e in counts.indexed)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${e.$2}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 22,
                      height: 5 + (best == 0 ? 0.0 : 90 * e.$2 / best),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: e.$2 == 0
                            ? Theme.of(context).colorScheme.outlineVariant
                            : e.$2 == best
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0xffb3a1dc),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      weekday(context, DateTime.parse(days[e.$1]).weekday),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (best == 0)
        Text(t('Belum ada aktivitas minggu ini.', 'No activity this week.')),
      if (best > 0)
        Text(
          '${t("Hari terbaik", "Best day")} ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(days[counts.indexOf(best)]))} · $week',
        ),
      for (final x in p.list('course'))
        ListTile(
          title: Text(x['title']),
          trailing: Text(
            '${p.sum("minutes", acts.where((a) => a["course"] == x["id"]).toList())} min',
          ),
        ),
      heading(t('7 hari mendatang', 'Next 7 days')),
      for (final x in p.active.where(
        (x) => x['due'] >= now && x['due'] <= now + 604800000,
      ))
        Text(
          '${MaterialLocalizations.of(context).formatMediumDate(date(x['due']))}   ${x['title']}',
        ),
      heading(t('Misi dan lencana', 'Quests and badges')),
      for (final e in quests.indexed)
        Builder(
          builder: (c) {
            final q = e.$2,
                key = 'claim${e.$1}${q.$4}',
                got = p.data.containsKey('e$key');
            return ListTile(
              title: Text(q.$1),
              subtitle: Text('${q.$2} / ${q.$3}   ·   +20 XP   ✦ 10'),
              trailing: got
                  ? const Icon(Icons.verified)
                  : TextButton(
                      onPressed: q.$2 < q.$3
                          ? null
                          : () async {
                              await p.award(key, 20, 10);
                              if (c.mounted) reward(c, 12, '+20 XP   ✦ 10');
                            },
                      child: Text(t('Klaim', 'Claim')),
                    ),
            );
          },
        ),
    ]);
  }
}

class FocusPage extends StatefulWidget {
  final RowData? task;
  const FocusPage({super.key, this.task});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  Timer? ticker;
  int mins = 25;
  bool finishing = false;
  int activity = 2;
  int audioReset = 0;
  final custom = TextEditingController();
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final s = context.p.timer;
      if (s['end'] != null && s['left'] == null && s['end'] <= now) {
        finish();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    custom.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (finishing) return;
    finishing = true;
    final p = context.p, t = context.t, x = p.timer;
    final int n = x['mins'];
    final level = p.level;
    if (!await p.settleFocus(now)) {
      finishing = false;
      return;
    }
    if (mounted) {
      reward(
        context,
        p.level > level ? 10 : 8,
        x['break'] == true
            ? t('Istirahat selesai', 'Break finished')
            : stage(p.level) > stage(level)
            ? '${t("Evolusi", "Evolution")} V${stage(p.level)}  ·  +$n XP   ✦ 5'
            : '+$n XP   ✦ 5',
      );
    }
    finishing = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Planner>(),
        s = p.timer,
        t = context.t,
        active = s['end'] != null,
        paused = s['left'] != null;
    final int remaining = active ? (s['left'] ?? s['end'] - now) : mins * 60000;
    final room = p.profile['room'] ?? 1;
    Future<void> start(int n, bool rest) => p.save({
      'id': 'timer',
      'kind': 'timer',
      'session': now,
      'activity': activity,
      'title': widget.task?['title'] ?? '',
      'course': widget.task?['course'],
      'mins': n,
      'break': rest,
      'end': now + n * 60000,
    });
    return sheet(t('Ruang fokus', 'Focus room'), [
      Center(
        child: Text(
          active ? s['title'] : widget.task?['title'] ?? rooms[room - 1],
        ),
      ),
      Center(
        child: Text(
          hm((remaining / 1000).ceil().clamp(0, 999999)),
          style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold),
        ),
      ),
      if (active)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LinearProgressIndicator(
            value: (1 - remaining / ((s['mins'] as int) * 60000)).clamp(
              0.0,
              1.0,
            ),
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      StudyScene(
        key: ValueKey(audioReset),
        room: room,
        pose: !active
            ? 1
            : paused
            ? 5
            : s['break'] == true
            ? (remaining > s['mins'] * 60000 - 2400
                  ? 8
                  : remaining > s['mins'] * 60000 - 30000
                  ? 6
                  : 7)
            : (s['activity'] ?? 2),
        locked: active && !paused && s['break'] != true,
      ),
      TextButton.icon(
        icon: const Icon(Icons.chair_outlined),
        label: Text(t('Ganti ruang', 'Change room')),
        onPressed: () {
          setState(() => audioReset++);
          context.go(const Companion(initialTab: 1));
        },
      ),
      if (!active) ...[
        DropdownButtonFormField<int>(
          initialValue: activity,
          decoration: InputDecoration(labelText: t('Aktivitas', 'Activity')),
          items: [
            for (final e in [
              t('Membaca', 'Reading'),
              t('Mengetik', 'Typing'),
              t('Menulis', 'Writing'),
              t('Mendengarkan', 'Listening'),
            ].indexed)
              DropdownMenuItem(value: e.$1 + 2, child: Text(e.$2)),
          ],
          onChanged: (v) => setState(() => activity = v ?? 2),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final n in [15, 25, 50])
              ChoiceChip(
                label: Text('$n min'),
                selected: mins == n,
                onSelected: (_) => setState(() {
                  custom.clear();
                  mins = n;
                }),
              ),
          ],
        ),
        field(
          custom,
          t('Menit lain (1–180)', 'Custom minutes (1–180)'),
          type: TextInputType.number,
          change: (v) {
            final m = int.tryParse(v);
            if (m != null && m > 0 && m <= 180) setState(() => mins = m);
          },
        ),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(custom.text);
            if (custom.text.isNotEmpty && (v == null || v < 1 || v > 180)) {
              context.msg(t('Pilih 1–180 menit', 'Choose 1–180 minutes'));
              return;
            }
            start(mins, false);
          },
          child: Text(t('Mulai', 'Start')),
        ),
        Wrap(
          children: [
            for (final n in [5, 15])
              TextButton(
                onPressed: () => start(n, true),
                child: Text('${t("Istirahat", "Break")} $n min'),
              ),
          ],
        ),
      ] else ...[
        heading(s['break'] == true ? t('Istirahat', 'Break') : rooms[room - 1]),
        FilledButton(
          onPressed: () => p.save({
            ...s,
            'left': paused ? null : remaining,
            'end': paused ? now + remaining : s['end'],
          }),
          child: Text(paused ? t('Lanjut', 'Resume') : t('Jeda', 'Pause')),
        ),
        TextButton(
          onPressed: () async {
            if (await confirm(
              context,
              t('Akhiri tanpa hadiah?', 'End without reward?'),
            )) {
              await p.save({'id': 'timer', 'kind': 'timer'});
            }
          },
          child: Text(t('Akhiri', 'End')),
        ),
      ],
    ]);
  }
}

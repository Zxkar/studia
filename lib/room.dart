import 'dart:math' as m;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'ui.dart';
import 'motion.dart';
import 'data.dart';

class StudyScene extends StatefulWidget {
  final int room, pose;
  final bool locked;
  const StudyScene({
    super.key,
    required this.room,
    required this.pose,
    required this.locked,
  });
  @override
  State<StudyScene> createState() => _StudySceneState();
}

class _StudySceneState extends State<StudyScene>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 360),
  );
  static const audio = MethodChannel('studia/ambient');
  bool sound = false, live = true;
  int soundRoom = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> play(int n) async {
    if (soundRoom == n) return;
    soundRoom = n;
    try {
      await audio.invokeMethod('room', n);
    } catch (_) {
      if (mounted && n > 0) {
        setState(() => sound = false);
        context.msg(context.t('Audio tidak tersedia', 'Audio unavailable'));
      }
    }
  }

  @override
  void deactivate() {
    play(0);
    super.deactivate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    live = state == AppLifecycleState.resumed;
    play(sound && live ? widget.room : 0);
  }

  @override
  void didUpdateWidget(StudyScene old) {
    super.didUpdateWidget(old);
    if (widget.room != old.room && sound && live) play(widget.room);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    play(0);
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final p = c.watch<Planner>(), t = c.t, r = widget.room;
    final reduced =
        MediaQuery.disableAnimationsOf(c) || p.profile['reduce'] == true;
    if (reduced) {
      clock.stop();
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
    final phase = p.profile['light'] ?? 0;
    final current = phase == 0 ? lightPhase(DateTime.now().hour) : phase;
    final key = 'detail$r', alt = p.profile[key] == true;
    final labels = [
      t('Lampu meja', 'Desk lamp'),
      t('Monitor indigo', 'Indigo monitor'),
      t('Lentera', 'Lantern'),
      t('Hujan sedang', 'Steady rain'),
      t('Putar globe', 'Turn globe'),
      t('Putar cincin', 'Turn ring'),
    ];
    final col = [
      Colors.transparent,
      const Color(0x18ffac54),
      Colors.transparent,
      const Color(0x33e77738),
      const Color(0x50132453),
    ][current];
    final tint = (r == 2 || r == 6) ? Colors.transparent : col;
    final height = (MediaQuery.sizeOf(c).height * .32).clamp(176.0, 320.0);
    return Column(
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                if (widget.pose == 1)
                  Image.asset(
                    'assets/08_$r.jpg',
                    height: height,
                    errorBuilder: (_, e, s) => SizedBox(
                      height: height,
                      width: 230,
                      child: const Icon(Icons.landscape_outlined),
                    ),
                  ),
                if (widget.pose != 1)
                  SizedBox(
                    width: height * 1.38,
                    height: height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/08_$r.jpg',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, e, s) =>
                              const ColoredBox(color: Color(0xff39324c)),
                        ),
                        Positioned.fill(
                          top: height * .42,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const [
                                    Color(0xff744023),
                                    Color(0xff171e44),
                                    Color(0xff835133),
                                    Color(0xff20465a),
                                    Color(0xff563521),
                                    Color(0xff252248),
                                  ][r - 1],
                                  const Color(0xff2f223a),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: height * .42,
                          child: Container(
                            height: height * .032,
                            color: const Color(0xffbf8050),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            height: height * .24,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xffce945e), Color(0xff85502f)],
                              ),
                              border: Border(
                                top: BorderSide(
                                  color: Color(0xffffdb9b),
                                  width: 3,
                                ),
                                bottom: BorderSide(
                                  color: Color(0xff6b3c2b),
                                  width: 8,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: height * .06,
                          bottom: height * .13,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final i in [0, 1, 2])
                                Container(
                                  width: height * (.21 + i * .02),
                                  height: height * .054,
                                  decoration: BoxDecoration(
                                    color: const [
                                      Color(0xffad6445),
                                      Color(0xff356960),
                                      Color(0xff53466d),
                                    ][i],
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Container(
                                      width: height * .175,
                                      height: height * .029,
                                      color: const Color(0xffffe9be),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Positioned(
                          right: height * .1,
                          bottom: height * .12,
                          child: Icon(
                            [
                              Icons.coffee_rounded,
                              Icons.headphones_rounded,
                              Icons.emoji_food_beverage,
                              Icons.local_cafe_rounded,
                              Icons.public,
                              Icons.auto_awesome,
                            ][r - 1],
                            size: height * .14,
                            color: const Color(0xffffdb99),
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: reduced ? 0 : 20000),
                    color: tint,
                  ),
                ),
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    duration: Duration(
                      milliseconds: reduced
                          ? 0
                          : r == 6
                          ? 1800
                          : r == 5
                          ? 1400
                          : 500,
                    ),
                    tween: Tween(end: alt ? 1 : 0),
                    builder: (c, v, _) => RepaintBoundary(
                      child: CustomPaint(
                        painter: Environment(clock, r, v, reduced),
                      ),
                    ),
                  ),
                ),
                if (widget.pose != 1)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: LiveMoka(
                        key: ValueKey(widget.pose),
                        pose: widget.pose,
                        outfit: p.profile['outfit'] ?? 1,
                        stage: p.profile['stage'] ?? stage(p.level),
                        motion: !reduced,
                        height: height * .9,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              isSelected: sound,
              tooltip: t('Suara ruang', 'Room sound'),
              icon: Icon(sound ? Icons.volume_up : Icons.volume_off_outlined),
              onPressed: () {
                setState(() => sound = !sound);
                play(sound ? widget.room : 0);
              },
            ),
            IconButton(
              tooltip: t('Pencahayaan', 'Lighting'),
              onPressed: r == 2 || r == 6
                  ? null
                  : () async {
                      final l = await showModalBottomSheet<int>(
                        context: c,
                        builder: (d) => SafeArea(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final e in [
                                  t('Otomatis', 'Auto'),
                                  t('Pagi', 'Morning'),
                                  t('Siang', 'Day'),
                                  t('Sore', 'Evening'),
                                  t('Malam', 'Night'),
                                ].indexed)
                                  ListTile(
                                    title: Text(e.$2),
                                    selected: e.$1 == phase,
                                    onTap: () => Navigator.pop(d, e.$1),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (l != null && mounted) {
                        await p.setProfile({'light': l});
                      }
                    },
              icon: const Icon(Icons.brightness_6_outlined),
            ),
            FilterChip(
              label: Text(labels[r - 1]),
              selected: alt,
              onSelected: widget.locked ? null : (v) => p.setProfile({key: v}),
            ),
          ],
        ),
        if (widget.pose != 1)
          Text(
            widget.locked
                ? t('Yuk, fokus bareng.', 'Let’s focus together.')
                : t('Waktunya istirahat.', 'Time for a break.'),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

class Environment extends CustomPainter {
  final Animation<double> clock;
  final int room;
  final double alt;
  final bool reduced;
  Environment(this.clock, this.room, this.alt, this.reduced)
    : super(repaint: clock);
  @override
  bool shouldRepaint(Environment old) =>
      old.room != room || old.alt != alt || old.reduced != reduced;
  @override
  void paint(Canvas c, Size s) {
    final t = reduced ? 0.0 : clock.value * 360;
    c.scale(s.width, s.height);
    void dot(double x, double y, double rad, Color color) =>
        c.drawCircle(Offset(x, y), rad, Paint()..color = color);
    void stroke(double x, double y, double u, double v, double w, Color col) =>
        c.drawLine(
          Offset(x, y),
          Offset(u, v),
          Paint()
            ..color = col
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round,
        );
    void glow(double x, double y, double rad, Color color) {
      final rect = Rect.fromCircle(center: Offset(x, y), radius: rad);
      c.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
              .createShader(rect),
      );
    }

    if (room == 1) {
      glow(.7, .37, .36, Color.fromARGB((alt * 105).round(), 255, 200, 90));
      for (int i = 0; i < 2; i++) {
        final k = (t / 4 + i * .5) % 1;
        final x = .84 + i * .035;
        c.drawPath(
          Path()
            ..moveTo(x, .73 - .06 * k)
            ..relativeCubicTo(.026, -.02, -.024, -.022, 0, -.05),
          Paint()
            ..color = Colors.white.withAlpha((125 * m.sin(m.pi * k)).round())
            ..style = PaintingStyle.stroke
            ..strokeWidth = .007,
        );
      }
    }
    if (room == 2) {
      c.save();
      c.clipRect(const Rect.fromLTWH(.11, .294, .24, .13));
      for (int i = 0; i < 7; i++) {
        final y = .295 + ((i + 1 - (t % 12 / .8).clamp(0, 1)) % 7) * .018;
        stroke(
          .126,
          y,
          .15 + .025 * (i % 5),
          y,
          .004,
          Color.lerp(Colors.lightBlueAccent, Colors.deepPurpleAccent, alt)!,
        );
      }
      c.restore();
      glow(.17, .33, .23, Color.fromARGB((alt * 60).round(), 90, 65, 255));
      glow((t / 60) % 1, .11, .13, const Color(0x28569aff));
    }
    if (room == 3) {
      glow(.08, .62, .29, Color.fromARGB((alt * 140).round(), 255, 182, 72));
      final k = t % 24 / 5;
      if (k < 1) {
        c.save();
        c.translate(.72 + .07 * m.sin(6 * k), .08 + .31 * k);
        c.rotate(5 * k);
        c.drawOval(
          const Rect.fromLTWH(-.016, -.008, .032, .016),
          Paint()..color = Colors.deepOrange.shade400,
        );
        c.restore();
      }
    }
    if (room == 4) {
      c.save();
      c.clipRect(const Rect.fromLTWH(0, 0, .4, .38));
      for (int i = 0; i < 32 + alt * 44; i++) {
        final x = (i * .617) % .4,
            y = ((i * .311 + t * (1 + i % 3) / 6) % 1) * .45;
        stroke(x, y, x - .009, y + .037, .002, const Color(0x99bcdeff));
      }
      for (int i = 0; i < 4; i++) {
        dot(
          .04 + i * .095,
          ((t / (4 + i % 3) + i * .32) % 1) * .38,
          .005,
          const Color(0xaaddf3ff),
        );
      }
      c.restore();
    }
    if (room == 5 || room == 1) {
      for (int i = 0; i < 6; i++) {
        final f = (t / (15 + i % 2 * 3) + i * .23) % 1;
        dot(
          .13 + .21 * i / 6 + .03 * m.sin(f * 6.283),
          .36 - f * .32,
          .004,
          Colors.white.withAlpha((180 * m.sin(f * m.pi)).round()),
        );
      }
    }
    if (room == 5 || room == 6) {
      c.save();
      c.translate(room == 5 ? 0.104 : .839, room == 5 ? 0.45 : .715);
      c.rotate(alt * (room == 5 ? 0.61 : .698));
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: .12, height: .055),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .007
          ..color = const Color(0xffefbf60),
      );
      c.restore();
    }
    if (room == 6) {
      for (int i = 0; i < 5; i++) {
        final x = .1 + i * .19, y = .09 + i % 3 * .085;
        glow(
          x,
          y,
          .028,
          Colors.white.withAlpha((190 + 25 * m.sin(t * m.pi / 3 + i)).round()),
        );
      }
      final k = (t % 72) / 1.5;
      if (k < 1 && !reduced) {
        stroke(
          .2 + k * .55,
          .1 + k * .12,
          .23 + k * .55,
          .106 + k * .12,
          .004,
          Colors.white70,
        );
      }
    }
  }
}

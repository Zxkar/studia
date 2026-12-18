import 'moka_volume.dart';

import 'dart:math' as m;

import 'package:flutter/material.dart';

int lightPhase(int hour) => hour < 5 || hour >= 19
    ? 4
    : hour < 11
    ? 1
    : hour < 16
    ? 2
    : 3;
int expressionFor(int pose, double s) {
  switch (pose) {
    case 2:
    case 3:
    case 4:
    case 5:
      return 3;
    case 6:
      return 5;
    case 7:
      return 8;
    case 8:
      return s < .4
          ? 6
          : s < 1.8
          ? 7
          : 5;
    case 9:
      return s < .35 ? 4 : 16;
    case 10:
      return 10;
    case 11:
      return s < .6 ? 13 : 11;
    case 12:
      return 12;
    default:
      return s % 16 < 1.2 ? 2 : 1;
  }
}

class LiveMoka extends StatefulWidget {
  final int pose, outfit, stage, face;
  final double height;
  final bool motion;
  const LiveMoka({
    super.key,
    this.pose = 1,
    this.outfit = 1,
    this.stage = 1,
    this.face = 0,
    this.height = 208,
    this.motion = true,
  });
  @override
  State<LiveMoka> createState() => _LiveMokaState();
}

class _LiveMokaState extends State<LiveMoka>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 240),
  );
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final moving = widget.motion && !MediaQuery.disableAnimationsOf(c);
    if (moving && !clock.isAnimating) {
      clock.repeat();
    } else if (!moving) {
      clock.stop();
    }
    return Semantics(
      image: true,
      label: 'Moka',
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.height,
          child: CustomPaint(
            painter: CatPaint(
              clock,
              widget.pose,
              widget.outfit,
              widget.stage,
              widget.face,
            ),
          ),
        ),
      ),
    );
  }
}

class CatPaint extends CustomPainter {
  final Animation<double> clock;
  final int pose, outfit, stage, face;
  CatPaint(this.clock, this.pose, this.outfit, this.stage, this.face)
    : super(repaint: clock);
  @override
  bool shouldRepaint(CatPaint old) =>
      old.pose != pose ||
      old.face != face ||
      old.outfit != outfit ||
      old.stage != stage;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.shortestSide / 240);
    final t = clock.value * 240, breath = m.sin(t * m.pi / 2);
    final f = face == 0 ? expressionFor(pose, t) : face;
    const orange = Color(0xffef883e),
        cream = Color(0xffffdda9),
        brown = Color(0xff632d21),
        stripe = Color(0xffb84a20),
        gold = Color(0xffffc549),
        purple = Color(0xff46335c);
    final cloth = const [
      purple,
      Color(0xff69745a),
      Color(0xff922e32),
      Color(0xff374155),
      Color(0xff775c4e),
      Color(0xff975635),
      Color(0xff698dba),
      Color(0xff9e8ac5),
      Colors.white,
      Color(0xff633b95),
      Color(0xff302541),
      Color(0xff164776),
    ][(outfit - 1).clamp(0, 11)];
    void oval(double x, double y, double w, double h, Color color) =>
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          Paint()..color = color,
        );
    void line(
      double x,
      double y,
      double u,
      double v,
      Color color, [
      double width = 3,
    ]) => c.drawLine(
      Offset(x, y),
      Offset(u, v),
      Paint()
        ..color = color
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width,
    );
    void path(Path path, Color col, [double width = 0]) => c.drawPath(
      path,
      Paint()
        ..color = col
        ..strokeCap = StrokeCap.round
        ..style = width == 0 ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = width,
    );
    void star(double x, double y, double r) {
      final shape = Path()..moveTo(x, y - r);
      for (int i = 1; i < 8; i++) {
        final angle = i * m.pi / 4, radius = i.isEven ? r : r * .36;
        shape.lineTo(x + radius * m.sin(angle), y - radius * m.cos(angle));
      }
      path(shape..close(), gold);
    }

    if (stage == 5) {
      c.drawOval(
        const Rect.fromLTWH(9, 45, 222, 145),
        Paint()
          ..color = gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      star(120 + 111 * m.cos(t), 117 + 72 * m.sin(t), 6);
    }
    if (pose == 10 || outfit == 10 || outfit == 11) {
      c.translate(12, 22);
      c.scale(.90);
    }
    oval(121, 219, 155, 15, const Color(0x222f1641));
    c.save();
    c.translate(170, 203);
    c.rotate(.11 * m.sin(t * m.pi / 3));
    volume(c, 14, -34, 70, 111, orange, angle: .31, stripes: 3);
    c.restore();
    final jump = pose == 10 ? 12 * m.sin(m.pi * t.clamp(0.0, 1.0)) : 0.0;
    c.translate(0, -jump);
    volume(c, 120, 165, 135, 103, orange, stripes: 3);
    volume(c, 120, 163, 94, 101, cream);
    if (outfit > 1) {
      oval(120, 165, 112, 90, cloth);
      line(120, 145, 120, 207, cream, 2);
    }
    for (final d in [-1.0, 1.0]) {
      volume(c, 120 + d * 38, 210, 36, 20, cream);
      for (int i = 0; i < 2; i++) {
        line(115 + d * 34 + 8 * i, 213, 115 + d * 34 + 8 * i, 218, orange, 1.4);
      }
    }
    path(
      Path()
        ..moveTo(68, 121)
        ..lineTo(120, 168)
        ..lineTo(175, 121)
        ..close(),
      purple,
    );
    volume(c, 167, 136, 17, 39, purple, angle: -.6);
    volume(c, 173, 128, 13, 27, purple, angle: -1.05);
    volume(c, 158, 121, 22, 20, purple);
    if (stage >= 2 || outfit == 12) {
      line(90, 140, 120, 165, gold, 1.6);
      line(120, 165, 150, 140, gold, 1.6);
    }
    if (stage >= 3) {
      oval(120, 145, 21, 21, gold);
      oval(120, 145, 17, 17, stage == 4 ? Colors.blue : purple);
    }
    star(120, 145, 8);
    if (stage == 5 || outfit == 12) {
      for (final d in [-1.0, 1.0]) {
        line(120 + d * 7, 176, 120 + d * 17, 186, gold, 1);
        star(120 + d * 7, 176, 3);
        star(120 + d * 17, 186, 3);
      }
    }
    if (outfit == 11) {
      line(152, 151, 96, 199, const Color(0xffb92c45), 10);
      line(154, 154, 98, 202, gold, 1);
    }
    if (outfit == 2) {
      for (final d in [-1.0, 1.0]) {
        line(120 + d * 15, 158, 120 + d * 12, 177, cream, 2);
      }
    }
    if (outfit == 3) {
      path(
        Path()
          ..moveTo(111, 172)
          ..cubicTo(93, 166, 96, 181, 105, 179)
          ..cubicTo(116, 177, 117, 193, 99, 188),
        cream,
        3,
      );
    }
    if (outfit == 6) volume(c, 120, 180, 12, 18, brown, angle: .5);
    if (outfit == 9) line(136, 166, 136, 185, Colors.teal, 4);

    c.save();
    c.translate(120, 82 + breath * 1.5 + (pose == 7 ? 22 : 0));
    c.rotate(
      f == 2
          ? 0.085
          : f == 8
          ? -.12
          : pose == 5
          ? 0.035 * m.sin(t * 2)
          : 0,
    );
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      c.rotate(
        (f == 6 || f == 14 ? 0.07 : 0) +
            (.05 * m.sin((t % 7) * 10) * (t % 7 < .64 ? 1 : 0)),
      );
      path(
        Path()
          ..moveTo(22, -33)
          ..quadraticBezierTo(42, -97, 56, -65)
          ..lineTo(68, -10)
          ..close(),
        stripe,
      );
      path(
        Path()
          ..moveTo(31, -32)
          ..lineTo(49, -65)
          ..lineTo(60, -22)
          ..close(),
        const Color(0xffffb19b),
      );
      c.restore();
    }
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      for (int i = 0; i < 2; i++) {
        final y = 18.0 * i;
        path(
          Path()
            ..moveTo(50, y - 21)
            ..quadraticBezierTo(63, y - 9, 72, y - 18)
            ..cubicTo(79, y - 4, 70, y + 6, 52, y + 9)
            ..close(),
          orange,
        );
      }
      c.restore();
    }
    volume(c, 0, 5, 132, 86, orange);
    volume(c, 0, 23, 73, 48, cream);
    path(
      Path()
        ..moveTo(-12, -35)
        ..quadraticBezierTo(0, -39, 9, -37)
        ..lineTo(3, -17)
        ..close(),
      const Color(0x968c3a19),
    );
    for (final d in [-1.0, 1.0]) {
      for (int i = 0; i < 2; i++) {
        final y = 13.0 + i * 5;
        path(
          Path()
            ..moveTo(d * 40, y)
            ..quadraticBezierTo(d * 49, y - 3, d * 54, y + 2 + i * 3),
          brown,
          2,
        );
      }
    }
    line(27, -27, 53, -39, gold, 9);
    line(50, -38, 54, -40, const Color(0xffef6550), 9);
    line(47, -40, 50, -34, const Color(0xffc4b6ac), 4);
    line(47, -40, 48, -38, Colors.white, 1.5);
    for (final d in [-1.0, 1.0]) {
      final x = d * 24, y = 3.0;
      final blink = (t + .25) % 4.8 < .17;
      final shut = blink || [5, 7, 8, 11, 12].contains(f) || (f == 4 && d > 0);
      if (shut) {
        path(
          Path()
            ..moveTo(x - 11, y)
            ..quadraticBezierTo(x, y + (f == 11 ? -8 : 7), x + 11, y),
          brown,
          3,
        );
      } else {
        final h = f == 1 || f == 6
            ? 9.0
            : f == 9 || f == 13
            ? 22.0
            : 16.0;
        oval(x, y, 27, h, cream);
        oval(
          x + (f == 3 ? 4 * m.sin(t * m.pi / 3) : 3),
          y + 1,
          12,
          h - 1,
          brown,
        );
        oval(x + 4, y - 2, 4, 4, Colors.white);
        if (f == 10) star(x, y, 5);
        line(
          x - 14,
          y - h / 2,
          x + 14,
          y - h / 2 + (f == 3 ? -d * 5 : 1),
          brown,
          3,
        );
      }

      path(
        Path()
          ..moveTo(x - d * 9, f == 15 ? -22 : -15)
          ..quadraticBezierTo(x, f == 14 && d < 0 ? -34 : -24, x + d * 7, -19),
        brown,
        4,
      );
      if (outfit == 4 || outfit == 9) {
        final lens = Paint()
          ..color = outfit == 4 ? purple : Colors.teal
          ..strokeWidth = 2.8
          ..style = PaintingStyle.stroke;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: 39, height: 25),
            const Radius.circular(6),
          ),
          lens,
        );
        if (d > 0) line(-5, y, 5, y, lens.color, 2);
      }
      if (outfit == 5) {
        c.drawCircle(
          Offset(x, y),
          18,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = purple,
        );
      }
      if (outfit == 8 || pose == 5) {
        oval(d * 71, 1, 23, 41, purple);
        oval(d * 72, 1, 12, 23, gold);
      }
    }

    oval(0, 14, 7, 4, brown);
    if ([7, 10, 11, 13].contains(f)) {
      oval(0, 29, 18, f == 7 ? 22 : 14, brown);
      oval(0, 33, 11, 6, const Color(0xffef8a81));
    } else {
      path(
        Path()
          ..moveTo(-14, 23)
          ..quadraticBezierTo(-4, 31, 0, 22)
          ..quadraticBezierTo(7, 29, 16, 20),
        brown,
        2.5,
      );
      if ([1, 2, 4, 16].contains(f)) {
        path(
          Path()
            ..moveTo(0, 23)
            ..quadraticBezierTo(8, 42, 16, 20)
            ..close(),
          brown,
        );
        oval(7, 28, 9, 5, const Color(0xfff28a75));
        path(
          Path()
            ..moveTo(10, 23)
            ..lineTo(13, 28)
            ..lineTo(15, 21)
            ..close(),
          Colors.white,
        );
      }
    }
    if (outfit == 12 || stage == 4) {
      for (final d in [-1.0, 1.0]) {
        for (int k = 0; k < 5; k++) {
          volume(
            c,
            d * (7 + 5.0 * k),
            -32 - k * 2.4,
            6,
            12,
            gold,
            angle: d * .7,
          );
        }
      }
    }
    if (outfit == 7) {
      path(
        Path()
          ..moveTo(-40, -38)
          ..quadraticBezierTo(-12, -73, 38, -46)
          ..lineTo(52, -27)
          ..quadraticBezierTo(0, -47, -40, -38),
        cloth,
      );
      oval(52, -27, 12, 12, cream);
    }
    if (outfit == 11) {
      path(
        Path()
          ..moveTo(-47, -49)
          ..lineTo(0, -67)
          ..lineTo(47, -49)
          ..lineTo(0, -32)
          ..close(),
        cloth,
      );
      line(-41, -49, -41, -25, gold, 2);
      oval(-41, -23, 6, 10, gold);
    }
    if (outfit == 10) {
      path(
        Path()
          ..moveTo(-43, -49)
          ..lineTo(0, -72)
          ..lineTo(44, -49)
          ..close(),
        cloth,
      );
      line(-46, -48, 46, -48, cloth, 9);
      star(0, -60, 5);
    }
    c.restore();
    if ([2, 4, 7, 11].contains(pose)) {
      for (final d in [-1.0, 1.0]) {
        path(
          Path()
            ..moveTo(120, 184)
            ..lineTo(120 + 62 * d, 172)
            ..lineTo(120 + 61 * d, 210)
            ..lineTo(120, 219)
            ..close(),
          const Color(0xfffff6df),
        );
        for (int i = 0; i < 3; i++) {
          line(
            120 + d * 10,
            192 + i * 8,
            120 + d * 51,
            184 + i * 8,
            Colors.brown.shade200,
            1.5,
          );
        }
      }
      if (pose == 2 && t % 40 < 1.1) {
        final x = 60 * m.cos(t % 40 * m.pi / 1.1);
        path(
          Path()
            ..moveTo(120, 184)
            ..lineTo(120 + x, 160)
            ..lineTo(120 + x, 200)
            ..lineTo(120, 219)
            ..close(),
          cream,
        );
      }
    }
    for (final d in [-1.0, 1.0]) {
      final lift = (pose == 9 && d < 0) || pose == 8 || pose == 10;
      final x =
              120 +
              d *
                  (lift
                      ? 75
                      : pose == 1
                      ? 15
                      : 38),
          y = lift
              ? 117 + 5 * m.sin(t * 8)
              : pose == 3
              ? 179 + 4 * d * m.sin(t * 14)
              : pose == 4 && d > 0
              ? 178 + 5 * m.sin(t * 6)
              : pose == 6
              ? 164 + 12 * m.cos(t * 2)
              : pose == 1
              ? 210.0
              : 192.0;
      final dx = x - (120 + d * 33), dy = y - 148;
      volume(
        c,
        x - dx * .5,
        y - dy * .5,
        35,
        m.sqrt(dx * dx + dy * dy) + 21,
        orange,
        angle: -m.atan2(dx, dy),
        stripes: 3,
      );
      volume(c, x, y, 30, 22, cream);
      for (final k in [-1, 1]) {
        line(x + 5 * k, y + 4, x + 5 * k, y + 9, const Color(0xffb97d50), 1);
      }
      if (lift) {
        oval(x, y + 2, 13, 10, const Color(0xffed9476));
      }
      if (pose == 4 && d > 0) {
        line(x - 16, y + 13, x + 8, y - 15, Colors.indigo, 5);
      }
    }
    if (pose == 3) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(65, 160, 110, 54),
          const Radius.circular(7),
        ),
        Paint()..color = purple,
      );
      star(120, 187, 6);
    }
    if (pose == 6) {
      final y = 164 + 12 * m.cos(t * 2);
      line(120, y - 5, 120, y + 5, stripe, 37);
      oval(120, y - 13, 37, 10, brown);
    }
    final sparks = const [0, 0, 1, 3, 5, 8][stage.clamp(1, 5)];
    for (int i = 0; i < sparks + (pose == 10 ? 4 : 0); i++) {
      final a = i * 2.4 + t * .6;
      star(
        120 + 103 * m.cos(a),
        112 + 92 * m.sin(a),
        3 + 1.6 * m.sin(t * 3 + i),
      );
    }
  }
}

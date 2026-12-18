import 'dart:math' as math;
import 'dart:ui';

// Orthographic projection of a lit ellipsoid. Cache geometry at unit scale.
// The camera faces +Z, with a warm key above and a cool left rim.
final _forms = <(Color, int), Vertices>{};
Vertices _mesh(Color base, int stripes) {
  final pts = <Offset>[], shades = <Color>[], index = <int>[];
  const rings = 22, sides = 72;
  for (int i = 0; i <= rings; i++) {
    final theta = math.pi * i / (rings * 2),
        r = math.sin(theta),
        z = math.cos(theta);
    for (int j = 0; j <= sides; j++) {
      final angle = 2 * math.pi * j / sides;
      final x = r * math.cos(angle), y = r * math.sin(angle);
      pts.add(Offset(x, y));
      final light = (.35 + .55 * z - .34 * y - .17 * x).clamp(0.0, 1.0);
      final rim = math.pow(1 - z, 3) * .34;
      var color = base;
      if (stripes > 0) {
        final wave = math.sin((y + .17 * z - .18 * x) * math.pi * stripes);
        final edge = ((.83 - y.abs()) * 8).clamp(0.0, 1.0);
        color = Color.lerp(
          base,
          const Color(0xff883619),
          .69 * edge * (.5 + wave).clamp(0.0, 1.0),
        )!;
      }
      color = Color.lerp(const Color(0xff602514), color, .27 + .73 * light)!;
      color = Color.lerp(
        color,
        const Color(0xffffe3bd),
        rim + .28 * math.pow(light, 4),
      )!;
      shades.add(color);
      if (i > 0 && j > 0) {
        final a = pts.length - 1, b = a - sides - 1;
        index.addAll([a, b, b - 1, b - 1, a - 1, a]);
      }
    }
  }
  return Vertices(VertexMode.triangles, pts, colors: shades, indices: index);
}

void volume(
  Canvas c,
  double x,
  double y,
  double w,
  double h,
  Color color, {
  double angle = 0,
  int stripes = 0,
}) {
  final mesh = _forms.putIfAbsent((
    color,
    stripes,
  ), () => _mesh(color, stripes));
  c.save();
  c.translate(x, y);
  c.rotate(angle);
  c.scale(w / 2, h / 2);
  c.drawVertices(mesh, BlendMode.dst, Paint()..color = const Color(0xffffffff));
  c.restore();
}

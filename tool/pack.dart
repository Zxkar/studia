import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  for (final f in Directory(
    '../Design/Moka',
  ).listSync().where((e) => e.path.endsWith('.png'))) {
    final name = f.uri.pathSegments.last.substring(0, 2);
    if (!['05', '06', '07', '08'].contains(name)) continue;
    final im = img.decodePng(File(f.path).readAsBytesSync())!;
    final room = name == '08', evo = name == '07';
    final cols = evo ? 5 : 3;
    for (
      int i = 0;
      i <
          (room
              ? 3
              : evo
              ? 5
              : 6);
      i++
    ) {
      final n = i + 1 + (f.path.contains('${name}B') ? (room ? 3 : 6) : 0);
      final x = (i % cols * im.width / cols).round() + 6;
      final y =
          (im.height *
                  (room
                      ? 0.07
                      : evo
                      ? 0.155
                      : i < 3
                      ? 0.064
                      : .52))
              .round();
      final cut = img.copyCrop(
        im,
        x: x,
        y: y,
        width: im.width ~/ cols - 12,
        height:
            (im.height *
                    (room
                        ? 0.86
                        : evo
                        ? 0.61
                        : .408))
                .round(),
      );
      File('assets/${name}_$n.jpg')
          .writeAsBytesSync(img.encodeJpg(cut, quality: 92));
      if (name == '05' && n == 1) {
        final icon = img.copyCrop(cut, x: 20, y: 0, width: 370, height: 370);
        for (final e in {
          'mdpi': 48,
          'hdpi': 72,
          'xhdpi': 96,
          'xxhdpi': 144,
          'xxxhdpi': 192,
        }.entries) {
          File('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png')
              .writeAsBytesSync(
                img.encodePng(img.copyResize(icon, width: e.value)),
              );
        }
      }
    }
  }
}

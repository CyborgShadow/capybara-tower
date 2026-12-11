import 'package:flutter/widgets.dart';

/// Studio colors, in light and dark versions.
class Pal {
  final Color bg, ink, soft, surf, panel, line, cloud;
  const Pal(this.bg, this.ink, this.soft, this.surf, this.panel, this.line, this.cloud);
  static const light = Pal(Color(0xFF7FD3FF), Color(0xFF1D2547), Color(0xFF46507A), Color(0xFFFFFBF2),
      Color(0xFFFFF5E2), Color(0xFF1D2547), Color(0x8CFFFFFF));
  static const dark = Pal(Color(0xFF0F1838), Color(0xFFFFF4E2), Color(0xFFBFC9EC), Color(0xFF1F2C58),
      Color(0xFF17224A), Color(0xFFFFB31A), Color(0x0FFFF1E0));
  static Pal of(BuildContext c) => MediaQuery.platformBrightnessOf(c) == Brightness.dark ? dark : light;
}

const accent = Color(0xFFFF6B2C); // yuzu orange
const plum = Color(0xFF1D2547);
const leaf = Color(0xFF2FB463);

TextStyle fredoka(double size, Color color, {double weight = 600, double height = 1.15}) => TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );

TextStyle nunito(double size, Color color, {double weight = 700, double height = 1.4}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );

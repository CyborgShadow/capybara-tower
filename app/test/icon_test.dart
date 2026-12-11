// ICON=1 flutter test --update-goldens test/icon_test.dart renders the app icon to
// assets/icon/icon-1024.png (full bleed) and icon-fg-1024.png (with padding for
// adaptive/maskable icons). tool/icons.sh resizes it for each platform.
import 'dart:io';
import 'dart:math' as math;

import 'package:capybara_tower/art.dart';
import 'package:capybara_tower/sim.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class IconPainter extends CustomPainter {
  final double pad;
  IconPainter(this.pad);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4FC3FF), Color(0xFF9BE3FF), Color(0xFFFFE6A8)],
          ).createShader(r));
    c.drawCircle(Offset(s.width * .84, s.height * .14), s.width * .08, Paint()..color = const Color(0xFFFFE066));
    final u = s.width * (1 - pad * 2) / 3.85; // pixels per meter
    // water
    final wy = s.height * (1 - pad) - u * .35;
    // Gilbert and a three-capy tower
    c.save();
    c.translate(s.width / 2 + u * .55, wy);
    c.scale(u);
    paintGator(c, look: -math.pi / 2.4);
    var y = -.55;
    for (final (k, look, left) in [(Kind.chonk, 0, false), (Kind.classic, 2, true), (Kind.baby, 1, false)]) {
      c.save();
      c.translate(-.5, y - k.h / 2);
      paintCapy(c, k, k.w, k.h, left: left, look: look);
      c.restore();
      y -= k.h;
    }
    c.restore();
    c.drawRect(Rect.fromLTRB(0, wy, s.width, s.height), Paint()..color = const Color(0xDD1FB2D0));
    c.drawLine(Offset(s.width * .12, wy + u * .35), Offset(s.width * .4, wy + u * .35),
        Paint()
          ..color = const Color(0x88FFFFFF)
          ..strokeWidth = u * .1
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(IconPainter o) => false;
}

void main() {
  for (final (name, pad) in [('icon-1024', .06), ('icon-fg-1024', .2)]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(1024, 1024);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(RepaintBoundary(child: CustomPaint(size: const Size(1024, 1024), painter: IconPainter(pad))));
      if (Platform.environment['ICON'] == '1') {
        await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('../assets/icon/$name.png'));
      }
    });
  }
}

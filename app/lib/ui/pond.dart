// Draws the pond: sky, hills, the height ruler, Gilbert, the tower, the vine,
// the water, splashes and sparkles.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../art.dart';
import '../game.dart';
import '../sim.dart';
import 'theme.dart';

/// Where the camera looks: pixels per meter and the world height at the bottom edge.
class Cam {
  double scale = 50, bottom = -2, x = 0;
}

double pondScale(Size s) => s.width > s.height ? math.min(s.width / 7.8, s.height / (s.height < 500 ? 7.2 : 9)) : math.min(s.width / 7.8, s.height / 12.5);

class PondPainter extends CustomPainter {
  final Game g;
  final Cam cam;
  final bool dark;
  final double time; // wall clock seconds, for idle motion
  final double topPad; // pixels covered by the HUD at the top
  PondPainter(this.g, this.cam, this.dark, this.time, this.topPad, Listenable repaint) : super(repaint: repaint);

  late Size _size;
  double get s => cam.scale;
  Offset w2s(double x, double y) => Offset(_size.width / 2 + (x - cam.x) * s, _size.height - (y - cam.bottom) * s);

  @override
  void paint(Canvas c, Size size) {
    _size = size;
    final sim = g.sim;
    _sky(c, size);
    _hills(c, size);
    _ruler(c, size);
    _vine(c, sim);
    // Gilbert.
    final go = w2s(sim.gatorX, sim.gatorY);
    c.save();
    c.translate(go.dx, go.dy);
    c.rotate(-sim.gatorAngle);
    c.scale(s);
    final target = sim.held != null ? sim.heldPos : (sim.falling?.body?.position);
    var look = -math.pi / 2;
    if (target != null) look = math.atan2(-(target.y - .62 - sim.gatorY), target.x - (sim.gatorX - 2.05));
    paintGator(c, look: look, oops: sim.phase == Phase.toppling || sim.phase == Phase.over, time: time, dark: dark);
    c.restore();
    // The tower.
    final wob = sim.wobble;
    for (final cp in sim.capys) {
      final b = cp.body!;
      final p = w2s(b.position.x, b.position.y);
      Face face;
      if (cp.wet) {
        face = Face.blissful;
      } else if (!cp.landed || sim.phase == Phase.toppling) {
        face = Face.surprised;
      } else if (wob > 1.1 || b.angularVelocity.abs() > .7) {
        face = Face.worried;
      } else {
        face = Face.happy;
      }
      var sx = 1.0, sy = 1.0;
      final since = sim.t - cp.landedAt;
      if (cp.landedAt >= 0 && since < .22) {
        final k = math.sin(since / .22 * math.pi);
        sy = 1 - .13 * k;
        sx = 1 + .08 * k;
      }
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(-b.angle);
      c.scale(s * sx, s * sy);
      if (sy != 1) c.translate(0, cp.kind.h / 2 * (1 - sy) / sy);
      if (cp.sticky && !cp.wet) _mud(c, cp.kind);
      paintCapy(c, cp.kind, cp.kind.w, cp.kind.h, left: cp.faceLeft, face: face, look: cp.look, time: time + cp.id);
      c.restore();
    }
    _water(c, size, sim);
    _splashes(c, sim);
    _sparks(c, sim);
    _pops(c, sim);
  }

  // ---------------------------------------------------------------- sky

  void _sky(Canvas c, Size size) {
    final alt = math.max(0.0, cam.bottom + size.height / s / 2); // meters at screen middle
    final k = (alt / 60).clamp(0.0, 1.0);
    final List<Color> cols;
    if (dark) {
      cols = [
        Color.lerp(const Color(0xFF1B2A6B), const Color(0xFF070B24), k)!,
        Color.lerp(const Color(0xFF3B2F7A), const Color(0xFF141A4A), k)!,
        Color.lerp(const Color(0xFF7A4C96), const Color(0xFF2A2366), k)!,
      ];
    } else {
      cols = [
        Color.lerp(const Color(0xFF4FC3FF), const Color(0xFF3F6BFF), k)!,
        Color.lerp(const Color(0xFF9BE3FF), const Color(0xFF7FA8FF), k)!,
        Color.lerp(const Color(0xFFFFE6A8), const Color(0xFFC6B8FF), k)!,
      ];
    }
    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols)
              .createShader(Offset.zero & size));
    // Sun (or moon) in the corner.
    final sun = Offset(size.width - math.min(90, size.width * .18), topPad + 70);
    if (dark) {
      c.drawCircle(sun, 30, Paint()..color = const Color(0xFFFFF2C6));
      c.drawCircle(sun.translate(12, -8), 26, Paint()..color = cols[0]);
      final rnd = math.Random(4);
      for (var i = 0; i < 70; i++) {
        final x = rnd.nextDouble() * size.width;
        final y = (rnd.nextDouble() * size.height * 1.6 + (cam.bottom * s * .15)) % size.height;
        final tw = .5 + .5 * math.sin(time * 2 + i);
        c.drawCircle(Offset(x, y), 1 + rnd.nextDouble() * 1.3, Paint()..color = Color.fromRGBO(255, 248, 220, .35 + .5 * tw));
      }
    } else {
      c.drawCircle(sun, 46, Paint()..color = const Color(0x55FFF3B0));
      c.drawCircle(sun, 32, Paint()..color = const Color(0xFFFFE066));
    }
    // Clouds placed in the world (slow parallax), every few meters of height.
    final cloud = Paint()..color = dark ? const Color(0x22FFFFFF) : const Color(0xDDFFFFFF);
    for (var i = 0; i < 18; i++) {
      final wy = 5.0 + i * 4.2;
      final y = size.height - (wy - cam.bottom * .7) * s * .7;
      if (y < -60 || y > size.height + 60) continue;
      final r = math.Random(i * 31 + 7);
      final span = size.width / s + 6;
      final wx = (r.nextDouble() * span + time * (.08 + r.nextDouble() * .1)) % span - span / 2;
      final x = size.width / 2 + wx * s;
      final cw = (1.2 + r.nextDouble()) * s;
      for (final (dx, dy, rr) in [(0.0, 0.0, .32), (.35, -.12, .38), (.72, 0.0, .3), (.36, .08, .3)]) {
        c.drawCircle(Offset(x + dx * cw, y + dy * cw), rr * cw, cloud);
      }
    }
  }

  void _hills(Canvas c, Size size) {
    // Two layers of jungle hills that sit on the far shore, with slight parallax.
    final layers = dark
        ? [const Color(0xFF243B5E), const Color(0xFF1A3350)]
        : [const Color(0xFF7FD69A), const Color(0xFF4CBF73)];
    for (var l = 0; l < 2; l++) {
      final base = w2s(0, -.1).dy - (l == 0 ? 0 : 0);
      final par = l == 0 ? .35 : .55;
      final p = Path()..moveTo(0, size.height);
      final amp = (l == 0 ? 2.4 : 1.4) * s;
      final shift = cam.x * s * par;
      for (var x = 0.0; x <= size.width + 8; x += 8) {
        final u = (x + shift) / s;
        final y = base - amp * (.55 + .25 * math.sin(u * .55 + l * 2) + .2 * math.sin(u * 1.3 + l));
        p.lineTo(x, y);
      }
      p
        ..lineTo(size.width, size.height)
        ..close();
      c.drawPath(p, Paint()..color = layers[l]);
    }
    // A couple of palm trees on the far shore.
    for (final px in [-5.8, 5.4, -9.5, 9.8]) {
      final b = w2s(px, 0);
      _palm(c, b, s * (px.abs() > 7 ? .8 : 1.0), px < 0);
    }
  }

  void _palm(Canvas c, Offset base, double k, bool lean) {
    final trunk = Paint()
      ..color = dark ? const Color(0xFF4A3A55) : const Color(0xFFB07A45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .22 * k
      ..strokeCap = StrokeCap.round;
    final top = base.translate((lean ? .6 : -.6) * k, -3.2 * k);
    final p = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(base.dx, base.dy - 1.8 * k, top.dx, top.dy);
    c.drawPath(p, trunk);
    final leafP = Paint()..color = dark ? const Color(0xFF2E5A55) : const Color(0xFF2FAE5B);
    final sway = math.sin(time * 1.2 + base.dx) * .08;
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + (i - 2) * .75 + sway;
      final end = top + Offset(math.cos(a), math.sin(a) + .6) * 1.3 * k;
      final mid = top + Offset(math.cos(a), math.sin(a) - .1) * .8 * k;
      final leafPath = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(mid.dx, mid.dy - .25 * k, end.dx, end.dy)
        ..quadraticBezierTo(mid.dx, mid.dy + .15 * k, top.dx, top.dy);
      c.drawPath(leafPath, leafP);
    }
  }

  void _ruler(Canvas c, Size size) {
    final ink = dark ? const Color(0x99FFFFFF) : const Color(0x991D2547);
    final tick = Paint()
      ..color = ink
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final x0 = 10.0;
    final lo = math.max(1, cam.bottom.floor());
    final hi = (cam.bottom + size.height / s).ceil();
    for (var m = lo; m <= hi; m++) {
      final y = w2s(0, gatorTop + m).dy;
      if (y < topPad) continue;
      final major = m % 5 == 0;
      c.drawLine(Offset(x0, y), Offset(x0 + (major ? 16 : 8), y), tick);
      if (major) _text(c, '$m m', Offset(x0 + 20, y - 9), 13, ink, align: false);
    }
    // Best tower so far.
    final best = g.mode == Mode.classic ? g.stats.bestHeight : 0.0;
    if (best > .5) {
      final y = w2s(0, gatorTop + best).dy;
      if (y > topPad && y < size.height) {
        final dash = Paint()
          ..color = accent.withValues(alpha: .8)
          ..strokeWidth = 2.5;
        for (var x = 60.0; x < size.width - 10; x += 18) {
          c.drawLine(Offset(x, y), Offset(x + 9, y), dash);
        }
        _pill(c, 'Best', Offset(size.width - 50, y), accent);
      }
    }
  }

  void _vine(Canvas c, Sim sim) {
    final anchor = w2s(0, sim.anchorY);
    // A leafy branch across the top.
    final branch = Paint()
      ..color = dark ? const Color(0xFF5B4A6E) : const Color(0xFF8A5A2B)
      ..strokeWidth = .2 * s
      ..strokeCap = StrokeCap.round;
    c.drawLine(anchor.translate(-2.4 * s, -.25 * s), anchor.translate(2.2 * s, .05 * s), branch);
    final lp = Paint()..color = dark ? const Color(0xFF2E7A62) : const Color(0xFF34C26A);
    for (var i = 0; i < 7; i++) {
      final x = -2.2 + i * .7;
      final o = anchor.translate(x * s, (-.2 + (x + 2.4) * .06) * s);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate((i.isEven ? .5 : -.4) + math.sin(time * 1.5 + i) * .08);
      c.drawOval(Rect.fromCenter(center: Offset(0, .18 * s), width: .26 * s, height: .44 * s), lp);
      c.restore();
    }
    final held = sim.held;
    if (held == null) return;
    final hp = sim.heldPos;
    final end = w2s(hp.x, hp.y + held.kind.h / 2 - .05);
    final vine = Paint()
      ..color = dark ? const Color(0xFF4FB07A) : const Color(0xFF239B52)
      ..strokeWidth = .09 * s
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final mid = Offset.lerp(anchor, end, .5)!.translate(-(end.dx - anchor.dx) * .12, 0);
    c.drawPath(
        Path()
          ..moveTo(anchor.dx, anchor.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy),
        vine);
    // Little leaves on the vine.
    for (final t in [.3, .6]) {
      final q = _quad(anchor, mid, end, t);
      c.drawOval(Rect.fromCenter(center: q.translate(.1 * s, 0), width: .22 * s, height: .12 * s), lp);
    }
    // A flower knot where the vine holds the capybara.
    for (var k = 0; k < 5; k++) {
      final a = k * math.pi * 2 / 5;
      c.drawCircle(end + Offset(math.cos(a), math.sin(a)) * .07 * s, .06 * s, Paint()..color = const Color(0xFFFF6FB5));
    }
    c.drawCircle(end, .05 * s, Paint()..color = const Color(0xFFFFE066));
    // The capybara, swinging along.
    final p = w2s(hp.x, hp.y);
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(sim.swingAngle * .35);
    c.scale(s);
    if (held.sticky) _mud(c, held.kind);
    paintCapy(c, held.kind, held.kind.w, held.kind.h,
        left: held.faceLeft, face: Face.happy, look: held.look, time: time, held: true);
    if (sim.armed == Power.calm) {
      final glow = Paint()
        ..color = const Color(0x553DBE5A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .06;
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: held.kind.w + .4, height: held.kind.h + .4), glow);
    }
    c.restore();
  }

  void _mud(Canvas c, Kind k) {
    final m = Paint()..color = const Color(0xFF7A4A22);
    for (var i = 0; i < 5; i++) {
      final x = -k.w / 2 + .15 + i * (k.w - .3) / 4;
      c.drawCircle(Offset(x, k.h / 2 - .04), .09 + (i % 2) * .04, m);
    }
  }

  Offset _quad(Offset a, Offset b, Offset c, double t) =>
      a * ((1 - t) * (1 - t)) + b * (2 * (1 - t) * t) + c * (t * t);

  // ---------------------------------------------------------------- water

  void _water(Canvas c, Size size, Sim sim) {
    final top = w2s(0, 0).dy;
    if (top > size.height + 10) return;
    final p = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final u = (x - size.width / 2) / s + cam.x;
      var y = top + math.sin(u * 2.2 + time * 1.8) * .045 * s + math.sin(u * 5.1 - time * 2.6) * .02 * s;
      // Little ripples around anyone floating.
      for (final cp in sim.capys) {
        if (!cp.wet) continue;
        final d = (u - cp.x).abs();
        if (d < 1.6) y += math.sin(d * 7 - time * 5) * .03 * s * (1 - d / 1.6);
      }
      p.lineTo(x, y);
    }
    p
      ..lineTo(size.width, size.height)
      ..close();
    final cols = dark
        ? [const Color(0xCC2A6FA8), const Color(0xF0143060)]
        : [const Color(0xBB2EC4D6), const Color(0xF01A8FB8)];
    c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols)
              .createShader(Rect.fromLTRB(0, top, size.width, size.height)));
    // Shine lines.
    final shine = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final r = math.Random(i + 3);
      final x = (r.nextDouble() * size.width + time * 12 * (r.nextBool() ? 1 : -1)) % (size.width + 60) - 30;
      final y = top + (.25 + r.nextDouble() * 1.4) * s;
      c.drawLine(Offset(x, y), Offset(x + (.3 + r.nextDouble() * .5) * s, y), shine);
    }
    // Lily pads and reeds near the edges.
    for (final lx in [-4.6, 4.9, -7.2, 7.6]) {
      final o = w2s(lx, .02);
      final pad = Paint()..color = dark ? const Color(0xFF2E7A62) : const Color(0xFF3CC46D);
      c.drawArc(Rect.fromCenter(center: o, width: .9 * s, height: .26 * s), .3, math.pi * 2 - .6, true, pad);
      if (lx.abs() > 6) {
        final reed = Paint()
          ..color = dark ? const Color(0xFF3B6B57) : const Color(0xFF2E9C55)
          ..strokeWidth = .07 * s
          ..strokeCap = StrokeCap.round;
        for (var k = 0; k < 3; k++) {
          final bx = o.dx + (k - 1) * .2 * s;
          final sway = math.sin(time * 1.3 + k + lx) * .06 * s;
          c.drawLine(Offset(bx, o.dy), Offset(bx + sway, o.dy - (1.1 + k * .2) * s), reed);
          c.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: Offset(bx + sway, o.dy - (1.0 + k * .2) * s), width: .14 * s, height: .38 * s),
                  Radius.circular(.07 * s)),
              Paint()..color = const Color(0xFF8A5A2B));
        }
      } else {
        // a pink lotus
        for (var k = 0; k < 5; k++) {
          final a = -math.pi / 2 + (k - 2) * .45;
          c.drawOval(
              Rect.fromCenter(center: o.translate(math.cos(a) * .1 * s, math.sin(a) * .1 * s - .05 * s), width: .12 * s, height: .2 * s),
              Paint()..color = const Color(0xFFFF8FC0));
        }
      }
    }
  }

  void _splashes(Canvas c, Sim sim) {
    for (final sp in sim.splashes) {
      final k = (sim.t - sp.born) / 1.2;
      final o = w2s(sp.x, 0);
      final drop = Paint()..color = Color.fromRGBO(220, 248, 255, (1 - k).clamp(0, 1));
      for (var i = 0; i < 9; i++) {
        final a = -math.pi / 2 + (i - 4) * .28;
        final v = (2.2 + (i % 3) * .6) * sp.size;
        final x = math.cos(a) * v * k * .9;
        final y = math.sin(a) * v * k + 6 * k * k;
        c.drawCircle(o + Offset(x, y) * s * .5, (.11 - .05 * k) * s, drop);
      }
      final ring = Paint()
        ..color = Color.fromRGBO(255, 255, 255, (1 - k) * .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .05 * s;
      c.drawOval(Rect.fromCenter(center: o, width: (sp.size + k * 2) * s, height: (.2 + k * .3) * s), ring);
    }
  }

  void _sparks(Canvas c, Sim sim) {
    for (final sp in g.sparks) {
      final k = ((sim.t - sp.born) / 1.0).clamp(0.0, 1.0);
      final o = w2s(sp.x, sp.y);
      final r = math.Random(sp.seed);
      for (var i = 0; i < 12; i++) {
        final a = r.nextDouble() * math.pi * 2;
        final d = (.6 + r.nextDouble() * .9) * Curves.easeOut.transform(k);
        final col = sp.gold ? const Color(0xFFFFD23F) : [const Color(0xFFFF6FB5), const Color(0xFF7AE1FF), const Color(0xFFFFE066)][i % 3];
        _star(c, o + Offset(math.cos(a), math.sin(a)) * d * s, (.13 * (1 - k)) * s, col.withValues(alpha: 1 - k));
      }
    }
  }

  void _star(Canvas c, Offset o, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * .42;
      final a = i * math.pi / 4 - math.pi / 2;
      final pt = o + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(p, Paint()..color = col);
  }

  void _pops(Canvas c, Sim sim) {
    for (final p in sim.pops) {
      final k = ((sim.t - p.born) / 1.4).clamp(0.0, 1.0);
      final o = w2s(p.x, p.y + k * .9);
      final a = k < .7 ? 1.0 : 1 - (k - .7) / .3;
      if (p.big) {
        final pop = k < .15 ? .6 + k / .15 * .5 : 1.1 - math.min(.1, (k - .15));
        _text(c, p.text, o, 22 * pop, accent.withValues(alpha: a), outline: const Color(0xFFFFFFFF));
      } else {
        _text(c, p.text, o, 16, (dark ? const Color(0xFFFFF4E2) : plum).withValues(alpha: a * .85));
      }
    }
  }

  void _pill(Canvas c, String t, Offset center, Color col) {
    final tp = _tp(t, 13, const Color(0xFFFFFFFF));
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: tp.width + 16, height: tp.height + 6), const Radius.circular(99));
    c.drawRRect(r, Paint()..color = col);
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  TextPainter _tp(String t, double size, Color col, {Color? outline}) => TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
              fontFamily: 'Fredoka',
              fontSize: size,
              fontVariations: const [FontVariation('wght', 700)],
              color: outline == null ? col : null,
              foreground: outline == null
                  ? null
                  : (Paint()
                    ..color = col
                    ..style = PaintingStyle.fill),
            )),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();

  void _text(Canvas c, String t, Offset o, double size, Color col, {Color? outline, bool align = true}) {
    if (outline != null) {
      final stroke = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
              fontFamily: 'Fredoka',
              fontSize: size,
              fontVariations: const [FontVariation('wght', 700)],
              foreground: Paint()
                ..color = outline.withValues(alpha: col.a)
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * .22
                ..strokeJoin = StrokeJoin.round,
            )),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      stroke.paint(c, align ? o - Offset(stroke.width / 2, stroke.height / 2) : o);
    }
    final tp = _tp(t, size, col, outline: outline);
    tp.paint(c, align ? o - Offset(tp.width / 2, tp.height / 2) : o);
  }

  @override
  bool shouldRepaint(PondPainter o) => true;
}

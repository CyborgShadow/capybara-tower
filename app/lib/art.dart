// All Capybara Tower art is drawn in code: capybaras, Gilbert the alligator,
// the pond and the little icons. Sizes are in "units" so the same drawing works
// in the physics world (meters) and in menus (pixels).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'sim.dart' show Kind;

enum Face { happy, surprised, worried, blissful, asleep }

/// A capybara's look: fur colors per body type.
class Fur {
  final Color main, dark, light, nose;
  const Fur(this.main, this.dark, this.light, this.nose);
}

const furs = {
  Kind.baby: Fur(Color(0xFFD9955A), Color(0xFFB0703C), Color(0xFFF0BE87), Color(0xFF6B3E22)),
  Kind.classic: Fur(Color(0xFFB9763F), Color(0xFF8E5527), Color(0xFFD9A06A), Color(0xFF5A321A)),
  Kind.chonk: Fur(Color(0xFFA0602F), Color(0xFF77431C), Color(0xFFC98A55), Color(0xFF4A2812)),
  Kind.sleepy: Fur(Color(0xFFC88850), Color(0xFF9C6232), Color(0xFFE6B27C), Color(0xFF5A321A)),
  Kind.lookout: Fur(Color(0xFFAE6E3B), Color(0xFF834D24), Color(0xFFD29B66), Color(0xFF5A321A)),
};

/// Accessories, unlocked by building taller towers. Index 0 is "just a capybara".
class Look {
  final String name, blurb;
  final int need; // best tower (capybaras) needed to unlock
  const Look(this.name, this.blurb, this.need);
}

const looks = [
  Look('Natural', 'Just a capybara, being chill.', 0),
  Look('Yuzu', 'A citrus on the head. A classic spa look.', 0),
  Look('Hibiscus', 'A bright flower tucked behind one ear.', 5),
  Look('Spa towel', 'Fresh from the hot spring.', 8),
  Look('Duckling', 'A tiny friend riding along.', 12),
  Look('Ribbon', 'A big pink bow. Very fancy.', 16),
  Look('Shades', 'Too cool for the pond.', 20),
  Look('Lily pad', 'A lily pad hat with a frog on top.', 25),
  Look('Party hat', 'Every tower is a party.', 30),
  Look('Crown', 'Royalty of the tallest towers.', 40),
];

List<int> unlockedLooks(int best) => [for (var i = 0; i < looks.length; i++) if (best >= looks[i].need) i];

Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Draws one capybara centered at the canvas origin in a [w] x [h] box, feet down
/// (canvas y grows downward). Head faces right unless [left].
void paintCapy(Canvas c, Kind kind, double w, double h,
    {bool left = false, Face face = Face.happy, int look = 0, double time = 0, bool held = false}) {
  final fur = furs[kind]!;
  c.save();
  if (left) c.scale(-1, 1);
  final sitting = kind == Kind.lookout;
  final lying = kind == Kind.sleepy;
  final u = math.min(w, h); // unit for small features
  final legH = sitting ? h * .1 : lying ? h * .1 : h * .16;
  final bottom = h / 2;
  final top = -h / 2;
  final leg = _fill(fur.dark);

  // Legs (a little dangly while held).
  final sway = held ? math.sin(time * 9) * u * .03 : 0.0;
  final legW = u * .17;
  final legXs = sitting ? [-w * .18, w * .14] : [-w * .32, -w * .12, w * .1, w * .28];
  for (var i = 0; i < legXs.length; i++) {
    final x = legXs[i] + (i.isEven ? sway : -sway);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - legW / 2, bottom - legH - u * .1, legW, legH + u * .1), Radius.circular(legW / 2)),
        leg);
  }

  // Body and head as one fluffy shape.
  late Rect bodyR, headR;
  if (sitting) {
    bodyR = Rect.fromLTRB(-w / 2, top + h * .3, w * .36, bottom - legH * .6);
    headR = Rect.fromLTRB(-w * .26, top, w / 2, top + h * .44);
  } else if (lying) {
    bodyR = Rect.fromLTRB(-w / 2, top + h * .08, w * .3, bottom - legH * .5);
    headR = Rect.fromLTRB(w * .2, top + h * .16, w / 2, bottom - legH * .4);
  } else {
    bodyR = Rect.fromLTRB(-w / 2, top + h * .06, w * .28, bottom - legH);
    headR = Rect.fromLTRB(w * .04, top + h * .02, w / 2, top + h * .68);
  }
  final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(bodyR, Radius.circular(bodyR.shortestSide * .46))),
      Path()
        ..addRRect(RRect.fromRectAndCorners(headR,
            topLeft: Radius.circular(headR.shortestSide * .45),
            topRight: Radius.circular(headR.shortestSide * .3),
            bottomRight: Radius.circular(headR.shortestSide * .32),
            bottomLeft: Radius.circular(headR.shortestSide * .4))));
  final shaded = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [fur.light, fur.main, fur.main, fur.dark],
      stops: const [0, .3, .75, 1],
    ).createShader(Rect.fromLTRB(-w / 2, top, w / 2, bottom));
  c.drawPath(shape, shaded);
  c.drawPath(shape, _stroke(fur.dark.withValues(alpha: .55), u * .035));

  // A few fur tufts on the back.
  final tuft = _stroke(fur.dark.withValues(alpha: .45), u * .03);
  for (var k = 0; k < 3; k++) {
    final x = bodyR.left + bodyR.width * (.25 + k * .18);
    final y = bodyR.top + bodyR.height * .32;
    c.drawLine(Offset(x, y), Offset(x + u * .05, y + u * .09), tuft);
  }

  // Snout: a darker, blunt muzzle at the front of the head.
  final muzzle = Rect.fromLTRB(headR.right - headR.width * .32, headR.top + headR.height * .34, headR.right, headR.bottom);
  c.drawRRect(RRect.fromRectAndRadius(muzzle, Radius.circular(muzzle.shortestSide * .4)), _fill(fur.dark.withValues(alpha: .55)));
  // Nostril and a tiny smile.
  c.drawOval(
      Rect.fromCenter(center: Offset(headR.right - headR.width * .1, headR.top + headR.height * .48), width: u * .07, height: u * .045),
      _fill(fur.nose));
  final mouthY = headR.top + headR.height * .78;
  final mouth = Path()
    ..moveTo(headR.right - headR.width * .2, mouthY)
    ..quadraticBezierTo(headR.right - headR.width * .12, mouthY + u * .05, headR.right - headR.width * .04, mouthY - u * .01);
  final surprisedMouth = face == Face.surprised || face == Face.worried;
  if (surprisedMouth) {
    c.drawOval(Rect.fromCenter(center: Offset(headR.right - headR.width * .13, mouthY), width: u * .07, height: u * .08), _fill(fur.nose));
  } else {
    c.drawPath(mouth, _stroke(fur.nose, u * .025));
  }

  // Ear.
  final ear = Offset(headR.left + headR.width * .3, headR.top + u * .03);
  c.drawOval(Rect.fromCenter(center: ear, width: u * .17, height: u * .13), _fill(fur.dark));
  c.drawOval(Rect.fromCenter(center: ear.translate(0, u * .01), width: u * .09, height: u * .06), _fill(const Color(0xFFE79A8E)));

  // Cheek blush.
  final eye = Offset(headR.left + headR.width * .52, headR.top + headR.height * .36);
  c.drawOval(Rect.fromCenter(center: eye.translate(u * .02, u * .14), width: u * .16, height: u * .09),
      _fill(const Color(0xFFFF7FA0).withValues(alpha: .45)));

  // Eye.
  final ink = fur.nose;
  final effFace = lying && face == Face.happy ? Face.asleep : face;
  switch (effFace) {
    case Face.happy:
      final p = Path()
        ..moveTo(eye.dx - u * .05, eye.dy + u * .015)
        ..quadraticBezierTo(eye.dx, eye.dy - u * .05, eye.dx + u * .05, eye.dy + u * .015);
      c.drawPath(p, _stroke(ink, u * .035));
    case Face.surprised:
      c.drawCircle(eye, u * .062, _fill(ink));
      c.drawCircle(eye.translate(-u * .015, -u * .018), u * .018, _fill(const Color(0xFFFFFFFF)));
    case Face.worried:
      c.drawCircle(eye, u * .05, _fill(ink));
      c.drawCircle(eye.translate(-u * .012, -u * .014), u * .014, _fill(const Color(0xFFFFFFFF)));
      c.drawLine(eye.translate(-u * .06, -u * .08), eye.translate(u * .04, -u * .1), _stroke(ink, u * .025));
    case Face.blissful:
    case Face.asleep:
      final p = Path()
        ..moveTo(eye.dx - u * .05, eye.dy - u * .005)
        ..quadraticBezierTo(eye.dx, eye.dy + u * .045, eye.dx + u * .05, eye.dy - u * .005);
      c.drawPath(p, _stroke(ink, u * .035));
  }

  _paintLook(c, look, headR, bodyR, u * 1.45, time);
  c.restore();

  // Sleepy Zz floats above (drawn unflipped so the letters read right).
  if (effFace == Face.asleep) {
    final z = _stroke(const Color(0xFF6C7BD9), u * .035);
    final k = (time * .6) % 1;
    for (var i = 0; i < 2; i++) {
      final s = u * (.1 + i * .05);
      final o = Offset((left ? -1 : 1) * (w * .3 + i * u * .2), top - u * .1 - i * u * .18 - k * u * .1);
      c.drawPath(
          Path()
            ..moveTo(o.dx - s, o.dy - s)
            ..lineTo(o.dx + s, o.dy - s)
            ..lineTo(o.dx - s, o.dy + s)
            ..lineTo(o.dx + s, o.dy + s),
          z);
    }
  }
}

void _paintLook(Canvas c, int look, Rect head, Rect body, double u, double time) {
  final crown = Offset(head.left + head.width * .5, head.top + u * .03);
  switch (look) {
    case 1: // yuzu
      final o = crown.translate(0, -u * .12);
      c.drawCircle(o, u * .15, _fill(const Color(0xFFFFB31A)));
      c.drawCircle(o.translate(-u * .05, -u * .05), u * .045, _fill(const Color(0xFFFFE08A)));
      final leaf = Path()
        ..moveTo(o.dx, o.dy - u * .14)
        ..quadraticBezierTo(o.dx + u * .14, o.dy - u * .26, o.dx + u * .2, o.dy - u * .16)
        ..quadraticBezierTo(o.dx + u * .1, o.dy - u * .1, o.dx, o.dy - u * .14);
      c.drawPath(leaf, _fill(const Color(0xFF3DBE5A)));
    case 2: // hibiscus
      final o = Offset(head.left + head.width * .15, head.top + u * .08);
      for (var k = 0; k < 5; k++) {
        final a = k * math.pi * 2 / 5 + .3;
        c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * u * .08, u * .075, _fill(const Color(0xFFFF4F7B)));
      }
      c.drawCircle(o, u * .045, _fill(const Color(0xFFFFE066)));
    case 3: // spa towel
      final r = Rect.fromCenter(center: crown.translate(u * .02, -u * .07), width: u * .5, height: u * .2);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(u * .1)), _fill(const Color(0xFF8FD3FF)));
      c.drawLine(r.centerLeft.translate(u * .08, 0), r.centerRight.translate(-u * .08, 0), _stroke(const Color(0xFFFFFFFF), u * .03));
    case 4: // duckling riding on the back
      final o = Offset(body.left + body.width * .45, body.top - u * .1);
      c.drawOval(Rect.fromCenter(center: o, width: u * .3, height: u * .2), _fill(const Color(0xFFFFD43B)));
      final hd = o.translate(u * .1, -u * .12);
      c.drawCircle(hd, u * .09, _fill(const Color(0xFFFFD43B)));
      c.drawOval(Rect.fromCenter(center: hd.translate(u * .09, u * .02), width: u * .1, height: u * .05), _fill(const Color(0xFFFF8A1F)));
      c.drawCircle(hd.translate(u * .03, -u * .02), u * .018, _fill(const Color(0xFF2A1442)));
    case 5: // ribbon
      final o = crown.translate(-u * .05, -u * .03);
      final p = _fill(const Color(0xFFFF6FB5));
      c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx - u * .16, o.dy - u * .1)
            ..lineTo(o.dx - u * .16, o.dy + u * .08)
            ..close(),
          p);
      c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + u * .16, o.dy - u * .1)
            ..lineTo(o.dx + u * .16, o.dy + u * .08)
            ..close(),
          p);
      c.drawCircle(o, u * .05, _fill(const Color(0xFFE0408F)));
    case 6: // shades
      final e = Offset(head.left + head.width * .52, head.top + head.height * .36);
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: e, width: u * .2, height: u * .12), Radius.circular(u * .04));
      c.drawRRect(r, _fill(const Color(0xFF1E1033)));
      c.drawLine(e.translate(-u * .1, -u * .03), e.translate(-u * .26, -u * .05), _stroke(const Color(0xFF1E1033), u * .025));
      c.drawLine(e.translate(-u * .05, -u * .03), e.translate(-u * .01, 0), _stroke(const Color(0x66FFFFFF), u * .02));
    case 7: // lily pad and frog
      final o = crown.translate(0, -u * .03);
      c.drawOval(Rect.fromCenter(center: o, width: u * .46, height: u * .1), _fill(const Color(0xFF2FAE5B)));
      final f = o.translate(0, -u * .1);
      c.drawOval(Rect.fromCenter(center: f, width: u * .2, height: u * .14), _fill(const Color(0xFF7BD95B)));
      c.drawCircle(f.translate(-u * .05, -u * .07), u * .04, _fill(const Color(0xFF7BD95B)));
      c.drawCircle(f.translate(u * .05, -u * .07), u * .04, _fill(const Color(0xFF7BD95B)));
      c.drawCircle(f.translate(-u * .05, -u * .07), u * .016, _fill(const Color(0xFF1E1033)));
      c.drawCircle(f.translate(u * .05, -u * .07), u * .016, _fill(const Color(0xFF1E1033)));
    case 8: // party hat
      final o = crown;
      final p = Path()
        ..moveTo(o.dx - u * .13, o.dy)
        ..lineTo(o.dx + u * .13, o.dy)
        ..lineTo(o.dx + u * .02, o.dy - u * .34)
        ..close();
      c.drawPath(p, _fill(const Color(0xFF7A5CFF)));
      c.drawLine(o.translate(-u * .07, -u * .1), o.translate(u * .08, -u * .12), _stroke(const Color(0xFFFFE066), u * .03));
      c.drawCircle(o.translate(u * .02, -u * .35), u * .05, _fill(const Color(0xFFFF4F7B)));
    case 9: // crown
      final o = crown.translate(0, -u * .02);
      final p = Path()
        ..moveTo(o.dx - u * .15, o.dy)
        ..lineTo(o.dx - u * .15, o.dy - u * .16)
        ..lineTo(o.dx - u * .07, o.dy - u * .08)
        ..lineTo(o.dx, o.dy - u * .2)
        ..lineTo(o.dx + u * .07, o.dy - u * .08)
        ..lineTo(o.dx + u * .15, o.dy - u * .16)
        ..lineTo(o.dx + u * .15, o.dy)
        ..close();
      c.drawPath(p, _fill(const Color(0xFFFFC42E)));
      c.drawCircle(o.translate(0, -u * .06), u * .03, _fill(const Color(0xFFFF4F7B)));
  }
}

/// Gilbert the alligator, drawn in world units (meters), origin at the water line
/// under the middle of his back. Canvas y grows downward, so his back is at y = -0.55.
void paintGator(Canvas c, {double look = 0, bool oops = false, double time = 0, bool dark = false}) {
  const g = Color(0xFF3CB46E), gd = Color(0xFF23864D), gl = Color(0xFF7DDB8E);
  final body = Path()
    ..moveTo(-3.3, -.08)
    ..quadraticBezierTo(-3.35, -.3, -3.05, -.32) // snout tip
    ..lineTo(-2.05, -.44)
    ..quadraticBezierTo(-1.95, -.5, -1.85, -.47)
    ..lineTo(-1.75, -.55)
    ..lineTo(1.75, -.55)
    ..quadraticBezierTo(1.95, -.5, 2.1, -.36)
    ..quadraticBezierTo(3.0, -.22, 3.65, -.1)
    ..lineTo(3.7, .2)
    ..lineTo(-3.3, .2)
    ..close();
  c.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [gl, g, gd])
            .createShader(const Rect.fromLTRB(-3.3, -.6, 3.7, .2)));
  // Bumpy back scutes.
  final bump = _fill(gd);
  for (var k = 0; k < 9; k++) {
    final x = -1.6 + k * .4;
    c.drawOval(Rect.fromCenter(center: Offset(x, -.5), width: .26, height: .12), bump);
  }
  for (var k = 0; k < 4; k++) {
    final x = 2.25 + k * .33;
    final y = -.33 + k * .055;
    c.drawPath(
        Path()
          ..moveTo(x - .1, y + .03)
          ..lineTo(x, y - .1)
          ..lineTo(x + .1, y + .03)
          ..close(),
        bump);
  }
  // Spots.
  for (final s in const [Offset(-1.1, -.3), Offset(.2, -.25), Offset(1.3, -.32), Offset(-.5, -.18)]) {
    c.drawOval(Rect.fromCenter(center: s, width: .22, height: .1), _fill(gl.withValues(alpha: .5)));
  }
  // Nostril bumps and the smile with little teeth.
  c.drawCircle(const Offset(-3.12, -.33), .06, _fill(g));
  c.drawCircle(const Offset(-3.12, -.35), .025, _fill(const Color(0xFF14502E)));
  final smile = Path()
    ..moveTo(-3.2, -.12)
    ..quadraticBezierTo(-2.6, -.02, -2.0, -.2);
  c.drawPath(smile, _stroke(const Color(0xFF14502E), .035));
  for (var k = 0; k < 4; k++) {
    final x = -3.0 + k * .24;
    final y = -.1 - (k == 3 ? .03 : 0);
    c.drawPath(
        Path()
          ..moveTo(x - .04, y - .02)
          ..lineTo(x + .04, y - .02)
          ..lineTo(x, y + .05)
          ..close(),
        _fill(const Color(0xFFFFFFFF)));
  }
  // Blush.
  c.drawOval(Rect.fromCenter(center: const Offset(-2.15, -.18), width: .3, height: .13),
      _fill(const Color(0xFFFF7FA0).withValues(alpha: .5)));
  // Big eye on a bump, looking up at the tower.
  const eo = Offset(-2.05, -.62);
  c.drawCircle(eo, .24, _fill(g));
  if (oops) {
    final s = _stroke(const Color(0xFF14502E), .05);
    c.drawLine(eo.translate(-.1, -.06), eo.translate(.08, 0), s);
    c.drawLine(eo.translate(.08, 0), eo.translate(-.1, .06), s);
  } else {
    c.drawCircle(eo.translate(0, -.02), .16, _fill(const Color(0xFFFFFFFF)));
    final dir = Offset(math.cos(look), math.sin(look)) * .06;
    c.drawCircle(eo.translate(dir.dx, dir.dy - .02), .09, _fill(const Color(0xFF1E1033)));
    c.drawCircle(eo.translate(dir.dx - .03, dir.dy - .05), .03, _fill(const Color(0xFFFFFFFF)));
  }
  // Eyelid line.
  c.drawArc(Rect.fromCircle(center: eo, radius: .24), math.pi * 1.1, math.pi * .8, false, _stroke(gd, .04));
}

/// Simple line icons for buttons.
class LineIcon extends StatelessWidget {
  final String name;
  final Color color;
  final double size;
  const LineIcon(this.name, {super.key, required this.color, this.size = 22});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _IconPainter(name, color));
}

class _IconPainter extends CustomPainter {
  final String name;
  final Color color;
  _IconPainter(this.name, this.color);
  @override
  void paint(Canvas c, Size s) {
    final u = s.width;
    final p = _stroke(color, u * .12);
    switch (name) {
      case 'menu':
        for (final y in [.25, .5, .75]) {
          c.drawLine(Offset(u * .18, u * y), Offset(u * .82, u * y), p);
        }
      case 'close':
        c.drawLine(Offset(u * .25, u * .25), Offset(u * .75, u * .75), p);
        c.drawLine(Offset(u * .75, u * .25), Offset(u * .25, u * .75), p);
      case 'calm': // a leaf
        final path = Path()
          ..moveTo(u * .2, u * .8)
          ..quadraticBezierTo(u * .15, u * .2, u * .82, u * .18)
          ..quadraticBezierTo(u * .8, u * .8, u * .2, u * .8);
        c.drawPath(path, _fill(const Color(0xFF3DBE5A)));
        c.drawLine(Offset(u * .2, u * .8), Offset(u * .62, u * .38), _stroke(const Color(0xFF1F7A37), u * .07));
      case 'mud': // a mud splat
        final m = _fill(const Color(0xFF8B5A2B));
        c.drawCircle(Offset(u * .5, u * .55), u * .26, m);
        for (var k = 0; k < 6; k++) {
          final a = k * math.pi / 3 + .4;
          c.drawCircle(Offset(u * .5, u * .55) + Offset(math.cos(a), math.sin(a)) * u * .3, u * .09, m);
        }
        c.drawCircle(Offset(u * .42, u * .47), u * .07, _fill(const Color(0x55FFFFFF)));
      case 'heart':
        final h = Path()
          ..moveTo(u * .5, u * .86)
          ..cubicTo(u * .05, u * .55, u * .05, u * .12, u * .5, u * .3)
          ..cubicTo(u * .95, u * .12, u * .95, u * .55, u * .5, u * .86);
        c.drawPath(h, _fill(color));
      case 'pillow':
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(u * .1, u * .3, u * .8, u * .44), Radius.circular(u * .18));
        c.drawRRect(r, _fill(const Color(0xFFB8A4FF)));
        c.drawLine(Offset(u * .3, u * .52), Offset(u * .7, u * .52), _stroke(const Color(0xFFFFFFFF), u * .06));
    }
  }

  @override
  bool shouldRepaint(_IconPainter o) => o.name != name || o.color != color;
}

/// A capybara as a widget (menus, Capydex).
class CapyArt extends StatelessWidget {
  final Kind kind;
  final double size;
  final int look;
  final Face face;
  final bool left;
  final bool silhouette;
  const CapyArt(this.kind,
      {super.key, required this.size, this.look = 0, this.face = Face.happy, this.left = false, this.silhouette = false});
  @override
  Widget build(BuildContext context) {
    final aspect = kind.h / kind.w;
    final w = size, h = size * aspect;
    return SizedBox(
      width: w,
      height: h + size * .3, // room for hats
      child: CustomPaint(painter: _CapyPainter(kind, look, face, left, silhouette)),
    );
  }
}

class _CapyPainter extends CustomPainter {
  final Kind kind;
  final int look;
  final Face face;
  final bool left, silhouette;
  _CapyPainter(this.kind, this.look, this.face, this.left, this.silhouette);
  @override
  void paint(Canvas c, Size s) {
    final scale = s.width / kind.w * .9;
    final h = kind.h * scale;
    c.save();
    c.translate(s.width / 2, s.height - h / 2 - 1);
    c.scale(scale);
    if (silhouette) {
      c.saveLayer(null, Paint()..colorFilter = const ColorFilter.mode(Color(0x55000000), BlendMode.srcIn));
    }
    paintCapy(c, kind, kind.w, kind.h, left: left, face: face, look: look);
    if (silhouette) c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_CapyPainter o) =>
      o.kind != kind || o.look != look || o.face != face || o.left != left || o.silhouette != silhouette;
}

/// Gilbert as a widget (title screen).
class GatorArt extends StatelessWidget {
  final double width;
  const GatorArt({super.key, required this.width});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, height: width * .17, child: CustomPaint(painter: _GatorPainter()));
}

class _GatorPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 7.1;
    c.save();
    c.translate(s.width * (3.35 / 7.1), s.height - .2 * k);
    c.scale(k);
    paintGator(c, look: -math.pi / 2);
    c.restore();
  }

  @override
  bool shouldRepaint(_GatorPainter o) => false;
}

// Capybara Tower physics and rules, with no Flutter dependencies so they can be
// tested on their own.
//
// Gilbert the alligator floats in the pond. A capybara swings from a vine above
// the tower; tap to let go. It keeps the vine's swing as it falls, lands on
// Gilbert's back (or on the capybaras already there) and real rigid-body physics
// decides whether the tower holds. If any capybara splashes into the pond, the
// whole tower tumbles in and the run is over.
//
// World units are meters, y points up, the water surface is y = 0.
import 'dart:math' as math;

import 'package:forge2d/forge2d.dart';

/// Mulberry32: tiny seeded random generator (exact on native and web).
class Rng {
  int s;
  Rng(int seed) : s = seed & 0xFFFFFFFF;
  double call() {
    s = (s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = s;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296;
  }

  int below(int n) => (call() * n).floor();

  /// 32-bit multiply in 16-bit halves: web ints are doubles and lose low bits.
  static int _imul(int a, int b) {
    final al = a & 0xFFFF, ah = (a >> 16) & 0xFFFF, bl = b & 0xFFFF, bh = (b >> 16) & 0xFFFF;
    return (al * bl + ((((ah * bl + al * bh) & 0xFFFF) << 16) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  }
}

double Function() mulberry(int seed) => Rng(seed).call;

/// Capybara body types. Sizes are the physics box, width x height in meters.
enum Kind {
  baby('Baby', .95, .62, 1.0),
  classic('Classic', 1.4, .88, 1.0),
  chonk('Chonk', 1.85, 1.04, 1.25),
  sleepy('Sleepy', 1.95, .74, 1.0),
  lookout('Lookout', .9, 1.32, 1.0);

  final String label;
  final double w, h, density;
  const Kind(this.label, this.w, this.h, this.density);
}

enum Power { calm, mud, pillow }

enum Phase { ready, playing, toppling, over }

/// One capybara in the world.
class Capy {
  final int id;
  final Kind kind;
  final int look; // accessory index (cosmetic)
  final bool faceLeft;
  final bool sticky;
  Body? body;
  bool landed = false;
  bool wet = false;
  double landedAt = -1; // sim time of first touch, for the squish
  Capy(this.id, this.kind, this.look, this.faceLeft, {this.sticky = false});
  double get x => body!.position.x;
  double get y => body!.position.y;
  double get angle => body!.angle;
}

/// Something the game should react to (sound, haptics, sparkle, banner).
class Ev {
  final String type; // drop, land, perfect, power, fail, splash, unlock, milestone
  final double x, y, v;
  final int n;
  final Kind? kind;
  const Ev(this.type, {this.x = 0, this.y = 0, this.v = 0, this.n = 0, this.kind});
}

/// A floating word ("Perfect!", "+10") drawn above the tower.
class Pop {
  final String text;
  final double x, y, born;
  final bool big;
  Pop(this.text, this.x, this.y, this.born, {this.big = false});
}

class Splash {
  final double x, born, size;
  Splash(this.x, this.born, this.size);
}

const double gatorTop = .55; // top of Gilbert's back when he sits still
const double gatorHalf = 1.85; // half the width of the flat part of his back
const double perfectDx = .2;
const int paddleAt = 10, fasterAt = 20, wiggleAt = 30;
const int startHearts = 3;

/// Pond physics and the rules of one tower.
class Sim {
  final int seed;
  final bool daily;
  final Rng rng;
  final List<int> looks; // unlocked accessories to dress new capybaras in
  late final World world;
  late final Body gator;
  final List<Capy> capys = [];
  final List<Ev> events = [];
  final List<Pop> pops = [];
  final List<Splash> splashes = [];
  final Map<Power, int> powers = {Power.calm: 1, Power.mud: 1, Power.pillow: 1};
  Phase phase = Phase.ready;
  int hearts = startHearts;
  double _graceUntil = -1; // a slip right after another costs no extra heart
  double t = 0;
  int score = 0, combo = 0, bestCombo = 0, perfects = 0;
  int _ids = 0;

  /// The capybara hanging on the vine (not in the physics world yet).
  Capy? held;
  Capy? falling; // the last one dropped, until it lands
  double _nextAt = 0; // when the next capybara appears on the vine
  double swingPhase = 0, swingSpeed = 1;
  Power? armed; // power-up applied to the capybara on the vine
  double holdY = 3.3; // vine end height (follows the tower)
  double toppleAt = 0, shrugDir = 1;
  double gatorX = 0, gatorY = 0, gatorAngle = 0, _gatorT = 0, _amp = 0;
  bool gatorMoves = true; // tests can keep Gilbert still
  double towerTop = gatorTop;
  int count = 0; // capybaras standing on the tower
  int maxCount = 0;
  double maxHeight = 0;
  final _weldQueue = <(Body, Body, Vector2)>[];

  static const double step = 1 / 60;
  static const double vine = 2.2;

  Sim({required this.seed, this.daily = false, List<int>? looks})
      : rng = Rng(seed),
        looks = looks ?? const [0] {
    world = World(Vector2(0, -11));
    world.setAllowSleep(true);
    gator = world.createBody(BodyDef(type: BodyType.kinematic, position: Vector2.zero()));
    // The flat back, slightly rounded at the ends, then a lower snout and tail.
    _poly(gator, [
      Vector2(-gatorHalf, .12), Vector2(gatorHalf, .12), Vector2(gatorHalf, gatorTop - .08),
      Vector2(gatorHalf - .12, gatorTop), Vector2(-gatorHalf + .12, gatorTop), Vector2(-gatorHalf, gatorTop - .08),
    ], friction: 1.0);
    _poly(gator, [Vector2(-3.25, .05), Vector2(-gatorHalf, .05), Vector2(-gatorHalf, .42), Vector2(-3.1, .3)], friction: .8);
    _poly(gator, [Vector2(gatorHalf, .1), Vector2(3.6, .05), Vector2(3.4, .2), Vector2(gatorHalf, .4)], friction: .8);
    _spawnHeld();
  }

  void _poly(Body b, List<Vector2> v, {double friction = .9, double density = 1}) {
    b.createFixture(FixtureDef(PolygonShape()..set(v), friction: friction, density: density, restitution: 0));
  }

  /// The rounded-box outline of a capybara (8 corners, the physics limit).
  static List<Vector2> outline(Kind k) {
    final w = k.w / 2, h = k.h / 2, ct = k.h * .12, cb = k.h * .06;
    return [
      Vector2(-w + cb, -h), Vector2(w - cb, -h), Vector2(w, -h + cb), Vector2(w, h - ct),
      Vector2(w - ct, h), Vector2(-w + ct, h), Vector2(-w, h - ct), Vector2(-w, -h + cb),
    ];
  }

  // ---------------------------------------------------------------- choosing

  Kind _nextKind() {
    if (armed == Power.pillow) return Kind.sleepy;
    if (_ids == 0) return Kind.classic;
    final n = count;
    // weights: baby, classic, chonk, sleepy, lookout
    final w = <double>[
      n < 6 ? 1 : 2,
      4,
      n < 3 ? 1 : 2,
      n < 2 ? 0 : 1.4,
      n < 15 ? 0 : (n < 25 ? .7 : 1.2),
    ];
    var r = rng() * w.reduce((a, b) => a + b);
    for (var k = 0; k < w.length; k++) {
      r -= w[k];
      if (r < 0) return Kind.values[k];
    }
    return Kind.classic;
  }

  void _spawnHeld() {
    final kind = _nextKind();
    final look = looks[rng.below(looks.length)];
    held = Capy(_ids++, kind, look, rng() < .5, sticky: armed == Power.mud);
    swingPhase = rng() * math.pi * 2;
  }

  // ---------------------------------------------------------------- swinging

  /// Swing gets quicker as the tower grows. Calm slows it way down.
  double get swingRate {
    final base = 1.05 + math.min(count, 40) * .02;
    return armed == Power.calm ? base * .35 : base;
  }

  /// Tests set this to 0 to hang capybaras straight down.
  double ampScale = 1;
  double get swingAmp => (.42 + math.min(count, 30) * .005) * ampScale;
  double get swingAngle => swingAmp * math.sin(swingPhase);
  double get anchorY => holdY + vine;

  /// Where the held capybara hangs right now (its center).
  Vector2 get heldPos {
    final a = swingAngle, h = held?.kind.h ?? .9;
    return Vector2(vine * math.sin(a), anchorY - vine * math.cos(a) - h / 2);
  }

  bool get canDrop => phase != Phase.toppling && phase != Phase.over && held != null;

  /// Use a power-up on the capybara on the vine. Returns false if none left.
  bool arm(Power p) {
    if (!canDrop || (powers[p] ?? 0) <= 0 || armed != null) return false;
    powers[p] = powers[p]! - 1;
    armed = p;
    if (p == Power.pillow || p == Power.mud) {
      // Swap in the new capybara right away so the player sees it.
      final old = held!;
      held = Capy(old.id, p == Power.pillow ? Kind.sleepy : old.kind, old.look, old.faceLeft, sticky: p == Power.mud);
    }
    events.add(Ev('power', n: p.index));
    return true;
  }

  void drop() {
    if (!canDrop) return;
    final c = held!;
    final pos = heldPos;
    final a = swingAngle;
    final omega = swingAmp * swingRate * math.cos(swingPhase);
    // Tangential velocity of the vine end, softened so it is fair but still matters.
    final v = Vector2(vine * omega * math.cos(a), vine * omega * math.sin(a)) * .3;
    final b = world.createBody(BodyDef(
      type: BodyType.dynamic,
      position: pos,
      linearVelocity: v,
      angularDamping: 2.5,
      linearDamping: .1,
      userData: c,
    ));
    b.createFixture(FixtureDef(PolygonShape()..set(outline(c.kind)),
        density: c.kind.density, friction: 1.3, restitution: 0));
    c.body = b;
    capys.add(c);
    falling = c;
    held = null;
    armed = null;
    _nextAt = t + 2.6;
    if (phase == Phase.ready) phase = Phase.playing;
    events.add(Ev('drop', x: pos.x, y: pos.y, kind: c.kind));
  }

  // ---------------------------------------------------------------- stepping

  void _moveGator(double dt) {
    if (phase == Phase.toppling || phase == Phase.over) {
      // A little shrug that tips everyone into the pond, then settle back.
      final k = t - toppleAt;
      final target = shrugDir * (k < .45 ? .42 * math.sin(k / .45 * math.pi / 2) : .42 * math.max(0, 1 - (k - .45) / 1.1));
      gator.angularVelocity = (target - gator.angle) / dt;
      // Then Gilbert sinks down to just his eyes, so everyone floats in the bath.
      final ty = k < .7 ? 0.0 : -.5;
      gator.linearVelocity = Vector2((0 - gator.position.x) * 1.5, (ty - gator.position.y) * 1.6);
      gatorX = gator.position.x;
      gatorY = gator.position.y;
      gatorAngle = gator.angle;
      return;
    }
    // Gilbert starts paddling once the tower gets going, and a little more later on.
    final n = count;
    final amp = !gatorMoves || n < paddleAt ? 0.0 : n < 20 ? .3 : n < 30 ? .55 : .8;
    final speed = n < 20 ? .35 : n < 30 ? .48 : .6;
    // Ease into a new paddling range so the tower never gets yanked.
    _amp += (amp - _amp) * math.min(1, dt * .25);
    _gatorT += dt * speed;
    final targetX = _amp * math.sin(_gatorT);
    gator.linearVelocity = Vector2((targetX - gator.position.x) / dt * .5, 0);
    final tilt = !gatorMoves || n < wiggleAt ? 0.0 : .025 * math.sin(_gatorT * 1.7);
    gator.angularVelocity = (tilt - gator.angle) / dt * .5;
    gatorX = gator.position.x;
    gatorAngle = gator.angle;
  }

  bool _touching(Body b, [Body? other]) {
    for (final c in b.contacts) {
      if (!c.isTouching()) continue;
      final o = c.fixtureA.body == b ? c.fixtureB.body : c.fixtureA.body;
      if (other == null || o == other) return true;
    }
    return false;
  }

  Body? _touchedBody(Body b) {
    Body? best;
    for (final c in b.contacts) {
      if (!c.isTouching()) continue;
      final o = c.fixtureA.body == b ? c.fixtureB.body : c.fixtureA.body;
      if (best == null || o.position.y > best.position.y) best = o;
    }
    return best;
  }

  double _top(Body b) {
    final c = b.userData as Capy;
    var top = -1e9;
    final sn = math.sin(b.angle), cs = math.cos(b.angle);
    for (final v in outline(c.kind)) {
      top = math.max(top, b.position.y + sn * v.x + cs * v.y);
    }
    return top;
  }

  /// Advance the pond by [dt] seconds (any frame length; steps at 60 Hz inside).
  double _acc = 0;
  void advance(double dt) {
    _acc += math.min(dt, .1);
    while (_acc >= step) {
      _acc -= step;
      tick();
    }
  }

  void tick() {
    t += step;
    if (held != null && phase != Phase.toppling && phase != Phase.over) swingPhase += swingRate * step;
    _moveGator(step);
    _buoyancy();
    _steady();
    world.stepDt(step);
    for (final (a, b, p) in _weldQueue) {
      final d = WeldJointDef()..initialize(a, b, p);
      world.createJoint(WeldJoint(d));
    }
    _weldQueue.clear();
    if (phase == Phase.playing) _rules();
    if (phase == Phase.toppling) {
      _splashes();
      if (t - toppleAt > 3.0) {
        phase = Phase.over;
        events.add(const Ev('over'));
      }
    } else if (phase == Phase.over) {
      _splashes();
    }
    pops.removeWhere((p) => t - p.born > 1.4);
    splashes.removeWhere((s) => t - s.born > 1.2);
  }

  void _rules() {
    // Landing of the capybara we just dropped.
    final f = falling;
    if (f != null && !f.landed && _touching(f.body!)) {
      f.landed = true;
      f.landedAt = t;
      falling = null;
      final under = _touchedBody(f.body!)!;
      final prev = under == gator ? null : under.userData as Capy?;
      final dx = (f.x - (prev?.x ?? gatorX)).abs();
      final perfect = dx < perfectDx && (prev == null || prev.landed);
      final impact = f.body!.linearVelocity.length;
      if (f.sticky) _weldQueue.add((f.body!, under, f.body!.position.clone()..y -= f.kind.h / 2));
      var gain = 10;
      if (perfect) {
        combo++;
        perfects++;
        bestCombo = math.max(bestCombo, combo);
        gain += 10 * combo;
        pops.add(Pop(combo > 1 ? 'Perfect ×$combo' : 'Perfect!', f.x, f.y + f.kind.h / 2 + .3, t, big: true));
        events.add(Ev('perfect', x: f.x, y: f.y, n: combo, kind: f.kind));
        if (combo % 3 == 0) _award();
      } else {
        combo = 0;
        events.add(Ev('land', x: f.x, y: f.y, v: impact, kind: f.kind));
      }
      score += gain;
      pops.add(Pop('+$gain', f.x + (f.faceLeft ? -.6 : .6), f.y, t));
      _nextAt = math.min(_nextAt, t + .45);
    }

    // Anyone in the pond? While hearts last, they just swim off and the tower stays.
    for (final c in List<Capy>.of(capys)) {
      if (c.y >= .12) continue;
      if (t < _graceUntil || hearts > 1) {
        if (t >= _graceUntil) {
          hearts--;
          _graceUntil = t + 1.5;
          events.add(Ev('slip', x: c.x, y: 0, n: hearts));
        }
        splashes.add(Splash(c.x, t, c.kind.w));
        events.add(Ev('splash', x: c.x, y: 0, v: 3, kind: c.kind));
        world.destroyBody(c.body!);
        capys.remove(c);
        if (falling == c) falling = null;
        _nextAt = math.min(_nextAt, t + .9);
        continue;
      }
      _fail(c);
      return;
    }

    // Count the standing tower and find its top.
    var top = gatorTop;
    var n = 0;
    for (final c in capys) {
      if (!c.landed) continue;
      n++;
      top = math.max(top, _top(c.body!));
    }
    final before = count;
    count = n;
    if (count > maxCount) {
      maxCount = count;
      if (maxCount % 5 == 0 && hearts < startHearts) {
        hearts++;
        events.add(Ev('heart', n: hearts));
      }
      if (maxCount % 10 == 0) {
        _award();
        events.add(Ev('milestone', n: maxCount));
      }
    }
    if (count > before && count % 5 == 0 && count != maxCount) {
      // regained after a slip; nothing extra
    }
    towerTop = top;
    maxHeight = math.max(maxHeight, top - gatorTop);
    final targetHold = math.max(3.3, top + 1.95);
    holdY += (targetHold - holdY) * math.min(1, step * 3);

    if (held == null && t >= _nextAt) _spawnHeld();
  }

  void _award() {
    final p = Power.values[rng.below(3)];
    powers[p] = math.min(9, (powers[p] ?? 0) + 1);
    events.add(Ev('earn', n: p.index));
  }

  void _fail(Capy who) {
    phase = Phase.toppling;
    toppleAt = t;
    held = null;
    falling = null;
    // Unglue everything and give the tower a gentle shove the way it was leaning.
    for (var j = world.joints.toList(); j.isNotEmpty; j = world.joints.toList()) {
      world.destroyJoint(j.first);
    }
    final dir = who.x >= gatorX ? 1.0 : -1.0;
    shrugDir = -dir; // roll so his back slopes down toward the side the tower fell
    for (final f in gator.fixtures) {
      f.friction = .05;
    }
    for (final c in capys) {
      final b = c.body!;
      b.setAwake(true);
      final h = math.max(0, c.y - gatorTop);
      b.applyLinearImpulse(Vector2(dir * (2.4 + h * .3) * b.mass, b.mass * 2.4), point: b.position + Vector2(0, c.kind.h * .3));
      b.angularDamping = .2;
    }
    events.add(Ev('fail', x: who.x, y: who.y, n: count));
  }

  /// A gentle helping hand for young builders: capybaras on the tower lean back
  /// toward upright and soak up wobbles, so a slightly-off landing settles instead
  /// of starting a slow topple. A big miss still slides off.
  void _steady() {
    if (phase != Phase.playing) return;
    for (final c in capys) {
      if (!c.landed || c.wet) continue;
      final b = c.body!;
      final rel = _wrap(b.angle - gator.angle);
      b.applyTorque((-rel * 9 - b.angularVelocity * 2.5) * b.inertia);
      final v = b.linearVelocity;
      final g = gator.linearVelocity;
      b.applyForce(Vector2((g.x - v.x) * b.mass * 1.2, 0));
    }
  }

  /// Capybaras love water: once in, they float, sit upright and relax.
  void _buoyancy() {
    for (final c in capys) {
      final b = c.body!;
      final depth = .35 - b.position.y; // float with the eyes above the water
      if (depth <= 0) continue;
      if (!c.wet && b.position.y < .3 && b.linearVelocity.y < 0) {
        c.wet = true;
        // Floating capybaras drift past each other instead of piling up.
        for (final f in b.fixtures) {
          f.filterData = Filter()..groupIndex = -1;
        }
        splashes.add(Splash(b.position.x, t, c.kind.w));
        events.add(Ev('splash', x: b.position.x, y: 0, v: b.linearVelocity.length, kind: c.kind));
      }
      if (!c.wet) continue;
      final m = b.mass;
      b.applyForce(Vector2(0, m * 11 * (1 + math.min(depth, 1.2) * 2.2)));
      b.linearDamping = 2.4;
      b.angularDamping = 3;
      b.applyTorque(-_wrap(b.angle) * m * 6);
    }
  }

  void _splashes() {
    // Gilbert wiggles until the last capybara slides off for a swim.
    if (phase == Phase.toppling && t - toppleAt > .3) {
      for (final c in capys) {
        if (!c.wet) c.body!.applyForce(Vector2(-shrugDir * c.body!.mass * 9, 0));
      }
    }
    // Keep floating capybaras from piling up in a heap: drift them apart a little.
    for (var i = 0; i < capys.length; i++) {
      final a = capys[i];
      if (!a.wet) continue;
      // Paddle back toward Gilbert so everyone stays in view for bath time.
      final ax = a.x;
      final b = a.body!;
      final out = ax - ax.clamp(-5.6, 5.6);
      if (out != 0) b.applyForce(Vector2(-out * b.mass * 6, 0));
      // ...and gently make room for each other.
      for (var j = 0; j < capys.length; j++) {
        final o = capys[j];
        if (j == i || !o.wet) continue;
        final dx = ax - o.x, room = (a.kind.w + o.kind.w) / 2;
        if (dx.abs() < room) b.applyForce(Vector2((dx >= 0 ? 1 : -1) * (room - dx.abs()) * b.mass * 5, 0));
      }
    }
  }

  static double _wrap(double a) {
    a = (a + math.pi) % (2 * math.pi);
    if (a < 0) a += 2 * math.pi;
    return a - math.pi;
  }

  /// Wobble of the standing tower (radians per second, biggest one), for faces.
  double get wobble {
    var w = 0.0;
    for (final c in capys) {
      if (c.landed && !c.wet) w = math.max(w, c.body!.angularVelocity.abs());
    }
    return w;
  }

  List<Ev> takeEvents() {
    final e = List<Ev>.of(events);
    events.clear();
    return e;
  }

  int get dropped => capys.length;
  bool get over => phase == Phase.over;
}

/// yyyymmdd for today (or [d]).
String dayKey([DateTime? d]) {
  final t = d ?? DateTime.now();
  return '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';
}

const int dailyGoal = 15;

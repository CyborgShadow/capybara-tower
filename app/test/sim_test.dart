import 'package:capybara_tower/sim.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:flutter_test/flutter_test.dart';

void run(Sim s, double secs) {
  for (var k = 0; k < secs * 60; k++) {
    s.tick();
  }
}

/// Wait for the next capybara on the vine.
void waitHeld(Sim s) {
  for (var k = 0; k < 600 && s.held == null && s.phase != Phase.toppling; k++) {
    s.tick();
  }
}

void main() {
  test('a straight tower of 12 stands, every landing is perfect', () {
    final s = Sim(seed: 1)
      ..ampScale = 0
      ..gatorMoves = false;
    final sw = Stopwatch()..start();
    for (var k = 0; k < 12; k++) {
      waitHeld(s);
      expect(s.held, isNotNull, reason: 'capy $k');
      s.drop();
      run(s, .2);
    }
    run(s, 3);
    // ignore: avoid_print
    print('12 capys, top ${s.towerTop.toStringAsFixed(2)} m, ${sw.elapsedMilliseconds} ms, score ${s.score}');
    expect(s.phase, Phase.playing);
    expect(s.count, 12);
    expect(s.perfects, 12);
    expect(s.towerTop, greaterThan(5));
  });

  test('a capybara dropped off the side topples the run into the pond', () {
    final s = Sim(seed: 2)
      ..ampScale = 0
      ..gatorMoves = false;
    for (var k = 0; k < 7; k++) {
      waitHeld(s);
      s.drop();
      run(s, .8);
    }
    waitHeld(s);
    s.hearts = 1; // last heart
    s.drop();
    // Way off to the side, past Gilbert's tail.
    s.capys.last.body!.setTransform(Vector2(5, 3), 0);
    run(s, 6);
    expect(s.phase, Phase.over);
    // Everybody floats happily, upright-ish, at the surface.
    for (final c in s.capys) {
      expect(c.wet, isTrue);
      expect(c.y, inInclusiveRange(-.6, 2.5));
    }
  });

  test('hearts: a slip costs one, the tower stays, every 5 stacked wins one back', () {
    final s = Sim(seed: 4)
      ..ampScale = 0
      ..gatorMoves = false;
    for (var k = 0; k < 3; k++) {
      waitHeld(s);
      s.drop();
      run(s, .8);
    }
    waitHeld(s);
    s.drop();
    s.capys.last.body!.setTransform(Vector2(6.5, 3), 0);
    run(s, 2);
    expect(s.phase, Phase.playing);
    expect(s.hearts, 2);
    expect(s.count, 3);
    for (var k = 0; k < 2; k++) {
      waitHeld(s);
      s.drop();
      run(s, .8);
    }
    expect(s.count, 5);
    expect(s.hearts, 3);
  });

  test('same seed, same capybaras (daily challenge is fair)', () {
    List<Kind> seq(int seed) {
      final s = Sim(seed: seed, daily: true)..ampScale = 0;
      final out = <Kind>[];
      for (var k = 0; k < 8; k++) {
        waitHeld(s);
        out.add(s.held!.kind);
        s.drop();
        run(s, .3);
      }
      return out;
    }

    expect(seq(20261211), seq(20261211));
    expect(Rng(20261211).call(), Rng(20261211).call());
  });

  test('power-ups: pillow gives a sleepy capy, mud glues, calm slows the swing', () {
    final s = Sim(seed: 3);
    waitHeld(s);
    final rate = s.swingRate;
    expect(s.arm(Power.calm), isTrue);
    expect(s.swingRate, lessThan(rate * .5));
    expect(s.arm(Power.mud), isFalse, reason: 'one at a time');
    s.ampScale = 0;
    s.drop();
    run(s, 1);
    waitHeld(s);
    expect(s.arm(Power.pillow), isTrue);
    expect(s.held!.kind, Kind.sleepy);
    s.drop();
    run(s, 1);
    waitHeld(s);
    expect(s.arm(Power.mud), isTrue);
    s.drop();
    run(s, 1);
    expect(s.world.joints.length, 1);
  });

  test('Rng matches the reference sequence (web ints are doubles)', () {
    final r = Rng(42);
    final got = [for (var k = 0; k < 3; k++) (r() * 1e9).floor()];
    expect(got, [601103751, 448290558, 852465793]);
  });
}

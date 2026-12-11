// BENCH=1 flutter test test/bench_test.dart: a bot that drops near the middle of the
// swing with some human-like error. Prints how tall its towers get.
import 'dart:io';
import 'dart:math' as math;

import 'package:capybara_tower/sim.dart';
import 'package:flutter_test/flutter_test.dart';

int play(int seed, double skill) {
  final s = Sim(seed: seed);
  final r = math.Random(seed);
  for (var n = 0; n < 4000 * 60 && s.phase != Phase.over && s.phase != Phase.toppling; n++) {
    s.tick();
    if (s.held != null && s.t > 0) {
      // drop when the capybara is roughly over the tower, with timing error
      final target = s.capys.where((c) => c.landed).fold<double>(s.gatorX, (a, c) => c.y > -1 ? c.x : a);
      if ((s.heldPos.x - target).abs() < .15 + r.nextDouble() * skill && r.nextDouble() < .2) s.drop();
    }
    if (s.maxCount >= 40) break;
  }
  return s.maxCount;
}

void main() {
  test('bench', () {
    if (Platform.environment['BENCH'] != '1') return;
    for (final skill in [.4, .9]) {
      final res = [for (var k = 0; k < 16; k++) play(k * 7919 + 1, skill)]..sort();
      // ignore: avoid_print
      print('skill error $skill: median ${res[8]}, ${res.where((x) => x >= 10).length}/16 reach 10: $res');
    }
  });
}

// Every sound is synthesized in Dart and rendered to samples once, so the same
// sounds play on every platform with no audio files.
import 'dart:math' as math;
import 'dart:typed_data';

import '../sim.dart' show mulberry;

const int sampleRate = 32000;
const double beat = 60 / 84;
double mf(num m) => 440 * math.pow(2, (m - 69) / 12).toDouble();
const penta = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81];

/// RBJ biquad, the same filter shapes Web Audio uses.
class _Biquad {
  double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  _Biquad.lowpass(double f, [double q = 0.8]) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = (1 - c) / 2 / a0;
    b1 = (1 - c) / a0;
    b2 = b0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  _Biquad.bandpass(double f, double q) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = al / a0;
    b1 = 0;
    b2 = -al / a0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  void _copyState(_Biquad? o) {
    if (o == null) return;
    x1 = o.x1;
    x2 = o.x2;
    y1 = o.y1;
    y2 = o.y2;
  }

  double run(double x) {
    final y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    return y;
  }
}

/// A mix being rendered: a dry bus, an echo send and a reverb send.
class Mix {
  final Float32List dry, echo, verb;
  Mix(double seconds)
      : dry = Float32List((seconds * sampleRate).ceil()),
        echo = Float32List((seconds * sampleRate).ceil()),
        verb = Float32List((seconds * sampleRate).ceil());
  int get length => dry.length;

  /// One note, mirroring the web game's tone(): exponential attack and decay,
  /// optional pitch glide, optional low or band pass filter.
  void tone(double f, double t, double d,
      {String type = 'sine',
      double? from,
      double glide = .06,
      double? to,
      double a = .008,
      double v = .3,
      double? lp,
      bool bp = false,
      double q = 1,
      bool echoSend = false,
      double verbSend = .25}) {
    final start = (t * sampleRate).round(), len = ((d + .05) * sampleRate).round();
    final filter = lp == null ? null : (bp ? _Biquad.bandpass(lp, q) : _Biquad.lowpass(lp));
    var phase = 0.0;
    for (var k = 0; k < len; k++) {
      final idx = start + k;
      if (idx >= length) break;
      final s = k / sampleRate;
      // pitch
      double fr;
      if (from != null && s < glide) {
        fr = from * math.pow(f / from, s / glide);
      } else if (to != null) {
        final t0 = from != null ? glide : 0.0, t1 = d * .8;
        fr = s >= t1 ? to : f * math.pow(to / f, (s - t0) / (t1 - t0));
      } else {
        fr = f;
      }
      phase += fr / sampleRate;
      phase -= phase.floorToDouble();
      double w;
      switch (type) {
        case 'triangle':
          w = 1 - 4 * (phase - .5).abs();
        case 'sawtooth':
          w = 2 * phase - 1;
        default:
          w = math.sin(2 * math.pi * phase);
      }
      // gain envelope: .0001 -> v over a, then -> .0001 at d
      double g;
      if (s < a) {
        g = .0001 * math.pow(v / .0001, s / a);
      } else if (s < d) {
        g = v * math.pow(.0001 / v, (s - a) / (d - a));
      } else {
        g = 0;
      }
      var y = w * g;
      if (filter != null) y = filter.run(y);
      dry[idx] += y;
      verb[idx] += y * verbSend;
      if (echoSend) echo[idx] += y;
    }
  }

  /// Short filtered noise click (paw taps).
  void tick(double freq, double v, double t, math.Random rnd) {
    final start = (t * sampleRate).round(), len = (.08 * sampleRate).round();
    final f = _Biquad.bandpass(freq, 4);
    for (var k = 0; k < len && start + k < length; k++) {
      final s = k / sampleRate;
      final g = s < .06 ? v * math.pow(.0001 / v, s / .06) : 0.0;
      final y = f.run((rnd.nextDouble() * 2 - 1) * g);
      dry[start + k] += y;
      verb[start + k] += y * .18;
    }
  }

  /// Filtered noise burst (splashes, rustles), optionally sweeping its center.
  void noise(double t, double d, double freq, double q, double v, math.Random rnd, {double? sweepTo}) {
    final start = (t * sampleRate).round(), len = (d * sampleRate).round();
    for (var k = 0; k < len && start + k < length; k++) {
      final s = k / sampleRate;
      final f = sweepTo == null ? freq : freq * math.pow(sweepTo / freq, s / d);
      if (k % 64 == 0) _nf = _Biquad.bandpass(f.toDouble(), q).._copyState(_nf);
      final g = s < .01 ? v * s / .01 : v * math.pow(.0001 / v, (s - .01) / (d - .01));
      final y = _nf!.run((rnd.nextDouble() * 2 - 1) * g);
      dry[start + k] += y;
      verb[start + k] += y * .25;
    }
    _nf = null;
  }

  _Biquad? _nf;

  /// Echo (delay with filtered feedback) and reverb, then a gentle limiter.
  Float32List finish({double gain = 1, bool wrap = false, int loopLen = 0}) {
    final out = Float32List(length);
    // echo: delay 0.75 beat, feedback .35 through a 1800 Hz low pass
    final dl = (beat * .75 * sampleRate).round();
    final buf = Float32List(dl);
    final lpf = _Biquad.lowpass(1800);
    var p = 0;
    for (var i = 0; i < length; i++) {
      final delayed = buf[p];
      final y = lpf.run(delayed);
      buf[p] = echo[i] + y * .35;
      p = (p + 1) % dl;
      out[i] = dry[i] + y;
      verb[i] += y * .5;
    }
    // reverb: Schroeder (4 combs, 2 allpasses), about a 2.5 s tail
    const combs = [1557, 1617, 1491, 1422];
    const fb = [.84, .83, .85, .82];
    final rev = Float32List(length);
    for (var c = 0; c < combs.length; c++) {
      final n = (combs[c] * sampleRate / 44100).round();
      final cb = Float32List(n);
      var lp = 0.0;
      var j = 0;
      for (var i = 0; i < length; i++) {
        final y = cb[j];
        lp = y * .7 + lp * .3;
        cb[j] = verb[i] + lp * fb[c];
        j = (j + 1) % n;
        rev[i] += y * .25;
      }
    }
    for (final ap in const [556, 225]) {
      final n = (ap * sampleRate / 44100).round();
      final ab = Float32List(n);
      var j = 0;
      for (var i = 0; i < length; i++) {
        final bo = ab[j];
        final x = rev[i];
        ab[j] = x + bo * .5;
        rev[i] = bo - x * .5;
        j = (j + 1) % n;
      }
    }
    for (var i = 0; i < length; i++) {
      out[i] += rev[i] * .6;
    }
    if (wrap && loopLen > 0) {
      for (var i = loopLen; i < length; i++) {
        out[i % loopLen] += out[i];
      }
    }
    final n = wrap && loopLen > 0 ? loopLen : length;
    final res = Float32List(n);
    for (var i = 0; i < n; i++) {
      final x = out[i] * gain;
      res[i] = x / (1 + x.abs() * .6); // soft limiter, like the compressor on the web
    }
    return res;
  }
}

/// All sound effects, rendered once. Variants add a little variety.
Map<String, List<Float32List>> renderSfx() {
  final rnd = math.Random(11);
  final out = <String, List<Float32List>>{};
  Float32List one(double secs, void Function(Mix m) f) {
    final m = Mix(secs);
    f(m);
    return m.finish(gain: .7);
  }

  // Letting go of the vine: a leafy little "fwip".
  out['drop'] = [
    for (var k = 0; k < 3; k++)
      one(.5, (m) {
        m.tone(900 + k * 60, 0, .12, from: 1500 + k * 80, glide: .1, type: 'triangle', v: .06);
        m.noise(0, .14, 2600, 1.2, .05, rnd);
      })
  ];
  // A soft, furry bump. Bigger capybaras land lower.
  out['land'] = [
    for (final f in [190.0, 150.0, 120.0, 135.0, 165.0])
      one(.7, (m) {
        m.tone(f, 0, .22, from: f * 1.6, glide: .05, v: .34, verbSend: .1);
        m.tick(700, .1, 0, rnd);
      })
  ];
  // Perfect landing: a bright marimba chime that climbs with the combo.
  out['perfect'] = [
    for (var c = 0; c < 10; c++)
      one(1.4, (m) {
        final n = penta[c % penta.length] + 12;
        m.tone(170, 0, .2, from: 260, glide: .05, v: .26, verbSend: .1);
        m.tone(mf(n), .03, .5, v: .16, echoSend: true);
        m.tone(mf(n + 12), .03, .25, v: .05);
        m.tone(mf(n + 7), .1, .45, v: .09, echoSend: true);
        if (c >= 2) m.tone(mf(n + 16), .17, .5, type: 'triangle', v: .05, echoSend: true);
      })
  ];
  // Capybara chirps (they really do squeak and purr).
  out['squeak'] = [
    for (var k = 0; k < 4; k++)
      one(.6, (m) {
        final f = 950.0 + k * 90;
        m.tone(f * 1.35, 0, .11, from: f, glide: .07, v: .07, lp: 2400, verbSend: .15);
        if (k.isEven) m.tone(f * 1.45, .14, .09, from: f * 1.1, glide: .05, v: .055, lp: 2400, verbSend: .15);
      })
  ];
  // Into the pond: a splash, then some bubbles.
  out['splash'] = [
    for (var k = 0; k < 3; k++)
      one(1.4, (m) {
        m.noise(0, .35, 900 + k * 250, .7, .2, rnd, sweepTo: 300);
        m.noise(.02, .2, 3200, 1.5, .06, rnd);
        for (var b = 0; b < 4; b++) {
          final f = 500 + rnd.nextDouble() * 500;
          m.tone(f * 1.8, .12 + b * .07 + rnd.nextDouble() * .04, .07, from: f, glide: .05, v: .05);
        }
      })
  ];
  out['power'] = [
    one(1.8, (m) {
      for (var k = 0; k < 6; k++) {
        m.tone(mf(72 + [0, 4, 7, 11, 14, 19][k]), k * .05, .45, v: .08, echoSend: true);
      }
      m.tone(mf(60), 0, .6, type: 'triangle', v: .06);
    })
  ];
  out['earn'] = [
    one(1.2, (m) {
      m.tone(mf(79), 0, .3, v: .1, echoSend: true);
      m.tone(mf(84), .09, .45, v: .1, echoSend: true);
    })
  ];
  out['milestone'] = [
    one(3.0, (m) {
      final ns = [67, 72, 76, 79, 84];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .08, .8, v: .12, echoSend: true);
      }
      for (final n in [60, 64, 67, 72]) {
        m.tone(mf(n), .45, 1.6, type: 'triangle', a: .05, v: .06);
      }
    })
  ];
  // The tower tips over: an "uh oh" slide down, then a cozy chord (it's bath time).
  out['fail'] = [
    one(2.6, (m) {
      m.tone(mf(74), 0, .25, type: 'triangle', v: .14);
      m.tone(mf(70), .22, .3, type: 'triangle', v: .14);
      m.tone(mf(62), .5, .7, type: 'triangle', from: mf(67), glide: .3, v: .12);
      for (final n in [53, 57, 60, 64]) {
        m.tone(mf(n), 1.2, 1.2, type: 'triangle', a: .08, v: .045, verbSend: .6);
      }
    })
  ];
  out['click'] = [one(.4, (m) => m.tone(mf(84), 0, .07, type: 'triangle', v: .022))];
  return out;
}

/// A lazy hot-spring bossa: Fmaj7 Em7 Dm7 G9, then Bbmaj7 Am7 Gm7 C7sus, with a
/// gently walking bass and a marimba melody. 16 bars, loops without a gap.
Future<Float32List> renderMusic({Future<void> Function()? yieldFn}) async {
  const prog = [
    [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [43, 50, 53, 57]],
    [[46, 50, 53, 57], [45, 48, 52, 55], [43, 46, 50, 53], [48, 53, 55, 58]],
  ];
  const scale = [65, 67, 69, 72, 74, 77, 79, 81, 84, 86];
  const bars = 16, steps = bars * 8;
  final loopSecs = steps * beat / 2;
  final m = Mix(loopSecs + 6);
  final rnd = mulberry(2027);
  var walk = 4;
  for (var s = 0; s < steps; s++) {
    final t = s * beat / 2, bar = s >> 3, e = s & 7;
    final ch = prog[(bar >> 2) & 1][bar % 4];
    if (e == 0) {
      for (var k = 0; k < ch.length; k++) {
        m.tone(mf(ch[k] + 12), t + k * .025, beat * 4 + .6, type: 'triangle', a: .4, v: .024, lp: 1200, verbSend: 1);
      }
    }
    // bossa bass: root on 1, fifth on the "and" of 2
    if (e == 0) m.tone(mf(ch[0] - 12), t, beat * 1.4, type: 'triangle', a: .01, v: .13, verbSend: .3);
    if (e == 3) m.tone(mf(ch[0] - 5), t, beat * .9, type: 'triangle', a: .01, v: .1, verbSend: .3);
    if (e == 4) m.tone(mf(ch[0] - 12), t, beat * .9, type: 'triangle', a: .01, v: .08, verbSend: .3);
    // soft rim click on the clave pattern
    if (const [0, 3, 6].contains(e) && bar.isOdd || const [2, 4].contains(e) && bar.isEven) {
      m.tone(1800, t, .03, type: 'triangle', v: .012, verbSend: .2);
    }
    final quiet = bar % 8 == 7;
    final p = quiet ? .08 : (e.isOdd ? .25 : .5);
    if (rnd() < p) {
      walk = math.max(0, math.min(scale.length - 1, walk + (rnd() * 5).floor() - 2));
      final n = scale[walk];
      // marimba: a sine plus a quiet overtone two octaves up, quick decay
      m.tone(mf(n), t, beat * .7, a: .003, v: .055, echoSend: true, verbSend: .6);
      m.tone(mf(n + 24), t, .08, a: .002, v: .012);
    }
    if (yieldFn != null && e == 7) await yieldFn();
  }
  return m.finish(gain: 1.5, wrap: true, loopLen: (loopSecs * sampleRate).round());
}

/// 16-bit mono WAV file bytes for native players.
Uint8List toWav(Float32List s) {
  final data = ByteData(44 + s.length * 2);
  void str(int o, String v) {
    for (var i = 0; i < v.length; i++) {
      data.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:capybara_tower/audio/synth.dart';

double rms(Float32List s) => math.sqrt(s.fold<double>(0, (a, x) => a + x * x) / s.length);
double peak(Float32List s) => s.fold<double>(0, (a, x) => math.max(a, x.abs()));

void main() {
  test('every sound effect renders, is audible and does not clip', () {
    final sw = Stopwatch()..start();
    final sfx = renderSfx();
    for (final e in sfx.entries) {
      for (final s in e.value) {
        expect(rms(s), greaterThan(.0004), reason: e.key);
        expect(peak(s), lessThan(1.0), reason: e.key);
      }
    }
    // ignore: avoid_print
    print('sfx rendered in ${sw.elapsedMilliseconds} ms');
    if (Platform.environment['WAVS'] != null) {
      for (final e in sfx.entries) {
        File('${Platform.environment['WAVS']}/${e.key}.wav').writeAsBytesSync(toWav(e.value.first));
      }
    }
  });

  test('music loop renders', () async {
    final sw = Stopwatch()..start();
    final m = await renderMusic();
    // ignore: avoid_print
    print('music ${(m.length / sampleRate).toStringAsFixed(1)} s rendered in ${sw.elapsedMilliseconds} ms, rms ${rms(m).toStringAsFixed(3)} peak ${peak(m).toStringAsFixed(2)}');
    expect(m.length / sampleRate, closeTo(16 * 4 * beat, .1));
    expect(rms(m), greaterThan(.01));
    expect(peak(m), lessThan(1.0));
    if (Platform.environment['WAVS'] != null) File('${Platform.environment['WAVS']}/music.wav').writeAsBytesSync(toWav(m));
  });
}

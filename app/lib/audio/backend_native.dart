import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import 'backend.dart';
import 'synth.dart' show toWav;

AudioBackend createBackend() => _SoLoudBackend();

class _SoLoudBackend implements AudioBackend {
  final s = SoLoud.instance;
  final loops = <SoundHandle>[];
  bool ok = false;

  @override
  void prime() {}

  @override
  Future<bool> init() async {
    if (ok) return true;
    try {
      await s.init(bufferSize: 1024, channels: Channels.mono);
      ok = true;
    } catch (_) {
      ok = false;
    }
    return ok;
  }

  @override
  Future<Object?> load(String name, Float32List pcm) async {
    if (!ok) return null;
    return s.loadMem('$name.wav', toWav(pcm));
  }

  @override
  void play(Object src, {double volume = 1}) {
    if (!ok) return;
    s.play(src as AudioSource, volume: volume);
  }

  @override
  Object? loop(Object src, double volume) {
    if (!ok) return null;
    final h = s.play(src as AudioSource, volume: volume, looping: true);
    loops.add(h);
    return h;
  }

  @override
  void fade(Object handle, double to, Duration time) {
    if (!ok) return;
    s.fadeVolume(handle as SoundHandle, to, time);
  }

  @override
  void suspend(bool paused) {
    if (!ok) return;
    for (final h in loops) {
      try {
        s.setPause(h, paused);
      } catch (_) {}
    }
  }
}

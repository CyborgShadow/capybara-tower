import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'backend.dart';
import 'synth.dart' show sampleRate;

AudioBackend createBackend() => _WebAudio();

class _Loop {
  final web.AudioBufferSourceNode src;
  final web.GainNode gain;
  _Loop(this.src, this.gain);
}

class _WebAudio implements AudioBackend {
  web.AudioContext? ctx;

  @override
  void prime() {
    try {
      ctx ??= web.AudioContext();
      if (ctx!.state != 'running') ctx!.resume();
    } catch (_) {}
  }

  @override
  Future<bool> init() async => ctx != null;

  @override
  Future<Object?> load(String name, Float32List pcm) async {
    final c = ctx;
    if (c == null) return null;
    final b = c.createBuffer(1, pcm.length, sampleRate);
    b.copyToChannel(pcm.toJS, 0);
    return b;
  }

  @override
  void play(Object src, {double volume = 1}) {
    final c = ctx;
    if (c == null) return;
    if (c.state != 'running') c.resume();
    final s = c.createBufferSource()..buffer = src as web.AudioBuffer;
    if (volume == 1) {
      s.connect(c.destination);
    } else {
      final g = c.createGain()..gain.value = volume;
      s.connect(g);
      g.connect(c.destination);
    }
    s.start();
  }

  @override
  Object? loop(Object src, double volume) {
    final c = ctx;
    if (c == null) return null;
    final s = c.createBufferSource()
      ..buffer = src as web.AudioBuffer
      ..loop = true;
    final g = c.createGain()..gain.value = volume;
    s.connect(g);
    g.connect(c.destination);
    s.start();
    return _Loop(s, g);
  }

  @override
  void fade(Object handle, double to, Duration time) {
    final c = ctx;
    if (c == null) return;
    final l = handle as _Loop;
    l.gain.gain.setTargetAtTime(to, c.currentTime, time.inMilliseconds / 3000);
  }

  @override
  void suspend(bool paused) {
    final c = ctx;
    if (c == null) return;
    paused ? c.suspend() : c.resume();
  }
}

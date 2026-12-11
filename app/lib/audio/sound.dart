// Game sounds: renders everything once, then plays it through the platform backend.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'backend.dart';
import 'backend_native.dart' if (dart.library.js_interop) 'backend_web.dart';
import 'synth.dart';

class Sound {
  final AudioBackend _b = createBackend();
  final _rnd = math.Random();
  final Map<String, List<Object>> _sfx = {};
  Object? _musicSrc, _musicHandle;
  bool _ready = false, _starting = false, _musicRendering = false;
  bool music = true, sfx = true;
  bool _wantMusic = false;

  /// Tests turn audio off so no sound device is touched.
  static bool off = false;

  /// First tap: unlock audio and render the sounds.
  void start() {
    if (off) return;
    _b.prime();
    if (_ready || _starting) return;
    _starting = true;
    () async {
      if (!await _b.init()) {
        _starting = false;
        return;
      }
      final r = renderSfx();
      for (final e in r.entries) {
        final list = <Object>[];
        for (var k = 0; k < e.value.length; k++) {
          final src = await _b.load('${e.key}$k', e.value[k]);
          if (src != null) list.add(src);
        }
        _sfx[e.key] = list;
      }
      _ready = true;
      _starting = false;
      if (_wantMusic) _ensureMusic();
    }();
  }

  void play(String name, [int arg = 0]) {
    if (!sfx || !_ready) return;
    final l = _sfx[name];
    if (l == null || l.isEmpty) return;
    final src = (name == 'land' || name == 'perfect') ? l[arg.clamp(0, l.length - 1)] : l[_rnd.nextInt(l.length)];
    _b.play(src);
  }

  void setMusic(bool on) {
    music = on;
    _wantMusic = on;
    if (!_ready) return;
    if (on) {
      _ensureMusic();
    } else if (_musicHandle != null) {
      _b.fade(_musicHandle!, 0, const Duration(milliseconds: 900));
    }
  }

  Future<void> _ensureMusic() async {
    if (_musicHandle != null) {
      _b.fade(_musicHandle!, 1, const Duration(milliseconds: 900));
      return;
    }
    if (_musicRendering) return;
    _musicRendering = true;
    final Float32List pcm = await renderMusic(yieldFn: () => Future<void>.delayed(Duration.zero));
    _musicSrc = await _b.load('music', pcm);
    _musicRendering = false;
    if (_musicSrc == null) return;
    _musicHandle = _b.loop(_musicSrc!, 0);
    if (_musicHandle != null) _b.fade(_musicHandle!, music ? 1 : 0, const Duration(milliseconds: 1500));
  }

  void suspend(bool paused) => _b.suspend(paused);
}

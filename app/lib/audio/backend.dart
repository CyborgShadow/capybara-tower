import 'dart:typed_data';

/// What the game needs from an audio player. Web uses Web Audio directly,
/// everything else uses SoLoud.
abstract class AudioBackend {
  /// Call from a tap: browsers only allow sound after the player touches the page.
  void prime();
  Future<bool> init();
  Future<Object?> load(String name, Float32List pcm);
  void play(Object src, {double volume = 1});
  Object? loop(Object src, double volume);
  void fade(Object handle, double to, Duration time);
  void suspend(bool paused);
}

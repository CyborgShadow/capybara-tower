// App state: the current tower, menus, settings and saved progress.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'art.dart' show unlockedLooks, looks;
import 'audio/sound.dart';
import 'platform/platform.dart' as plat;
import 'sim.dart';

enum Mode { classic, daily }

enum Sheet { none, start, menu, how, dex, stats, over }

/// A sparkle burst in world coordinates (perfect landings, power-ups).
class Spark {
  final double x, y, born;
  final int seed;
  final bool gold;
  Spark(this.x, this.y, this.born, this.seed, {this.gold = false});
}

class Stats {
  int best = 0, bestScore = 0, games = 0, capys = 0, perfects = 0, bestCombo = 0;
  double bestHeight = 0;
  String dailyDate = '';
  int dailyBest = 0, streak = 0;
  String lastDailyDone = '';
  Map<String, dynamic> toJson() => {
        'best': best,
        'bestScore': bestScore,
        'games': games,
        'capys': capys,
        'perfects': perfects,
        'bestCombo': bestCombo,
        'bestHeight': bestHeight,
        'dailyDate': dailyDate,
        'dailyBest': dailyBest,
        'streak': streak,
        'lastDailyDone': lastDailyDone,
      };
  void read(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    best = i('best');
    bestScore = i('bestScore');
    games = i('games');
    capys = i('capys');
    perfects = i('perfects');
    bestCombo = i('bestCombo');
    bestHeight = (j['bestHeight'] as num?)?.toDouble() ?? 0;
    dailyDate = j['dailyDate'] as String? ?? '';
    dailyBest = i('dailyBest');
    streak = i('streak');
    lastDailyDone = j['lastDailyDone'] as String? ?? '';
  }
}

/// What the last run ended with (for the results card).
class Result {
  final int count, score, combo;
  final double height;
  final bool newBest, newBestScore, dailyWon;
  final List<int> unlocked;
  Result(this.count, this.score, this.combo, this.height,
      {this.newBest = false, this.newBestScore = false, this.dailyWon = false, this.unlocked = const []});
}

class Game extends ChangeNotifier {
  final sound = Sound();
  final stats = Stats();
  late Sim sim;
  Mode mode = Mode.classic;
  Sheet sheet = Sheet.start;
  bool music = true, sfx = true, haptics = true;
  final sparks = <Spark>[];
  Result? result;
  String? banner; // short message over the pond ("Gilbert starts paddling!")
  double bannerAt = -10;
  int pulse = 0; // bumps when the HUD should hop
  int _sparkSeed = 0;
  bool _overShown = false;

  Game() {
    sim = Sim(seed: _seed(Mode.classic), looks: unlockedLooks(0));
  }

  int _seed(Mode m) => m == Mode.daily ? int.parse(dayKey()) : DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF;

  Future<void> load({bool readSave = true}) async {
    if (readSave) {
      try {
        final raw = await plat.loadSave();
        if (raw != null) {
          final j = jsonDecode(raw) as Map<String, dynamic>;
          stats.read((j['stats'] as Map?)?.cast<String, dynamic>() ?? {});
          music = j['music'] as bool? ?? true;
          sfx = j['sfx'] as bool? ?? true;
          haptics = j['haptics'] as bool? ?? true;
        }
      } catch (_) {}
    }
    sound.music = music;
    sound.sfx = sfx;
    sim = Sim(seed: _seed(Mode.classic), looks: unlockedLooks(stats.best));
  }

  void save() {
    plat.writeSave(jsonEncode({'v': 1, 'stats': stats.toJson(), 'music': music, 'sfx': sfx, 'haptics': haptics}));
  }

  /// True once a tower is underway: going back to the title screen then holds it
  /// still so it can be resumed exactly as it was (no hearts or score lost).
  bool get inRun => _inRun && !sim.over;
  bool _inRun = false;

  bool get paused => sheet != Sheet.none && sheet != Sheet.over && (sheet != Sheet.start || inRun);
  bool get playing => sheet == Sheet.none;

  /// Called every frame with the real time since the last one.
  void frame(double dt) {
    if (paused) return;
    sim.advance(dt);
    var changed = false;
    for (final e in sim.takeEvents()) {
      changed = true;
      _react(e);
    }
    sparks.removeWhere((s) => sim.t - s.born > 1.0);
    if (changed) notifyListeners();
  }

  void _buzz(String k) {
    if (haptics) plat.buzz(k);
  }

  void _react(Ev e) {
    switch (e.type) {
      case 'drop':
        sound.play('drop');
        _buzz('tap');
      case 'land':
        sound.play('land', e.kind?.index ?? 1);
        _buzz(e.v > 6 ? 'merge' : 'slide');
        if (math.Random().nextDouble() < .35) sound.play('squeak');
        pulse++;
      case 'perfect':
        sound.play('perfect', e.n - 1);
        if (e.n >= 2) sound.play('squeak');
        _buzz('merge');
        sparks.add(Spark(e.x, e.y, sim.t, _sparkSeed++, gold: e.n >= 3));
        pulse++;
      case 'power':
        sound.play('power');
        _buzz('merge');
      case 'earn':
        sound.play('earn');
        _say('You earned a ${['Calm leaf', 'Mud pack', 'Pillow'][e.n]}!');
      case 'milestone':
        sound.play('milestone');
        _buzz('big');
        _say('${e.n} capybaras tall!');
      case 'fail':
        sound.play('fail');
        _buzz('stuck');
        _say('Bath time!');
      case 'splash':
        sound.play('splash');
      case 'slip':
        _buzz('stuck');
        sound.play('fail');
        _say(e.n == 1 ? 'Splash! Last heart, careful!' : 'Splash! ${e.n} hearts left');
      case 'heart':
        sound.play('earn');
        _say('A heart came back!');
      case 'over':
        _finish();
    }
    if (e.type == 'land' || e.type == 'perfect') {
      if (sim.count == paddleAt && sim.maxCount == paddleAt) _say('Gilbert starts paddling!');
      if (sim.count == fasterAt && sim.maxCount == fasterAt) _say('Gilbert paddles faster!');
      if (sim.count == wiggleAt && sim.maxCount == wiggleAt) _say('Gilbert is getting wiggly!');
    }
  }

  void _say(String s) {
    banner = s;
    bannerAt = sim.t;
  }

  void _finish() {
    if (_overShown) return;
    _overShown = true;
    final n = sim.maxCount;
    final st = stats;
    final before = unlockedLooks(st.best);
    final newBest = mode == Mode.classic && n > st.best;
    final newBestScore = mode == Mode.classic && sim.score > st.bestScore;
    st.games++;
    st.capys += n;
    st.perfects += sim.perfects;
    st.bestCombo = math.max(st.bestCombo, sim.bestCombo);
    if (mode == Mode.classic) {
      st.best = math.max(st.best, n);
      st.bestScore = math.max(st.bestScore, sim.score);
      st.bestHeight = math.max(st.bestHeight, sim.maxHeight);
    }
    var dailyWon = false;
    if (mode == Mode.daily) {
      final today = dayKey();
      if (st.dailyDate != today) {
        st.dailyDate = today;
        st.dailyBest = 0;
      }
      st.dailyBest = math.max(st.dailyBest, n);
      if (n >= dailyGoal && st.lastDailyDone != today) {
        final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
        st.streak = st.lastDailyDone == yesterday ? st.streak + 1 : 1;
        st.lastDailyDone = today;
        dailyWon = true;
      }
      // Daily towers count toward unlocks too.
      st.best = math.max(st.best, n);
    }
    final after = unlockedLooks(st.best);
    result = Result(n, sim.score, sim.bestCombo, sim.maxHeight,
        newBest: newBest, newBestScore: newBestScore, dailyWon: dailyWon, unlocked: [for (final l in after) if (!before.contains(l)) l]);
    save();
    sheet = Sheet.over;
    notifyListeners();
  }

  // ---------------------------------------------------------------- input

  void tapPond() {
    sound.start();
    if (sheet == Sheet.start) {
      play();
      return;
    }
    if (sheet != Sheet.none) return;
    sim.drop();
    notifyListeners();
  }

  void usePower(Power p) {
    sound.start();
    if (sheet != Sheet.none) return;
    if (sim.arm(p)) {
      sparks.add(Spark(sim.heldPos.x, sim.heldPos.y, sim.t, _sparkSeed++, gold: true));
    } else {
      sound.play('click');
    }
    notifyListeners();
  }

  void play() {
    sound.start();
    sound.setMusic(music);
    if (sim.over) {
      newGame(mode);
      return;
    }
    _inRun = true;
    sheet = Sheet.none;
    notifyListeners();
  }

  void newGame(Mode m) {
    sound.start();
    sound.setMusic(music);
    mode = m;
    sim = Sim(seed: _seed(m), daily: m == Mode.daily, looks: unlockedLooks(stats.best));
    sparks.clear();
    banner = null;
    result = null;
    _overShown = false;
    _inRun = true;
    sheet = Sheet.none;
    if (m == Mode.daily) _say('Daily tower: stack $dailyGoal!');
    notifyListeners();
  }

  void open(Sheet s) {
    sound.start();
    sound.play('click');
    sheet = s;
    notifyListeners();
  }

  /// Back to the title screen. The current tower waits there, paused.
  void home() {
    sound.start();
    sound.play('click');
    sheet = Sheet.start;
    notifyListeners();
  }

  void close() {
    sound.play('click');
    sheet = sim.over ? Sheet.over : Sheet.none;
    notifyListeners();
  }

  void setMusic(bool on) {
    music = on;
    sound.start();
    sound.setMusic(on);
    save();
    notifyListeners();
  }

  void setSfx(bool on) {
    sfx = on;
    sound.sfx = on;
    save();
    notifyListeners();
  }

  void setHaptics(bool on) {
    haptics = on;
    if (on) plat.buzz('merge');
    save();
    notifyListeners();
  }

  bool get dailyDoneToday => stats.lastDailyDone == dayKey();
  int get dailyBestToday => stats.dailyDate == dayKey() ? stats.dailyBest : 0;
  int get nextUnlock {
    for (final l in looks) {
      if (l.need > stats.best) return l.need;
    }
    return 0;
  }
}

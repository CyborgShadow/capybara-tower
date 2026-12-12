// The play screen: the pond, the HUD on top, power-ups at the bottom, and menus.
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../art.dart';
import '../game.dart';
import '../sim.dart';
import 'pond.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets.dart';

class Home extends StatefulWidget {
  final Game game;
  const Home(this.game, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  Game get g => widget.game;
  late final Ticker _ticker;
  final frame = ValueNotifier<int>(0);
  final cam = Cam();
  Duration _last = Duration.zero;
  double clock = 0;
  Size _size = Size.zero;
  double _topPad = 80;
  bool _camReady = false;
  late final AppLifecycleListener _life;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _life = AppLifecycleListener(
      onHide: () => g.sound.suspend(true),
      onShow: () => g.sound.suspend(false),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _life.dispose();
    frame.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onTick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .1);
    _last = now;
    clock += dt;
    g.frame(dt);
    _moveCamera(dt);
    frame.value++;
  }

  void _moveCamera(double dt) {
    if (_size.isEmpty) return;
    final sim = g.sim;
    final bath = sim.phase == Phase.toppling || sim.phase == Phase.over;
    // Zoom out a little for bath time so every floating capybara is in view.
    final want = bath ? math.min(pondScale(_size), _size.width / 13) : pondScale(_size);
    cam.scale = !_camReady ? want : cam.scale + (want - cam.scale) * math.min(1, dt * 1.5);
    final s = cam.scale;
    final viewH = _size.height / s;
    final top = sim.anchorY + (_topPad + 24) / s + .3;
    var target = math.max(-2.2, top - viewH);
    var rate = 3.0;
    if (bath) {
      target = -2.2;
      rate = 1.3;
    }
    if (!_camReady) {
      cam.bottom = target;
      _camReady = true;
    } else {
      cam.bottom += (target - cam.bottom) * math.min(1, dt * rate);
    }
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      g.sheet == Sheet.none ? g.open(Sheet.menu) : (g.sheet == Sheet.start || g.sheet == Sheet.over ? null : g.close());
      return KeyEventResult.handled;
    }
    if (g.sheet != Sheet.none) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.arrowDown) {
      g.tapPond();
      return KeyEventResult.handled;
    }
    final i = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3].indexOf(k);
    if (i >= 0) {
      g.usePower(Power.values[i]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dark = mq.platformBrightness == Brightness.dark;
    _topPad = mq.padding.top + 64;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _key,
      child: LayoutBuilder(builder: (context, box) {
        _size = box.biggest;
        return Stack(children: [
          Positioned.fill(
            child: Semantics(
              label: 'Pond. Tap to drop the capybara.',
              button: true,
              onTap: g.tapPond,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => g.tapPond(),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _LivePainter(g, cam, dark, () => clock, () => _topPad, frame),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: ListenableBuilder(listenable: g, builder: (context, _) => _overlay(context))),
        ]);
      }),
    );
  }

  Widget _overlay(BuildContext context) {
    return Stack(children: [
      if (g.sheet != Sheet.start) SafeArea(child: Align(alignment: Alignment.topCenter, child: _hud(context))),
      if (g.sheet == Sheet.none) SafeArea(child: _bottom(context)),
      if (g.sheet == Sheet.none) _bannerLayer(context),
      if (g.sheet != Sheet.none) _sheetLayer(context),
    ]);
  }

  Widget _hud(BuildContext context) {
    final p = Pal.of(context);
    final sim = g.sim;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            BackPill('Menu', label: 'Back to menu', onTap: g.home),
            const SizedBox(height: 6),
            IcoBtn('menu', label: 'Options', onTap: () => g.open(Sheet.menu)),
          ]),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              // Narrow phones with big text: shrink the score card a little rather than overflow.
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: Bouncy(
                pulse: g.pulse,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 4, 16, 6),
                  decoration: BoxDecoration(
                    color: p.surf,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 3))],
                  ),
                  child: Semantics(
                    liveRegion: true,
                    label: '${sim.count} capybaras tall. Score ${sim.score}.',
                    excludeSemantics: true,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      CapyArt(Kind.classic, size: 34),
                      const SizedBox(width: 8),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text('${sim.count}', style: fredoka(26, p.ink, height: 1)),
                        Text('Score ${sim.score}', style: nunito(12.5, p.soft, weight: 800, height: 1.2)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Pill(child: Text(g.mode == Mode.daily ? 'Goal $dailyGoal' : 'Best ${g.stats.best}')),
            const SizedBox(height: 6),
            Semantics(
              label: '${sim.hearts} of $startHearts hearts',
              excludeSemantics: true,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < startHearts; i++)
                  LineIcon('heart', color: i < sim.hearts ? const Color(0xFFFF4F7B) : p.ink.withValues(alpha: .22), size: 22),
              ]),
            ),
            if (sim.combo >= 2) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(99)),
                child: Text('Combo ×${sim.combo}', style: nunito(14, const Color(0xFFFFFFFF), weight: 800, height: 1.3)),
              ),
            ],
          ]),
        ]),
      ),
    );
  }

  Widget _bottom(BuildContext context) {
    final sim = g.sim;
    final p = Pal.of(context);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final size = MediaQuery.sizeOf(context);
    final side = size.width > size.height && size.height < 500; // short landscape: stack on the right
    final buttons = [
      for (final pw in Power.values) ...[
        if (pw.index > 0) SizedBox(width: side ? 0 : 10, height: side ? 8 : 0),
        PowerBtn(pw,
            count: sim.powers[pw] ?? 0, armed: sim.armed == pw, busy: sim.armed != null || !sim.canDrop, onTap: () => g.usePower(pw)),
      ]
    ];
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Align(
        alignment: side ? Alignment.bottomRight : Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (sim.phase == Phase.ready)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Bob(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(99)),
                    child: Text('Tap anywhere to let go', style: nunito(16, p.bg, weight: 800)),
                  ),
                ),
              ),
            side
                ? IntrinsicWidth(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons))
                : Row(mainAxisSize: MainAxisSize.min, children: buttons),
          ]),
        ),
      ),
    );
  }

  Widget _bannerLayer(BuildContext context) {
    final p = Pal.of(context);
    return IgnorePointer(
      child: ValueListenableBuilder<int>(
        valueListenable: frame,
        builder: (context, _, _) {
          final b = g.banner;
          final age = g.sim.t - g.bannerAt;
          if (b == null || age > 2.4 || age < 0) return const SizedBox();
          final a = age < .2 ? age / .2 : age > 1.9 ? (2.4 - age) / .5 : 1.0;
          final pop = age < .2 ? .85 + age / .2 * .15 : 1.0;
          return Align(
            alignment: const Alignment(0, -.45),
            child: Opacity(
              opacity: a.clamp(0, 1),
              child: Transform.scale(
                scale: pop,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surf,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.line, width: 3),
                  ),
                  child: Text(b,
                      textAlign: TextAlign.center,
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                      style: fredoka(20, p.ink)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheetLayer(BuildContext context) {
    final s = g.sheet;
    final dismissable = s != Sheet.start && s != Sheet.over;
    final Widget card = switch (s) {
      Sheet.start => startSheet(context, g),
      Sheet.menu => menuSheet(context, g),
      Sheet.how => howSheet(context, g),
      Sheet.dex => dexSheet(context, g),
      Sheet.stats => statsSheet(context, g),
      Sheet.over => overSheet(context, g),
      Sheet.none => const SizedBox(),
    };
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: dismissable ? g.close : null,
          child: ColoredBox(color: s == Sheet.start ? const Color(0x22000000) : const Color(0x66101830)),
        ),
      ),
      SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final centered = Center(child: Padding(padding: const EdgeInsets.all(14), child: card));
          if (s != Sheet.start || !allGamesLink) return centered;
          final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
          final pill = Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaler),
              child: BackPill('All games', label: 'Back to all games on cyborgshadow.com', onTap: openAllGames),
            ),
          );
          // Wide screens: the pill fits beside the card. Narrow ones: it sits above it.
          if ((box.maxWidth - 480) / 2 >= 64 + scaler.scale(76)) {
            return Stack(children: [centered, Align(alignment: Alignment.topLeft, child: pill)]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [pill, Expanded(child: centered)]);
        }),
      ),
    ]);
  }
}

class _LivePainter extends PondPainter {
  final double Function() clockFn;
  final double Function() padFn;
  _LivePainter(Game g, Cam cam, bool dark, this.clockFn, this.padFn, Listenable repaint)
      : super(g, cam, dark, 0, 0, repaint);
  @override
  double get time => clockFn();
  @override
  double get topPad => padFn();
}

/// A power-up button: icon, count badge, label.
class PowerBtn extends StatelessWidget {
  final Power power;
  final int count;
  final bool armed, busy;
  final VoidCallback onTap;
  const PowerBtn(this.power, {super.key, required this.count, required this.armed, required this.busy, required this.onTap});

  static const names = ['Calm', 'Mud', 'Pillow'];
  static const hints = ['Slows the swing', 'Sticks where it lands', 'A big flat sleepy capy'];

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final off = count == 0 && !armed || busy && !armed;
    return Opacity(
      opacity: off ? .55 : 1,
      child: Press(
        onTap: onTap,
        color: armed ? accent : p.surf,
        shadow: p.line,
        radius: 16,
        selected: armed,
        label: '${names[power.index]}: ${hints[power.index]}. $count left.',
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          LineIcon(['calm', 'mud', 'pillow'][power.index], color: p.ink, size: 28),
          const SizedBox(width: 6),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(names[power.index], style: fredoka(15, armed ? const Color(0xFFFFFFFF) : p.ink, height: 1.1)),
            Text(armed ? 'On!' : '×$count', style: nunito(12.5, armed ? const Color(0xFFFFE9DC) : p.soft, weight: 800, height: 1.2)),
          ]),
        ]),
      ),
    );
  }
}

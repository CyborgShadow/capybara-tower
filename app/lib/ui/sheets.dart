// Pop-up cards: title, menu, how to play, Capydex, stats and results.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../art.dart';
import '../game.dart';
import '../sim.dart';
import 'theme.dart';
import 'widgets.dart';

const siteUrl = 'https://cyborgshadow.com/';

/// Shows the "All games" pill on the title screen. Web only: store builds have no
/// website link. Tests switch it on to check the layout.
bool allGamesLink = kIsWeb;

/// Back to the studio site, in the same tab.
void openAllGames() => launchUrl(Uri.parse(siteUrl), webOnlyWindowName: '_self');

void openLink(String page) => launchUrl(Uri.parse('$siteUrl$page'), mode: LaunchMode.externalApplication);

/// Card that holds a pop-up's content; scrolls when the text is large.
class SheetCard extends StatelessWidget {
  final List<Widget> children;
  final bool center;
  final VoidCallback? onClose;
  const SheetCard({super.key, required this.children, this.center = false, this.onClose});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final small = MediaQuery.sizeOf(context).width <= 600;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.panel,
          border: Border.all(color: p.line, width: 4),
          borderRadius: BorderRadius.circular(small ? 18 : 22),
          boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(small ? 14 : 18),
          child: Stack(children: [
            SingleChildScrollView(
              padding: EdgeInsets.all(small ? 16 : 20),
              child: Column(
                crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var k = 0; k < children.length; k++) ...[
                    if (k > 0) const SizedBox(height: 14),
                    children[k],
                  ]
                ],
              ),
            ),
            if (onClose != null)
              Positioned(top: 8, right: 8, child: IcoBtn('close', label: 'Close', size: 40, onTap: onClose!)),
          ]),
        ),
      ),
    );
  }
}

Widget h2(BuildContext c, String t, {TextAlign align = TextAlign.start}) {
  final small = MediaQuery.sizeOf(c).width <= 600;
  return Padding(
    padding: EdgeInsets.only(right: align == TextAlign.start ? 44 : 0),
    child: Semantics(header: true, child: Text(t, textAlign: align, style: fredoka(small ? 24 : 28, Pal.of(c).ink))),
  );
}

Widget body(BuildContext c, String t, {TextAlign align = TextAlign.start}) =>
    Text(t, textAlign: align, style: nunito(16, Pal.of(c).soft, weight: 700));

/// Big menu choice with a capybara on the left.
class BigBtn extends StatelessWidget {
  final Kind kind;
  final int look;
  final String title, sub;
  final bool hot;
  final VoidCallback onTap;
  const BigBtn(
      {super.key, required this.kind, this.look = 0, required this.title, required this.sub, this.hot = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: hot ? accent : p.surf,
      shadow: p.line,
      radius: 16,
      minHeight: 64,
      label: title,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(children: [
        SizedBox(width: 52, child: Center(child: CapyArt(kind, size: 48, look: look))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: fredoka(19, hot ? const Color(0xFFFFFFFF) : p.ink)),
            Text(sub, style: nunito(14, hot ? const Color(0xFFFFEADF) : p.soft, weight: 700, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

String _dailySub(Game g) {
  if (g.dailyDoneToday) return 'Done today! Streak: ${g.stats.streak}. Try for a taller one.';
  final b = g.dailyBestToday;
  return b > 0 ? 'Stack $dailyGoal with today\'s capybaras. Best today: $b.' : 'Stack $dailyGoal. Same capybaras for everyone today.';
}

Widget startSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  final small = MediaQuery.sizeOf(context).width <= 600;
  return SheetCard(center: true, children: [
    SizedBox(
      height: small ? 120 : 150,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        Positioned(bottom: 0, child: GatorArt(width: small ? 240 : 300)),
        Positioned(
          bottom: small ? 26 : 34,
          child: Bob(
            lift: 4,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CapyArt(Kind.baby, size: small ? 42 : 52, look: 1),
              CapyArt(Kind.classic, size: small ? 64 : 80, look: 2, left: true),
            ]),
          ),
        ),
      ]),
    ),
    Semantics(
      header: true,
      child: Text('Capybara Tower', textAlign: TextAlign.center, style: fredoka(small ? 36 : 44, p.ink, height: 1)),
    ),
    body(context, 'Swing, drop and stack capybaras on Gilbert the alligator. Keep it balanced or everyone takes a bath!',
        align: TextAlign.center),
    SizedBox(width: double.infinity, child: Btn(g.inRun ? 'Resume' : 'Play', hot: true, fontSize: 22, minHeight: 56, onTap: g.play)),
    SizedBox(
        width: double.infinity,
        child: Btn(g.dailyDoneToday ? 'Daily tower (done!)' : 'Daily tower', onTap: () => g.newGame(Mode.daily))),
    Text('No ads. No tracking. Just capybaras.', textAlign: TextAlign.center, style: nunito(14, p.soft, weight: 700)),
  ]);
}

Widget menuSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  return SheetCard(onClose: g.close, children: [
    h2(context, 'Menu'),
    BigBtn(
        kind: Kind.classic,
        look: 1,
        title: 'New tower',
        sub: 'Start fresh. Best: ${g.stats.best} capybaras.',
        hot: true,
        onTap: () => g.newGame(Mode.classic)),
    BigBtn(kind: Kind.lookout, look: 7, title: 'Daily tower', sub: _dailySub(g), onTap: () => g.newGame(Mode.daily)),
    Row(children: [
      Expanded(child: Btn('How to play', fontSize: 16, onTap: () => g.open(Sheet.how))),
      const SizedBox(width: 10),
      Expanded(child: Btn('Capydex', fontSize: 16, onTap: () => g.open(Sheet.dex))),
    ]),
    Btn('Stats', fontSize: 16, onTap: () => g.open(Sheet.stats)),
    Toggle('Music', 'A lazy hot-spring tune', value: g.music, onChanged: g.setMusic),
    Toggle('Sounds', 'Plops, chirps and splashes', value: g.sfx, onChanged: g.setSfx),
    Toggle('Vibration', 'A little buzz on landings', value: g.haptics, onChanged: g.setHaptics),
    Wrap(alignment: WrapAlignment.center, spacing: 18, children: [
      _link(context, 'Privacy', () => openLink('privacy.html')),
      _link(context, 'Terms', () => openLink('terms.html')),
    ]),
    Text('No ads. No tracking. Your progress stays on this device.',
        textAlign: TextAlign.center, style: nunito(13, p.soft, weight: 700)),
  ]);
}

Widget _link(BuildContext c, String t, VoidCallback onTap) => Semantics(
      link: true,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(t,
                style: nunito(15, Pal.of(c).ink, weight: 800)
                    .copyWith(decoration: TextDecoration.underline, decorationColor: Pal.of(c).ink)),
          ),
        ),
      ),
    );

Widget howSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  Widget row(Widget icon, String title, String text) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 56, child: Center(child: icon)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: fredoka(18, p.ink)),
            Text(text, style: nunito(15, p.soft, weight: 700, height: 1.35)),
          ]),
        ),
      ]);
  return SheetCard(onClose: g.close, children: [
    h2(context, 'How to play'),
    row(CapyArt(Kind.classic, size: 50), 'Tap to drop',
        'A capybara swings on a vine. Tap anywhere (or press Space) to let go. It keeps the swing as it falls, so time it well.'),
    row(CapyArt(Kind.baby, size: 44, look: 1), 'Stack them up',
        'Land on Gilbert\'s back or on the tower. You have 3 hearts: a capybara that falls in the pond costs one, and every 5 capybaras stacked wins one back. When the hearts run out, the whole tower tips over for a bath.'),
    row(CapyArt(Kind.chonk, size: 50, face: Face.surprised), 'Perfect landings',
        'Land right on the middle of the one below for bonus points. Three perfects in a row earn a power-up.'),
    row(const LineIcon('calm', color: Color(0xFF000000), size: 36), 'Calm leaf', 'Slows the vine way down for one capybara.'),
    row(const LineIcon('mud', color: Color(0xFF000000), size: 36), 'Mud pack', 'The next capybara sticks where it lands.'),
    row(const LineIcon('pillow', color: Color(0xFF000000), size: 36), 'Pillow',
        'Swaps in a big, flat, sleepy capybara. Great for steadying things.'),
    row(CapyArt(Kind.lookout, size: 34, look: 6), 'Watch out',
        'Gilbert starts paddling at $paddleAt capybaras, faster at $fasterAt, and gets wiggly at $wiggleAt. Every 10 capybaras earns a power-up.'),
    body(context, 'Taller towers unlock new looks in the Capydex. The Daily tower gives everyone the same capybaras.'),
  ]);
}

Widget dexSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  final best = g.stats.best;
  return SheetCard(onClose: g.close, children: [
    h2(context, 'Capydex'),
    body(context, 'Build taller towers to unlock new looks. New capybaras wear the looks you have unlocked.'),
    Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
      for (var i = 0; i < looks.length; i++)
        Semantics(
          label: best >= looks[i].need ? '${looks[i].name}: ${looks[i].blurb}' : 'Locked. Stack ${looks[i].need} capybaras.',
          excludeSemantics: true,
          child: Container(
            width: 128,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              CapyArt(Kind.classic, size: 72, look: i, silhouette: best < looks[i].need),
              const SizedBox(height: 4),
              Text(best >= looks[i].need ? looks[i].name : 'Stack ${looks[i].need}',
                  textAlign: TextAlign.center, style: fredoka(15, p.ink)),
            ]),
          ),
        ),
    ]),
  ]);
}

Widget statsSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  final s = g.stats;
  Widget stat(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: nunito(16, p.soft, weight: 700))),
          Text(v, style: fredoka(18, p.ink)),
        ]),
      );
  return SheetCard(onClose: g.close, children: [
    h2(context, 'Stats'),
    Column(children: [
      stat('Tallest tower', '${s.best} capybaras'),
      stat('Highest climb', '${s.bestHeight.toStringAsFixed(1)} m'),
      stat('Best score', '${s.bestScore}'),
      stat('Best combo', '×${s.bestCombo}'),
      stat('Perfect landings', '${s.perfects}'),
      stat('Capybaras stacked', '${s.capys}'),
      stat('Towers built', '${s.games}'),
      stat('Daily streak', '${s.streak}'),
    ]),
  ]);
}

Widget overSheet(BuildContext context, Game g) {
  final p = Pal.of(context);
  final r = g.result;
  if (r == null) return const SizedBox();
  final daily = g.mode == Mode.daily;
  final title = r.dailyWon
      ? 'Daily tower done!'
      : r.newBest
          ? 'New best tower!'
          : r.count == 0
              ? 'Splash!'
              : 'Bath time!';
  return SheetCard(center: true, children: [
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Bob(phase: .3, child: CapyArt(Kind.baby, size: 54, face: Face.blissful, look: 3)),
      Bob(child: CapyArt(Kind.classic, size: 78, face: Face.blissful, look: 1, left: true)),
    ]),
    Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: fredoka(32, p.ink, height: 1.05))),
    Text('${r.count} ${r.count == 1 ? 'capybara' : 'capybaras'} tall', textAlign: TextAlign.center, style: fredoka(22, accent)),
    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      Pill(child: Text('Score ${r.score}')),
      Pill(child: Text('${r.height.toStringAsFixed(1)} m')),
      if (r.combo >= 2) Pill(child: Text('Combo ×${r.combo}')),
      if (!daily) Pill(dark: true, child: Text('Best ${g.stats.best}')),
      if (daily) Pill(dark: true, child: Text(g.dailyDoneToday ? 'Streak ${g.stats.streak}' : 'Goal $dailyGoal')),
    ]),
    for (final u in r.unlocked)
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          CapyArt(Kind.classic, size: 56, look: u),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('New look: ${looks[u].name}', style: fredoka(17, p.ink)),
              Text(looks[u].blurb, style: nunito(14, p.soft, weight: 700, height: 1.3)),
            ]),
          ),
        ]),
      ),
    if (r.unlocked.isEmpty && g.nextUnlock > 0)
      body(context, 'Stack ${g.nextUnlock} to unlock the next look.', align: TextAlign.center),
    SizedBox(
        width: double.infinity,
        child: Btn(daily ? 'Try the daily again' : 'Build again', hot: true, fontSize: 20, minHeight: 54, onTap: () => g.newGame(g.mode))),
    Row(children: [
      Expanded(child: Btn('Menu', fontSize: 16, onTap: () => g.open(Sheet.menu))),
      const SizedBox(width: 10),
      Expanded(
          child: daily
              ? Btn('New tower', fontSize: 16, onTap: () => g.newGame(Mode.classic))
              : Btn('Daily', fontSize: 16, onTap: () => g.newGame(Mode.daily))),
    ]),
  ]);
}

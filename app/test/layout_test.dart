// Walks every screen on phones (including very large system text), tablets and
// desktops, light and dark, and fails on any overflow or layout error. With
// SHOTS=1 and --update-goldens it also writes screenshots to test/goldens/.
import 'dart:io';

import 'package:capybara_tower/art.dart';
import 'package:capybara_tower/audio/sound.dart';
import 'package:capybara_tower/game.dart';
import 'package:capybara_tower/main.dart';
import 'package:capybara_tower/sim.dart';
import 'package:capybara_tower/ui/sheets.dart' show allGamesLink;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:shared_preferences/shared_preferences.dart';

const devices = <String, (Size, double, EdgeInsets)>{
  'small320': (Size(320, 568), 1.0, EdgeInsets.only(top: 20)),
  'phone360': (Size(360, 760), 1.0, EdgeInsets.only(top: 24, bottom: 16)),
  'phone360-bigtext': (Size(360, 760), 1.3, EdgeInsets.only(top: 24, bottom: 16)),
  'phone412-hugetext': (Size(412, 915), 1.6, EdgeInsets.only(top: 28, bottom: 16)),
  'phone412-maxtext': (Size(412, 915), 2.0, EdgeInsets.only(top: 28, bottom: 16)),
  'iphone390': (Size(390, 844), 1.0, EdgeInsets.only(top: 47, bottom: 34)),
  'phone-landscape': (Size(844, 390), 1.0, EdgeInsets.only(left: 47, right: 47, bottom: 21)),
  'tablet768': (Size(768, 1024), 1.0, EdgeInsets.only(top: 24)),
  'tablet1024': (Size(1024, 768), 1.0, EdgeInsets.only(top: 24)),
  'laptop1366': (Size(1366, 768), 1.0, EdgeInsets.zero),
  'desktop1920': (Size(1920, 1080), 1.0, EdgeInsets.zero),
};

Future<void> loadFonts() async {
  for (final f in ['Fredoka', 'Nunito']) {
    final l = FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    await l.load();
  }
}

void ticks(Sim s, double secs) {
  for (var k = 0; k < secs * 60; k++) {
    s.tick();
  }
}

void main() {
  final shots = Platform.environment['SHOTS'] == '1';
  Sound.off = true;
  allGamesLink = true; // web-only pill; forced on so every layout covers it
  setUpAll(loadFonts);

  for (final e in devices.entries) {
    for (final dark in [false, true]) {
      testWidgets('${e.key}${dark ? ' dark' : ''}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final (size, scale, pad) = e.value;
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        tester.view.padding = FakeViewPadding(top: pad.top * 2, bottom: pad.bottom * 2, left: pad.left * 2, right: pad.right * 2);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });

        late Game g;
        await tester.runAsync(() async {
          g = Game();
          await g.load(readSave: false);
        });
        await tester.pumpWidget(CapyApp(g));
        await tester.pump(const Duration(milliseconds: 400));

        Future<void> shot(String name) async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: '${e.key} $name');
          if (shots && (!dark || e.key == 'iphone390' || e.key == 'phone412-hugetext')) {
            await expectLater(find.byType(CapyApp), matchesGoldenFile('goldens/${e.key}${dark ? '-dark' : ''}-$name.png'));
          }
        }

        await shot('1-start');
        expect(find.bySemanticsLabel('Back to all games on cyborgshadow.com'), findsOneWidget);
        expect(find.bySemanticsLabel('Back to menu'), findsNothing);
        g.play();
        await shot('2-ready');
        expect(find.bySemanticsLabel('Back to menu'), findsOneWidget);
        expect(find.bySemanticsLabel('Back to all games on cyborgshadow.com'), findsNothing);
        // Build a tower: everyone unlocked so the looks show up.
        g.stats.best = 40;
        g.newGame(Mode.classic);
        g.sim = Sim(seed: 7, looks: unlockedLooks(40));
        final s = g.sim
          ..ampScale = 0
          ..gatorMoves = false;
        for (var k = 0; k < 9; k++) {
          for (var j = 0; j < 400 && s.held == null; j++) {
            s.tick();
          }
          if (k == 4) s.arm(Power.mud);
          if (k == 7) s.arm(Power.pillow);
          s.drop();
          ticks(s, k == 8 ? .4 : 1.2);
        }
        s.ampScale = 1;
        ticks(s, .5);
        g.sparks.clear();
        for (var k = 0; k < 30; k++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        await shot('3-tower');
        // Menu goes back to the title screen; the tower waits there untouched.
        final before = (s.t, s.count, s.score, s.hearts, s.capys.length);
        await tester.tap(find.bySemanticsLabel('Back to menu'));
        expect(g.sheet, Sheet.start);
        for (var k = 0; k < 20; k++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect((s.t, s.count, s.score, s.hearts, s.capys.length), before);
        expect(find.text('Resume'), findsOneWidget);
        await shot('3-home-paused');
        await tester.ensureVisible(find.text('Resume'));
        await tester.pump();
        await tester.tap(find.text('Resume'));
        expect(g.sheet, Sheet.none);
        expect(g.sim, same(s));
        await shot('3-resumed');
        for (final sh in [Sheet.menu, Sheet.how, Sheet.dex, Sheet.stats]) {
          g.open(sh);
          await shot('4-${sh.name}');
        }
        g.close();
        // Knock one off: the tower tumbles into the pond.
        for (var j = 0; j < 400 && s.held == null; j++) {
          s.tick();
        }
        s.hearts = 1;
        s.drop();
        s.capys.last.body!.setTransform(Vector2(6.5, s.towerTop + 1), 0);
        for (var k = 0; k < 200 && s.phase != Phase.toppling; k++) {
          s.tick();
        }
        ticks(s, .7);
        g.frame(0);
        await tester.pump(const Duration(milliseconds: 16));
        await shot('5-toppling');
        for (var k = 0; k < 40 && g.sheet != Sheet.over; k++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(g.sheet, Sheet.over);
        await shot('6-over');
        g.newGame(Mode.daily);
        await shot('7-daily');
        expect(unlockedLooks(g.stats.best).length, looks.length);
        g.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }
}

// SHOTS=1 flutter test --update-goldens test/art_sheet_test.dart writes a sheet of
// every capybara, look and face for a visual check.
import 'dart:io';

import 'package:capybara_tower/art.dart';
import 'package:capybara_tower/sim.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('art sheet', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF9BE3FF),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in Kind.values) CapyArt(k, size: 200),
          for (final f in Face.values) CapyArt(Kind.classic, size: 160, face: f),
          for (var i = 0; i < looks.length; i++) CapyArt(Kind.classic, size: 140, look: i, left: i.isOdd),
          const GatorArt(width: 600),
        ]),
      ),
    ));
    expect(tester.takeException(), isNull);
    if (Platform.environment['SHOTS'] == '1') {
      await expectLater(find.byType(Wrap), matchesGoldenFile('goldens/art-sheet.png'));
    }
  });
}

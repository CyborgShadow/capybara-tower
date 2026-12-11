# Capybara Tower

A cozy, ad-free stacking game. A capybara swings from a vine; tap to let go and
drop it onto Gilbert the alligator's back. Stack them as high as you can. If anyone
slips into the pond, the whole tower tips over and everybody takes a bath.

**Play:** https://cyborgshadow.github.io/capybara-tower/

- Real physics: capybaras keep the vine's swing as they fall, wobble, lean and topple.
- **Perfect landings** right on the middle score combo bonuses. Three in a row earn a power-up.
- Power-ups: **Calm leaf** slows the swing, **Mud pack** makes the next capybara stick,
  **Pillow** swaps in a big flat sleepy capybara.
- Gilbert starts paddling at 6 capybaras, faster at 14, and gets wiggly at 18.
- Five kinds of capybara (Baby, Classic, Chonk, Sleepy, Lookout) and ten looks to unlock
  in the **Capydex** (yuzu, hibiscus, spa towel, duckling, crown and more).
- A **Daily tower** where everyone gets the same capybaras, with a streak for stacking 15.
- No ads, no tracking, no accounts. Progress stays on your device.
  [Privacy](https://cyborgshadow.com/privacy.html) · [Terms](https://cyborgshadow.com/terms.html)

Built with Flutter (`app/`) so the same game ships to the web, Android, iOS, and Steam.
Physics by forge2d (a pure Dart Box2D port). All art is drawn in code and all sound is
synthesized, so there are no image or audio files besides the app icon.

## Working on it

```
cd app
flutter test                               # physics, 22 screen layouts, sounds
flutter test --platform chrome test/sim_test.dart
SHOTS=1 flutter test --update-goldens test/layout_test.dart   # screenshots in test/goldens/
ICON=1 flutter test --update-goldens test/icon_test.dart      # redraw the app icon
dart run flutter_launcher_icons                               # platform icons from it
```

Made by CyborgShadow.

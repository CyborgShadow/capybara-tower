import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'game.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final game = Game();
  await game.load();
  runApp(CapyApp(game));
}

class CapyApp extends StatelessWidget {
  final Game game;
  const CapyApp(this.game, {super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Capybara Tower',
      color: const Color(0xFF7FD3FF),
      debugShowCheckedModeBanner: false,
      textStyle: nunito(16, plum),
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (c, _, _) => builder(c)),
      home: Builder(builder: (context) {
        final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            statusBarColor: const Color(0x00000000),
            systemNavigationBarColor: dark ? Pal.dark.bg : Pal.light.bg,
          ),
          child: DefaultTextStyle(
            style: nunito(16, Pal.of(context).ink),
            child: Home(game),
          ),
        );
      }),
    );
  }
}

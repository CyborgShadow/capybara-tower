{{flutter_js}}
{{flutter_build_config}}

// Capybara Tower's own loader settings (this file replaces Flutter's generated default).
// - No serviceWorkerSettings: Flutter's built-in service worker stays unregistered.
//   Our sw.js is the only one; two workers on one scope took turns and reloaded the page.
// - fontFallbackBaseUrl: Flutter's default downloads missing-glyph fonts from
//   fonts.gstatic.com. Point it at this site instead so the game never contacts Google;
//   a glyph we don't ship just draws as a box. The CSP in index.html enforces this too.
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'assets/fonts/fallback/',
  },
});

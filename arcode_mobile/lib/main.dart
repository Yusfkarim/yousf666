import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppStore store = AppStore();
  await store.load();
  runApp(ArcodeApp(store: store));
}

class ArcodeApp extends StatelessWidget {
  const ArcodeApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, Widget? child) {
        final bool rtl = store.locale == 'ku';
        return MaterialApp(
          title: 'Arcode',
          debugShowCheckedModeBanner: false,
          theme: buildArcodeTheme(store.themeId),
          locale: Locale(store.locale),
          supportedLocales: const <Locale>[Locale('ku'), Locale('en')],
          builder: (BuildContext context, Widget? inner) {
            return Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: inner ?? const SizedBox.shrink(),
            );
          },
          home: HomeScreen(store: store),
        );
      },
    );
  }
}

/// The small square wordmark used in app bars and the onboarding hero.
class ArcodeMark extends StatelessWidget {
  const ArcodeMark({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            palette.accent,
            palette.accent.withOpacity(0.55),
          ],
        ),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Text(
        'A',
        style: TextStyle(
          color: palette.isDark ? Colors.black : Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.52,
          height: 1,
        ),
      ),
    );
  }
}

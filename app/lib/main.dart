import 'package:flutter/material.dart';

import 'data/repository.dart';
import 'screens/contact.dart';
import 'screens/home.dart';
import 'screens/info_tabs.dart';
import 'screens/news.dart';
import 'screens/products.dart';

void main() => runApp(const SspApp());

/// Brand red (#F32635 from sspworld.com) on neutral blue-black surfaces. Every colour is set
/// explicitly: a seeded scheme tints the surfaces and containers brown/pink.
final _theme = () {
  const red = Color(0xFFF32635);
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: red,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD10F27),
    onPrimaryContainer: Colors.white,
    secondary: Color(0xFF2F8CFF),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFF1B5FD1),
    onSecondaryContainer: Colors.white,
    tertiary: Color(0xFFFFB020),
    onTertiary: Color(0xFF1A1200),
    error: Color(0xFFFF5252),
    onError: Colors.white,
    surface: Color(0xFF0D0E12),
    onSurface: Color(0xFFF4F5F8),
    onSurfaceVariant: Color(0xFFA9B0C0),
    surfaceContainerLowest: Color(0xFF0A0B0E),
    surfaceContainerLow: Color(0xFF13151A),
    surfaceContainer: Color(0xFF181B22),
    surfaceContainerHigh: Color(0xFF1F232C),
    surfaceContainerHighest: Color(0xFF282D38),
    outline: Color(0xFF4A5164),
    outlineVariant: Color(0xFF2A2F3B),
    surfaceTint: Colors.transparent,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: red,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? Colors.white : scheme.onSurfaceVariant),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? red : null),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : scheme.onSurfaceVariant),
      ),
    ),
    cardTheme: CardThemeData(color: scheme.surfaceContainer, surfaceTintColor: Colors.transparent),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}();

class SspApp extends StatelessWidget {
  const SspApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SSP World',
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: const HomeShell(),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  // Bumped when fresh data lands, so tabs rebuild and re-read it.
  int _dataVersion = 0;

  // Tab order: Home, Products, News, Downloads, Contact. About is reached from the Home header.
  static const _titles = ['', 'Products', 'News', 'Downloads', 'Contact'];

  @override
  void initState() {
    super.initState();
    // Background refresh: one tiny meta.json request, full download only if content changed.
    repo.refresh().then((changed) {
      if (changed && mounted) setState(() => _dataVersion++);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: _index == 0 ? null : AppBar(title: Text(_titles[_index])),
        body: KeyedSubtree(
          key: ValueKey(_dataVersion),
          child: IndexedStack(index: _index, children: [
            HomeTab(onSelectTab: (i) => setState(() => _index = i)),
            const ProductsTab(),
            const NewsTab(),
            const DownloadsTab(),
            const ContactTab(),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.lightbulb_outline), selectedIcon: Icon(Icons.lightbulb), label: 'Products'),
            NavigationDestination(icon: Icon(Icons.newspaper_outlined), selectedIcon: Icon(Icons.newspaper), label: 'News'),
            NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: 'Downloads'),
            NavigationDestination(icon: Icon(Icons.contact_mail_outlined), selectedIcon: Icon(Icons.contact_mail), label: 'Contact'),
          ],
        ),
      );
}

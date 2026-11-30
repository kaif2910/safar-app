import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'repository.dart';
import 'screens.dart';
import 'service.dart';
import 'splash_auth.dart';
import 'theme_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final svc = SafarService(LocalRepository(), liveSync: true);
  await svc.init();
  runApp(ChangeNotifierProvider.value(value: svc, child: const SafarApp()));
}

class SafarApp extends StatefulWidget {
  final bool skipSplash;
  const SafarApp({super.key, this.skipSplash = false});

  @override
  State<SafarApp> createState() => _SafarAppState();
}

class _SafarAppState extends State<SafarApp> {
  final _navKey = GlobalKey<NavigatorState>();
  late bool _showSplash = !widget.skipSplash;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();
    final home = _showSplash
        ? SplashScreen(onDone: () => setState(() => _showSplash = false))
        : (s.me == null ? const LoginScreen() : const Shell());

    return MaterialApp(
      title: 'SAFAR',
      navigatorKey: _navKey,
      debugShowCheckedModeBanner: false,
      theme: buildSafarTheme(dark: false),
      darkTheme: buildSafarTheme(dark: true),
      themeMode: s.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return GlobalCallOverlay(navKey: _navKey, child: child);
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: home,
      ),
    );
  }
}

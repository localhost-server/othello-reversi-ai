import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine/engine.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF071214),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final engine = createOthelloEngine();
  debugPrint('[OthelloReversi] Engine backend: ${engine.backendName}');
  runApp(OthelloProApp(engine: engine));
}

class OthelloProApp extends StatelessWidget {
  const OthelloProApp({super.key, required this.engine});

  final OthelloEngine engine;

  @override
  Widget build(BuildContext context) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2CE6FF),
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF3CEEFF),
      onPrimary: const Color(0xFF041317),
      secondary: const Color(0xFFF5B863),
      tertiary: const Color(0xFFFF5A36),
      surface: const Color(0xFF0B171B),
      surfaceContainerHighest: const Color(0xFF13242A),
    );

    return MaterialApp(
      title: 'Othello Reversi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: baseScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF071214),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF091619),
          foregroundColor: Color(0xFFE9F7FA),
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF091619),
          indicatorColor: const Color(0xFF3CEEFF).withValues(alpha: 0.16),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? const Color(0xFF3CEEFF) : const Color(0xFF8AA4AD),
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? const Color(0xFF3CEEFF) : const Color(0xFF8AA4AD),
            );
          }),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF0E1B20),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: const Color(0xFF3CEEFF).withValues(alpha: 0.14)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF22D3EE),
            foregroundColor: const Color(0xFF041317),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFD8F3F8),
            side: BorderSide(color: const Color(0xFF3CEEFF).withValues(alpha: 0.35)),
          ),
        ),
      ),
      home: HomeScreen(engine: engine),
    );
  }
}

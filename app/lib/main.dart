import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine/engine.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  final engine = createOthelloEngine();
  debugPrint('[OthelloReversi] Engine backend: ${engine.backendName}');
  runApp(OthelloProApp(engine: engine));
}

class OthelloProApp extends StatelessWidget {
  const OthelloProApp({super.key, required this.engine});

  final OthelloEngine engine;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Othello Reversi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF10B981),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0B1117),
      ),
      home: HomeScreen(engine: engine),
    );
  }
}

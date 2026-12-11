import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine/engine.dart';
import 'theme/app_theme_store.dart';
import 'ui/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await AppThemeStore.instance.ensureLoaded();
  final engine = createOthelloEngine();
  debugPrint('[OthelloReversi] Engine backend: ${engine.backendName}');
  runApp(OthelloProApp(engine: engine));
}

class OthelloProApp extends StatelessWidget {
  const OthelloProApp({super.key, required this.engine});

  final OthelloEngine engine;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeStore.instance,
      builder: (context, _) {
        final spec = AppThemeStore.instance.boardSpec;
        SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: spec.scaffoldBg,
          systemNavigationBarIconBrightness: Brightness.light,
        ));
        return MaterialApp(
          title: 'Othello Reversi',
          debugShowCheckedModeBanner: false,
          theme: AppThemeStore.instance.buildThemeData(),
          home: HomeScreen(engine: engine),
        );
      },
    );
  }
}

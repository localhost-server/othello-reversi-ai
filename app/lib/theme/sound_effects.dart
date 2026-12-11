import 'package:flutter/services.dart' show MethodChannel;

import 'app_theme_store.dart';

/// Zero-latency native Android SoundPool audio dispatcher via MethodChannel.
/// Silently no-ops on platforms/tests where the native channel is absent or muted.
class SoundEffects {
  SoundEffects._();

  static const MethodChannel _channel = MethodChannel('com.othellopro.othello_pro/prefs');

  static void play(String name, {double volume = 0.85, double rate = 1.0}) {
    if (!AppThemeStore.instance.soundEnabled) return;
    _channel.invokeMethod<bool>('playSound', {
      'name': name,
      'volume': volume,
      'rate': rate,
    }).catchError((_) => false);
  }
}

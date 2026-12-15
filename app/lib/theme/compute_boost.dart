import 'dart:async';
import 'package:flutter/services.dart';

/// Native Android compute boost (analogous to `bro-boost`):
/// holds a ref-counted Android `PARTIAL_WAKE_LOCK` + Android 12+ ADPF
/// `PerformanceHintManager` CPU clock hint while Omni's all-core Rust SMP
/// engine is actively searching, then releases immediately when idle.
class ComputeBoost {
  static const MethodChannel _channel =
      MethodChannel('com.othellopro.othello_pro/prefs');

  static Future<void> _set(bool active) async {
    try {
      await _channel.invokeMethod<bool>('setComputeBoost', {'active': active});
    } catch (_) {
      // Safe no-op on non-Android platforms and headless unit/widget tests.
    }
  }

  static Future<T> withBoost<T>(Future<T> Function() action) async {
    unawaited(_set(true));
    try {
      return await action();
    } finally {
      unawaited(_set(false));
    }
  }
}

package com.othellopro.othello_pro

import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.othellopro.othello_pro/prefs"
        private const val PREFS_NAME = "othello_pro_prefs"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                when (call.method) {
                    "getStringList" -> {
                        val key = call.argument<String>("key")
                        if (key == null) {
                            result.error("ARG_ERROR", "Missing key", null)
                        } else {
                            val list = prefs.getStringSet(key, emptySet())?.toList()?.sorted() ?: emptyList()
                            result.success(list)
                        }
                    }
                    "setStringList" -> {
                        val key = call.argument<String>("key")
                        val values = call.argument<List<String>>("values")
                        if (key == null || values == null) {
                            result.error("ARG_ERROR", "Missing key or values", null)
                        } else {
                            prefs.edit().putStringSet(key, values.toSet()).apply()
                            result.success(true)
                        }
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("ARG_ERROR", "Missing url", null)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("OPEN_FAILED", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

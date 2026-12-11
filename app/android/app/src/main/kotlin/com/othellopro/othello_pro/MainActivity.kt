package com.othellopro.othello_pro

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.SoundPool
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.othellopro.othello_pro/prefs"
        private const val PREFS_NAME = "othello_pro_prefs"
    }

    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()

    private fun initSoundPool() {
        if (soundPool != null) return
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val pool = SoundPool.Builder()
            .setMaxStreams(6)
            .setAudioAttributes(attrs)
            .build()
        soundIds["place"] = pool.load(this, R.raw.sfx_place, 1)
        soundIds["flip"] = pool.load(this, R.raw.sfx_flip, 1)
        soundIds["corner"] = pool.load(this, R.raw.sfx_corner, 1)
        soundIds["edge"] = pool.load(this, R.raw.sfx_edge, 1)
        soundIds["surge"] = pool.load(this, R.raw.sfx_surge, 1)
        soundIds["pass"] = pool.load(this, R.raw.sfx_pass, 1)
        soundIds["victory"] = pool.load(this, R.raw.sfx_victory, 1)
        soundIds["mistake"] = pool.load(this, R.raw.sfx_mistake, 1)
        soundPool = pool
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        soundIds.clear()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initSoundPool()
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
                    "playSound" -> {
                        val name = call.argument<String>("name")
                        val volume = (call.argument<Double>("volume") ?: 0.85).toFloat().coerceIn(0f, 1f)
                        val rate = (call.argument<Double>("rate") ?: 1.0).toFloat().coerceIn(0.5f, 2.0f)
                        val sid = if (name != null) soundIds[name] else null
                        if (sid != null) {
                            soundPool?.play(sid, volume, volume, 1, 0, rate)
                        }
                        result.success(sid != null)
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

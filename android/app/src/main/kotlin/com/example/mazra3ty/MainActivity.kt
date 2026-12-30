package com.example.mazra3ty

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var voice: VoiceEngine? = null
    private var events: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The push function targets this channel id; without it Android falls
        // back to a generic channel and the alerts lose their name and priority.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "mazra3ty_default",
                "إشعارات مزرعتي",
                NotificationManager.IMPORTANCE_HIGH
            )
            channel.description = "تنبيهات التحصيل والخوارج وأعضاء المزرعة"
            channel.enableVibration(true)
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
    }

    // One engine for the whole visit: the microphone, the speaker and the gate
    // that keeps the model from hearing its own voice all live in VoiceEngine.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "mazra3ty/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val engine = voice ?: VoiceEngine(applicationContext) { event ->
                        main.post { events?.success(event) }
                    }.also { voice = it }
                    val mic = call.argument<Int>("micRate") ?: 16000
                    val model = call.argument<Int>("modelRate") ?: 24000
                    result.success(engine.start(mic, model))
                }
                "write" -> {
                    val data = call.argument<ByteArray>("bytes")
                    if (data != null && data.isNotEmpty()) voice?.write(data)
                    result.success(true)
                }
                "writeFile" -> {
                    val data = call.argument<ByteArray>("bytes")
                    val rate = call.argument<Int>("rate") ?: 24000
                    if (data != null && data.isNotEmpty()) {
                        voice?.writeFile(data, rate)
                    }
                    result.success(true)
                }
                "takeAudio" -> result.success(voice?.takeAudio())
                "endTurn" -> {
                    voice?.endTurn()
                    result.success(true)
                }
                "stopTurn" -> {
                    voice?.stopTurn()
                    result.success(true)
                }
                "hold" -> {
                    voice?.hold(call.argument<Boolean>("value") ?: false)
                    result.success(true)
                }
                "stop" -> {
                    voice?.stop()
                    result.success(true)
                }
                "stats" -> result.success(voice?.stats() ?: mapOf<String, Any?>())
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "mazra3ty/voice/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    events = sink
                }

                override fun onCancel(arguments: Any?) {
                    events = null
                }
            }
        )
    }

    override fun onDestroy() {
        voice?.stop()
        voice = null
        super.onDestroy()
    }
}

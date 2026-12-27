package com.example.mazra3ty

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.LinkedBlockingQueue

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var track: AudioTrack? = null
    private var writer: Thread? = null
    private val queue = LinkedBlockingQueue<ByteArray>()
    private val main = Handler(Looper.getMainLooper())
    private val end = ByteArray(0)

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

    // The assistant answers with the model's own voice. Those PCM chunks are
    // written to a streaming AudioTrack as they arrive, so it starts speaking
    // immediately instead of waiting for the whole reply.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        channel = MethodChannel(messenger, "mazra3ty/audio")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val rate = call.argument<Int>("sampleRate") ?: 24000
                    startTrack(rate)
                    result.success(true)
                }
                "write" -> {
                    val data = call.argument<ByteArray>("data")
                    if (data == null || data.isEmpty()) {
                        result.success(false)
                    } else {
                        queue.offer(data)
                        result.success(true)
                    }
                }
                "end" -> {
                    queue.offer(end)
                    result.success(true)
                }
                "stop" -> {
                    stopTrack()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startTrack(sampleRate: Int) {
        stopTrack()
        val minBuffer = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val bufferSize = if (minBuffer > 0) minBuffer * 2 else 16384
        val created = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(bufferSize)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
        track = created
        created.play()
        writer = Thread {
            try {
                while (true) {
                    val chunk = queue.take()
                    if (chunk.isEmpty()) {
                        val current = track
                        track = null
                        try {
                            current?.stop()
                        } catch (_: Exception) {
                        }
                        try {
                            current?.release()
                        } catch (_: Exception) {
                        }
                        main.post { channel?.invokeMethod("finished", null) }
                        return@Thread
                    }
                    val current = track
                    if (current != null) {
                        try {
                            current.write(chunk, 0, chunk.size)
                        } catch (_: Exception) {
                            return@Thread
                        }
                    }
                }
            } catch (_: InterruptedException) {
            }
        }.also { it.start() }
    }

    private fun stopTrack() {
        val current = track
        track = null
        writer?.interrupt()
        writer = null
        queue.clear()
        try {
            current?.pause()
        } catch (_: Exception) {
        }
        try {
            current?.flush()
        } catch (_: Exception) {
        }
        try {
            current?.release()
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        stopTrack()
        super.onDestroy()
    }
}

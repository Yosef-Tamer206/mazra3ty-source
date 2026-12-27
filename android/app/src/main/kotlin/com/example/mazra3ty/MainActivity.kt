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
import android.os.SystemClock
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

    // One conversation's numbers, so a stutter can be diagnosed from the phone
    // instead of guessed at: how evenly the audio arrived, how much was
    // dropped, and how often the track ran dry.
    private var chunks = 0
    private var bytesIn = 0L
    private var drops = 0
    private var maxGapMs = 0L
    private var gapsOver40 = 0
    private var lastArrival = 0L
    private var underrunsAtStart = 0
    private var bufferMs = 0L
    private var leadMs = 1000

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
                        val now = SystemClock.elapsedRealtime()
                        if (lastArrival != 0L) {
                            val gap = now - lastArrival
                            if (gap > maxGapMs) maxGapMs = gap
                            if (gap > 40) gapsOver40++
                        if (gap > 500 && leadMs < 1500) leadMs = 1500
                        }
                        lastArrival = now
                        chunks++
                        bytesIn += data.size
                        // Never stall the socket: drop the oldest audio instead.
                        if (queue.size > 512) {
                            queue.poll()
                            drops++
                        }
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
        // Half a second of room, so a jittery socket cannot starve the sink.
        // Two seconds of room: sized for the stalls the phone reported.
        val reserve = sampleRate * 4
        val bufferSize = if (minBuffer > reserve) minBuffer else reserve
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
        chunks = 0
        bytesIn = 0L
        drops = 0
        maxGapMs = 0L
        gapsOver40 = 0
        lastArrival = 0L
        underrunsAtStart = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            created.underrunCount
        } else {
            0
        }
        bufferMs = if (sampleRate > 0) (bufferSize * 1000L / (sampleRate * 2L)) else 0L
        // The reserve is collected before the first sample plays. It starts at
        // one second and grows to 1.5 s for the rest of the session once the
        // network shows a hole longer than half a second.
        val lead = sampleRate * 2 * leadMs / 1000
        writer = Thread {
            try {
                android.os.Process.setThreadPriority(
                    android.os.Process.THREAD_PRIORITY_AUDIO
                )
                var playing = false
                var queued = 0
                val held = ArrayList<ByteArray>()
                while (true) {
                    val chunk = queue.take()
                    if (chunk.isEmpty()) {
                        for (part in held) created.write(part, 0, part.size)
                        held.clear()
                        if (!playing) {
                            created.play()
                            playing = true
                        }
                        val current = track
                        track = null
                        val underruns =
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                                created.underrunCount - underrunsAtStart
                            } else {
                                -1
                            }
                        val stats = mapOf(
                            "chunks" to chunks,
                            "drops" to drops,
                            "maxGapMs" to maxGapMs,
                            "gapsOver40" to gapsOver40,
                            "underruns" to underruns,
                            "bytes" to bytesIn,
                            "bufferMs" to bufferMs,
                            "leadMs" to leadMs
                        )
                        try {
                            current?.stop()
                        } catch (_: Exception) {
                        }
                        try {
                            current?.release()
                        } catch (_: Exception) {
                        }
                        main.post { channel?.invokeMethod("finished", stats) }
                        return@Thread
                    }
                    if (!playing) {
                        held.add(chunk)
                        queued += chunk.size
                        if (queued >= lead) {
                            for (part in held) created.write(part, 0, part.size)
                            held.clear()
                            created.play()
                            playing = true
                        }
                    } else {
                        created.write(chunk, 0, chunk.size)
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

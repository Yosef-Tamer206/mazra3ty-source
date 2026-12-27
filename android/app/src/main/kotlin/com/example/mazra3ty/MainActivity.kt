package com.example.mazra3ty

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.LinkedBlockingQueue
import kotlin.math.floor

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var track: AudioTrack? = null
    private var writer: Thread? = null
    private val queue = LinkedBlockingQueue<ByteArray>()
    private val main = Handler(Looper.getMainLooper())
    private val end = ByteArray(0)

    // One conversation's numbers, so a stutter can be diagnosed from the phone
    // instead of guessed at: how evenly the audio arrived, how much was
    // dropped, how often the track ran dry, how long the last chunk took to
    // play out, and which rate the device actually took.
    private var chunks = 0
    private var bytesIn = 0L
    private var drops = 0
    private var maxGapMs = 0L
    private var gapsOver40 = 0
    private var lastArrival = 0L
    private var underrunsAtStart = 0
    private var bufferMs = 0L
    private var leadMs = 1000
    private var deviceRate = 48000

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
        // The model speaks 24 kHz. Asking the device for a rate it does not run
        // at leaves the conversion to the framework, chunk by chunk, which is
        // heard as choppiness even while the track never runs dry. So the track
        // runs at the device's own rate and the conversion happens here, once,
        // continuously across chunks.
        val native = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                getSystemService(AudioManager::class.java)
                    ?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)
                    ?.toIntOrNull() ?: 48000
            } catch (_: Throwable) {
                48000
            }
        } else {
            48000
        }
        deviceRate = if (native in 8000..192000) native else 48000
        val minBuffer = AudioTrack.getMinBufferSize(
            deviceRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        // Two seconds of room: sized for the stalls the phone reported.
        val reserve = deviceRate * 4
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
                    .setSampleRate(deviceRate)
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
        bufferMs = if (deviceRate > 0) (bufferSize * 1000L / (deviceRate * 2L)) else 0L
        // The reserve is collected before the first sample plays. It starts at
        // one second and grows to 1.5 s for the rest of the session once the
        // network shows a hole longer than half a second.
        val lead = deviceRate * 2 * leadMs / 1000
        val resampler = Resampler(sampleRate, deviceRate)
        writer = Thread {
            var playing = false
            var queued = 0
            var written = 0L
            val held = ArrayList<ShortArray>()
            try {
                android.os.Process.setThreadPriority(
                    android.os.Process.THREAD_PRIORITY_URGENT_AUDIO
                )
                while (true) {
                    val chunk = queue.take()
                    if (chunk.isEmpty()) {
                        for (part in held) {
                            created.write(part, 0, part.size)
                            written += part.size * 2L
                        }
                        held.clear()
                        if (!playing && written > 0) {
                            created.play()
                            playing = true
                        }
                        // The reply is not over when the last chunk is written:
                        // the track can still hold two seconds of it. Wait for
                        // the head to pass the last frame, so whoever mutes the
                        // microphone learns the truth, not the queue's view.
                        var tailMs = 0L
                        val frames = written / 2
                        if (playing && frames > 0) {
                            val startedAt = SystemClock.elapsedRealtime()
                            while (true) {
                                val head =
                                    created.playbackHeadPosition.toLong() and 0xFFFFFFFFL
                                if (head + 1 >= frames) break
                                if (SystemClock.elapsedRealtime() - startedAt > 25000) break
                                Thread.sleep(40)
                            }
                            tailMs = SystemClock.elapsedRealtime() - startedAt
                        }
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
                            "leadMs" to leadMs,
                            "tailMs" to tailMs,
                            "devRate" to deviceRate,
                            // 0 is the normal media path; 3 means the phone
                            // put us on the voice-call path, which is what
                            // makes speech sound chopped.
                            "mode" to audioMode()
                        )
                        track = null
                        release(created)
                        main.post { channel?.invokeMethod("finished", stats) }
                        return@Thread
                    }
                    val pcm = resampler.process(chunk)
                    if (pcm.isEmpty()) continue
                    if (!playing) {
                        held.add(pcm)
                        queued += pcm.size * 2
                        if (queued >= lead) {
                            for (part in held) {
                                created.write(part, 0, part.size)
                                written += part.size * 2L
                            }
                            held.clear()
                            created.play()
                            playing = true
                        }
                    } else {
                        created.write(pcm, 0, pcm.size)
                        written += pcm.size * 2L
                    }
                }
            } catch (_: InterruptedException) {
                // A stop from the screen: it has already unmuted itself.
            } catch (_: Throwable) {
                // A released track must not take the app down with it.
            } finally {
                if (track === created) track = null
                release(created)
            }
        }.also { it.start() }
    }

    /// 16-bit mono PCM from the model's rate to the rate the device runs at,
    /// with the fractional position carried across chunks so there is no seam
    /// at every chunk boundary.
    private class Resampler(srcRate: Int, dstRate: Int) {
        private val step = if (dstRate > 0) srcRate.toDouble() / dstRate else 1.0
        private var previous = 0.0
        private var pos = 0.0
        private var primed = false

        fun process(bytes: ByteArray): ShortArray {
            val n = bytes.size / 2
            if (n == 0) return ShortArray(0)
            val src = ShortArray(n)
            ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(src)
            if (step == 1.0) {
                previous = src[n - 1].toDouble()
                primed = true
                return src
            }
            fun at(k: Int): Double = when {
                k < 0 -> if (primed) previous else src[0].toDouble()
                k >= n -> src[n - 1].toDouble()
                else -> src[k].toDouble()
            }
            val out = ArrayList<Short>(n + 2)
            while (pos < n) {
                val i = floor(pos).toInt()
                val frac = pos - i
                val a = at(i)
                val b = at(i + 1)
                val v = a + (b - a) * frac
                out.add(v.coerceIn(-32768.0, 32767.0).toInt().toShort())
                pos += step
            }
            pos -= n
            previous = src[n - 1].toDouble()
            primed = true
            return out.toShortArray()
        }
    }

    private fun audioMode(): Int = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            getSystemService(AudioManager::class.java)?.mode ?: -1
        } else {
            -1
        }
    } catch (_: Throwable) {
        -1
    }

    private fun release(created: AudioTrack) {
        try {
            created.pause()
        } catch (_: Exception) {
        }
        try {
            created.flush()
        } catch (_: Exception) {
        }
        try {
            created.release()
        } catch (_: Exception) {
        }
    }

    private fun stopTrack() {
        val current = track
        track = null
        writer?.interrupt()
        writer = null
        queue.clear()
        if (current != null) release(current)
    }

    override fun onDestroy() {
        stopTrack()
        super.onDestroy()
    }
}

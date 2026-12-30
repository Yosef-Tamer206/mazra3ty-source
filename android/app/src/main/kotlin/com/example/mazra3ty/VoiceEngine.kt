package com.example.mazra3ty

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Process
import android.os.SystemClock
import java.io.ByteArrayOutputStream
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * The whole voice path of the assistant, in one place and off the Dart side.
 *
 * Capture runs on its own urgent thread with the platform's echo canceller and
 * noise suppressor on the voice-communication source, so the phone stays in a
 * mode that suits a conversation. Playback runs at the device's own rate on a
 * second thread that keeps a small low-latency track topped up from a ring
 * buffer, so a jittery socket costs latency, never a hole in the sound.
 *
 * The gate lives here too: while a reply is playing nothing reaches the model
 * unless he talks over it, and the frame that decides that is the frame that
 * is then sent. Nothing above this class can open the microphone mid-reply.
 */
class VoiceEngine(
    private val context: Context,
    private val emit: (Map<String, Any?>) -> Unit
) {
    private val running = AtomicBoolean(false)
    private val speaking = AtomicBoolean(false)
    private val capturePaused = AtomicBoolean(false)
    @Volatile private var lastLevelValue = 0.0
    private val holding = AtomicBoolean(false)
    private val endRequested = AtomicBoolean(false)

    private var record: AudioRecord? = null
    private var aec: AcousticEchoCanceler? = null
    private var ns: NoiseSuppressor? = null
    private var captureThread: Thread? = null

    private var track: AudioTrack? = null
    private var feedThread: Thread? = null
    private val ring = Ring(1 shl 22)

    private val turnGen = AtomicInteger(0)

    // What the phone's audio mode was before we touched it. The voice source
    // can leave a device in communication mode, which routes the reply through
    // the call path; we put it back to normal and restore his mode on the way
    // out.
    private var previousMode = -1

    private var micRate = 16000
    private var modelRate = 24000
    private var deviceRate = 48000

    // Counted where the thing happens: frames read from the phone, frames the
    // gate held back, frames actually handed to the socket, and the frames
    // that took the turn back.
    private val micFrames = AtomicInteger(0)
    private val micHeld = AtomicInteger(0)
    private val micSent = AtomicInteger(0)

    private val chunks = AtomicInteger(0)
    private val drops = AtomicInteger(0)
    private val gapsOver40 = AtomicInteger(0)
    private val maxGapMs = AtomicLong(0)
    private val lastArrival = AtomicLong(0)
    private val bytesIn = AtomicLong(0)
    private var underrunsAtStart = 0
    // How much audio is held before playback starts. Latency is the price of
    // a weak line; a hole in the middle of a sentence is what he will not
    // accept, so the reserve starts at two seconds and only ever grows.
    @Volatile private var reserveMs = 400
    private var tailMs = 0L
    private var bufferMs = 0L

    // Barge-in is judged against the room while the reply plays, not against a
    // fixed number: the echo canceller makes his voice quieter than the echo
    // was, so a fixed bar would never be cleared.
    @Volatile private var noiseFloor = 0.0
    @Volatile private var lastThr = 0.0
    @Volatile private var calibrating = false
    private var calibrateFrom = 0L
    @Volatile private var endRequestedAt = 0L
    private var lastLevel = 0L
    @Volatile private var recErr: String = ""
    @Volatile private var firstFrameAt = 0L
    @Volatile private var readErrors = 0
    // The utterance goes up compressed. A minute of 16 kHz PCM is 1.9 MB and
    // the upload, not the model, was most of the wait: AAC at 32 kbps is a
    // twentieth of the size, and the model takes it.
    private var encoder: MediaCodec? = null
    private val aacOut = ByteArrayOutputStream()
    private val aacLock = Any()
    @Volatile private var aacOk = false
    @Volatile private var aacLast = 0
    @Volatile private var dryCount = 0
    @Volatile private var startedAt = 0L
    @Volatile private var fileBytes = 0
    @Volatile private var fileRate = 0
    @Volatile private var fileBaseHead = 0L
    // The reply being played whole, from a file, by its own thread. The feeder
    // must not call the end of the turn while this is set: the ring is empty
    // the whole time, so it would open the microphone over the reply.
    @Volatile private var filePlaying = false
    private var fileThread: Thread? = null

    val isSpeaking: Boolean get() = speaking.get()

    fun stats(): Map<String, Any?> = mapOf(
        "mic" to micFrames.get(),
        "held" to micHeld.get(),
        "sent" to micSent.get(),
        "barge" to 0,
        "chunks" to chunks.get(),
        "drops" to drops.get(),
        "gapsOver40" to gapsOver40.get(),
        "maxGapMs" to maxGapMs.get(),
        "underruns" to underruns(),
        "bufferMs" to reserveMs,
        "leadMs" to reserveMs,
        "tailMs" to tailMs,
        "devRate" to deviceRate,
        "mode" to audioMode(),
        "lvl" to (lastLevelValue * 100).toInt(),
        "thr" to (lastThr * 100).toInt(),
        "speaking" to speaking.get(),
        "holding" to holding.get(),
        // Why the capture side is or is not delivering frames, so a single
        // screenshot can say it without guessing.
        "rec" to try {
            if (record?.state == AudioRecord.STATE_INITIALIZED) 1 else 0
        } catch (_: Throwable) {
            -1
        },
        "recording" to try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                record?.recordingState == AudioRecord.RECORDSTATE_RECORDING
            ) 1 else 0
        } catch (_: Throwable) {
            -1
        },
        "recErr" to recErr,
        "first" to firstFrameAt,
        "readErr" to readErrors,
        // What came in and what it is played at, so a wrong rate is visible on
        // the line instead of being guessed at by ear.
        "wavRate" to fileRate,
        "trackRate" to deviceRate,
        "file" to fileBytes,
        "aac" to aacLast,
        "aacOn" to aacOk,
        // Underruns that happened while our own writer was feeding the track,
        // so a flush or a barge-in is not counted against the playback.
        "dry" to dryCount
    )

    private fun underruns(): Long {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return -1
        val t = track ?: return -1
        return (t.underrunCount - underrunsAtStart).toLong()
    }

    private fun setAudioMode(mode: Int) {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            am?.mode = mode
        } catch (_: Throwable) {
        }
    }

    private fun audioMode(): Int = try {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        am?.mode ?: -1
    } catch (_: Throwable) {
        -1
    }

    // ---------------------------------------------------------------- start

    fun start(mic: Int, model: Int): Map<String, Any?> {
        if (running.get()) return stats()
        micRate = mic
        modelRate = model
        running.set(true)
        speaking.set(false)
        filePlaying = false
        capturePaused.set(false)
        endRequested.set(false)
        micFrames.set(0)
        micHeld.set(0)
        micSent.set(0)
        chunks.set(0)
        drops.set(0)
        gapsOver40.set(0)
        maxGapMs.set(0)
        lastArrival.set(0)
        bytesIn.set(0)
        tailMs = 0
        reserveMs = 400
        ring.clear()
        recErr = ""
        firstFrameAt = 0L
        readErrors = 0
        startedAt = SystemClock.elapsedRealtime()
        val micOk = openMic()
        if (micOk) startEncoder(micRate)
        val outOk = openTrack()
        if (!micOk || !outOk) {
            stop()
            return mapOf("ok" to false, "mic" to micOk, "out" to outOk)
        }
        return stats() + mapOf("ok" to true, "aec" to (aec != null), "ns" to (ns != null))
    }

    private fun openMic(): Boolean {
        return try {
            val minBuf = AudioRecord.getMinBufferSize(
                micRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val buffer = max(minBuf * 2, micRate * 2 / 5) // at least 200 ms of room
            @Suppress("DEPRECATION")
            val created = AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                micRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                buffer
            )
            if (created.state != AudioRecord.STATE_INITIALIZED) {
                created.release()
                return false
            }
            // The platform's own echo canceller and noise suppressor: the reply
            // must not come back in through the microphone.
            try {
                if (AcousticEchoCanceler.isAvailable()) {
                    aec = AcousticEchoCanceler.create(created.audioSessionId)
                    aec?.enabled = true
                }
            } catch (_: Throwable) {
            }
            try {
                if (NoiseSuppressor.isAvailable()) {
                    ns = NoiseSuppressor.create(created.audioSessionId)
                    ns?.enabled = true
                }
            } catch (_: Throwable) {
            }
            created.startRecording()
            // Whoever set communication mode (the platform, on this source),
            // it is cleared here so the reply plays on the media path.
            if (previousMode < 0) previousMode = audioMode()
            setAudioMode(AudioManager.MODE_NORMAL)
            record = created
            captureThread = Thread { captureLoop(created) }.also { it.start() }
            true
        } catch (e: Throwable) {
            recErr = (e.javaClass.simpleName + ": " + (e.message ?: "")).take(40)
            false
        }
    }

    private fun openTrack(): Boolean {
        return try {
            val native = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    am?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull()
                        ?: 48000
                } catch (_: Throwable) {
                    48000
                }
            } else {
                48000
            }
            deviceRate = if (native in 8000..192000) native else 48000
            val minBuf = AudioTrack.getMinBufferSize(
                deviceRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            // A reply is played as a whole file, so the track is the only
            // buffer between the writer and the speaker: it holds 400 ms, and
            // a scheduling hiccup shorter than that cannot empty it. A buffer
            // this size leaves the low-latency path, which is the point - that
            // path's sliver is what he heard as a chop.
            val trackBytes = max(minBuf * 2, deviceRate * 2 * 400 / 1000)
            bufferMs = trackBytes * 1000L / (deviceRate * 2L)
            val builder = AudioTrack.Builder()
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
                .setBufferSizeInBytes(trackBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                builder.setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
            }
            val created = builder.build()
            underrunsAtStart = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                created.underrunCount
            } else {
                0
            }
            track = created
            feedThread = Thread { feedLoop(created) }.also { it.start() }
            true
        } catch (_: Throwable) {
            false
        }
    }

    // -------------------------------------------------------------- capture

    private fun captureLoop(rec: AudioRecord) {
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        } catch (_: Throwable) {
        }
        val frameBytes = micRate * 2 / 50 // 20 ms
        val buf = ByteArray(frameBytes)
        while (running.get()) {
            if (capturePaused.get()) {
                // The reply owns the audio path while it plays.
                Thread.sleep(20)
                continue
            }
            val read = try {
                rec.read(buf, 0, buf.size)
            } catch (_: Throwable) {
                -1
            }
            if (read <= 0) {
                // A stopped microphone is not a read error.
                if (!capturePaused.get()) readErrors++
                Thread.sleep(5)
                continue
            }
            if (read < buf.size) continue
            val frame = buf.copyOf(read)
            if (firstFrameAt == 0L) {
                firstFrameAt = SystemClock.elapsedRealtime() - startedAt
            }
            micFrames.incrementAndGet()
            val level = rms(frame)
            val now = SystemClock.elapsedRealtime()
            if (now - lastLevel > 110) {
                lastLevel = now
                emit(mapOf("type" to "level", "value" to level))
            }
            lastLevelValue = level
            if (holding.get()) {
                micHeld.incrementAndGet()
                continue
            }
            if (speaking.get()) {
                // A reply plays to its end. He asked for this: talking over the
                // answer used to cut it, and a cut answer is worse than waiting.
                // Nothing he says here reaches the model or stops the speaker;
                // the microphone is closed until the reply has finished.
                micHeld.incrementAndGet()
                continue
            }
            micSent.incrementAndGet()
            encode(frame)
            emit(mapOf("type" to "mic", "bytes" to frame))
        }
    }

    /// Close the microphone while the reply plays, and open it again after.
    private fun pauseCapture() {
        if (!capturePaused.compareAndSet(false, true)) return
        try {
            record?.stop()
        } catch (_: Throwable) {
        }
    }

    private fun resumeCapture() {
        if (!capturePaused.compareAndSet(true, false)) return
        try {
            record?.startRecording()
        } catch (_: Throwable) {
        }
    }

    private fun startEncoder(rate: Int) {
        try {
            val format = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC, rate, 1
            )
            format.setInteger(
                MediaFormat.KEY_AAC_PROFILE,
                MediaCodecInfo.CodecProfileLevel.AACObjectLC
            )
            format.setInteger(MediaFormat.KEY_BIT_RATE, 32000)
            format.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 8192)
            val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            encoder = codec
            aacOk = true
        } catch (_: Throwable) {
            encoder = null
            aacOk = false
        }
    }

    private fun encode(frame: ByteArray) {
        val codec = encoder ?: return
        try {
            val index = codec.dequeueInputBuffer(0)
            if (index >= 0) {
                val input = codec.getInputBuffer(index) ?: return
                input.clear()
                input.put(frame)
                codec.queueInputBuffer(index, 0, frame.size, 0, 0)
            }
            val info = MediaCodec.BufferInfo()
            while (true) {
                val out = codec.dequeueOutputBuffer(info, 0)
                if (out < 0) break
                val buffer = codec.getOutputBuffer(out)
                if (buffer != null && info.size > 0) {
                    val payload = ByteArray(info.size)
                    buffer.position(info.offset)
                    buffer.get(payload, 0, info.size)
                    synchronized(aacLock) {
                        adtsHeader(payload.size)
                        aacOut.write(payload)
                    }
                }
                codec.releaseOutputBuffer(out, false)
            }
        } catch (_: Throwable) {
            aacOk = false
        }
    }

    /// One ADTS frame header, so the bytes are a plain AAC file the API takes.
    private fun adtsHeader(payload: Int) {
        val len = payload + 7
        val freq = when (micRate) {
            8000 -> 11
            11025 -> 10
            12000 -> 9
            16000 -> 8
            22050 -> 7
            24000 -> 6
            32000 -> 5
            44100 -> 4
            48000 -> 3
            else -> 8
        }
        aacOut.write(0xFF)
        aacOut.write(0xF1)
        aacOut.write((1 shl 6) or (freq shl 2) or (1 shr 2))
        aacOut.write(((1 and 3) shl 6) or ((len shr 11) and 0x03))
        aacOut.write((len shr 3) and 0xFF)
        aacOut.write(((len and 0x07) shl 5) or 0x1F)
        aacOut.write(0xFC)
    }

    /// The utterance just spoken, compressed, and the buffer starts again.
    fun takeAudio(): ByteArray? {
        if (!aacOk) return null
        synchronized(aacLock) {
            if (aacOut.size() == 0) return null
            val bytes = aacOut.toByteArray()
            aacOut.reset()
            aacLast = bytes.size
            return bytes
        }
    }

    /// Drop what was captured but never sent: a room with no sentence in it.
    fun resetAudio() {
        synchronized(aacLock) { aacOut.reset() }
    }

    private fun rms(pcm: ByteArray): Double {
        if (pcm.size < 4) return 0.0
        var sum = 0.0
        var i = 0
        while (i + 1 < pcm.size) {
            val s = ((pcm[i].toInt() and 0xFF) or (pcm[i + 1].toInt() shl 8)).toShort().toDouble()
            sum += s * s
            i += 2
        }
        val mean = sum / (pcm.size / 2)
        val value = sqrt(mean) / 32768.0
        return if (value > 1.0) 1.0 else value
    }

    // ------------------------------------------------------------- playback

    /** Model audio, already at the model's rate. */
    fun write(pcm: ByteArray) {
        if (!running.get() || pcm.isEmpty()) return
        val now = SystemClock.elapsedRealtime()
        val previous = lastArrival.getAndSet(now)
        if (previous != 0L) {
            val gap = now - previous
            if (gap > maxGapMs.get()) maxGapMs.set(gap)
            if (gap > 40) gapsOver40.incrementAndGet()
            if (gap > 1000) {
                val grown = max(reserveMs * 2, 800)
                reserveMs = min(1200, grown)
            }
        }
        chunks.incrementAndGet()
        bytesIn.addAndGet(pcm.size.toLong())
        if (!speaking.get()) {
            speaking.set(true)
            endRequested.set(false)
            noiseFloor = 0.0
            lastThr = 0.0
            calibrating = true
            calibrateFrom = now
            tailMs = 0
        }
        val resampled = resample(pcm, modelRate, deviceRate)
        if (ring.write(resampled) < resampled.size) drops.incrementAndGet()
    }

    /**
     * A whole reply in one piece, at the rate it was decoded at.
     *
     * The reply is complete before it gets here, so nothing has to be buffered
     * against a network: it goes straight at the track with blocking writes,
     * on a thread of its own, and the operating system paces us. The ring and
     * the feeder are for audio that arrives in bits; this path does not use
     * them.
     */
    fun writeFile(pcm: ByteArray, rate: Int) {
        if (!running.get() || pcm.isEmpty()) return
        val now = SystemClock.elapsedRealtime()
        chunks.incrementAndGet()
        bytesIn.addAndGet(pcm.size.toLong())
        fileBytes = pcm.size
        fileRate = rate
        if (!speaking.get()) {
            speaking.set(true)
            endRequested.set(false)
            noiseFloor = 0.0
            lastThr = 0.0
            calibrating = true
            calibrateFrom = now
            tailMs = 0
        }
        pauseCapture()
        val gen = turnGen.get()
        filePlaying = true
        // Resampling a megabyte on the caller's thread is a visible stall: the
        // caller is the platform thread, so the work goes with the audio.
        fileThread = Thread {
            val samples = if (rate in 8000..192000 && rate != deviceRate) {
                resample(pcm, rate, deviceRate)
            } else {
                pcm
            }
            playWhole(samples, gen)
        }.also { it.start() }
    }

    private fun playWhole(samples: ByteArray, gen: Int) {
        val out = track ?: return
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        } catch (_: Throwable) {
        }
        fileBaseHead = headOf(out)
        val dryFrom = try {
            out.underrunCount
        } catch (_: Throwable) {
            0
        }
        // Fill before starting. A track that begins empty underruns on the
        // first hiccup; one that begins with 200 ms in it does not.
        val preroll = deviceRate * 2 * 200 / 1000
        var offset = 0
        while (offset < samples.size && offset < preroll) {
            val count = min(preroll - offset, samples.size - offset)
            val wrote = try {
                out.write(samples, offset, count)
            } catch (_: Throwable) {
                -1
            }
            if (wrote <= 0) break
            offset += wrote
        }
        try {
            out.play()
        } catch (_: Throwable) {
        }
        // Then 20 ms at a time: the write returns as soon as the track has
        // room, so the buffer stays full instead of being handed a slab that
        // leaves a gap behind it.
        val block = deviceRate * 2 / 50
        while (offset < samples.size && running.get() && turnGen.get() == gen) {
            val count = min(block, samples.size - offset)
            val wrote = try {
                // Blocking: the track says when it has room, so it is never
                // left empty because a thread was not scheduled in time.
                out.write(samples, offset, count)
            } catch (_: Throwable) {
                -1
            }
            if (wrote <= 0) break
            offset += wrote
        }
        val frames = offset / 2
        var drained = false
        val waitFrom = SystemClock.elapsedRealtime()
        while (running.get() && turnGen.get() == gen) {
            if (headOf(out) - fileBaseHead >= frames) {
                drained = true
                break
            }
            if (SystemClock.elapsedRealtime() - waitFrom > 25000) break
            Thread.sleep(10)
        }
        tailMs = if (endRequestedAt > 0) {
            SystemClock.elapsedRealtime() - endRequestedAt
        } else {
            0L
        }
        filePlaying = false
        resumeCapture()
        try {
            val dry = out.underrunCount - dryFrom
            if (dry > 0) dryCount += dry
        } catch (_: Throwable) {
        }
        if (turnGen.get() == gen && speaking.getAndSet(false)) {
            endRequested.set(false)
            emit(mapOf("type" to "turnEnd", "stats" to stats(), "cut" to !drained))
        }
    }

    /** No more audio for this turn: it plays out, then the gate opens. */
    fun endTurn() {
        endRequestedAt = SystemClock.elapsedRealtime()
        endRequested.set(true)
    }

    /** Cut the reply now. */
    fun stopTurn(notify: Boolean = true) {
        filePlaying = false
        resumeCapture()
        ring.clear()
        endRequested.set(false)
        endRequestedAt = 0L
        turnGen.incrementAndGet()
        try {
            // Paused and emptied, not playing again: a track that plays with
            // nothing in it underruns the moment it starts, and the next reply
            // fills it before it plays.
            track?.pause()
            track?.flush()
        } catch (_: Throwable) {
        }
        if (speaking.getAndSet(false) && notify) {
            tailMs = 0
            emit(mapOf("type" to "turnEnd", "stats" to stats(), "cut" to true))
        }
    }

    /** Something above this class decided the microphone must stay shut. */
    fun hold(value: Boolean) {
        holding.set(value)
    }

    private fun feedLoop(out: AudioTrack) {
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        } catch (_: Throwable) {
        }
        val block = ByteArray(deviceRate * 2 / 100) // 10 ms
        var pending = 0
        var written = 0L
        var started = false
        var playing = false
        var baseHead = 0L
        var myGen = turnGen.get()
        while (running.get()) {
            // A reply that was cut starts over: its frames and its head belong
            // to the turn that ended, not to the next one.
            if (turnGen.get() != myGen) {
                myGen = turnGen.get()
                written = 0
                pending = 0
                started = false
            }
            if (!started) {
                // Wait for the reserve so a jittery socket does not open with a
                // hole; a reply shorter than the reserve still has to be heard,
                // so the end of the turn starts it as well.
                val reserve = deviceRate * 2 * reserveMs / 1000
                if (ring.available() == 0) {
                    Thread.sleep(5)
                    continue
                }
                if (ring.available() < reserve && !endRequested.get()) {
                    Thread.sleep(5)
                    continue
                }
                started = true
                baseHead = headOf(out)
            }
            if (pending == 0 && ring.available() > 0) {
                pending = ring.read(block, block.size)
                if (pending > 0 && !playing) {
                    try {
                        out.play()
                        playing = true
                    } catch (_: Throwable) {
                    }
                }
            }
            if (pending > 0) {
                val wrote = try {
                    out.write(block, 0, pending, AudioTrack.WRITE_NON_BLOCKING)
                } catch (_: Throwable) {
                    -1
                }
                if (wrote > 0) {
                    written += wrote.toLong()
                    if (wrote < pending) {
                        System.arraycopy(block, wrote, block, 0, pending - wrote)
                    }
                    pending -= wrote
                }
            }
            // Nothing left to play and the turn is over: the answer has finished
            // coming out of the phone.
            if (endRequested.get() && !filePlaying && pending == 0 &&
                ring.available() == 0
            ) {
                val frames = written / 2
                var drained = false
                val waitFrom = SystemClock.elapsedRealtime()
                while (SystemClock.elapsedRealtime() - waitFrom < 25000) {
                    if (headOf(out) - baseHead + 1 >= frames) {
                        drained = true
                        break
                    }
                    Thread.sleep(20)
                }
                tailMs = if (endRequestedAt > 0) {
                    SystemClock.elapsedRealtime() - endRequestedAt
                } else {
                    0L
                }
                if (speaking.getAndSet(false)) {
                    emit(mapOf("type" to "turnEnd", "stats" to stats(), "cut" to !drained))
                }
                endRequested.set(false)
                started = false
                playing = false
                written = 0
                pending = 0
            }
            Thread.sleep(2)
        }
    }

    private fun headOf(out: AudioTrack): Long = try {
        out.playbackHeadPosition.toLong() and 0xFFFFFFFFL
    } catch (_: Throwable) {
        0L
    }

    // ---------------------------------------------------------------- stop

    fun stop() {
        running.set(false)
        if (previousMode >= 0) {
            setAudioMode(previousMode)
            previousMode = -1
        }
        holding.set(false)
        speaking.set(false)
        filePlaying = false
        endRequested.set(false)
        captureThread?.let { t ->
            try {
                t.join(300)
            } catch (_: Throwable) {
            }
        }
        captureThread = null
        try {
            record?.stop()
        } catch (_: Throwable) {
        }
        try {
            record?.release()
        } catch (_: Throwable) {
        }
        record = null
        try {
            aec?.release()
        } catch (_: Throwable) {
        }
        aec = null
        try {
            ns?.release()
        } catch (_: Throwable) {
        }
        ns = null
        fileThread?.let { t ->
            try {
                t.join(300)
            } catch (_: Throwable) {
            }
        }
        fileThread = null
        try {
            encoder?.stop()
            encoder?.release()
        } catch (_: Throwable) {
        }
        encoder = null
        aacOk = false
        synchronized(aacLock) { aacOut.reset() }
        feedThread?.let { t ->
            try {
                t.join(300)
            } catch (_: Throwable) {
            }
        }
        feedThread = null
        try {
            track?.pause()
        } catch (_: Throwable) {
        }
        try {
            track?.flush()
        } catch (_: Throwable) {
        }
        try {
            track?.release()
        } catch (_: Throwable) {
        }
        track = null
        ring.clear()
    }

    // -------------------------------------------------------------- pieces

    /** 16-bit mono PCM from one rate to another, carrying the fractional
     *  position so chunk boundaries do not click. */
    private fun resample(src: ByteArray, from: Int, to: Int): ByteArray {
        val n = src.size / 2
        if (n == 0) return ByteArray(0)
        val samples = ShortArray(n)
        val buf = java.nio.ByteBuffer.wrap(src).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        buf.asShortBuffer().get(samples)
        if (from == to) return src
        val step = from.toDouble() / to
        val outCount = floor(n / step).toInt()
        val out = ByteArray(outCount * 2)
        val ob = java.nio.ByteBuffer.wrap(out).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        var pos = 0.0
        for (i in 0 until outCount) {
            val idx = pos.toInt()
            val frac = pos - idx
            val a = samples[min(idx, n - 1)].toDouble()
            val b = samples[min(idx + 1, n - 1)].toDouble()
            val v = a + (b - a) * frac
            ob.putShort(v.coerceIn(-32768.0, 32767.0).toInt().toShort())
            pos += step
        }
        return out
    }

    /** A plain byte ring: the socket writes, the feeder reads, neither waits. */
    private class Ring(capacity: Int) {
        private val buffer = ByteArray(capacity)
        private var head = 0
        private var tail = 0
        private var size = 0

        @Synchronized
        fun write(src: ByteArray): Int {
            val room = buffer.size - size
            val count = min(room, src.size)
            var i = 0
            while (i < count) {
                buffer[(tail + i) % buffer.size] = src[i]
                i++
            }
            tail = (tail + count) % buffer.size
            size += count
            return count
        }

        @Synchronized
        fun read(dst: ByteArray, max: Int): Int {
            val count = min(max, size)
            var i = 0
            while (i < count) {
                dst[i] = buffer[(head + i) % buffer.size]
                i++
            }
            head = (head + count) % buffer.size
            size -= count
            return count
        }

        @Synchronized
        fun available(): Int = size

        @Synchronized
        fun clear() {
            head = 0
            tail = 0
            size = 0
        }
    }
}

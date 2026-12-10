package com.fasosoft.safelink

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaDataSource
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

/**
 * Lecture des enregistrements en langue nationale (issue #81, ADR 0022).
 *
 * L'interface envoie les enregistrements, déjà lus dans l'APK, dans l'ordre
 * où ils doivent être dits ; ils sont joués l'un après l'autre depuis la
 * mémoire, sans fichier écrit ni permission. `play` répond à la fin de la
 * lecture : vrai si tout a été lu, faux en cas d'erreur ou d'arrêt.
 */
class VoicePlayer private constructor(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var pending: MethodChannel.Result? = null

    private fun play(clips: List<ByteArray>, result: MethodChannel.Result) {
        stop()
        if (clips.isEmpty()) {
            result.success(true)
            return
        }
        pending = result
        playAt(clips, 0)
    }

    private fun playAt(clips: List<ByteArray>, index: Int) {
        if (index >= clips.size) {
            finish(true)
            return
        }
        val media = MediaPlayer()
        player = media
        try {
            media.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            media.setDataSource(BytesSource(clips[index]))
            media.setOnCompletionListener {
                it.release()
                if (player === it) {
                    player = null
                    // Courte pause entre deux phrases.
                    main.postDelayed({ if (pending != null) playAt(clips, index + 1) }, PAUSE_MS)
                }
            }
            media.setOnErrorListener { mp, _, _ ->
                mp.release()
                if (player === mp) {
                    player = null
                    finish(false)
                }
                true
            }
            media.setOnPreparedListener { it.start() }
            media.prepareAsync()
        } catch (e: IOException) {
            media.release()
            player = null
            finish(false)
        } catch (e: RuntimeException) {
            media.release()
            player = null
            finish(false)
        }
    }

    /**
     * Son court du verdict (choix du porteur du 10/12/2026). Muet quand le
     * téléphone est en silencieux ou en vibreur ; joué comme un son
     * d'interface, sans interrompre la voix. Répond à la fin du son.
     */
    private fun earcon(bytes: ByteArray?, result: MethodChannel.Result) {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (bytes == null || audio == null || audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) {
            result.success(false)
            return
        }
        val media = MediaPlayer()
        var answered = false
        fun answer(played: Boolean) {
            if (answered) return
            answered = true
            result.success(played)
        }
        try {
            media.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            media.setDataSource(BytesSource(bytes))
            media.setOnCompletionListener {
                it.release()
                answer(true)
            }
            media.setOnErrorListener { mp, _, _ ->
                mp.release()
                answer(false)
                true
            }
            media.setOnPreparedListener { it.start() }
            media.prepareAsync()
        } catch (e: IOException) {
            media.release()
            answer(false)
        } catch (e: RuntimeException) {
            media.release()
            answer(false)
        }
    }

    private fun stop() {
        main.removeCallbacksAndMessages(null)
        player?.let {
            try {
                it.stop()
            } catch (e: IllegalStateException) {
                // Pas encore prêt : release suffit.
            }
            it.release()
        }
        player = null
        finish(false)
    }

    private fun finish(complete: Boolean) {
        val result = pending ?: return
        pending = null
        result.success(complete)
    }

    /** Enregistrement lu depuis la mémoire. */
    private class BytesSource(private val bytes: ByteArray) : MediaDataSource() {
        override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
            if (position >= bytes.size) return -1
            val count = minOf(size.toLong(), bytes.size - position).toInt()
            System.arraycopy(bytes, position.toInt(), buffer, offset, count)
            return count
        }

        override fun getSize(): Long = bytes.size.toLong()

        override fun close() = Unit
    }

    companion object {
        private const val CHANNEL = "com.fasosoft.safelink/voix"
        private const val PAUSE_MS = 250L

        /** Ouvre le canal sur [messenger] ; renvoie de quoi le fermer. */
        fun register(messenger: BinaryMessenger, context: Context): () -> Unit {
            val voice = VoicePlayer(context.applicationContext)
            val channel = MethodChannel(messenger, CHANNEL)
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> voice.play(call.argument<List<ByteArray>>("clips") ?: emptyList(), result)
                    "earcon" -> voice.earcon(call.argument<ByteArray>("sound"), result)
                    "stop" -> {
                        voice.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
            return {
                voice.stop()
                channel.setMethodCallHandler(null)
            }
        }
    }
}

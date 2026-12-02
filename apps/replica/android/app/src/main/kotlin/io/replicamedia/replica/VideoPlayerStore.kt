package io.replicamedia.replica

import android.os.Handler
import android.os.Looper
import android.util.Log
import io.ymusic.player.PlaybackState
import io.ymusic.player.PlaybackConfig
import io.ymusic.player.mse.MsePlayer

internal class VideoPlayerStore(private val create: () -> MsePlayer) {
    var playbackConfig = PlaybackConfig(audioOnly = false)
    var onPipStateChanged: (() -> Unit)? = null
    var activePlaying: Boolean = false
        private set
    var activeAspectRatio: Float = 16f / 9f
        private set
    val isPipEligible: Boolean
        get() = !closed && owner != null && activePlaying

    private val main = Handler(Looper.getMainLooper())
    private var player: MsePlayer? = null
    private var owner: Any? = null
    private var closed = false
    private val expire = Runnable { if (owner == null) discard() }

    fun updatePipState(token: Any, playing: Boolean, aspectRatio: Float) {
        if (!owns(token)) return
        val clamped = if (aspectRatio.isFinite() && aspectRatio > 0f) aspectRatio else 16f / 9f
        val changed = activePlaying != playing || kotlin.math.abs(activeAspectRatio - clamped) > 0.01f
        activePlaying = playing
        activeAspectRatio = clamped
        if (changed) onPipStateChanged?.invoke()
    }

    fun togglePlayPause() {
        val current = player ?: return
        if (owner == null || closed) return
        if (activePlaying) current.pause() else current.play()
    }

    fun pauseActive() {
        val current = player ?: return
        if (owner == null || closed) return
        if (activePlaying) current.pause()
    }

    fun warmUp() {
        check(Looper.myLooper() == Looper.getMainLooper())
        if (closed || player != null) return
        player = create().also { it.init() }
        Log.i("ReplicaVideoTiming", "engine_created")
        main.postDelayed(expire, 60_000L)
    }

    fun acquire(token: Any): MsePlayer {
        check(!closed)
        warmUp()
        main.removeCallbacks(expire)
        val current = checkNotNull(player)
        if (owner != null) {
            current.pause()
            current.stop()
            current.setVideoSurface(null)
        }
        owner = token
        activePlaying = false
        activeAspectRatio = 16f / 9f
        onPipStateChanged?.invoke()
        if ((current.status.value.state as? PlaybackState.Error)?.error?.needReset == true) {
            current.reset()
        }
        return current
    }

    fun owns(token: Any): Boolean = owner === token && !closed

    fun release(token: Any) {
        if (!owns(token)) return
        owner = null
        activePlaying = false
        onPipStateChanged?.invoke()
        player?.pause()
        player?.stop()
        player?.setVideoSurface(null)
        main.postDelayed(expire, 60_000L)
    }

    fun close() {
        closed = true
        owner = null
        activePlaying = false
        onPipStateChanged?.invoke()
        main.removeCallbacks(expire)
        discard()
    }

    private fun discard() {
        player?.release()
        player = null
    }
}

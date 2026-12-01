package io.replicamedia.replica

import android.os.Handler
import android.os.Looper
import android.util.Log
import io.ymusic.player.PlaybackState
import io.ymusic.player.PlaybackConfig
import io.ymusic.player.mse.MsePlayer

internal class VideoPlayerStore(private val create: () -> MsePlayer) {
    var playbackConfig = PlaybackConfig(audioOnly = false)
    private val main = Handler(Looper.getMainLooper())
    private var player: MsePlayer? = null
    private var owner: Any? = null
    private var closed = false
    private val expire = Runnable { if (owner == null) discard() }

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
        if ((current.status.value.state as? PlaybackState.Error)?.error?.needReset == true) {
            current.reset()
        }
        return current
    }

    fun owns(token: Any): Boolean = owner === token && !closed

    fun release(token: Any) {
        if (!owns(token)) return
        owner = null
        player?.pause()
        player?.stop()
        player?.setVideoSurface(null)
        main.postDelayed(expire, 60_000L)
    }

    fun close() {
        closed = true
        owner = null
        main.removeCallbacks(expire)
        discard()
    }

    private fun discard() {
        player?.release()
        player = null
    }
}

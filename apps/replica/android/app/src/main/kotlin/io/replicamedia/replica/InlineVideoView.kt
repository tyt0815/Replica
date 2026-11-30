package io.replicamedia.replica

import android.content.Context
import android.graphics.Color
import android.graphics.SurfaceTexture
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.ymusic.mse.MseVideoSurface
import io.ymusic.player.PlayableItem
import io.ymusic.player.PlaybackConfig
import io.ymusic.player.PlaybackState
import io.ymusic.player.isPlaying
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.first
import kotlin.math.roundToInt

internal class InlineVideoView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    videoId: String,
    private val players: VideoPlayerStore,
) : PlatformView {
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val channel = MethodChannel(messenger, "$TYPE/$viewId")
    private var disposed = false
    private var playing = false
    private var videoAspect = 16f / 9f
    private var surfaceTexture: SurfaceTexture? = null
    private var surface: Surface? = null
    private val openedAt = SystemClock.elapsedRealtime()
    private var framesAtLoad = Int.MAX_VALUE
    private var firstFrameReported = false

    private val textureView = TextureView(context).apply {
        isOpaque = true
    }

    private val container = FrameLayout(context).apply {
        setBackgroundColor(Color.BLACK)
        addView(
            textureView,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
                Gravity.CENTER,
            ),
        )
        addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
            val w = right - left
            val h = bottom - top
            if (w != oldRight - oldLeft || h != oldBottom - oldTop) {
                updateTextureLayout(w, h)
            }
        }
    }

    private val msePlayer = players.acquire(this)

    init {
        require(VIDEO_ID.matches(videoId))
        textureView.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(st: SurfaceTexture, width: Int, height: Int) {
                if (disposed || !players.owns(this@InlineVideoView)) return
                reportViewport(width, height)
                if (surfaceTexture == null) {
                    surfaceTexture = st
                    val created = Surface(st)
                    surface = created
                    msePlayer.setVideoSurface(MseVideoSurface(created))
                } else if (st !== surfaceTexture) {
                    surfaceTexture?.let { kept ->
                        runCatching { textureView.setSurfaceTexture(kept) }
                    }
                }
            }

            override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, width: Int, height: Int) {
                if (!disposed && players.owns(this@InlineVideoView)) reportViewport(width, height)
            }

            override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean = disposed

            override fun onSurfaceTextureUpdated(st: SurfaceTexture) {
                if (!disposed && players.owns(this@InlineVideoView) && !firstFrameReported && msePlayer.presentedFrames() > framesAtLoad) {
                    firstFrameReported = true
                    Log.i("ReplicaVideoTiming", "first_frame_ms=${SystemClock.elapsedRealtime() - openedAt}")
                }
            }
        }

        channel.setMethodCallHandler { call, result ->
            main.post {
                if (disposed || !players.owns(this@InlineVideoView)) {
                    result.success(null)
                    return@post
                }
                when (call.method) {
                    "play" -> {
                        msePlayer.play()
                        result.success(null)
                    }
                    "pause" -> {
                        msePlayer.pause()
                        result.success(null)
                    }
                    "seek" -> {
                        val ms = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                        msePlayer.seekTo(ms)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        scope.launch {
            msePlayer.status.collect { status ->
                if (disposed || !players.owns(this@InlineVideoView)) return@collect
                val error = (status.state as? PlaybackState.Error)?.error
                if (error != null) android.util.Log.e("ReplicaVideo", "${error.code}: ${error.message}", error.cause)
                val next = status.state.isPlaying()
                if (next != playing) {
                    playing = next
                    channel.invokeMethod("playback", playing)
                }
                val size = status.videoSize
                if (size != null && size.width > 0 && size.height > 0) {
                    val ratio = size.width.toFloat() / size.height.toFloat()
                    if (kotlin.math.abs(ratio - videoAspect) > 0.01f) {
                        videoAspect = ratio
                        updateTextureLayout(container.width, container.height)
                    }
                }
            }
        }

        scope.launch {
            msePlayer.status.first { it.state.readyToLoad }
            if (disposed || !players.owns(this@InlineVideoView)) return@launch
            Log.i("ReplicaVideoTiming", "engine_ready_ms=${SystemClock.elapsedRealtime() - openedAt}")
            framesAtLoad = msePlayer.presentedFrames()
            msePlayer.load(
                source = PlayableItem.YtMedia(videoId = videoId),
                startPositionMs = 0L,
                playWhenReady = true,
                config = PlaybackConfig(audioOnly = false),
            )
        }
    }

    private fun reportViewport(width: Int, height: Int) {
        if (disposed || !players.owns(this)) return
        val density = textureView.resources.displayMetrics.density
        if (width <= 0 || height <= 0 || density <= 0f) return
        msePlayer.setViewport((width / density).roundToInt(), (height / density).roundToInt())
    }

    private fun updateTextureLayout(containerWidth: Int, containerHeight: Int) {
        if (containerWidth <= 0 || containerHeight <= 0 || videoAspect <= 0f) return
        val containerAspect = containerWidth.toFloat() / containerHeight.toFloat()
        val targetWidth: Int
        val targetHeight: Int
        if (containerAspect > videoAspect) {
            targetHeight = containerHeight
            targetWidth = (containerHeight * videoAspect).roundToInt().coerceAtLeast(1)
        } else {
            targetWidth = containerWidth
            targetHeight = (containerWidth / videoAspect).roundToInt().coerceAtLeast(1)
        }
        val lp = textureView.layoutParams as? FrameLayout.LayoutParams
        if (lp == null || lp.width != targetWidth || lp.height != targetHeight) {
            textureView.layoutParams = FrameLayout.LayoutParams(targetWidth, targetHeight, Gravity.CENTER)
        }
        reportViewport(targetWidth, targetHeight)
    }

    override fun getView(): View = container

    override fun dispose() {
        if (disposed) return
        disposed = true
        scope.cancel()
        channel.setMethodCallHandler(null)
        textureView.surfaceTextureListener = null
        players.release(this)
        surface?.release()
        surface = null
        surfaceTexture?.release()
        surfaceTexture = null
        (container.parent as? ViewGroup)?.removeView(container)
    }

    class Factory(
        private val messenger: BinaryMessenger,
        private val players: VideoPlayerStore,
    ) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
            val videoId = (args as? Map<*, *>)?.get("video_id") as? String ?: ""
            require(VIDEO_ID.matches(videoId))
            return InlineVideoView(context, messenger, viewId, videoId, players)
        }
    }
    companion object {
        const val TYPE = "io.replicamedia.replica/inline-video"
        private val VIDEO_ID = Regex("[A-Za-z0-9_-]{11}")
    }
}

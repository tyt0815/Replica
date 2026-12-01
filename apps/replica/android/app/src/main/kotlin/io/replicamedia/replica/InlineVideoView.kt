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
import io.ymusic.player.VideoQualityState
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
    private val requestedDefaultQuality: String? = null,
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
    private var endedReported = false
    private var config = players.playbackConfig
    private var settingSequence = maxOf(config.preferVideoQuality.second, config.preferCaptionLanguage.second)
    private var manualQualityOverride = false
    private var defaultQualityApplied = false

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
                        val progress = msePlayer.progress.value
                        if (progress.seekable) {
                            val requested = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                            val ms = if (progress.durationMs > 0L) requested.coerceAtMost(progress.durationMs) else requested
                            msePlayer.seekTo(progress.mediaSeekMs(ms))
                        }
                        result.success(null)
                    }
                    "state" -> result.success(playerState())
                    "setSpeed" -> {
                        val speed = call.argument<Number>("speed")?.toFloat()
                        if (speed == null || !speed.isFinite() || speed !in 0.25f..2f) {
                            result.error("invalid_speed", "재생 속도는 0.25배에서 2배 사이여야 합니다.", null)
                        } else {
                            applyConfig(config.copy(speed = speed), persist = call.argument<Boolean>("temporary") != true)
                            result.success(playerState())
                        }
                    }
                    "setQuality" -> {
                        val quality = call.argument<String>("quality").orEmpty()
                        if (quality != VideoQualityState.AUTO && qualityOptions().none { it.quality == quality }) {
                            result.error("unavailable_quality", "이 영상에서 지원하지 않는 화질입니다.", null)
                        } else {
                            manualQualityOverride = true
                            applyConfig(config.copy(preferVideoQuality = quality to ++settingSequence))
                            result.success(playerState())
                        }
                    }
                    "setCaption" -> {
                        val id = call.argument<String>("id")
                        val track = msePlayer.captions.value.tracks.firstOrNull { it.id == id || it.languageCode == id }
                        if (id != null && track == null) {
                            result.error("unavailable_caption", "이 영상에서 지원하지 않는 자막입니다.", null)
                        } else {
                            applyConfig(if (track == null) config.copy(captionVisible = false) else config.copy(
                                captionVisible = true,
                                preferCaptionLanguage = track.id to ++settingSequence,
                            ))
                            result.success(playerState())
                        }
                    }
                    "setCaptionsEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        if (enabled && msePlayer.captions.value.tracks.isEmpty()) {
                            result.error("unavailable_caption", "이 영상에는 사용할 수 있는 자막이 없습니다.", null)
                        } else {
                            applyConfig(config.copy(captionVisible = enabled))
                            result.success(playerState())
                        }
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
                val ended = (status.state as? PlaybackState.Prepared)?.ended == true
                val next = status.state.isPlaying() && !ended
                if (next != playing) {
                    playing = next
                    players.updatePipState(this@InlineVideoView, playing, videoAspect)
                    channel.invokeMethod("playback", playing)
                }
                emitState()
                if (ended && !endedReported) {
                    endedReported = true
                    channel.invokeMethod("ended", null)
                } else if (!ended) {
                    endedReported = false
                }
                val size = status.videoSize
                if (size != null && size.width > 0 && size.height > 0) {
                    val ratio = size.width.toFloat() / size.height.toFloat()
                    if (kotlin.math.abs(ratio - videoAspect) > 0.01f) {
                        videoAspect = ratio
                        players.updatePipState(this@InlineVideoView, playing, videoAspect)
                        updateTextureLayout(container.width, container.height)
                    }
                }
            }
        }

        scope.launch { msePlayer.progress.collect { emitState() } }
        scope.launch {
            msePlayer.videoQuality.collect {
                applyDefaultQualityFallbackIfNeeded()
                emitState()
            }
        }
        scope.launch { msePlayer.captions.collect { emitState() } }
        scope.launch { msePlayer.captionLines.collect { emitState() } }

        scope.launch {
            msePlayer.status.first { it.state.readyToLoad }
            if (disposed || !players.owns(this@InlineVideoView)) return@launch
            Log.i("ReplicaVideoTiming", "engine_ready_ms=${SystemClock.elapsedRealtime() - openedAt}")
            framesAtLoad = msePlayer.presentedFrames()
            if (!requestedDefaultQuality.isNullOrBlank()) {
                config = config.copy(preferVideoQuality = requestedDefaultQuality to ++settingSequence)
            }
            msePlayer.load(
                source = PlayableItem.YtMedia(videoId = videoId),
                startPositionMs = 0L,
                playWhenReady = true,
                config = config,
            )
        }
    }

    private fun applyDefaultQualityFallbackIfNeeded() {
        if (manualQualityOverride || defaultQualityApplied) return
        val preferred = requestedDefaultQuality?.takeIf { it.isNotBlank() } ?: return
        if (preferred == VideoQualityState.AUTO) {
            defaultQualityApplied = true
            return
        }
        val available = qualityOptions().filter { it.quality != VideoQualityState.AUTO }
        if (available.isEmpty()) return
        defaultQualityApplied = true
        val resolved = resolvePreferredQuality(preferred, available.map { it.quality })
        if (resolved != null && resolved != config.preferVideoQuality.first) {
            applyConfig(config.copy(preferVideoQuality = resolved to ++settingSequence), persist = false)
        }
    }

    private fun resolvePreferredQuality(preferred: String, available: List<String>): String? {
        if (preferred in available) return preferred
        val targetHeight = VideoQualityState.heightForQuality(preferred) ?: return null
        val ranked = available.mapNotNull { id ->
            VideoQualityState.heightForQuality(id)?.let { h -> id to h }
        }
        if (ranked.isEmpty()) return null
        val descending = ranked.filter { it.second <= targetHeight }.maxByOrNull { it.second }
        return (descending ?: ranked.minByOrNull { it.second })?.first
    }

    private fun qualityOptions() = msePlayer.videoQuality.value.options.filter {
        it.quality != VideoQualityState.AUDIO_ONLY &&
            (VideoQualityState.heightForQuality(it.quality)?.let { height -> height <= 2160 } ?: true)
    }

    private fun applyConfig(next: PlaybackConfig, persist: Boolean = true) {
        config = next
        if (persist) players.playbackConfig = next
        msePlayer.setConfig(next)
        emitState()
    }

    private fun emitState() {
        if (!disposed && players.owns(this)) channel.invokeMethod("state", playerState())
    }

    private fun playerState(): Map<String, Any?> {
        val status = msePlayer.status.value
        val progress = msePlayer.progress.value
        val quality = msePlayer.videoQuality.value
        val captions = msePlayer.captions.value
        val prepared = status.state as? PlaybackState.Prepared
        return mapOf(
            "playing" to (status.state.isPlaying() && prepared?.ended != true),
            "isLive" to (status.live || progress.isLive),
            "positionMs" to progress.positionMs,
            "durationMs" to progress.durationMs.coerceAtLeast(0L),
            "bufferedPositionMs" to progress.bufferedPositionMs,
            "seekable" to progress.seekable,
            "buffering" to (prepared?.buffering ?: (status.state !is PlaybackState.Error && !firstFrameReported)),
            "ended" to (prepared?.ended == true),
            "speed" to config.speed.toDouble(),
            "quality" to config.preferVideoQuality.first,
            "actualQuality" to quality.actualQuality,
            "qualities" to qualityOptions().map { mapOf("id" to it.quality, "label" to it.label) },
            "captionsEnabled" to (config.captionVisible && captions.tracks.isNotEmpty()),
            "captionId" to captions.selectedLanguage,
            "captionTracks" to captions.tracks.map { mapOf(
                "id" to it.id,
                "languageCode" to it.languageCode,
                "label" to it.displayName,
                "automatic" to (it.kind == "asr"),
            ) },
            "captionLines" to msePlayer.captionLines.value.map { mapOf("id" to it.id, "text" to it.text) },
            "error" to status.error?.message,
        )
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
            val map = args as? Map<*, *>
            val videoId = map?.get("video_id") as? String ?: ""
            val preferredQuality = map?.get("preferred_quality") as? String
            require(VIDEO_ID.matches(videoId))
            return InlineVideoView(context, messenger, viewId, videoId, players, preferredQuality)
        }
    }
    companion object {
        const val TYPE = "io.replicamedia.replica/inline-video"
        private val VIDEO_ID = Regex("[A-Za-z0-9_-]{11}")
    }
}

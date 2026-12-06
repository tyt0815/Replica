package io.replicamedia.replica

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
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
    private val context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    videoId: String,
    private val players: VideoPlayerStore,
    private val textureRegistry: TextureRegistry,
    private val requestedDefaultQuality: String? = null,
    private val initialStartPositionMs: Long = 0L,
    private val onKeepScreenOnChanged: (Boolean) -> Unit = {},
) {
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val channel = MethodChannel(messenger, "$TYPE/$viewId")
    private var disposed = false
    private var playing = false
    private var videoAspect = 16f / 9f
    private var lastViewportWidthDp = 0
    private var lastViewportHeightDp = 0
    private val textureEntry: TextureRegistry.SurfaceTextureEntry =
        textureRegistry.createSurfaceTexture().apply {
            surfaceTexture().setDefaultBufferSize(1920, 1080)
        }
    private var surface: Surface? = Surface(textureEntry.surfaceTexture())
    private val openedAt = SystemClock.elapsedRealtime()
    private var framesAtLoad = Int.MAX_VALUE
    private var firstFrameReported = false
    private var endedReported = false
    private var config = players.playbackConfig
    private var settingSequence = maxOf(config.preferVideoQuality.second, config.preferCaptionLanguage.second)
    private var manualQualityOverride = false
    private var defaultQualityApplied = false
    private var loadStarted = false
    private var qualitySnapshotBeforeLoad: VideoQualityState? = null
    private var emittedState: Map<String, Any?> = emptyMap()

    private val msePlayer = players.acquire(this)

    fun textureId(): Long = textureEntry.id()

    init {
        require(VIDEO_ID.matches(videoId))
        surface?.let { created ->
            msePlayer.setVideoSurface(MseVideoSurface(created))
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
                    "setViewport" -> {
                        val widthDp = call.argument<Number>("widthDp")?.toInt() ?: 0
                        val heightDp = call.argument<Number>("heightDp")?.toInt() ?: 0
                        reportViewportDp(widthDp, heightDp)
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
                val ended = (status.state as? PlaybackState.Prepared)?.ended == true
                val next = status.state.isPlaying() && !ended
                if (next != playing) {
                    playing = next
                    onKeepScreenOnChanged(playing)
                    players.updatePipState(this@InlineVideoView, playing, videoAspect)
                    channel.invokeMethod("playback", playing)
                }
                if (!firstFrameReported && msePlayer.presentedFrames() > framesAtLoad) {
                    firstFrameReported = true
                    Log.i("ReplicaVideoTiming", "first_frame_ms=${SystemClock.elapsedRealtime() - openedAt}")
                }
                val size = status.videoSize
                if (size != null && size.width > 0 && size.height > 0) {
                    val ratio = size.width.toFloat() / size.height.toFloat()
                    if (kotlin.math.abs(ratio - videoAspect) > 0.01f) {
                        videoAspect = ratio
                        players.updatePipState(this@InlineVideoView, playing, videoAspect)
                    }
                }
                emitState()
                if (ended && !endedReported) {
                    endedReported = true
                    channel.invokeMethod("ended", null)
                } else if (!ended) {
                    endedReported = false
                }
            }
        }

        scope.launch { msePlayer.progress.collect { emitProgress() } }
        scope.launch {
            msePlayer.videoQuality.collect { qualityState ->
                if (loadStarted && qualityState !== qualitySnapshotBeforeLoad) {
                    applyDefaultQualityFallbackIfNeeded()
                }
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
            ensureInitialViewport()
            if (!requestedDefaultQuality.isNullOrBlank()) {
                config = config.copy(preferVideoQuality = requestedDefaultQuality to ++settingSequence)
            }
            qualitySnapshotBeforeLoad = msePlayer.videoQuality.value
            loadStarted = true
            msePlayer.load(
                source = PlayableItem.YtMedia(videoId = videoId),
                startPositionMs = initialStartPositionMs,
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

    private fun emitProgress() {
        if (disposed || !players.owns(this)) return
        if (emittedState.isEmpty()) {
            emitState()
            return
        }
        val status = msePlayer.status.value
        val progress = msePlayer.progress.value
        val nextPosition = progress.positionMs
        val nextDuration = progress.durationMs.coerceAtLeast(0L)
        val nextBuffered = progress.bufferedPositionMs
        val nextSeekable = progress.seekable
        val nextLive = status.live || progress.isLive
        val changes = LinkedHashMap<String, Any?>(5)
        if (emittedState["positionMs"] != nextPosition) changes["positionMs"] = nextPosition
        if (emittedState["durationMs"] != nextDuration) changes["durationMs"] = nextDuration
        if (emittedState["bufferedPositionMs"] != nextBuffered) changes["bufferedPositionMs"] = nextBuffered
        if (emittedState["seekable"] != nextSeekable) changes["seekable"] = nextSeekable
        if (emittedState["isLive"] != nextLive) changes["isLive"] = nextLive
        if (changes.isEmpty()) return
        val updated = LinkedHashMap(emittedState)
        updated.putAll(changes)
        emittedState = updated
        channel.invokeMethod("state", changes)
    }

    private fun emitState() {
        if (disposed || !players.owns(this)) return
        val state = playerState()
        val changes = state.filter { (key, value) -> !emittedState.containsKey(key) || emittedState[key] != value }
        emittedState = state
        if (changes.isNotEmpty()) channel.invokeMethod("state", changes)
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
            "textureId" to textureEntry.id(),
            "videoAspect" to videoAspect.toDouble(),
            "error" to status.error?.message,
        )
    }

    private fun ensureInitialViewport() {
        if (lastViewportWidthDp > 0 && lastViewportHeightDp > 0) {
            msePlayer.setViewport(lastViewportWidthDp, lastViewportHeightDp)
            return
        }
        val dm = context.resources.displayMetrics
        val density = dm.density.takeIf { it > 0f } ?: 1f
        val widthDp = (dm.widthPixels / density).roundToInt().coerceAtLeast(360)
        val heightDp = (widthDp * 9f / 16f).roundToInt().coerceAtLeast(202)
        msePlayer.setViewport(widthDp, heightDp)
    }

    private fun reportViewportDp(widthDp: Int, heightDp: Int) {
        if (disposed || !players.owns(this)) return
        if (widthDp <= 0 || heightDp <= 0) return
        if (widthDp == lastViewportWidthDp && heightDp == lastViewportHeightDp) return
        lastViewportWidthDp = widthDp
        lastViewportHeightDp = heightDp
        msePlayer.setViewport(widthDp, heightDp)
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        if (playing) {
            playing = false
            onKeepScreenOnChanged(false)
        }
        scope.cancel()
        channel.setMethodCallHandler(null)
        players.release(this)
        surface?.release()
        surface = null
        textureEntry.release()
    }

    companion object {
        const val TYPE = "io.replicamedia.replica/inline-video"
        const val HOST_CHANNEL = "io.replicamedia.replica/inline-video-host"
        internal val VIDEO_ID = Regex("[A-Za-z0-9_-]{11}")
    }
}

internal class InlineVideoHost(
    private val context: Context,
    private val messenger: BinaryMessenger,
    private val players: VideoPlayerStore,
    private val textureRegistry: TextureRegistry,
    private val onKeepScreenOnChanged: (Boolean) -> Unit,
) {
    private val hostChannel = MethodChannel(messenger, InlineVideoView.HOST_CHANNEL)
    private val controllers = LinkedHashMap<Int, InlineVideoView>()

    init {
        hostChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "create" -> {
                    val viewId = call.argument<Number>("view_id")?.toInt()
                    val videoId = call.argument<String>("video_id").orEmpty()
                    val preferredQuality = call.argument<String>("preferred_quality")
                    val startPositionMs = (call.argument<Number>("start_position_ms")?.toLong() ?: 0L).coerceAtLeast(0L)
                    if (viewId == null || !InlineVideoView.VIDEO_ID.matches(videoId)) {
                        result.error("invalid_args", "올바른 영상 ID가 필요합니다.", null)
                        return@setMethodCallHandler
                    }
                    controllers.remove(viewId)?.dispose()
                    val controller = InlineVideoView(
                        context = context,
                        messenger = messenger,
                        viewId = viewId,
                        videoId = videoId,
                        players = players,
                        textureRegistry = textureRegistry,
                        requestedDefaultQuality = preferredQuality,
                        initialStartPositionMs = startPositionMs,
                        onKeepScreenOnChanged = onKeepScreenOnChanged,
                    )
                    controllers[viewId] = controller
                    result.success(controller.textureId())
                }
                "dispose" -> {
                    val viewId = call.argument<Number>("view_id")?.toInt()
                    if (viewId != null) {
                        controllers.remove(viewId)?.dispose()
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun disposeAll() {
        hostChannel.setMethodCallHandler(null)
        val active = controllers.values.toList()
        controllers.clear()
        for (controller in active) {
            controller.dispose()
        }
        onKeepScreenOnChanged(false)
    }
}

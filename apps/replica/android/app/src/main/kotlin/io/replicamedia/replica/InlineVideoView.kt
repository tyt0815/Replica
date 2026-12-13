package io.replicamedia.replica

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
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
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

internal class InlineVideoView(
    private val context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    private val videoId: String,
    private val players: VideoPlayerStore,
    private val textureRegistry: TextureRegistry,
    private val requestedDefaultQuality: String? = null,
    private var wifiDefaultQuality: String? = null,
    private var mobileDefaultQuality: String? = null,
    private val initialStartPositionMs: Long = 0L,
    private val onKeepScreenOnChanged: (Boolean) -> Unit = {},
) {
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val channel = MethodChannel(messenger, "$TYPE/$viewId")
    private val connectivityManager =
        context.getSystemService(ConnectivityManager::class.java)
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var disposed = false
    private var playing = false
    private var userPaused = false
    private var videoAspect = 16f / 9f
    private var lastViewportWidthDp = 0
    private var lastViewportHeightDp = 0
    private var lastViewportDensity = 0f
    private val textureEntry: TextureRegistry.SurfaceTextureEntry =
        textureRegistry.createSurfaceTexture().apply {
            surfaceTexture().setDefaultBufferSize(1920, 1080)
        }
    private var surface: Surface? = Surface(textureEntry.surfaceTexture())
    private val openedAt = SystemClock.elapsedRealtime()
    private var framesAtLoad = Int.MAX_VALUE
    private var firstFrameReported = false
    private var endedReported = false
    private var lastKnownPositionMs = initialStartPositionMs
    private var config = players.playbackConfig
    private var settingSequence = maxOf(config.preferVideoQuality.second, config.preferCaptionLanguage.second)
    private var qualityMode: String = resolveInitialQualityMode()
    private var defaultQualityApplied = false
    private var loadStarted = false
    private var qualitySnapshotBeforeLoad: VideoQualityState? = null
    private var emittedState: Map<String, Any?> = emptyMap()
    private var qualitySwitchGraceUntilMs = 0L
    private var resumeAfterQualitySwitch = false
    private var viewportQualityJob: Job? = null
    private var retryJob: Job? = null
    private var networkSwitchWatchdogJob: Job? = null
    private var retryAttempts = 0
    private var waitingForNetwork = false
    private var retryStatusMessage: String? = null
    private var lastKnownWifi: Boolean? = null

    private val msePlayer = players.acquire(this)

    fun textureId(): Long = textureEntry.id()

    init {
        require(VIDEO_ID.matches(videoId))
        surface?.let { created ->
            msePlayer.setVideoSurface(MseVideoSurface(created))
        }
        lastKnownWifi = readWifiState()
        registerNetworkCallback()

        channel.setMethodCallHandler { call, result ->
            main.post {
                if (disposed || !players.owns(this@InlineVideoView)) {
                    result.success(null)
                    return@post
                }
                when (call.method) {
                    "play" -> {
                        userPaused = false
                        msePlayer.play()
                        result.success(null)
                    }
                    "pause" -> {
                        userPaused = true
                        resumeAfterQualitySwitch = false
                        msePlayer.pause()
                        result.success(null)
                    }
                    "seek" -> {
                        val progress = msePlayer.progress.value
                        if (progress.seekable) {
                            val requested = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                            val ms = if (progress.durationMs > 0L) requested.coerceAtMost(progress.durationMs) else requested
                            lastKnownPositionMs = ms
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
                        val isSpecial = quality == VideoQualityPolicy.AUTO ||
                            quality == VideoQualityPolicy.AUTO_RESOLUTION
                        if (!isSpecial && qualityOptions().none { it.quality == quality }) {
                            result.error("unavailable_quality", "이 영상에서 지원하지 않는 화질입니다.", null)
                        } else {
                            qualityMode = quality
                            defaultQualityApplied = true
                            applyCurrentQualityMode(smooth = true, persist = quality != VideoQualityPolicy.AUTO_RESOLUTION)
                            result.success(playerState())
                        }
                    }
                    "setNetworkQualities" -> {
                        wifiDefaultQuality = call.argument<String>("wifi_quality")
                        mobileDefaultQuality = call.argument<String>("mobile_quality")
                        result.success(null)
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
                        val dpr = call.argument<Number>("dpr")?.toFloat() ?: 0f
                        reportViewportDp(widthDp, heightDp, dpr)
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
                if (error != null) {
                    Log.e("ReplicaVideo", "${error.code}: ${error.message}", error.cause)
                    handlePlaybackError()
                } else if (status.state is PlaybackState.Prepared) {
                    clearRetryState()
                }
                val prepared = status.state as? PlaybackState.Prepared
                val ended = prepared?.ended == true
                val next = status.state.isPlaying() && !ended
                val nowMs = SystemClock.elapsedRealtime()
                if (resumeAfterQualitySwitch) {
                    if (nowMs >= qualitySwitchGraceUntilMs) {
                        resumeAfterQualitySwitch = false
                    } else if (!next && !userPaused && prepared != null && !ended) {
                        msePlayer.play()
                    }
                }
                if (next != playing) {
                    playing = next
                    onKeepScreenOnChanged(playing)
                    players.updatePipState(this@InlineVideoView, playing, videoAspect)
                    channel.invokeMethod("playback", playing)
                }
                if (!firstFrameReported && msePlayer.presentedFrames() > framesAtLoad) {
                    firstFrameReported = true
                    clearRetryState()
                    Log.i("ReplicaVideoTiming", "first_frame_ms=${SystemClock.elapsedRealtime() - openedAt}")
                }
                val size = status.videoSize
                if (size != null && size.width > 0 && size.height > 0) {
                    val ratio = size.width.toFloat() / size.height.toFloat()
                    if (kotlin.math.abs(ratio - videoAspect) > 0.01f) {
                        videoAspect = ratio
                        players.updatePipState(this@InlineVideoView, playing, videoAspect)
                        if (qualityMode == VideoQualityPolicy.AUTO_RESOLUTION && loadStarted) {
                            applyCurrentQualityMode(smooth = true, persist = false)
                        }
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
                    applyDefaultQualityIfNeeded()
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
            val initialPlayerQuality = resolveInitialPlayerQuality()
            if (initialPlayerQuality != null) {
                config = config.copy(preferVideoQuality = initialPlayerQuality to ++settingSequence)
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

    private fun resolveInitialQualityMode(): String {
        val onWifi = readWifiState()
        val byNetwork = when (onWifi) {
            true -> wifiDefaultQuality
            false -> mobileDefaultQuality
            null -> null
        }
        return byNetwork?.takeIf { it.isNotBlank() }
            ?: requestedDefaultQuality?.takeIf { it.isNotBlank() }
            ?: VideoQualityPolicy.AUTO
    }

    private fun resolveInitialPlayerQuality(): String? = when (qualityMode) {
        VideoQualityPolicy.AUTO -> VideoQualityPolicy.AUTO
        VideoQualityPolicy.AUTO_RESOLUTION -> VideoQualityPolicy.resolveForViewport(
            widthDp = effectiveViewportWidthDp(),
            heightDp = effectiveViewportHeightDp(),
            density = currentDensity(),
            available = STANDARD_QUALITIES,
            videoAspect = videoAspect,
        ) ?: VideoQualityPolicy.AUTO
        else -> qualityMode
    }

    private fun hasActiveInternet(): Boolean {
        val cm = connectivityManager ?: return true
        val active = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(active) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    private fun readWifiState(): Boolean? {
        val cm = connectivityManager ?: return null
        val active = cm.activeNetwork ?: return null
        val caps = cm.getNetworkCapabilities(active) ?: return null
        if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) return null
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
    }

    private fun registerNetworkCallback() {
        val cm = connectivityManager ?: return
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                main.post { onNetworkStateChanged() }
            }

            override fun onLost(network: Network) {
                main.post { onNetworkStateChanged() }
            }

            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
                main.post { onNetworkStateChanged() }
            }
        }
        networkCallback = callback
        runCatching { cm.registerDefaultNetworkCallback(callback) }
            .onFailure { networkCallback = null }
    }

    private fun onNetworkStateChanged() {
        if (disposed || !players.owns(this)) return
        val hasInternet = hasActiveInternet()
        val nowWifi = readWifiState()
        val switchedNetwork = lastKnownWifi != null && nowWifi != null && nowWifi != lastKnownWifi
        if (nowWifi != null) {
            lastKnownWifi = nowWifi
        }

        if (switchedNetwork) {
            val nextDefault = if (nowWifi == true) wifiDefaultQuality else mobileDefaultQuality
            if (!nextDefault.isNullOrBlank() && nextDefault != qualityMode) {
                qualityMode = nextDefault
                defaultQualityApplied = false
                applyCurrentQualityMode(smooth = true, persist = false)
            }
            if (msePlayer.status.value.state is PlaybackState.Error) {
                retryAttempts = 0
                waitingForNetwork = false
                retryStatusMessage = "네트워크 전환 감지 — 다시 연결 중..."
                emitState()
                triggerReload()
            } else if (loadStarted && !firstFrameReported) {
                networkSwitchWatchdogJob?.cancel()
                networkSwitchWatchdogJob = scope.launch {
                    delay(2500L)
                    if (disposed || !players.owns(this@InlineVideoView) || firstFrameReported) return@launch
                    if (hasActiveInternet()) {
                        retryStatusMessage = "네트워크 전환 감지 — 다시 연결 중..."
                        emitState()
                        triggerReload()
                    }
                }
            }
            return
        }

        if (hasInternet && waitingForNetwork) {
            waitingForNetwork = false
            retryAttempts = 0
            retryStatusMessage = "네트워크 다시 연결 중..."
            emitState()
            triggerReload()
        }
    }

    private fun handlePlaybackError() {
        if (disposed || !players.owns(this) || !loadStarted) return
        if (!hasActiveInternet()) {
            waitingForNetwork = true
            retryJob?.cancel()
            retryStatusMessage = "네트워크 연결을 기다리는 중..."
            emitState()
            return
        }
        if (retryAttempts >= RETRY_DELAYS_MS.size) {
            retryStatusMessage = null
            emitState()
            return
        }
        val delayMs = RETRY_DELAYS_MS[retryAttempts]
        retryAttempts++
        retryStatusMessage = "네트워크 연결을 다시 시도하는 중..."
        emitState()
        retryJob?.cancel()
        retryJob = scope.launch {
            delay(delayMs)
            if (disposed || !players.owns(this@InlineVideoView)) return@launch
            if (!hasActiveInternet()) {
                waitingForNetwork = true
                retryStatusMessage = "네트워크 연결을 기다리는 중..."
                emitState()
                return@launch
            }
            triggerReload()
        }
    }

    private fun triggerReload() {
        if (disposed || !players.owns(this) || !loadStarted) return
        retryJob?.cancel()
        networkSwitchWatchdogJob?.cancel()
        val resumeAt = lastKnownPositionMs.coerceAtLeast(0L)
        framesAtLoad = msePlayer.presentedFrames()
        msePlayer.load(
            source = PlayableItem.YtMedia(videoId = videoId),
            startPositionMs = resumeAt,
            playWhenReady = !userPaused,
            config = config,
        )
    }

    private fun clearRetryState() {
        retryJob?.cancel()
        retryJob = null
        networkSwitchWatchdogJob?.cancel()
        networkSwitchWatchdogJob = null
        retryAttempts = 0
        waitingForNetwork = false
        if (retryStatusMessage != null) {
            retryStatusMessage = null
            emitState()
        }
    }

    private fun applyDefaultQualityIfNeeded() {
        if (defaultQualityApplied && qualityMode != VideoQualityPolicy.AUTO_RESOLUTION) return
        val available = qualityOptions().map { it.quality }.filter { it != VideoQualityPolicy.AUTO }
        if (available.isEmpty()) return
        defaultQualityApplied = true
        applyCurrentQualityMode(smooth = firstFrameReported, persist = false)
    }

    private fun applyCurrentQualityMode(smooth: Boolean, persist: Boolean) {
        val available = qualityOptions().map { it.quality }
        val resolved = when (qualityMode) {
            VideoQualityPolicy.AUTO -> VideoQualityPolicy.AUTO
            VideoQualityPolicy.AUTO_RESOLUTION -> VideoQualityPolicy.resolveForViewport(
                widthDp = effectiveViewportWidthDp(),
                heightDp = effectiveViewportHeightDp(),
                density = currentDensity(),
                available = if (available.isNotEmpty()) available else STANDARD_QUALITIES,
                videoAspect = videoAspect,
            ) ?: VideoQualityPolicy.AUTO
            else -> VideoQualityPolicy.resolvePreferred(qualityMode, available)
                ?: if (available.isEmpty()) qualityMode else return
        }
        if (resolved == config.preferVideoQuality.first) {
            emitState()
            return
        }
        if (smooth && firstFrameReported) {
            val wasPlaying = playing || msePlayer.status.value.state.isPlaying()
            if (wasPlaying && !userPaused) {
                resumeAfterQualitySwitch = true
                qualitySwitchGraceUntilMs = SystemClock.elapsedRealtime() + QUALITY_SWITCH_GRACE_MS
            }
        }
        applyConfig(
            config.copy(preferVideoQuality = resolved to ++settingSequence),
            persist = persist,
        )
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
        if (nextPosition > 0L) lastKnownPositionMs = nextPosition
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
        val inQualityGrace = firstFrameReported &&
            SystemClock.elapsedRealtime() < qualitySwitchGraceUntilMs &&
            retryStatusMessage == null
        val isBuffering = when {
            retryStatusMessage != null -> true
            inQualityGrace -> false
            else -> prepared?.buffering ?: (status.state !is PlaybackState.Error && !firstFrameReported)
        }
        return mapOf(
            "playing" to (status.state.isPlaying() && prepared?.ended != true),
            "isLive" to (status.live || progress.isLive),
            "positionMs" to progress.positionMs,
            "durationMs" to progress.durationMs.coerceAtLeast(0L),
            "bufferedPositionMs" to progress.bufferedPositionMs,
            "seekable" to progress.seekable,
            "buffering" to isBuffering,
            "ended" to (prepared?.ended == true),
            "speed" to config.speed.toDouble(),
            "quality" to qualityMode,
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
            "error" to (retryStatusMessage ?: status.error?.message),
        )
    }

    private fun currentDensity(): Float =
        lastViewportDensity.takeIf { it.isFinite() && it > 0f }
            ?: context.resources.displayMetrics.density.takeIf { it > 0f }
            ?: 1f

    private fun effectiveViewportWidthDp(): Int {
        if (lastViewportWidthDp > 0) return lastViewportWidthDp
        val dm = context.resources.displayMetrics
        return (dm.widthPixels / currentDensity()).roundToInt().coerceAtLeast(360)
    }

    private fun effectiveViewportHeightDp(): Int {
        if (lastViewportHeightDp > 0) return lastViewportHeightDp
        return (effectiveViewportWidthDp() * 9f / 16f).roundToInt().coerceAtLeast(202)
    }

    private fun ensureInitialViewport() {
        msePlayer.setViewport(effectiveViewportWidthDp(), effectiveViewportHeightDp())
    }

    private fun reportViewportDp(widthDp: Int, heightDp: Int, density: Float = 0f) {
        if (disposed || !players.owns(this)) return
        if (widthDp <= 0 || heightDp <= 0) return
        val nextDensity = if (density.isFinite() && density > 0f) density else lastViewportDensity
        val densityChanged = kotlin.math.abs(nextDensity - lastViewportDensity) > 0.01f
        if (widthDp == lastViewportWidthDp && heightDp == lastViewportHeightDp && !densityChanged) return
        lastViewportWidthDp = widthDp
        lastViewportHeightDp = heightDp
        lastViewportDensity = nextDensity
        msePlayer.setViewport(widthDp, heightDp)
        if (qualityMode == VideoQualityPolicy.AUTO_RESOLUTION && loadStarted) {
            viewportQualityJob?.cancel()
            viewportQualityJob = scope.launch {
                delay(350L)
                if (disposed || !players.owns(this@InlineVideoView)) return@launch
                if (qualityMode == VideoQualityPolicy.AUTO_RESOLUTION) {
                    applyCurrentQualityMode(smooth = true, persist = false)
                }
            }
        }
    }

    fun updateNetworkQualities(wifiQuality: String?, mobileQuality: String?) {
        wifiDefaultQuality = wifiQuality
        mobileDefaultQuality = mobileQuality
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        networkCallback?.let { cb ->
            runCatching { connectivityManager?.unregisterNetworkCallback(cb) }
        }
        networkCallback = null
        viewportQualityJob?.cancel()
        retryJob?.cancel()
        networkSwitchWatchdogJob?.cancel()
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
        private const val QUALITY_SWITCH_GRACE_MS = 2500L
        private val RETRY_DELAYS_MS = longArrayOf(500L, 1200L, 2000L, 3000L, 4000L, 5000L)
        private val STANDARD_QUALITIES = listOf(
            "tiny",
            "small",
            "medium",
            "large",
            "hd720",
            "hd1080",
            "hd1440",
            "hd2160",
        )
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
                    val wifiQuality = call.argument<String>("wifi_quality")
                    val mobileQuality = call.argument<String>("mobile_quality")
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
                        wifiDefaultQuality = wifiQuality,
                        mobileDefaultQuality = mobileQuality,
                        initialStartPositionMs = startPositionMs,
                        onKeepScreenOnChanged = onKeepScreenOnChanged,
                    )
                    controllers[viewId] = controller
                    result.success(controller.textureId())
                }
                "updateNetworkQualities" -> {
                    val wifiQuality = call.argument<String>("wifi_quality")
                    val mobileQuality = call.argument<String>("mobile_quality")
                    for (controller in controllers.values) {
                        controller.updateNetworkQualities(wifiQuality, mobileQuality)
                    }
                    result.success(null)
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

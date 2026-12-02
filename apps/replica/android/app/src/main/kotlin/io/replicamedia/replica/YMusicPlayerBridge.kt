package io.replicamedia.replica

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.ymusic.player.LocalPlayer
import io.ymusic.player.LocalPlayerContext
import io.ymusic.player.PlayableItem
import io.ymusic.player.PlaybackConfig
import io.ymusic.player.PlaybackState
import io.ymusic.player.createLocalPlayer
import io.ymusic.player.isEnded
import io.ymusic.player.isPlaying
import io.ymusic.player.mse.MsePlayer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.io.File

class YMusicPlayerBridge(
    private val context: Context,
    private val streamPlayerFactory: (() -> MsePlayer)? = null,
) {
    private enum class ActiveMode { LOCAL, STREAM }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var channel: MethodChannel? = null
    private var ymusicPlayer: LocalPlayer? = null
    private var exoPlayer: ExoPlayer? = null
    private var streamPlayer: MsePlayer? = null
    private var streamStatusJob: Job? = null
    private var streamProgressJob: Job? = null
    private var streamLoadJob: Job? = null
    private var streamLoadIssued = false
    private var activeMode = ActiveMode.LOCAL
    private var lastPlaying: Boolean? = null
    private var lastState: PlaybackState? = null
    private var lastDurationMs: Long = -1L
    private var pendingLoad: MethodChannel.Result? = null

    fun warmUpStream() {
        mainHandler.post { ensureStreamPlayer() }
    }

    fun attach(messenger: BinaryMessenger) {
        val ch = MethodChannel(messenger, "io.replicamedia.replica/player")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            mainHandler.post {
                try {
                    when (call.method) {
                        "init" -> {
                            ensureLocalPlayer()
                            result.success(true)
                        }
                        "loadFile" -> {
                            val path = call.argument<String>("path").orEmpty()
                            val startMs = (call.argument<Number>("initialPositionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                            streamLoadJob?.cancel()
                            streamLoadJob = null
                            streamLoadIssued = false
                            streamPlayer?.stop()
                            activeMode = ActiveMode.LOCAL
                            ensureLocalPlayer()
                            finishLoad()
                            pendingLoad = result
                            lastDurationMs = -1L
                            lastState = null
                            val ym = ymusicPlayer
                            if (ym != null) {
                                ym.load(
                                    source = PlayableItem.LocalMedia(uri = path),
                                    startPositionMs = startMs,
                                    playWhenReady = false,
                                )
                            } else {
                                val exo = exoPlayer!!
                                val uri = if (path.startsWith("file://") || path.startsWith("content://")) {
                                    Uri.parse(path)
                                } else {
                                    Uri.fromFile(File(path))
                                }
                                exo.setMediaItem(MediaItem.fromUri(uri), startMs)
                                exo.prepare()
                            }
                        }
                        "loadStream" -> {
                            val videoId = call.argument<String>("videoId").orEmpty()
                            val startMs = (call.argument<Number>("initialPositionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                            val player = ensureStreamPlayer()
                            if (player == null || videoId.isBlank()) {
                                result.error("stream_unavailable", "스트리밍 플레이어를 사용할 수 없습니다.", null)
                                return@post
                            }
                            streamLoadJob?.cancel()
                            streamLoadIssued = false
                            ymusicPlayer?.stop()
                            exoPlayer?.stop()
                            activeMode = ActiveMode.STREAM
                            finishLoad()
                            pendingLoad = result
                            lastDurationMs = -1L
                            lastState = null
                            streamLoadJob = scope.launch {
                                try {
                                    val readyState = withTimeoutOrNull(12_000L) {
                                        player.status.first {
                                            it.state.readyToLoad || it.state is PlaybackState.Error
                                        }.state
                                    }
                                    if (activeMode != ActiveMode.STREAM) return@launch
                                    if (readyState == null) {
                                        resetStreamPlayer()
                                        finishLoad("스트리밍 엔진 초기화 시간 초과")
                                        return@launch
                                    }
                                    if (readyState is PlaybackState.Error) {
                                        val msg = readyState.error.message
                                        resetStreamPlayer()
                                        finishLoad(msg)
                                        return@launch
                                    }
                                    player.stop()
                                    streamLoadIssued = true
                                    player.load(
                                        source = PlayableItem.YtMedia(videoId = videoId),
                                        startPositionMs = startMs,
                                        playWhenReady = true,
                                        config = PlaybackConfig(audioOnly = true),
                                    )
                                    val loadTimeout = withTimeoutOrNull(12_000L) {
                                        player.status.first { status ->
                                            val st = status.state
                                            (st is PlaybackState.Prepared && !st.buffering) ||
                                                st is PlaybackState.Error
                                        }.state
                                    }
                                    if (activeMode != ActiveMode.STREAM) return@launch
                                    if (loadTimeout == null) {
                                        resetStreamPlayer()
                                        finishLoad("스트리밍 로드 시간 초과")
                                    } else if (loadTimeout is PlaybackState.Error) {
                                        val msg = loadTimeout.error.message
                                        if (loadTimeout.error.needReset) resetStreamPlayer()
                                        finishLoad(msg)
                                    } else {
                                        finishLoad()
                                    }
                                } catch (t: Throwable) {
                                    Log.w("ReplicaMusicStream", "loadStream failed for $videoId", t)
                                    if (activeMode == ActiveMode.STREAM) {
                                        finishLoad(t.message ?: "스트리밍 로드 실패")
                                    }
                                }
                            }
                        }
                        "play" -> {
                            when (activeMode) {
                                ActiveMode.LOCAL -> {
                                    ensureLocalPlayer()
                                    ymusicPlayer?.play() ?: exoPlayer?.play()
                                }
                                ActiveMode.STREAM -> streamPlayer?.play()
                            }
                            result.success(true)
                        }
                        "pause" -> {
                            when (activeMode) {
                                ActiveMode.LOCAL -> ymusicPlayer?.pause() ?: exoPlayer?.pause()
                                ActiveMode.STREAM -> streamPlayer?.pause()
                            }
                            result.success(true)
                        }
                        "seek" -> {
                            val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                            when (activeMode) {
                                ActiveMode.LOCAL -> ymusicPlayer?.seekTo(posMs) ?: exoPlayer?.seekTo(posMs)
                                ActiveMode.STREAM -> {
                                    val sp = streamPlayer
                                    if (sp != null) {
                                        val progress = sp.progress.value
                                        val target = if (progress.durationMs > 0L) posMs.coerceAtMost(progress.durationMs) else posMs
                                        sp.seekTo(progress.mediaSeekMs(target))
                                    }
                                }
                            }
                            result.success(true)
                        }
                        "stop" -> {
                            streamLoadJob?.cancel()
                            streamLoadJob = null
                            streamLoadIssued = false
                            finishLoad()
                            ymusicPlayer?.stop()
                            exoPlayer?.stop()
                            streamPlayer?.stop()
                            lastState = null
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (t: Throwable) {
                    if (pendingLoad === result) pendingLoad = null
                    result.error("player_error", t.message ?: t.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun finishLoad(error: String? = null) {
        val result = pendingLoad ?: return
        pendingLoad = null
        if (error == null) result.success(null) else result.error("player_error", error, null)
    }

    private fun resetStreamPlayer() {
        streamStatusJob?.cancel()
        streamStatusJob = null
        streamProgressJob?.cancel()
        streamProgressJob = null
        streamPlayer?.release()
        streamPlayer = null
        streamLoadIssued = false
    }

    private fun ensureStreamPlayer(): MsePlayer? {
        val existing = streamPlayer
        if (existing != null) {
            val st = existing.status.value.state
            if (st is PlaybackState.Error && st.error.needReset) {
                resetStreamPlayer()
            } else {
                return existing
            }
        }
        val factory = streamPlayerFactory ?: return null
        val created = runCatching { factory().also { it.init() } }
            .onFailure { Log.w("ReplicaMusicStream", "stream player init failed", it) }
            .getOrNull() ?: return null
        streamPlayer = created
        streamStatusJob = scope.launch {
            created.status.collect { status ->
                if (activeMode != ActiveMode.STREAM) return@collect
                val state = status.state
                if (streamLoadIssued && state is PlaybackState.Prepared && !state.buffering) {
                    finishLoad()
                }
                if (state is PlaybackState.Error) {
                    Log.w("ReplicaMusicStream", "stream error ${state.error.code}: ${state.error.message}", state.error.cause)
                    finishLoad(state.error.message)
                }
                val isPlaying = state.isPlaying() && !state.isEnded()
                if (lastPlaying != isPlaying) {
                    lastPlaying = isPlaying
                    channel?.invokeMethod("playing", isPlaying)
                }
                if (state.isEnded() && lastState?.isEnded() != true) {
                    channel?.invokeMethod("completed", null)
                }
                val err = state as? PlaybackState.Error
                if (err != null && lastState !is PlaybackState.Error) {
                    channel?.invokeMethod("error", err.error.message)
                }
                lastState = state
            }
        }
        streamProgressJob = scope.launch {
            created.progress.collect { prog ->
                if (activeMode != ActiveMode.STREAM) return@collect
                channel?.invokeMethod("position", prog.positionMs)
                if (prog.durationMs > 0L && prog.durationMs != lastDurationMs) {
                    lastDurationMs = prog.durationMs
                    channel?.invokeMethod("duration", prog.durationMs)
                }
            }
        }
        return created
    }

    private fun ensureLocalPlayer() {
        if (ymusicPlayer != null || exoPlayer != null) return
        val ym = runCatching {
            createLocalPlayer(LocalPlayerContext(context.applicationContext)).also { it.init() }
        }.getOrNull()
        if (ym != null) {
            ymusicPlayer = ym
            scope.launch {
                ym.status.collect { status ->
                    if (activeMode != ActiveMode.LOCAL) return@collect
                    val state = status.state
                    if (state is PlaybackState.Prepared && !state.buffering) finishLoad()
                    if (state is PlaybackState.Error) finishLoad(state.error.message ?: "재생 오류")
                    val isPlaying = state.isPlaying()
                    if (lastPlaying != isPlaying) {
                        lastPlaying = isPlaying
                        channel?.invokeMethod("playing", isPlaying)
                    }
                    if (status.state.isEnded() && lastState?.isEnded() != true) {
                        channel?.invokeMethod("completed", null)
                    }
                    val err = status.state as? PlaybackState.Error
                    if (err != null && lastState !is PlaybackState.Error) {
                        channel?.invokeMethod("error", err.error.message)
                    }
                    lastState = status.state
                }
            }
            scope.launch {
                ym.progress.collect { prog ->
                    if (activeMode != ActiveMode.LOCAL) return@collect
                    channel?.invokeMethod("position", prog.positionMs)
                    if (prog.durationMs > 0L && prog.durationMs != lastDurationMs) {
                        lastDurationMs = prog.durationMs
                        channel?.invokeMethod("duration", prog.durationMs)
                    }
                }
            }
            return
        }

        val attrs = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
            .build()
        val exo = ExoPlayer.Builder(context.applicationContext)
            .setLooper(Looper.getMainLooper())
            .setAudioAttributes(attrs, false)
            .setHandleAudioBecomingNoisy(true)
            .build()
        exo.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                if (activeMode != ActiveMode.LOCAL) return
                if (lastPlaying != isPlaying) {
                    lastPlaying = isPlaying
                    channel?.invokeMethod("playing", isPlaying)
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (activeMode != ActiveMode.LOCAL) return
                if (playbackState == Player.STATE_READY) {
                    finishLoad()
                    val dur = exo.duration
                    if (dur > 0L && dur != lastDurationMs) {
                        lastDurationMs = dur
                        channel?.invokeMethod("duration", dur)
                    }
                } else if (playbackState == Player.STATE_ENDED) {
                    channel?.invokeMethod("completed", null)
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (activeMode != ActiveMode.LOCAL) return
                finishLoad(error.message ?: "재생 오류")
                channel?.invokeMethod("error", error.message ?: "재생 오류")
            }
        })
        exoPlayer = exo
        scope.launch {
            while (isActive) {
                if (activeMode == ActiveMode.LOCAL && exo.isPlaying) {
                    channel?.invokeMethod("position", exo.currentPosition.coerceAtLeast(0L))
                    val dur = exo.duration
                    if (dur > 0L && dur != lastDurationMs) {
                        lastDurationMs = dur
                        channel?.invokeMethod("duration", dur)
                    }
                }
                delay(200L)
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        mainHandler.post {
            streamLoadJob?.cancel()
            streamLoadJob = null
            finishLoad()
            ymusicPlayer?.release()
            ymusicPlayer = null
            exoPlayer?.release()
            exoPlayer = null
            resetStreamPlayer()
        }
        scope.cancel()
    }
}

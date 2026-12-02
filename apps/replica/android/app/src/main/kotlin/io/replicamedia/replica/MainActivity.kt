package io.replicamedia.replica

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.database.ContentObserver
import android.graphics.drawable.Icon
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Rational
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.replicamedia.replica.backend.ReplicaBackend
import io.ymusic.dynamicengine.DynamicEngineManager
import io.ymusic.dynamicengine.androidEngineCacheStore
import io.ymusic.dynamicengine.embeddedEngineJsSource
import io.ymusic.dynamicengine.player.DynamicEnginePlayer
import io.ymusic.dynamicengine.yt.ytRefreshSession
import io.ymusic.mse.MseDecoderCaps
import io.ymusic.mse.MseVideoSurface
import io.ymusic.player.mse.MsePlayer
import io.ymusic.ytmedia.cache.DiskMediaBlobCache
import io.ymusic.ytmedia.cache.MediaCache
import io.ymusic.ytmedia.cache.SqlDelightBlobIndex
import io.ymusic.ytmedia.cache.SqlDelightSegmentIndex
import io.ymusic.ytmedia.cache.androidSegmentDatabaseDriver
import io.ymusic.ytmedia.proxy.LocalMediaProxy
import kmphttp.KmpHttpClient
import kmphttp.create
import okio.FileSystem
import okio.Path.Companion.toPath
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.io.File
import java.lang.reflect.Method
import java.util.concurrent.Executors
import kotlin.math.roundToInt
import kotlin.time.Duration.Companion.seconds

class MainActivity : AudioServiceActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val backendScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val playerJsExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "replica-player-js").apply { isDaemon = true }
    }

    private val backendRequests = ConcurrentHashMap<String, Job>()
    private var backendChannel: MethodChannel? = null
    private var playerBridge: YMusicPlayerBridge? = null
    private var videoPlayers: VideoPlayerStore? = null
    private var updatePlugin: AppUpdatePlugin? = null
    private var accountChannel: MethodChannel? = null
    private var videoChannel: MethodChannel? = null
    private var inlineVideoHost: InlineVideoHost? = null
    private var previousVideoOrientation: Int? = null
    private var previousVideoCutoutMode: Int? = null
    private var volumeChannel: MethodChannel? = null
    private var volumeObserver: ContentObserver? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var pipReceiver: BroadcastReceiver? = null
    private var inPipMode = false
    private var suppressPipOnLeave = false
    private var semGetFineVolumeMethod: Method? = null
    private var semSetFineVolumeMethod: Method? = null
    private var lastReportedVolume: Double = -1.0
    private var pendingLoginResult: MethodChannel.Result? = null
    private var notificationPermissionRequested = false

    private lateinit var cookieJar: WebViewCookieJar
    private lateinit var engineManager: DynamicEngineManager
    private lateinit var backend: ReplicaBackend

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MseDecoderCaps.start(null)
        cookieJar = WebViewCookieJar()
        val httpClient = KmpHttpClient.create {
            cookieJar = this@MainActivity.cookieJar
            defaultExecuteTimeout = 30.seconds
        }
        val cacheStore = androidEngineCacheStore(applicationContext)
        engineManager = DynamicEngineManager(
            client = httpClient,
            appVersion = BuildConfig.VERSION_CODE,
            jsSource = embeddedEngineJsSource(),
            cacheStore = cacheStore,
            cookieJar = cookieJar,
        )
        backendScope.launch {
            runCatching { engineManager.start() }
        }
        val mediaCache = runCatching {
            val driver = androidSegmentDatabaseDriver(applicationContext)
            val blobDir = File(applicationContext.cacheDir, "media_blobs").apply { mkdirs() }
            val blobs = DiskMediaBlobCache(
                root = blobDir.absolutePath.toPath(),
                fileSystem = FileSystem.SYSTEM,
                index = SqlDelightBlobIndex(driver, System::currentTimeMillis),
                budgetBytes = 128L * 1024 * 1024,
            )
            val index = SqlDelightSegmentIndex(driver, System::currentTimeMillis)
            MediaCache(blobs = blobs, index = index)
        }.onFailure {
            android.util.Log.w("ReplicaMediaCache", "media_cache_init_failed", it)
        }.getOrNull()
        val mediaProxy = mediaCache?.let { cache ->
            LocalMediaProxy(
                cache = cache,
                client = httpClient,
                userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
                serveSabrHits = false,
            )
        }
        backend = ReplicaBackend(
            httpClient = httpClient,
            cookieProvider = { cookieJar.youtubeCookieHeader() },
            engineManager = engineManager,
            playerEngineFactory = {
                android.util.Log.i("ReplicaMusicTiming", "engine_created")
                DynamicEnginePlayer.create(
                    client = httpClient,
                    appVersion = BuildConfig.VERSION_CODE,
                    dispatcher = playerJsExecutor.asCoroutineDispatcher(),
                    cacheStore = cacheStore,
                    cookieJar = cookieJar,
                    videoSurface = null,
                    main = engineManager,
                )
            },
            cacheDirectory = applicationContext.cacheDir,
            mediaCache = mediaCache,
            ffmpegBinaryPath = File(applicationInfo.nativeLibraryDir, "libffmpeg.so")
                .takeIf { it.isFile }?.absolutePath,
            coreVersion = BuildConfig.VERSION_NAME,
        )
        backendScope.launch {
            val startedAt = android.os.SystemClock.elapsedRealtime()
            runCatching { backend.preparePlayback() }
                .onSuccess { android.util.Log.i("ReplicaMusicTiming", "engine_ready_ms=${android.os.SystemClock.elapsedRealtime() - startedAt}") }
                .onFailure { android.util.Log.w("ReplicaMusicTiming", "warm_up_failed", it) }
        }
        val players = VideoPlayerStore {
            MsePlayer.create(
                client = httpClient,
                appVersion = BuildConfig.VERSION_CODE,
                cacheStore = cacheStore,
                cookieJar = cookieJar,
                videoSurface = MseVideoSurface(),
                main = engineManager,
                mediaProxy = mediaProxy,
            )
        }
        videoPlayers = players
        players.onPipStateChanged = { mainHandler.post { updatePipParams() } }
        players.warmUp()
        registerPipReceiver()

        backendChannel = MethodChannel(messenger, "io.replicamedia.replica/backend").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "invoke" -> {
                        val requestJson = call.argument<String>("request").orEmpty()
                        val replied = java.util.concurrent.atomic.AtomicBoolean(false)
                        val requestId = call.argument<String>("request_id")
                        val job = backendScope.launch(start = CoroutineStart.LAZY) {
                            val responseJson = backend.invoke(requestJson)
                            mainHandler.post { if (replied.compareAndSet(false, true)) result.success(responseJson) }
                        }
                        if (requestId != null) backendRequests.put(requestId, job)?.cancel()
                        job.invokeOnCompletion { failure ->
                            if (requestId != null) backendRequests.remove(requestId, job)
                            if (failure is CancellationException) {
                                mainHandler.post { if (replied.compareAndSet(false, true)) result.error("request_cancelled", "요청이 취소되었습니다.", null) }
                            }
                        }
                        job.start()
                    }
                    "cancelRequest" -> {
                        call.argument<String>("request_id")?.let { backendRequests[it]?.cancel() }
                        result.success(true)
                    }
                    "updateProgress" -> {
                        val (done, total) = backend.readUpdateDownloadProgress()
                        result.success(mapOf("downloaded_bytes" to done, "total_bytes" to total))
                    }
                    "trackProgress" -> {
                        val map = backend.readTrackDownloadProgress().mapValues { (_, pair) ->
                            mapOf("downloaded_bytes" to pair.first, "total_bytes" to pair.second)
                        }
                        result.success(map)
                    }
                    "cancelUpdate" -> {
                        backend.cancelUpdateDownload()
                        result.success(true)
                    }
                    "trimThumbnails" -> {
                        val directory = call.argument<String>("cache_dir")?.let(::File) ?: applicationContext.cacheDir
                        backendScope.launch {
                            runCatching { backend.trimThumbnails(directory) }
                            mainHandler.post { result.success(null) }
                        }
                    }
                    "fetchThumbnail" -> {
                        val url = call.argument<String>("url").orEmpty()
                        val cacheDir = call.argument<String>("cache_dir")
                            ?.takeIf { it.isNotBlank() }
                            ?.let(::File)
                            ?: applicationContext.cacheDir
                        backendScope.launch {
                            val path = runCatching { backend.fetchThumbnail(url, cacheDir, call.argument<String>("cache_key")) }.getOrNull()
                            mainHandler.post { result.success(path) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        playerBridge = YMusicPlayerBridge(
            context = applicationContext,
            streamPlayerFactory = {
                MsePlayer.create(
                    client = httpClient,
                    appVersion = BuildConfig.VERSION_CODE,
                    cacheStore = cacheStore,
                    cookieJar = cookieJar,
                    videoSurface = MseVideoSurface(),
                    main = engineManager,
                    mediaProxy = mediaProxy,
                )
            },
        ).also {
            it.attach(messenger)
            it.warmUpStream()
        }
        updatePlugin = AppUpdatePlugin(applicationContext).also { it.attach(messenger) }
        ensureNotificationPermission()

        inlineVideoHost?.disposeAll()
        inlineVideoHost = InlineVideoHost(
            context = applicationContext,
            messenger = messenger,
            players = players,
            textureRegistry = flutterEngine.renderer,
            onKeepScreenOnChanged = { keepOn ->
                runOnUiThread {
                    if (keepOn) {
                        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
            },
        )
        videoChannel = MethodChannel(messenger, "io.replicamedia.replica/video").also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "fullscreen") {
                    val controller = WindowCompat.getInsetsController(window, window.decorView)
                    val systemBars = WindowInsetsCompat.Type.systemBars()
                    if (call.argument<Boolean>("enabled") == true) {
                        if (Build.VERSION.SDK_INT >= 28) {
                            val attributes = window.attributes
                            if (previousVideoCutoutMode == null) previousVideoCutoutMode = attributes.layoutInDisplayCutoutMode
                            attributes.layoutInDisplayCutoutMode = if (Build.VERSION.SDK_INT >= 30)
                                android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                            else android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                            window.attributes = attributes
                        }
                        val portrait = call.argument<Boolean>("portrait") == true
                        if (!portrait) {
                            if (previousVideoOrientation == null) previousVideoOrientation = requestedOrientation
                            requestedOrientation = android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                        }
                        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                        controller.hide(systemBars)
                    } else {
                        if (Build.VERSION.SDK_INT >= 28) {
                            previousVideoCutoutMode?.let { mode ->
                                val attributes = window.attributes
                                attributes.layoutInDisplayCutoutMode = mode
                                window.attributes = attributes
                            }
                            previousVideoCutoutMode = null
                        }
                        previousVideoOrientation?.let { requestedOrientation = it }
                        previousVideoOrientation = null
                        controller.show(systemBars)
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method == "enterPip") {
                    val entered = if (canEnterPip() && !isInPictureInPictureMode) {
                        runCatching { enterPictureInPictureMode(buildPipParams()) }.getOrDefault(false)
                    } else false
                    result.success(entered)
                    return@setMethodCallHandler
                }
                if (call.method == "pipState") {
                    result.success(inPipMode)
                    return@setMethodCallHandler
                }
                if (call.method == "openUrl") {
                    val target = call.argument<String>("url").orEmpty()
                    if (target.startsWith("http://") || target.startsWith("https://")) {
                        runCatching {
                            startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(target)))
                        }
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method != "share") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val link = call.argument<String>("url").orEmpty()
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, link)
                }
                startActivity(Intent.createChooser(send, null))
                result.success(null)
            }
        }

        accountChannel = MethodChannel(messenger, "com.tyt0815.replicamusic/account").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "session" -> result.success(WebLoginActivity.readSession(applicationContext))
                    "logout" -> {
                        WebLoginActivity.clearSession(applicationContext)
                        backendScope.launch { runCatching { engineManager.ytRefreshSession() } }
                        result.success(true)
                    }
                    "login" -> {
                        if (pendingLoginResult != null) {
                            result.error("busy", "로그인이 이미 진행 중입니다.", null)
                            return@setMethodCallHandler
                        }
                        pendingLoginResult = result
                        @Suppress("DEPRECATION")
                        suppressPipOnLeave = true
                        startActivityForResult(Intent(this, WebLoginActivity::class.java), REQ_LOGIN)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        initFineVolumeReflection(audioManager)

        volumeChannel = MethodChannel(messenger, "com.tyt0815.replicamusic/volume").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> result.success(readMediaVolumeRatio(audioManager))
                    "set" -> {
                        val vol = (call.argument<Number>("volume")?.toDouble() ?: 0.5)
                            .coerceIn(0.0, 1.0)
                        applyMediaVolumeRatio(audioManager, vol)
                        val updated = readMediaVolumeRatio(audioManager)
                        lastReportedVolume = updated
                        result.success(updated)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        val emitIfChanged = {
            val current = readMediaVolumeRatio(audioManager)
            if (kotlin.math.abs(current - lastReportedVolume) > 0.0005) {
                lastReportedVolume = current
                mainHandler.post {
                    volumeChannel?.invokeMethod("changed", current)
                }
            }
        }

        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val streamType = intent?.getIntExtra(
                    "android.media.EXTRA_VOLUME_STREAM_TYPE",
                    AudioManager.STREAM_MUSIC,
                ) ?: AudioManager.STREAM_MUSIC
                if (streamType == AudioManager.STREAM_MUSIC) {
                    emitIfChanged()
                }
            }
        }
        volumeReceiver = receiver
        val filter = IntentFilter().apply {
            addAction("android.media.VOLUME_CHANGED_ACTION")
            addAction("android.media.STREAM_MUTE_CHANGED_ACTION")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }

        val observer = object : ContentObserver(mainHandler) {
            override fun onChange(selfChange: Boolean) {
                super.onChange(selfChange)
                emitIfChanged()
            }
        }
        volumeObserver = observer
        contentResolver.registerContentObserver(
            Settings.System.CONTENT_URI,
            true,
            observer,
        )
    }

    private fun initFineVolumeReflection(audioManager: AudioManager) {
        try {
            val clazz = audioManager.javaClass
            semGetFineVolumeMethod = clazz.getMethod("semGetFineVolume", Int::class.javaPrimitiveType)
            semSetFineVolumeMethod = clazz.getMethod(
                "semSetFineVolume",
                Int::class.javaPrimitiveType,
                Int::class.javaPrimitiveType,
                Int::class.javaPrimitiveType,
            )
        } catch (_: Throwable) {
            semGetFineVolumeMethod = null
            semSetFineVolumeMethod = null
        }
    }

    private fun readMediaVolumeRatio(audioManager: AudioManager): Double {
        val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (maxVol <= 0) return 0.5
        val getter = semGetFineVolumeMethod
        if (getter != null) {
            try {
                val fine = (getter.invoke(audioManager, AudioManager.STREAM_MUSIC) as? Int) ?: -1
                val maxFine = maxVol * 10
                if (fine in 0..maxFine && maxFine > 0) {
                    return (fine.toDouble() / maxFine.toDouble()).coerceIn(0.0, 1.0)
                }
            } catch (_: Throwable) {}
        }
        val current = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
        return (current.toDouble() / maxVol.toDouble()).coerceIn(0.0, 1.0)
    }

    private fun applyMediaVolumeRatio(audioManager: AudioManager, ratio: Double) {
        val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (maxVol <= 0) return
        val setter = semSetFineVolumeMethod
        if (setter != null) {
            try {
                val maxFine = maxVol * 10
                val targetFine = (ratio * maxFine).roundToInt().coerceIn(0, maxFine)
                setter.invoke(audioManager, AudioManager.STREAM_MUSIC, targetFine, 0)
                return
            } catch (_: Throwable) {}
        }
        val target = (ratio * maxVol).roundToInt().coerceIn(0, maxVol)
        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_LOGIN) {
            val callback = pendingLoginResult
            pendingLoginResult = null
            if (resultCode == Activity.RESULT_OK) {
                backendScope.launch { runCatching { engineManager.ytRefreshSession() } }
                callback?.success(WebLoginActivity.readSession(applicationContext))
            } else {
                callback?.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun canEnterPip(): Boolean =
        packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE) &&
            videoPlayers?.isPipEligible == true

    private fun buildPipParams(): PictureInPictureParams {
        val players = videoPlayers
        val playing = players?.activePlaying == true
        val rawAspect = players?.activeAspectRatio ?: (16f / 9f)
        val clampedAspect = rawAspect.coerceIn(100f / 239f, 239f / 100f)
        val ratio = Rational((clampedAspect * 1000f).roundToInt().coerceAtLeast(1), 1000)
        val toggleIntent = PendingIntent.getBroadcast(
            this,
            REQ_PIP_TOGGLE,
            Intent(ACTION_PIP_TOGGLE).setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = Icon.createWithResource(
            this,
            if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
        )
        val title = if (playing) "일시정지" else "재생"
        val action = RemoteAction(icon, title, title, toggleIntent)
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(ratio)
            .setActions(listOf(action))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(canEnterPip())
            builder.setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    private fun updatePipParams() {
        val activePlaying = videoPlayers?.activePlaying == true
        if (activePlaying) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) return
        runCatching { setPictureInPictureParams(buildPipParams()) }
    }

    private fun registerPipReceiver() {
        if (pipReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == ACTION_PIP_TOGGLE) {
                    mainHandler.post { videoPlayers?.togglePlayPause() }
                }
            }
        }
        pipReceiver = receiver
        val filter = IntentFilter(ACTION_PIP_TOGGLE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
    }

    override fun onResume() {
        super.onResume()
        suppressPipOnLeave = false
    }

    override fun onStop() {
        super.onStop()
        videoPlayers?.pauseActive()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (!suppressPipOnLeave && canEnterPip() && !isInPictureInPictureMode) {
            runCatching { enterPictureInPictureMode(buildPipParams()) }
        }
    }

    override fun onPictureInPictureRequested(): Boolean {
        if (!suppressPipOnLeave && canEnterPip() && !isInPictureInPictureMode) {
            runCatching { enterPictureInPictureMode(buildPipParams()) }
            return true
        }
        return super.onPictureInPictureRequested()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        inPipMode = isInPictureInPictureMode
        videoChannel?.invokeMethod("pipChanged", isInPictureInPictureMode)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pipReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Throwable) {}
        }
        pipReceiver = null
        videoPlayers?.onPipStateChanged = null
        videoPlayers?.close()
        videoPlayers = null
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        volumeReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Throwable) {}
        }
        volumeReceiver = null
        volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
        volumeObserver = null
        volumeChannel?.setMethodCallHandler(null)
        volumeChannel = null
        backendChannel?.setMethodCallHandler(null)
        backendChannel = null
        playerBridge?.detach()
        playerBridge = null
        updatePlugin?.detach()
        updatePlugin = null
        accountChannel?.setMethodCallHandler(null)
        accountChannel = null
        videoChannel?.setMethodCallHandler(null)
        videoChannel = null
        inlineVideoHost?.disposeAll()
        inlineVideoHost = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        backendScope.cancel()
        backendScope.launch(NonCancellable) {
            try {
                if (::backend.isInitialized) backend.closePlayback()
            } finally {
                playerJsExecutor.shutdown()
            }
        }
        super.onDestroy()
    }

    private fun ensureNotificationPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || notificationPermissionRequested) {
            return
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            return
        }
        notificationPermissionRequested = true
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_POST_NOTIFICATIONS)
    }

    companion object {
        private const val REQ_LOGIN = 4091
        private const val REQ_POST_NOTIFICATIONS = 4092
        private const val REQ_PIP_TOGGLE = 4093
        private const val ACTION_PIP_TOGGLE = "io.replicamedia.replica.PIP_TOGGLE_PLAY"
    }
}

package io.replicamedia.replica

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

@SuppressLint("SetJavaScriptEnabled")
internal class InlineVideoView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    videoId: String,
) : PlatformView {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "$TYPE/$viewId")
    private var disposed = false
    private var playing = false
    private val web = WebView(context).apply {
        setBackgroundColor(Color.BLACK)
        settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            mediaPlaybackRequiresUserGesture = false
            allowFileAccess = false
            allowContentAccess = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        }
        webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                request.isForMainFrame
        }
    }

    private val observePlayback = object : Runnable {
        override fun run() {
            if (disposed) return
            web.evaluateJavascript("typeof player === 'undefined' ? null : player.getPlayerState?.()") { value ->
                if (disposed) return@evaluateJavascript
                val next = when (value) {
                    "1" -> true
                    "0", "2", "-1", "5" -> false
                    else -> playing
                }
                if (next != playing) {
                    playing = next
                    channel.invokeMethod("playback", playing)
                }
            }
            main.postDelayed(this, 350)
        }
    }

    init {
        require(VIDEO_ID.matches(videoId))
        channel.setMethodCallHandler { call, result ->
            if (call.method == "play" || call.method == "pause") {
                web.evaluateJavascript("setPlayback(${call.method == "play"})", null)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        val origin = "https://${context.packageName}"
        web.loadDataWithBaseURL(
            "$origin/",
            """
            <!doctype html>
            <html lang="ko">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <meta name="referrer" content="strict-origin-when-cross-origin">
            <style>
              html, body { margin: 0; width: 100%; height: 100%; overflow: hidden; background: black; }
              #screen { transform-origin: top left; }
              iframe { width: 100%; height: 100%; display: block; border: 0; }
            </style>
            <div id="screen">
              <iframe id="player" title="YouTube 영상" allow="autoplay; encrypted-media"
                src="https://www.youtube.com/embed/$videoId?autoplay=1&amp;playsinline=1&amp;controls=0&amp;fs=0&amp;enablejsapi=1&amp;origin=$origin"></iframe>
            </div>
            <script>
              let player;
              let requestedPlayback;
              function resize() {
                const screen = document.getElementById('screen');
                const width = Math.max(innerWidth, 360);
                screen.style.width = width + 'px';
                screen.style.height = (width * 9 / 16) + 'px';
                screen.style.transform = 'scale(' + (innerWidth / width) + ')';
              }
              addEventListener('resize', resize);
              resize();
              function onYouTubeIframeAPIReady() {
                player = new YT.Player('player', { events: {
                  onReady: () => { if (requestedPlayback !== undefined) setPlayback(requestedPlayback); }
                }});
              }
              function setPlayback(playing) {
                requestedPlayback = playing;
                if (playing) player?.playVideo?.();
                else player?.pauseVideo?.();
              }
            </script>
            <script src="https://www.youtube.com/iframe_api"></script>
            </html>
            """.trimIndent(),
            "text/html",
            "UTF-8",
            null,
        )
        main.post(observePlayback)
    }

    override fun getView(): View = web

    override fun dispose() {
        disposed = true
        main.removeCallbacks(observePlayback)
        channel.setMethodCallHandler(null)
        (web.parent as? ViewGroup)?.removeView(web)
        web.stopLoading()
        web.onPause()
        web.destroy()
    }

    class Factory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
            val videoId = (args as? Map<*, *>)?.get("video_id") as? String ?: ""
            return InlineVideoView(context, messenger, viewId, videoId)
        }
    }

    companion object {
        const val TYPE = "io.replicamedia.replica/inline-video"
        private val VIDEO_ID = Regex("[A-Za-z0-9_-]{11}")
    }
}

package io.replicamedia.replica

import android.annotation.SuppressLint
import android.app.Activity
import android.os.Bundle
import android.view.MenuItem
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient

class ShortsExperimentActivity : Activity() {
    private var browser: WebView? = null

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        title = "쇼츠 기록 검증 · YouTube 웹"
        actionBar?.setDisplayHomeAsUpEnabled(true)
        val videoId = intent.getStringExtra("videoId").orEmpty()
        if (!Regex("[A-Za-z0-9_-]{11}").matches(videoId)) {
            finish()
            return
        }
        val view = WebView(this)
        browser = view
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        }
        CookieManager.getInstance().apply {
            setAcceptCookie(true)
            setAcceptThirdPartyCookies(view, true)
        }
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame) return false
                val host = request.url.host.orEmpty()
                return request.url.scheme != "https" ||
                    (host != "youtube.com" && !host.endsWith(".youtube.com"))
            }

            override fun onPageFinished(view: WebView, url: String?) {
                CookieManager.getInstance().flush()
            }
        }
        setContentView(view)
        if (savedInstanceState == null || view.restoreState(savedInstanceState) == null) {
            view.loadUrl("https://m.youtube.com/shorts/$videoId")
        }
    }

    override fun onOptionsItemSelected(item: MenuItem): Boolean {
        if (item.itemId == android.R.id.home) {
            finish()
            return true
        }
        return super.onOptionsItemSelected(item)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        browser?.saveState(outState)
        super.onSaveInstanceState(outState)
    }

    override fun onPause() {
        browser?.evaluateJavascript("document.querySelectorAll('video').forEach(v => v.pause())", null)
        browser?.onPause()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        browser?.onResume()
    }

    override fun onDestroy() {
        browser?.apply {
            stopLoading()
            removeAllViews()
            destroy()
        }
        browser = null
        super.onDestroy()
    }
}

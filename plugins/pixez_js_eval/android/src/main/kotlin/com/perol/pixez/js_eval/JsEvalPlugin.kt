package com.perol.pixez.js_eval

import android.annotation.SuppressLint
import android.app.Activity
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import java.io.ByteArrayInputStream
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

internal class BlockedWebViewClient : WebViewClient() {
    override fun shouldInterceptRequest(
        view: WebView?,
        request: WebResourceRequest?
    ): WebResourceResponse =
        WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))

    override fun shouldOverrideUrlLoading(
        view: WebView?,
        request: WebResourceRequest?
    ): Boolean = true
}

@SuppressLint("SetJavaScriptEnabled")
internal fun configureHardenedWebView(webView: WebView) {
    webView.settings.apply {
        javaScriptEnabled = true
        allowFileAccess = false
        allowContentAccess = false
        domStorageEnabled = false
        blockNetworkLoads = true
        blockNetworkImage = true
        javaScriptCanOpenWindowsAutomatically = false
        cacheMode = WebSettings.LOAD_NO_CACHE
    }
    webView.webViewClient = BlockedWebViewClient()
}

internal class JsEvalPlugin(
    private val activity: Activity,
    private val webViewFactory: () -> WebView = { WebView(activity) }
) : JsEvalApi {
    private val activeWebViews = mutableSetOf<WebView>()

    fun dispose() {
        val snapshot = activeWebViews.toList()
        activeWebViews.clear()
        snapshot.forEach { it.destroy() }
    }

    override suspend fun eval(
        json: String,
        function: String,
        part: Long,
        mime: String
    ): String = suspendCancellableCoroutine { continuation ->
        val webView = webViewFactory().also {
            configureHardenedWebView(it)
        }
        activeWebViews.add(webView)

        fun cleanup() {
            if (activeWebViews.remove(webView)) {
                webView.destroy()
            }
        }

        continuation.invokeOnCancellation {
            cleanup()
        }

        val escapedJson = json.replace("\\", "\\\\").replace("'", "\\'")
        val extension = mime.replace(".", "")
        try {
            webView.evaluateJavascript(
                """
        $function
        javascript:eval(JSON.parse('$escapedJson'), $part, '$extension')
        """.trimIndent()
            ) { value ->
                try {
                    if (continuation.isActive) {
                        continuation.resume((value ?: "").trim('"'))
                    }
                } finally {
                    cleanup()
                }
            }
        } catch (t: Throwable) {
            cleanup()
            if (continuation.isActive) {
                continuation.resumeWithException(t)
            }
        }
    }
}

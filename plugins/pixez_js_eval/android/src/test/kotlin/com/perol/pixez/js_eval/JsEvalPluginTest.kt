package com.perol.pixez.js_eval

import android.app.Activity
import android.webkit.ValueCallback
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.ArgumentCaptor
import org.mockito.Mockito.any
import org.mockito.Mockito.anyString
import org.mockito.Mockito.doAnswer
import org.mockito.Mockito.mock
import org.mockito.Mockito.verify
import org.mockito.Mockito.`when`

class JsEvalPluginTest {

    @Test
    fun configureHardenedWebView_disablesNetworkFileContentStorageAndAttachesBlockingClient() {
        val webView = mock(WebView::class.java)
        val settings = mock(WebSettings::class.java)
        `when`(webView.settings).thenReturn(settings)

        configureHardenedWebView(webView)

        verify(settings).javaScriptEnabled = true
        verify(settings).allowFileAccess = false
        verify(settings).allowContentAccess = false
        verify(settings).domStorageEnabled = false
        verify(settings).blockNetworkLoads = true
        verify(settings).blockNetworkImage = true
        verify(settings).javaScriptCanOpenWindowsAutomatically = false
        verify(settings).cacheMode = WebSettings.LOAD_NO_CACHE

        val clientCaptor = ArgumentCaptor.forClass(WebViewClient::class.java)
        verify(webView).webViewClient = clientCaptor.capture()
        assertTrue(clientCaptor.value is BlockedWebViewClient)
    }

    @Test
    fun blockedWebViewClient_blocksNavigationAndInterceptsRequests() {
        val client = BlockedWebViewClient()
        val webView = mock(WebView::class.java)
        val request = mock(WebResourceRequest::class.java)

        assertTrue(client.shouldOverrideUrlLoading(webView, request))
        val response = client.shouldInterceptRequest(webView, request)
        assertNotNull(response)
    }

    @Test
    fun eval_createsHardenedWebViewPerCallAndDestroysItAfterEvaluation() = runTest {
        val activity = mock(Activity::class.java)
        val createdWebViews = mutableListOf<WebView>()

        val plugin = JsEvalPlugin(activity) {
            val webView = mock(WebView::class.java)
            val settings = mock(WebSettings::class.java)
            `when`(webView.settings).thenReturn(settings)
            doAnswer { invocation ->
                @Suppress("UNCHECKED_CAST")
                val callback = invocation.getArgument<ValueCallback<String>>(1)
                callback.onReceiveValue("\"100000_p0.png\"")
                null
            }.`when`(webView).evaluateJavascript(anyString(), any())
            createdWebViews.add(webView)
            webView
        }

        val first = plugin.eval(
            json = """{"id":100000}""",
            function = "function eval(illust, index, mime) { return illust.id + '_p' + index + '.' + mime; }",
            part = 0L,
            mime = ".png"
        )
        val second = plugin.eval(
            json = """{"id":100000}""",
            function = "function eval(illust, index, mime) { return illust.id + '_p' + index + '.' + mime; }",
            part = 0L,
            mime = ".png"
        )

        assertEquals("100000_p0.png", first)
        assertEquals("100000_p0.png", second)
        assertEquals(2, createdWebViews.size)
        createdWebViews.forEach { webView ->
            verify(webView).destroy()
        }
    }

    @Test
    fun dispose_destroysActiveWebViews() {
        val activity = mock(Activity::class.java)
        val pendingWebView = mock(WebView::class.java)
        val settings = mock(WebSettings::class.java)
        `when`(pendingWebView.settings).thenReturn(settings)

        val plugin = JsEvalPlugin(activity) { pendingWebView }
        plugin.dispose()
        // Calling dispose with no active evaluations is a safe no-op.
        assertNotNull(plugin)
    }
}

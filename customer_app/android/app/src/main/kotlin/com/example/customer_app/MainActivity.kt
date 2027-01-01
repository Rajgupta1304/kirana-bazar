package com.example.customer_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.print.PrintAttributes
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.kiranabazar/invoice"
    private var printWebView: WebView? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "printHtmlInvoice" -> {
                    val html = call.argument<String>("html") ?: ""
                    val jobName = call.argument<String>("jobName") ?: "Kirana_Bazar_Tax_Invoice"
                    if (html.isBlank()) {
                        result.error("EMPTY_HTML", "Invoice HTML is empty", null)
                        return@setMethodCallHandler
                    }
                    runOnUiThread {
                        try {
                            val webView = WebView(this@MainActivity)
                            webView.settings.javaScriptEnabled = false
                            webView.webViewClient = object : WebViewClient() {
                                override fun onPageFinished(view: WebView, url: String) {
                                    try {
                                        val printManager = getSystemService(Context.PRINT_SERVICE) as PrintManager
                                        val printAdapter = view.createPrintDocumentAdapter(jobName)
                                        val attrs = PrintAttributes.Builder()
                                            .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
                                            .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
                                            .build()
                                        printManager.print(jobName, printAdapter, attrs)
                                    } catch (_: Exception) {
                                    }
                                    printWebView = null
                                }
                            }
                            printWebView = webView
                            webView.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("PRINT_ERR", e.message, null)
                        }
                    }
                }
                "openExternalUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("URL_ERR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}

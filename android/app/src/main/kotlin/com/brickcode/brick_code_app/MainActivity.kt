package com.brickcode.brick_code_app

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.brickcode/pdf"
    private val executor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPageCount" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing PDF path", null)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            try {
                                val file = File(path)
                                ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                    PdfRenderer(pfd).use { renderer ->
                                        val count = renderer.pageCount
                                        runOnUiThread { result.success(count) }
                                    }
                                }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PDF_ERROR", e.message, null) }
                            }
                        }
                    }

                    "renderPage" -> {
                        val path = call.argument<String>("path")
                        val pageIndex = call.argument<Int>("pageIndex") ?: 0
                        val targetWidth = call.argument<Int>("width") ?: 1280
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing PDF path", null)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            try {
                                val file = File(path)
                                ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                    PdfRenderer(pfd).use { renderer ->
                                        if (pageIndex < 0 || pageIndex >= renderer.pageCount) {
                                            runOnUiThread {
                                                result.error("OUT_OF_RANGE", "Invalid page index: $pageIndex", null)
                                            }
                                            return@execute
                                        }
                                        renderer.openPage(pageIndex).use { page ->
                                            val scale = targetWidth.toFloat() / page.width.toFloat().coerceAtLeast(1f)
                                            val w = targetWidth.coerceIn(320, 2200)
                                            val h = (page.height * scale).toInt().coerceIn(240, 3200)
                                            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                                            bitmap.eraseColor(Color.WHITE)
                                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                            val out = ByteArrayOutputStream()
                                            bitmap.compress(Bitmap.CompressFormat.PNG, 92, out)
                                            bitmap.recycle()
                                            val bytes = out.toByteArray()
                                            runOnUiThread { result.success(bytes) }
                                        }
                                    }
                                }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PDF_RENDER_ERROR", e.message, null) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }
}

package com.group_2_final_project_mobile_app.billify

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
    private val pdfExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Visor de PDF dentro de la app sin paquetes extra: PdfRenderer de Android
        // convierte cada página en PNG y Flutter las muestra con zoom.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "billify/pdf")
            .setMethodCallHandler { call, result ->
                if (call.method != "renderPages") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val width = call.argument<Int>("width") ?: 1080
                if (bytes == null) {
                    result.error("ARGS", "Falta el PDF", null)
                    return@setMethodCallHandler
                }
                pdfExecutor.execute {
                    try {
                        val pages = renderPages(bytes, width)
                        runOnUiThread { result.success(pages) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("RENDER", e.message, null) }
                    }
                }
            }
    }

    private fun renderPages(bytes: ByteArray, width: Int): List<ByteArray> {
        val file = File.createTempFile("billify", ".pdf", cacheDir)
        try {
            file.writeBytes(bytes)
            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                PdfRenderer(fd).use { renderer ->
                    return (0 until renderer.pageCount).map { index ->
                        renderer.openPage(index).use { page ->
                            val height = width * page.height / page.width
                            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                            bitmap.eraseColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            val out = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                            bitmap.recycle()
                            out.toByteArray()
                        }
                    }
                }
            }
        } finally {
            file.delete()
        }
    }
}

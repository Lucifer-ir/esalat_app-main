package com.esalatcar.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Base64
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val downloadChannel = "esalat/gallery"
    private val createDocumentRequestCode = 4810
    private var pendingPngBytes: ByteArray? = null
    private var pendingDownloadResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (BuildConfig.FLAVOR != "open") {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "savePng") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                if (pendingDownloadResult != null) {
                    result.error(
                        "DOWNLOAD_IN_PROGRESS",
                        "یک پنجره دانلود دیگر در حال اجرا است",
                        null
                    )
                    return@setMethodCallHandler
                }

                try {
                    val encoded = call.argument<String>("base64")
                        ?: throw IllegalArgumentException("محتوای تصویر ارسال نشده است")
                    val requestedName = call.argument<String>("fileName") ?: "kroki.png"
                    val safeName = requestedName
                        .replace(Regex("[^A-Za-z0-9._-]"), "_")
                        .let { if (it.endsWith(".png", ignoreCase = true)) it else "$it.png" }

                    pendingPngBytes = Base64.decode(encoded, Base64.DEFAULT)
                    pendingDownloadResult = result

                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "image/png"
                        putExtra(Intent.EXTRA_TITLE, safeName)
                    }
                    startActivityForResult(intent, createDocumentRequestCode)
                } catch (error: Exception) {
                    pendingPngBytes = null
                    pendingDownloadResult = null
                    result.error(
                        "PNG_DOWNLOAD_FAILED",
                        error.message ?: "باز کردن پنجره دانلود ناموفق بود",
                        null
                    )
                }
            }
    }

    @Deprecated("Deprecated in Android, retained for compatibility with FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != createDocumentRequestCode) return

        val result = pendingDownloadResult
        val bytes = pendingPngBytes
        pendingDownloadResult = null
        pendingPngBytes = null

        val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            result?.success(false)
            return
        }

        try {
            if (bytes == null) {
                throw IllegalStateException("محتوای تصویر در دسترس نیست")
            }
            contentResolver.openOutputStream(uri)?.use { output ->
                output.write(bytes)
                output.flush()
            } ?: throw IllegalStateException("امکان نوشتن فایل وجود ندارد")
            result?.success(true)
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            result?.error(
                "PNG_DOWNLOAD_FAILED",
                error.message ?: "دانلود تصویر ناموفق بود",
                null
            )
        }
    }
}

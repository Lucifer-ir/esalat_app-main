package com.esalatcar.app

import android.content.ContentValues
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.util.Base64
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val galleryChannel = "esalat/gallery"

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, galleryChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "savePng") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                try {
                    val encoded = call.argument<String>("base64")
                        ?: throw IllegalArgumentException("محتوای تصویر ارسال نشده است")
                    val requestedName = call.argument<String>("fileName") ?: "kroki.png"
                    val safeName = requestedName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                        .let { if (it.endsWith(".png")) it else "$it.png" }
                    val bytes = Base64.decode(encoded, Base64.DEFAULT)

                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Esalat")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                    }

                    val resolver = contentResolver
                    val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                    } else {
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                    }
                    val uri = resolver.insert(collection, values)
                        ?: throw IllegalStateException("امکان ایجاد فایل در گالری وجود ندارد")
                    try {
                        resolver.openOutputStream(uri)?.use { output ->
                            output.write(bytes)
                            output.flush()
                        } ?: throw IllegalStateException("امکان نوشتن تصویر وجود ندارد")
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            val completed = ContentValues().apply {
                                put(MediaStore.Images.Media.IS_PENDING, 0)
                            }
                            resolver.update(uri, completed, null, null)
                        }
                        result.success(uri.toString())
                    } catch (error: Exception) {
                        resolver.delete(uri, null, null)
                        throw error
                    }
                } catch (error: Exception) {
                    result.error("GALLERY_SAVE_FAILED", error.message ?: "ذخیره تصویر ناموفق بود", null)
                }
            }
    }
}

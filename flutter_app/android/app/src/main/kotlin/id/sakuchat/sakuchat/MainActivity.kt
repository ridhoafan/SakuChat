package id.sakuchat.sakuchat

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.core.content.FileProvider
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "id.sakuchat/native"
    }

    private var methodChannel: MethodChannel? = null
    private var pendingSharePayload: Map<String, Any?>? = null
    private var dartShareListenerReady: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppInfo" -> {
                    result.success(buildAppInfo())
                }
                "getInitialShare" -> {
                    dartShareListenerReady = true
                    val payload = pendingSharePayload
                    pendingSharePayload = null
                    result.success(payload)
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "APK path is empty", null)
                    } else {
                        try {
                            launchApkInstaller(filePath)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message ?: "Failed to launch installer", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun buildAppInfo(): Map<String, Any> {
        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, 0)
        }
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode.toInt()
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.versionCode
        }
        return mapOf(
            "versionName" to (pkgInfo.versionName ?: "1.0.0"),
            "versionCode" to versionCode,
            "abis" to Build.SUPPORTED_ABIS.toList(),
            "cacheDir" to cacheDir.absolutePath,
        )
    }

    private fun launchApkInstaller(filePath: String) {
        val apkFile = File(filePath)
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.updater.fileprovider",
            apkFile
        )
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(installIntent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        val mimeType = intent.type ?: return

        if (mimeType.startsWith("text/")) {
            val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            if (!sharedText.isNullOrEmpty()) {
                deliverSharePayload(
                    mapOf(
                        "kind" to "text",
                        "text" to sharedText,
                    )
                )
            }
            return
        }

        if (mimeType.startsWith("image/")) {
            val imageUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (imageUri != null) {
                runOfflineOcr(imageUri)
            }
        }
    }

    private fun runOfflineOcr(imageUri: Uri) {
        try {
            val inputImage = InputImage.fromFilePath(this, imageUri)
            // Lazily instantiated only when a receipt image is actually shared (0ms startup cost)
            val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            recognizer.process(inputImage)
                .addOnSuccessListener { visionText ->
                    val extracted = visionText.text.trim()
                    recognizer.close()
                    if (extracted.isNotEmpty()) {
                        deliverSharePayload(
                            mapOf(
                                "kind" to "ocr",
                                "text" to extracted,
                            )
                        )
                    } else {
                        deliverSharePayload(
                            mapOf(
                                "kind" to "ocr_error",
                                "error" to "Teks tidak terbaca pada gambar struk.",
                            )
                        )
                    }
                }
                .addOnFailureListener { e ->
                    recognizer.close()
                    deliverSharePayload(
                        mapOf(
                            "kind" to "ocr_error",
                            "error" to (e.localizedMessage ?: "Gagal memindai struk QRIS."),
                        )
                    )
                }
        } catch (e: Exception) {
            deliverSharePayload(
                mapOf(
                    "kind" to "ocr_error",
                    "error" to (e.localizedMessage ?: "Gagal membuka gambar struk."),
                )
            )
        }
    }

    private fun deliverSharePayload(payload: Map<String, Any?>) {
        val channel = methodChannel
        if (channel != null && dartShareListenerReady) {
            runOnUiThread {
                channel.invokeMethod("onShareReceived", payload)
            }
        } else {
            pendingSharePayload = payload
        }
    }
}

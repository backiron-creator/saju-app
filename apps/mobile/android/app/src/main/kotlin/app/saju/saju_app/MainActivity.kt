package app.saju.saju_app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 앱 안에서 바로 업데이트하기(lib/core/app_update.dart). 받은 APK 로 안드로이드 설치 화면을 연다.
        // 설치 권한(REQUEST_INSTALL_PACKAGES)과 파일 공유(FileProvider)는 시험용 APK 에만 들어간다(src/sideload).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.saju/update").setMethodCallHandler { call, result ->
            if (call.method != "install") return@setMethodCallHandler result.notImplemented()
            val path = call.argument<String>("path") ?: return@setMethodCallHandler result.success("failed")
            result.success(installApk(File(path)))
        }
    }

    private fun installApk(file: File): String {
        if (!file.exists()) return "failed"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            // 처음 한 번: "이 출처 허용" 설정 화면을 연다
            return try {
                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                "permission"
            } catch (e: Exception) {
                "failed"
            }
        }
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.update_files", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "started"
        } catch (e: Exception) {
            "failed"
        }
    }
}

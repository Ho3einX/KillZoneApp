package ir.killzone.killzone

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Read-only report of the device proxy, used by the Dart side to refuse
        // pinned API traffic while an interception proxy is configured.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.killzone/network_security")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "systemProxy" -> result.success(systemProxy())
                    else -> result.notImplemented()
                }
            }
        // In-app updater: version info, install permission, and handing a
        // downloaded APK to the system installer, which upgrades the app in
        // place (same signature, higher versionCode) and keeps its data.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.killzone/app_update")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "installedApp" -> {
                            val info = packageInfo(packageName)
                            result.success(
                                mapOf(
                                    "package_name" to packageName,
                                    "version_name" to (info.versionName ?: ""),
                                    "build_number" to versionCodeOf(info),
                                )
                            )
                        }
                        "canInstallPackages" -> result.success(canInstallPackages())
                        "openInstallPermissionSettings" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startActivity(
                                    Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                                )
                            }
                            result.success(null)
                        }
                        "downloadDirectory" -> {
                            val dir = File(cacheDir, "updates")
                            dir.mkdirs()
                            result.success(dir.absolutePath)
                        }
                        "install" -> installApk(call.argument<String>("path"), result)
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun packageInfo(name: String): PackageInfo =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(name, android.content.pm.PackageManager.PackageInfoFlags.of(0))
        } else {
            packageManager.getPackageInfo(name, 0)
        }

    @Suppress("DEPRECATION")
    private fun versionCodeOf(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    @Suppress("DEPRECATION")
    private fun installApk(path: String?, result: MethodChannel.Result) {
        val updates = File(cacheDir, "updates").canonicalFile
        val file = path?.let { File(it).canonicalFile }
        // Only files in our own update folder are ever handed out.
        if (file == null || !file.exists() || file.parentFile != updates) {
            result.error("invalid_apk", "Update file not found", null)
            return
        }
        val archive = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
        if (archive == null) {
            result.error("invalid_apk", "Not a readable APK", null)
            return
        }
        if (archive.packageName != packageName) {
            result.error("wrong_package", "APK is for ${archive.packageName}", null)
            return
        }
        if (versionCodeOf(archive) <= versionCodeOf(packageInfo(packageName))) {
            result.error("not_newer", "APK is not newer than the installed build", null)
            return
        }
        if (!canInstallPackages()) {
            result.error("no_permission", "Install unknown apps is not allowed", null)
            return
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
        result.success(null)
    }

    private fun systemProxy(): String? {
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            val info = cm?.defaultProxy
            if (info != null) {
                val host = info.host
                if (!host.isNullOrBlank()) return "PROXY $host:${info.port}"
                val pac = info.pacFileUrl
                if (pac != null && pac.toString().isNotBlank() && pac.toString() != "about:blank") {
                    return "PAC $pac"
                }
            }
        } catch (e: Exception) {
            // Fall back to the JVM properties below.
        }
        for (prefix in listOf("https", "http")) {
            val host = System.getProperty("$prefix.proxyHost")
            if (!host.isNullOrBlank()) {
                return "PROXY $host:${System.getProperty("$prefix.proxyPort") ?: ""}"
            }
        }
        return null
    }
}

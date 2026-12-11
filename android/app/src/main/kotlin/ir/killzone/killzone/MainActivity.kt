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
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Deep links (killzone://… and https://killzone.ir/app/…). Flutter's own
    // deep linking is off in the manifest; the Dart side (DeepLinks) decides
    // which screen a link opens, so the full URI, host included, goes there.
    private var initialLink: String? = null
    private var queuedLink: String? = null
    private var linkSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = linkFrom(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.killzone/deep_links")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Handed out once, so a restarted engine does not reopen it.
                    "initialLink" -> {
                        result.success(initialLink)
                        initialLink = null
                    }
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.killzone/deep_links/events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    linkSink = events
                    queuedLink?.let { events.success(it) }
                    queuedLink = null
                }

                override fun onCancel(arguments: Any?) {
                    linkSink = null
                }
            })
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = linkFrom(intent) ?: return
        val sink = linkSink
        if (sink != null) sink.success(link) else queuedLink = link
    }

    private fun linkFrom(intent: Intent?): String? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        // Reopened from Recents: the old link was already handled.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val link = intent.dataString ?: return null
        return if (link.length <= 2048) link else null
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

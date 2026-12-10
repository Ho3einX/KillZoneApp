package ir.killzone.killzone

import android.content.Context
import android.net.ConnectivityManager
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

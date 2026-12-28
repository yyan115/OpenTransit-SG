package io.github.yyan115.opentransitsg

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The screen of the app and the calls that need it. */
class MainActivity : FlutterActivity() {
    private val location by lazy { LocationReader(this, this) }
    private val documents by lazy { Documents(this) }
    private var launchStop: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        launchStop = intent?.getStringExtra(EXTRA_STOP)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "location" -> location.current(result)
            "launchStop" -> result.success(launchStop.also { launchStop = null })
            "startAlert", "stopAlert", "activeAlert", "remind" -> handleAlert(call, result)
            "widget", "shortcuts" -> handleHomeScreen(call, result)
            "saveFile" -> documents.save(call.argument("name"), call.argument("content"), result)
            "openFile" -> documents.open(result)
            else -> result.notImplemented()
        }
    }

    private fun handleAlert(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startAlert" -> {
                Notices(this).askPermission(this)
                result.success(AlertService.start(this, call.arguments as String))
            }
            "stopAlert" -> {
                AlertService.stop(this)
                result.success(null)
            }
            "activeAlert" -> result.success(AlertService.active)
            else -> {
                Notices(this).askPermission(this)
                Reminders.schedule(this, call.arguments as Map<*, *>)
                result.success(null)
            }
        }
    }

    private fun handleHomeScreen(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "widget") {
            StopWidget.update(this, call.arguments as String)
        } else {
            Shortcuts.set(this, call.arguments as Map<*, *>)
        }
        result.success(null)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        location.onPermissionResult(requestCode)
    }

    @Deprecated("The activity of Flutter has no result API of AndroidX.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        documents.onResult(requestCode, resultCode, data)
    }

    companion object {
        const val CHANNEL = "opentransit/platform"
        const val EXTRA_STOP = "stop"
    }
}

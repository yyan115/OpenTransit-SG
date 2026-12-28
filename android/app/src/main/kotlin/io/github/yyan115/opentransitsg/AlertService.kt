package io.github.yyan115.opentransitsg

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Runs one alert in Dart code without a screen. */
class AlertService : Service() {
    private var engine: FlutterEngine? = null
    private val notices by lazy { Notices(this) }
    private val location by lazy { LocationReader(this, null) }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val request = intent?.getStringExtra(EXTRA_REQUEST)
        if (request == null || intent.action == ACTION_STOP) {
            finish()
            return START_NOT_STICKY
        }
        val ride = request.contains(RIDE_MARK) && location.granted()
        val type =
            if (ride) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            }
        val notification = notices.watching(getString(R.string.app_name), "", null)
        startForeground(Notices.WATCHING_ID, notification, type)
        active = request
        run(request)
        return START_NOT_STICKY
    }

    private fun run(request: String) {
        engine?.destroy()
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        val started = FlutterEngine(this)
        MethodChannel(started.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
        started.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), LIBRARY, ENTRYPOINT),
            listOf(request),
        )
        engine = started
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "location" -> location.current(result)
            "status", "notify" -> {
                show(call)
                result.success(null)
            }
            "widget" -> {
                StopWidget.update(this, call.arguments as String)
                result.success(null)
            }
            "done" -> {
                result.success(null)
                finish()
            }
            else -> result.notImplemented()
        }
    }

    private fun show(call: MethodCall) {
        val title = call.argument<String>("title").orEmpty()
        val text = call.argument<String>("text").orEmpty()
        if (call.method == "notify") {
            notices.alert(title, text)
        } else {
            val until = call.argument<Number>("until")?.toLong()
            notices.update(notices.watching(title, text, until))
        }
    }

    private fun finish() {
        active = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        engine?.destroy()
        engine = null
        active = null
        super.onDestroy()
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        finish()
    }

    companion object {
        const val CHANNEL = "opentransit/alerts"
        const val ENTRYPOINT = "alertMain"

        // Named, so that the function is found when another library starts the app.
        const val LIBRARY = "package:opentransit_sg/main.dart"
        const val ACTION_STOP = "io.github.yyan115.opentransitsg.STOP"
        const val EXTRA_REQUEST = "request"
        private const val RIDE_MARK = "\"type\":\"ride\""

        /** The request that runs now. */
        var active: String? = null
            private set

        fun intent(context: Context, request: String): Intent =
            Intent(context, AlertService::class.java).putExtra(EXTRA_REQUEST, request)

        fun start(context: Context, request: String): Boolean =
            context.startForegroundService(intent(context, request)) != null

        fun stop(context: Context) {
            // The service ends a moment later, and the app asks at once.
            active = null
            context.stopService(Intent(context, AlertService::class.java))
        }
    }
}

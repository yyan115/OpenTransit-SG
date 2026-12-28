package io.github.yyan115.opentransitsg

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** One position fix from Android itself, without Google Play services. */
class LocationReader(private val context: Context, private val activity: Activity?) {
    private var pending: MethodChannel.Result? = null

    fun current(result: MethodChannel.Result) {
        if (granted()) {
            read(result)
            return
        }
        if (activity == null || pending != null) {
            result.success(null)
            return
        }
        pending = result
        activity.requestPermissions(PERMISSIONS, REQUEST)
    }

    fun onPermissionResult(requestCode: Int) {
        val waiting = pending
        if (requestCode != REQUEST || waiting == null) return
        pending = null
        if (granted()) read(waiting) else waiting.success(null)
    }

    fun granted(): Boolean =
        PERMISSIONS.any {
            context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
        }

    private fun provider(manager: LocationManager): String? {
        val wanted = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            wanted.add(LocationManager.FUSED_PROVIDER)
        }
        wanted.add(LocationManager.GPS_PROVIDER)
        wanted.add(LocationManager.NETWORK_PROVIDER)
        return wanted.firstOrNull { it in manager.allProviders && manager.isProviderEnabled(it) }
    }

    @SuppressLint("MissingPermission")
    private fun read(result: MethodChannel.Result) {
        val manager = context.getSystemService(LocationManager::class.java)
        val provider = provider(manager)
        if (provider == null) {
            result.success(null)
            return
        }
        val answer = Once(result)
        val handler = Handler(Looper.getMainLooper())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            manager.getCurrentLocation(provider, null, context.mainExecutor) { answer.send(it) }
        } else {
            val listener = LocationListener { answer.send(it) }
            @Suppress("DEPRECATION")
            manager.requestSingleUpdate(provider, listener, Looper.getMainLooper())
            handler.postDelayed({ manager.removeUpdates(listener) }, TIMEOUT_MILLIS)
        }
        handler.postDelayed({ answer.send(manager.getLastKnownLocation(provider)) }, TIMEOUT_MILLIS)
    }

    /** A method result accepts one answer. */
    private class Once(private val result: MethodChannel.Result) {
        private var sent = false

        fun send(location: Location?) {
            if (sent) return
            sent = true
            result.success(location?.let { listOf(it.latitude, it.longitude) })
        }
    }

    private companion object {
        const val REQUEST = 4101
        const val TIMEOUT_MILLIS = 15_000L
        val PERMISSIONS =
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            )
    }
}

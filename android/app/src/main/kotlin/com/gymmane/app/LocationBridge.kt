package com.gymmane.app

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

object LocationBridge {
    const val METHOD = "gymmane/location"
    const val EVENTS = "gymmane/location/stream"

    private const val REQUEST_CODE = 4273
    private const val INTERVAL_MS = 1000L
    private const val MAX_INTERVAL_MS = 10000L

    private val main = Handler(Looper.getMainLooper())
    private var activity: Activity? = null
    private var sink: EventChannel.EventSink? = null
    private var pendingStart: MethodChannel.Result? = null
    private var listening = false
    private var intervalMs = INTERVAL_MS
    private var activeProviders: List<String> = emptyList()

    private val manager: LocationManager?
        get() = activity?.getSystemService(LocationManager::class.java)

    private val listener = LocationListener { location -> emit(location) }

    fun attach(activity: Activity, methods: MethodChannel, events: EventChannel) {
        this.activity = activity
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
        methods.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(result)
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "interval" -> {
                    val ms = ((call.arguments as? Map<*, *>)?.get("ms") as? Number)?.toLong() ?: INTERVAL_MS
                    intervalMs = ms.coerceIn(INTERVAL_MS, MAX_INTERVAL_MS)
                    result.success(applyInterval())
                }
                else -> result.notImplemented()
            }
        }
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val result = pendingStart
        pendingStart = null
        if (result == null) return true
        if (grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }) {
            start(result)
        } else {
            result.success(false)
        }
        return true
    }

    private fun start(result: MethodChannel.Result) {
        val activity = this.activity
        val manager = this.manager
        if (activity == null || manager == null) {
            result.success(false)
            return
        }
        val fine = activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (!fine) {
            pendingStart = result
            activity.requestPermissions(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION), REQUEST_CODE)
            return
        }
        val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
            .filter { provider ->
                try {
                    manager.isProviderEnabled(provider)
                } catch (e: Exception) {
                    false
                }
            }
        if (providers.isEmpty()) {
            result.success(false)
            return
        }
        listening = true
        activeProviders = providers
        for (provider in providers) {
            try {
                register(manager, provider)
            } catch (e: SecurityException) {
                listening = false
                result.success(false)
                return
            }
        }
        try {
            manager.getLastKnownLocation(LocationManager.GPS_PROVIDER)?.let { emit(it) }
        } catch (e: SecurityException) {
            return
        }
        result.success(true)
    }

    private fun register(manager: LocationManager, provider: String) {
        manager.requestLocationUpdates(provider, intervalMs, 0f, listener, Looper.getMainLooper())
    }

    private fun applyInterval(): Boolean {
        if (!listening) return false
        val manager = this.manager ?: return false
        for (provider in activeProviders) {
            try {
                register(manager, provider)
            } catch (e: SecurityException) {
                return false
            }
        }
        return true
    }

    private fun stop() {
        listening = false
        activeProviders = emptyList()
        val manager = this.manager ?: return
        try {
            manager.removeUpdates(listener)
        } catch (e: SecurityException) {
            return
        }
    }

    private fun emit(location: Location) {
        if (!listening) return
        main.post {
            sink?.success(
                mapOf(
                    "lat" to location.latitude,
                    "lon" to location.longitude,
                    "ms" to location.time,
                    "ele" to if (location.hasAltitude()) location.altitude else null,
                    "accuracy" to if (location.hasAccuracy()) location.accuracy.toDouble() else 0.0,
                    "speed" to if (location.hasSpeed()) location.speed.toDouble() else null,
                ),
            )
        }
    }
}

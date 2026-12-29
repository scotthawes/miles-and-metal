package com.gymmane.app

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

object HrBridge {
    const val METHOD = "gymmane/hr"
    const val EVENTS = "gymmane/hr/stream"

    private const val REQUEST_CODE = 4272
    private const val CONNECT_TIMEOUT_MS = 15_000L

    private val HR_SERVICE: UUID = UUID.fromString("0000180D-0000-1000-8000-00805F9B34FB")
    private val HR_MEASUREMENT: UUID = UUID.fromString("00002A37-0000-1000-8000-00805F9B34FB")
    private val BATTERY_SERVICE: UUID = UUID.fromString("0000180F-0000-1000-8000-00805F9B34FB")
    private val BATTERY_LEVEL: UUID = UUID.fromString("00002A19-0000-1000-8000-00805F9B34FB")
    private val CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805F9B34FB")

    private val main = Handler(Looper.getMainLooper())

    private var activity: Activity? = null
    private var sink: EventChannel.EventSink? = null
    private var gatt: BluetoothGatt? = null
    private var scanning: ScanCallback? = null
    private var pendingConnect: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingAction: (() -> Unit)? = null
    private var suppressDrop: BluetoothGatt? = null
    private val seen = mutableSetOf<String>()

    private val adapter: BluetoothAdapter?
        get() = activity?.getSystemService(BluetoothManager::class.java)?.adapter

    private val neededPermissions: Array<String>
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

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
        methods.setMethodCallHandler { call, result -> handle(call, result) }
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val action = pendingAction
        val result = pendingPermissionResult
        pendingAction = null
        pendingPermissionResult = null
        if (grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }) {
            action?.invoke()
        } else {
            emit(mapOf("event" to "drop", "reason" to "permission"))
            result?.success(null)
        }
        return true
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scan" -> withPermission(result) {
                scan()
                result.success(null)
            }
            "stopScan" -> {
                stopScan()
                result.success(null)
            }
            "connect" -> {
                val address = call.argument<String>("deviceId")
                if (address.isNullOrBlank()) {
                    result.success(null)
                    return
                }
                withPermission(result) { connect(address, result) }
            }
            "disconnect" -> {
                close()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun withPermission(result: MethodChannel.Result, action: () -> Unit) {
        val activity = this.activity
        if (activity == null) {
            result.success(null)
            return
        }
        val missing = neededPermissions.filter {
            activity.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            action()
            return
        }
        pendingAction = action
        pendingPermissionResult = result
        activity.requestPermissions(missing.toTypedArray(), REQUEST_CODE)
    }

    private fun scan() {
        stopScan()
        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                main.post {
                    val address = result.device.address
                    if (!seen.add(address)) return@post
                    val name = result.scanRecord?.deviceName ?: result.device.name ?: return@post
                    emit(mapOf("event" to "found", "id" to address, "name" to name))
                }
            }

            override fun onScanFailed(errorCode: Int) {
                main.post { emit(mapOf("event" to "drop", "reason" to "scan")) }
            }
        }
        scanning = callback
        val scanner = adapter?.bluetoothLeScanner
        if (scanner == null) {
            scanning = null
            emit(mapOf("event" to "drop", "reason" to "scan"))
            return
        }
        val settings = ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build()
        try {
            scanner.startScan(null, settings, callback)
        } catch (e: SecurityException) {
            scanning = null
            emit(mapOf("event" to "drop", "reason" to "permission"))
        }
    }

    private fun stopScan() {
        val callback = scanning ?: return
        adapter?.bluetoothLeScanner?.stopScan(callback)
        scanning = null
    }

    private fun connect(address: String, result: MethodChannel.Result) {
        close()
        val previous = pendingConnect
        pendingConnect = null
        previous?.success(null)
        val adapter = adapter
        if (adapter == null || !adapter.isEnabled) {
            result.success(null)
            return
        }
        val device = try {
            adapter.getRemoteDevice(address)
        } catch (e: IllegalArgumentException) {
            result.success(null)
            return
        }
        pendingConnect = result
        val transport = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            device.connectGatt(activity, false, gattCallback, BluetoothDevice.TRANSPORT_LE)
        } else {
            device.connectGatt(activity, false, gattCallback)
        }
        if (transport == null) {
            pendingConnect = null
            result.success(null)
            return
        }
        gatt = transport
        main.postDelayed({
            val pending = if (this.gatt === transport) pendingConnect else null
            if (pending != null) {
                pendingConnect = null
                pending.success(null)
                close()
            }
        }, CONNECT_TIMEOUT_MS)
    }

    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            main.post {
                if (newState == BluetoothProfile.STATE_CONNECTED) {
                    if (this@HrBridge.gatt === gatt) gatt.discoverServices()
                    return@post
                }
                if (newState != BluetoothProfile.STATE_DISCONNECTED) return@post
                val active = this@HrBridge.gatt === gatt
                val deliberate = suppressDrop === gatt
                if (deliberate) suppressDrop = null
                if (active) {
                    if (!deliberate) emit(mapOf("event" to "drop", "reason" to "disconnected"))
                    val pending = pendingConnect
                    pendingConnect = null
                    pending?.success(null)
                    this@HrBridge.gatt = null
                }
                try {
                    gatt.close()
                } catch (_: SecurityException) {
                }
            }
        }

        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            main.post {
                if (this@HrBridge.gatt !== gatt) {
                    try {
                        gatt.close()
                    } catch (_: SecurityException) {
                    }
                    return@post
                }
                val service = gatt.getService(HR_SERVICE)
                val measurement = service?.getCharacteristic(HR_MEASUREMENT)
                if (measurement == null || status != BluetoothGatt.GATT_SUCCESS) {
                    val pending = pendingConnect
                    pendingConnect = null
                    pending?.success(null)
                    close()
                    return@post
                }
                gatt.setCharacteristicNotification(measurement, true)
                enableNotifications(gatt, measurement)
                gatt.getService(BATTERY_SERVICE)?.getCharacteristic(BATTERY_LEVEL)?.let { gatt.readCharacteristic(it) }
                val pending = pendingConnect
                pendingConnect = null
                pending?.success(mapOf("id" to gatt.device.address, "name" to (gatt.device.name ?: gatt.device.address)))
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onCharacteristicChanged(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) beat(characteristic.value)
        }

        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            beat(value)
        }

        @Deprecated("Deprecated in Java")
        override fun onCharacteristicRead(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            status: Int,
        ) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) battery(gatt, characteristic, status, characteristic.value)
        }

        override fun onCharacteristicRead(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
            status: Int,
        ) {
            battery(gatt, characteristic, status, value)
        }
    }

    private fun enableNotifications(gatt: BluetoothGatt, measurement: BluetoothGattCharacteristic) {
        val descriptor = measurement.getDescriptor(CCCD) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            gatt.writeDescriptor(descriptor, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE)
        } else {
            @Suppress("DEPRECATION")
            descriptor.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
            @Suppress("DEPRECATION")
            gatt.writeDescriptor(descriptor)
        }
    }

    private fun battery(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic, status: Int, value: ByteArray) {
        if (characteristic.uuid != BATTERY_LEVEL || status != BluetoothGatt.GATT_SUCCESS || value.isEmpty()) return
        emit(mapOf("event" to "battery", "id" to gatt.device.address, "battery" to (value[0].toInt() and 0xFF)))
    }

    private fun beat(value: ByteArray) {
        val bpm = parse(value) ?: return
        emit(mapOf("event" to "hr", "ms" to System.currentTimeMillis(), "bpm" to bpm))
    }

    private fun parse(value: ByteArray): Int? {
        if (value.size < 2) return null
        val flags = value[0].toInt() and 0xFF
        if (flags and 0x01 != 0) {
            if (value.size < 3) return null
            return (value[1].toInt() and 0xFF) or ((value[2].toInt() and 0xFF) shl 8)
        }
        return value[1].toInt() and 0xFF
    }

    private fun close() {
        stopScan()
        seen.clear()
        val unanswered = pendingConnect
        pendingConnect = null
        unanswered?.success(null)
        val current = gatt
        gatt = null
        if (current != null) {
            suppressDrop = current
            try {
                current.disconnect()
            } catch (_: SecurityException) {
            } finally {
                try {
                    current.close()
                } catch (_: SecurityException) {
                }
            }
        }
    }

    private fun emit(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }
}

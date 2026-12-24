package com.omnicalc.omnicalc

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import android.view.WindowManager
import io.flutter.plugin.common.EventChannel

/**
 * Streams the compass or the level to Dart while its screen is open.
 *
 * "compass" sends [degrees from magnetic north, accuracy 0 to 3].
 * "level" sends the pull of gravity along the screen's right, top and front.
 * Both follow the screen as it rotates.
 */
internal class MotionSensors(private val activity: Activity) :
    EventChannel.StreamHandler, SensorEventListener {
    private val manager = activity.getSystemService(Activity.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var active: List<Sensor> = emptyList()
    private var magnetAccuracy = SensorManager.SENSOR_STATUS_ACCURACY_HIGH
    private val turned = FloatArray(9)
    private val onScreen = FloatArray(9)
    private val angles = FloatArray(3)

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val wanted = if (arguments == "compass") {
            // The rotation sensor blends compass, gyroscope and gravity. It can
            // work without a compass, so ask for the compass too.
            val magnet = manager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
            val rotation = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                ?: manager.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
            if (magnet == null || rotation == null) emptyList() else listOf(rotation, magnet)
        } else {
            listOfNotNull(
                manager.getDefaultSensor(Sensor.TYPE_GRAVITY)
                    ?: manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER),
            )
        }
        if (wanted.isEmpty()) {
            events.error("unavailable", "No such sensor", null)
            return
        }
        sink = events
        active = wanted
        // Both hands may be busy, so keep the screen on.
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        resume()
    }

    override fun onCancel(arguments: Any?) {
        pause()
        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        active = emptyList()
        sink = null
    }

    fun pause() = manager.unregisterListener(this)

    fun resume() {
        for (s in active) manager.registerListener(this, s, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) magnetAccuracy = accuracy
    }

    @Suppress("DEPRECATION") // The replacement needs Android 11.
    private fun screenTurn() = activity.windowManager.defaultDisplay.rotation

    override fun onSensorChanged(event: SensorEvent) {
        val sink = sink ?: return
        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> magnetAccuracy = event.accuracy
            Sensor.TYPE_GRAVITY, Sensor.TYPE_ACCELEROMETER -> {
                val (x, y, z) = event.values.map { it.toDouble() }
                val (right, top) = when (screenTurn()) {
                    Surface.ROTATION_90 -> -y to x
                    Surface.ROTATION_180 -> -x to -y
                    Surface.ROTATION_270 -> y to -x
                    else -> x to y
                }
                sink.success(listOf(right, top, z))
            }
            else -> {
                // Some phones report extra values that this call refuses.
                SensorManager.getRotationMatrixFromVector(turned, event.values.copyOf(4))
                val (x, y) = when (screenTurn()) {
                    Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                    Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                    Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                    else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
                }
                SensorManager.remapCoordinateSystem(turned, x, y, onScreen)
                SensorManager.getOrientation(onScreen, angles)
                val degrees = (Math.toDegrees(angles[0].toDouble()) + 360) % 360
                sink.success(listOf(degrees, magnetAccuracy.coerceAtLeast(0).toDouble()))
            }
        }
    }
}

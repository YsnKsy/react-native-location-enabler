package com.reactnativelocationenabler

import android.app.Activity
import android.content.Intent
import android.content.IntentSender
import android.util.Log
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.BaseActivityEventListener
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.modules.core.DeviceEventManagerModule
import com.google.android.gms.common.api.ResolvableApiException
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.LocationSettingsRequest
import com.google.android.gms.location.Priority

class LocationEnablerModule(reactContext: ReactApplicationContext) :
  ReactContextBaseJavaModule(reactContext) {

  /** Promise of the resolution dialog being shown, resolved in onActivityResult. */
  private var pendingResolution: Promise? = null

  private val activityEventListener = object : BaseActivityEventListener() {
    override fun onActivityResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?) {
      if (requestCode != REQUEST_TURN_DEVICE_LOCATION_ON) return
      val promise = pendingResolution
      pendingResolution = null
      settle(promise, resultCode == Activity.RESULT_OK)
    }
  }

  init {
    reactContext.addActivityEventListener(activityEventListener)
  }

  override fun getName(): String = NAME

  override fun getConstants(): Map<String, Any> = mapOf(
    "HIGH_ACCURACY" to Priority.PRIORITY_HIGH_ACCURACY,
    "BALANCED_POWER_ACCURACY" to Priority.PRIORITY_BALANCED_POWER_ACCURACY,
    "LOW_POWER" to Priority.PRIORITY_LOW_POWER,
    "NO_POWER" to Priority.PRIORITY_PASSIVE,
  )

  /** Checks the settings; resolves and emits `locationEnabled`. */
  @ReactMethod
  fun checkSettings(config: ReadableMap, promise: Promise) {
    val activity = reactApplicationContext.currentActivity
    if (activity == null) {
      Log.w(NAME, "checkSettings: no current activity")
      settle(promise, false)
      return
    }
    LocationServices.getSettingsClient(activity)
      .checkLocationSettings(buildSettingsRequest(config))
      .addOnSuccessListener { settle(promise, true) }
      .addOnFailureListener { settle(promise, false) }
  }

  /**
   * Shows Play Services' dialog when the settings can be resolved. Resolves `true` at once
   * when they are already satisfied, `false` when they cannot be resolved, otherwise with
   * the user's choice in the dialog.
   */
  @ReactMethod
  fun requestResolutionSettings(config: ReadableMap, promise: Promise) {
    val activity = reactApplicationContext.currentActivity
    if (activity == null) {
      Log.w(NAME, "requestResolutionSettings: no current activity")
      settle(promise, false)
      return
    }
    LocationServices.getSettingsClient(activity)
      .checkLocationSettings(buildSettingsRequest(config))
      .addOnSuccessListener { settle(promise, true) }
      .addOnFailureListener { exception ->
        if (exception !is ResolvableApiException) {
          settle(promise, false)
          return@addOnFailureListener
        }
        // Only one dialog at a time: an earlier caller still waiting gets `false`.
        pendingResolution?.resolve(false)
        pendingResolution = promise
        try {
          exception.startResolutionForResult(activity, REQUEST_TURN_DEVICE_LOCATION_ON)
        } catch (e: IntentSender.SendIntentException) {
          Log.e(NAME, "requestResolutionSettings: cannot start the resolution", e)
          pendingResolution = null
          settle(promise, false)
        }
      }
  }

  // Required by NativeEventEmitter (RN >= 0.65); events are emitted whatever the count.
  @ReactMethod
  fun addListener(@Suppress("UNUSED_PARAMETER") eventName: String) = Unit

  @ReactMethod
  fun removeListeners(@Suppress("UNUSED_PARAMETER") count: Double) = Unit

  override fun invalidate() {
    reactApplicationContext.removeActivityEventListener(activityEventListener)
    pendingResolution?.resolve(false)
    pendingResolution = null
    super.invalidate()
  }

  private fun buildSettingsRequest(config: ReadableMap): LocationSettingsRequest {
    val priority =
      if (config.hasKey("priority")) config.getInt("priority") else Priority.PRIORITY_BALANCED_POWER_ACCURACY
    val alwaysShow = config.hasKey("alwaysShow") && config.getBoolean("alwaysShow")
    val needBle = config.hasKey("needBle") && config.getBoolean("needBle")
    val locationRequest = LocationRequest.Builder(priority, LOCATION_INTERVAL_MS).build()
    return LocationSettingsRequest.Builder()
      .addLocationRequest(locationRequest)
      .setAlwaysShow(alwaysShow)
      .setNeedBle(needBle)
      .build()
  }

  /** Resolves [promise] (when given) and emits the event with the same value. */
  private fun settle(promise: Promise?, locationEnabled: Boolean) {
    promise?.resolve(locationEnabled)
    if (!reactApplicationContext.hasActiveReactInstance()) return
    val payload = Arguments.createMap().apply { putBoolean("locationEnabled", locationEnabled) }
    reactApplicationContext
      .getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
      .emit(EVENT_NAME, payload)
  }

  companion object {
    const val NAME = "LocationEnabler"
    const val EVENT_NAME = "onChangeLocationSettings"
    private const val REQUEST_TURN_DEVICE_LOCATION_ON = 29
    // Only used to build the settings request: no location updates are requested.
    private const val LOCATION_INTERVAL_MS = 10_000L
  }
}

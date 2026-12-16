package com.reactnativelocationenabler

import android.app.Activity
import android.content.Intent
import android.content.IntentSender
import android.util.Log
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.BaseActivityEventListener
import com.facebook.react.bridge.LifecycleEventListener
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
import java.lang.ref.WeakReference
import java.util.concurrent.atomic.AtomicReference

class LocationEnablerModule(reactContext: ReactApplicationContext) :
  ReactContextBaseJavaModule(reactContext) {

  /** A caller of requestResolutionSettings waiting for the dialog, with its own request. */
  private class PendingResolution(val promise: Promise, val request: LocationSettingsRequest)

  /**
   * Callers waiting for the resolution dialog being shown (empty when none is shown); the
   * first one opened it. Swapped atomically: invalidate() may run on another thread than the
   * main-thread Play Services callbacks.
   */
  private val pendingResolutions = AtomicReference<List<PendingResolution>>(emptyList())

  /** The activity that showed the dialog, to tell a lost dialog result from a pending one. */
  @Volatile private var dialogActivity: WeakReference<Activity>? = null

  private val activityEventListener = object : BaseActivityEventListener() {
    override fun onActivityResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?) {
      if (requestCode != REQUEST_TURN_DEVICE_LOCATION_ON) return
      // Nobody waits (a dialog started before a JS reload, or another user of code 29).
      val pending = takePendingResolutions()
      if (pending.isEmpty()) return
      settleResolutions(pending, resultCode == Activity.RESULT_OK)
    }
  }

  private val lifecycleEventListener = object : LifecycleEventListener {
    override fun onHostResume() = Unit

    override fun onHostPause() = Unit

    // The activity that showed the dialog is going away for good: its result will never come
    // back, so the waiting callers would wait forever. A recreated activity (configuration
    // change, "Don't keep activities") is not finishing and still receives the result.
    override fun onHostDestroy() {
      val shownBy = dialogActivity?.get()
      if (shownBy == null || shownBy.isFinishing) {
        settle(takePendingResolutions().map { it.promise }, false)
      }
    }
  }

  init {
    reactContext.addActivityEventListener(activityEventListener)
    reactContext.addLifecycleEventListener(lifecycleEventListener)
  }

  override fun getName(): String = NAME

  // Kept for apps reading NativeModules.LocationEnabler directly: the JS wrapper's PRIORITIES
  // (src/types.ts, the source of truth) holds the same values.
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
    val request = buildSettingsRequest(config) ?: return settle(promise, false)
    LocationServices.getSettingsClient(activity)
      .checkLocationSettings(request)
      .addOnSuccessListener { settle(promise, true) }
      .addOnFailureListener { settle(promise, false) }
  }

  /**
   * Shows Play Services' dialog when the settings can be resolved. Resolves `true` at once
   * when they are already satisfied, `false` when they cannot be resolved, otherwise with
   * the user's choice in the dialog. A caller arriving while the dialog is shown does not open
   * a second one: once it closes, it resolves with whether its own settings are satisfied.
   */
  @ReactMethod
  fun requestResolutionSettings(config: ReadableMap, promise: Promise) {
    val activity = reactApplicationContext.currentActivity
    if (activity == null) {
      Log.w(NAME, "requestResolutionSettings: no current activity")
      settle(promise, false)
      return
    }
    val request = buildSettingsRequest(config) ?: return settle(promise, false)
    LocationServices.getSettingsClient(activity)
      .checkLocationSettings(request)
      .addOnSuccessListener { settle(promise, true) }
      .addOnFailureListener { exception ->
        if (exception !is ResolvableApiException) {
          settle(promise, false)
          return@addOnFailureListener
        }
        // The activity may have gone while the settings were being checked.
        val current = reactApplicationContext.currentActivity
        if (current == null || current.isFinishing || current.isDestroyed) {
          Log.w(NAME, "requestResolutionSettings: no activity to show the dialog")
          settle(promise, false)
          return@addOnFailureListener
        }
        // A dialog whose activity is finishing will never report back: release its callers.
        // A recreated activity (destroyed, not finishing) still receives the result.
        val shownBy = dialogActivity?.get()
        if (pendingResolutions.get().isNotEmpty() && shownBy != null && shownBy.isFinishing) {
          Log.w(NAME, "requestResolutionSettings: the previous dialog's result was lost")
          settle(takePendingResolutions().map { it.promise }, false)
        }
        // One dialog at a time: a caller arriving while it is shown waits for it to close.
        val waiter = PendingResolution(promise, request)
        val alreadyShown = pendingResolutions.getAndUpdate { it + waiter }.isNotEmpty()
        if (alreadyShown) return@addOnFailureListener
        dialogActivity = WeakReference(current)
        try {
          exception.startResolutionForResult(current, REQUEST_TURN_DEVICE_LOCATION_ON)
        } catch (e: IntentSender.SendIntentException) {
          Log.e(NAME, "requestResolutionSettings: cannot start the resolution", e)
          settle(takePendingResolutions().map { it.promise }, false)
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
    reactApplicationContext.removeLifecycleEventListener(lifecycleEventListener)
    // Tearing down: resolve the waiting callers without emitting to a dying JS runtime.
    takePendingResolutions().forEach { it.promise.resolve(false) }
    super.invalidate()
  }

  /**
   * The settings request for [config], or null when it is invalid (a value of the wrong type,
   * a priority that is not one of Priority.PRIORITY_*): the caller then resolves `false`
   * instead of throwing inside a @ReactMethod.
   */
  private fun buildSettingsRequest(config: ReadableMap): LocationSettingsRequest? =
    try {
      // A key that is absent or null (`undefined`/`null` in JS) takes its default.
      fun has(key: String) = config.hasKey(key) && !config.isNull(key)
      val priority = if (has("priority")) config.getInt("priority") else Priority.PRIORITY_BALANCED_POWER_ACCURACY
      val alwaysShow = has("alwaysShow") && config.getBoolean("alwaysShow")
      val needBle = has("needBle") && config.getBoolean("needBle")
      val locationRequest = LocationRequest.Builder(priority, LOCATION_INTERVAL_MS).build()
      LocationSettingsRequest.Builder()
        .addLocationRequest(locationRequest)
        .setAlwaysShow(alwaysShow)
        .setNeedBle(needBle)
        .build()
    } catch (e: RuntimeException) {
      Log.e(NAME, "invalid config: $config", e)
      null
    }

  private fun takePendingResolutions(): List<PendingResolution> {
    dialogActivity = null
    return pendingResolutions.getAndSet(emptyList())
  }

  /**
   * The dialog closed: the caller that opened it gets the user's choice; a caller that waited
   * with its own config gets whether that config is now satisfied (no second dialog).
   */
  private fun settleResolutions(pending: List<PendingResolution>, accepted: Boolean) {
    settle(pending.first().promise, accepted)
    val waiters = pending.drop(1)
    if (waiters.isEmpty()) return
    val activity = reactApplicationContext.currentActivity
    if (activity == null) {
      settle(waiters.map { it.promise }, false)
      return
    }
    val client = LocationServices.getSettingsClient(activity)
    waiters.forEach { waiter ->
      client.checkLocationSettings(waiter.request)
        .addOnSuccessListener { settle(waiter.promise, true) }
        .addOnFailureListener { settle(waiter.promise, false) }
    }
  }

  private fun settle(promise: Promise, locationEnabled: Boolean) = settle(listOf(promise), locationEnabled)

  /** Resolves [promises] and emits the event once with the same value; nothing when empty. */
  private fun settle(promises: List<Promise>, locationEnabled: Boolean) {
    if (promises.isEmpty()) return
    promises.forEach { it.resolve(locationEnabled) }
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

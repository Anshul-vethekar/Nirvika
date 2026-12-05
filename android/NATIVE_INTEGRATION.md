# NIRVIKA — Native Android (Kotlin) Integration

This document describes the exact native contract the Dart/Flutter layer is
coded against, every permission we request and why, the foreground-service-type
rationale, and the **real** platform limitations. Nothing here claims a
capability works when it does not — the app is a safety tool and honesty about
limits is a correctness requirement.

---

## 1. Channel contract

Package: `com.nirvika.nirvika_mobile`
Source dir: `app/src/main/kotlin/com/nirvika/nirvika_mobile/`

### MethodChannel `com.nirvika/native`

All methods take a `Map` of arguments and return a `Map`.

| Method | Arguments | Result |
| --- | --- | --- |
| `startProtectionService` | `shakeEnabled:Boolean, shakeSensitivity:Double, voicePhraseEnabled:Boolean, voicePhrase:String, volumeKeyEnabled:Boolean, fallDetectionEnabled:Boolean` | `{started:Boolean, foreground:Boolean, unavailable:List<String>}` |
| `stopProtectionService` | — | `{stopped:Boolean}` |
| `protectionStatus` | — | `{running:Boolean, sensorsActive:Boolean, microphoneActive:Boolean, volumeKeyActive:Boolean, batteryLevel:Int, batteryOptimized:Boolean, notificationsEnabled:Boolean, sdkInt:Int}` |
| `sendSms` | `recipients:List<String>, body:String, incidentRef:String` | `{results:List<Map{recipient,status,detail}>, permissionGranted:Boolean}` |
| `openSmsComposer` | `recipients:List<String>, body:String` | `{opened:Boolean}` |
| `startAudioRecording` | `incidentRef:String` | `{started:Boolean, path:String, error:String?}` |
| `stopAudioRecording` | — | `{path:String, durationSeconds:Int, sizeBytes:Long}` (+ `error:String?`) |
| `startVideoRecording` | `incidentRef:String` | `{started:Boolean, path:String, error:String?}` |
| `stopVideoRecording` | — | `{path:String, durationSeconds:Int, error:String?}` |
| `getDeviceStatus` | — | `{batteryLevel:Int, charging:Boolean, networkType:String, locationEnabled:Boolean}` |
| `requestIgnoreBatteryOptimizations` | — | `{prompted:Boolean}` |
| `calibrateShake` | `seconds:Int` | `{maxMagnitude:Double, averageMagnitude:Double, recommendedThreshold:Double, samples:Int}` |
| `testVoicePhrase` | `phrase:String, seconds:Int` | `{heard:Boolean, transcript:String, recognizerAvailable:Boolean}` |
| `openAppSettings` | — | `{opened:Boolean}` |

`batteryOptimized = true` means the app IS subject to battery optimization
(i.e. `!isIgnoringBatteryOptimizations`). This is the "you may be killed"
state the UI should warn about.

### EventChannel `com.nirvika/events`

Emits a `Map` per detection:

```
{ type: "SHAKE" | "FALL" | "VOICE_PHRASE" | "VOLUME_BUTTON", magnitude?: Double, at: Long }
```

Events are emitted **only** while the corresponding capability is started AND
actually available (registered detector / granted permission / present
recognizer). `magnitude` is filled for `SHAKE`/`FALL` (multiples of g).

`NativeBridge` (`NativeBridge.kt`) is the single bridge: the Flutter engine's
`EventSink` is registered by `MainActivity` (`onListen`) and cleared on
`onCancel`. The long-lived `ProtectionForegroundService` reaches the sink
through `NativeBridge.emit(...)`, which always posts to the main thread
(required by the platform-channel contract).

---

## 2. Permissions and why each is needed

| Permission | Reason | Notes |
| --- | --- | --- |
| `INTERNET` | Map tiles, optional reverse-geocoding, plugin traffic. | Normal. |
| `ACCESS_NETWORK_STATE` | `getDeviceStatus.networkType`, choose offline behaviour. | Normal, read-only. |
| `ACCESS_FINE_LOCATION` | Attach precise position to the SOS SMS / share flow. | Runtime. |
| `ACCESS_COARSE_LOCATION` | Fallback position when fine is denied/unavailable. | Runtime. |
| `ACCESS_BACKGROUND_LOCATION` | Keep sharing position while the protection service runs and the app is backgrounded. | Runtime (API 29+). |
| `SEND_SMS` | Send the emergency SMS directly without opening an app. | **Dangerous**, runtime. |
| `RECORD_AUDIO` | Voice safe-phrase detection + audio evidence capture. | **Dangerous**, runtime. |
| `CAMERA` | Video evidence capture (best-effort; see limitations). | **Dangerous**, runtime. |
| `FOREGROUND_SERVICE` | Required to run `ProtectionForegroundService`. | Normal. |
| `FOREGROUND_SERVICE_LOCATION` | Declares the `location` FGS type (API 34+ enforcement). | Normal. |
| `FOREGROUND_SERVICE_MICROPHONE` | Declares the `microphone` FGS type (voice detection). | Normal. |
| `FOREGROUND_SERVICE_CAMERA` | Declares the `camera` FGS type (video evidence). | Normal. |
| `POST_NOTIFICATIONS` | Show the mandatory persistent protection notification (API 33+). | Runtime. |
| `WAKE_LOCK` | Keep the CPU alive during an active emergency so monitoring does not stall. | Normal. |
| `VIBRATE` | Haptic feedback for countdowns / alarms. | Normal. |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Let the user exempt NIRVIKA so OEM battery savers do not kill monitoring. | Special; opens a system dialog. |

We deliberately **do NOT** add `BIND_ACCESSIBILITY_SERVICE`. Intercepting the UI
would let the app read everything on screen — unacceptable for a trustworthy
safety app. As a consequence, hardware volume-key presses cannot be captured
reliably (see §4).

`<uses-feature>` for `android.hardware.camera` and
`android.hardware.location.gps` are declared `required="false"` so the app still
installs on devices lacking them.

---

## 3. Foreground-service-type rationale

`ProtectionForegroundService` computes its foreground service type as an `int`
from the enabled capabilities (guarded by `SDK_INT >= 29`, else `0`):

```
LOCATION                        // always: the emergency flow shares position
| MICROPHONE   (if voicePhraseEnabled)
| CAMERA       (if a camera capability is enabled)
```

The manifest declares a **superset** of what may be used at runtime:

```xml
android:foregroundServiceType="location|microphone|camera"
```

Rationale:

- `startForeground` on API 29+ must pass a type that is a subset of the
  manifest-declared types, so the manifest must include every value we might
  compute.
- API 34+ additionally requires the matching `FOREGROUND_SERVICE_*` permissions
  (declared in §2) and a running use that justifies each type. We only add
  `microphone` when the voice detector will really use the mic, and `camera`
  only when a camera capability is enabled — over-declaring types we do not use
  is both dishonest and a Play-policy risk.
- Below API 29 the concept does not exist, so we pass `0`.

The notification (channel id `nirvika_protection`) is **persistent and visible**
and names the active capabilities. Monitoring stops when the user taps the
notification's "Stop" action, or when `stopProtectionService` is called.

---

## 4. Platform limitations (read before trusting any capability)

### 4a. Volume-key detection — unreliable by design

Android exposes **no public API** to observe physical volume-key presses. The
`VolumeKeyDetector` relies on side effects: a `ContentObserver` on the volume
system-settings URIs and the hidden `android.media.VOLUME_CHANGED_ACTION`
broadcast.

- It fires only on OEM/Android versions that deliver one of those signals to the
  app; on many devices it never fires, or fires only in the foreground.
- It must **never** be the sole trigger. The manual SOS button is the
  guaranteed path.
- We refuse to request accessibility permissions to intercept key events.

### 4b. Background voice detection — best-effort only

`VoicePhraseDetector` uses `SpeechRecognizer` with partial results and a
`PREFER_OFFLINE` hint. Matching is **local only** — NIRVIKA never uploads the
conversation (the OS recognizer may still use the network; that is out of our
control).

- Works **only** while the foreground service is alive and the notification is
  shown.
- Requires `RECORD_AUDIO`; otherwise `start()` fails and `unavailableReason` is
  set.
- Android may throttle/terminate background mic access (Doze, OEM "app freeze").
- Does **not** work when the phone is off, or during a phone call that holds the
  mic. Continuous recognition is inherently interrupted, so the detector
  re-arms itself after results and recoverable errors with a short delay.
- Manual SOS fallback is mandatory.

### 4c. SMS delivery semantics — SUBMITTED ≠ DELIVERED

`SmsDispatcher` reports per-recipient status using the documented vocabulary
**`SUBMITTED` | `FAILED` | `UNKNOWN`**:

- A successful `SmsManager.sendTextMessage` / `sendMultipartTextMessage` call
  means the OS accepted the request → `SUBMITTED`. It is **not** proof of
  delivery.
- Missing `SEND_SMS` → `permissionGranted=false` and every recipient is
  `FAILED` with detail `"SEND_SMS permission not granted"`.
- Exceptions → `FAILED` with the exception message; anything unclassifiable →
  `UNKNOWN`.
- `SENT` and `DELIVERED` `PendingIntent`s are registered. `SENT`/`DELIVERED`
  results are recorded asynchronously; `DELIVERED` is surfaced **only in the
  `detail` field** (as `"DELIVERED"`) when the carrier actually confirms receipt,
  never as the returned status.

`openSmsComposer` uses `ACTION_SENDTO` with `smsto:` + semicolon-joined
recipients and returns `{opened:false}` on `ActivityNotFoundException`.

### 4d. Fall detection — heuristic, non-medical

`FallDetector` looks for a low-g window followed by a high-g impact within a
window. That same signature is produced by dropping the phone on a bed or
tossing it on a sofa, and is missed for soft falls or when the phone is held.

- It is a convenience trigger, **not** a validated medical algorithm.
- The app **must** ask the user to confirm any detected fall (with a countdown)
  before treating it as an emergency. It is never a silent confirmation.
- Shake detection is likewise heuristic and produces both false positives and
  false negatives.

### 4e. Video evidence — not guaranteed

`MediaCaptureManager` fully implements audio capture (AAC/MPEG-4, real path,
duration, size). Video capture attempts the legacy `MediaRecorder` +
`Camera` binding; because modern Android normally requires a bound
camera/surface (CameraX/Camera2), this frequently fails. On failure it returns a
clear `error` string — it never reports a fake success.

---

## 5. Build configuration notes

- `minSdk = 24` in `app/build.gradle.kts`.
- `manifestPlaceholders["GOOGLE_MAPS_API_KEY"]` is populated from the Gradle
  property `GOOGLE_MAPS_API_KEY` (empty string if unset). Provide it via
  `-PGOOGLE_MAPS_API_KEY=...` or `gradle.properties` so the Google Maps Flutter
  plugin can render.
- Dependencies: `androidx.core:core-ktx:1.13.1` and
  `org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1`.
- Java 17 (`sourceCompatibility`/`targetCompatibility`/`jvmTarget`).

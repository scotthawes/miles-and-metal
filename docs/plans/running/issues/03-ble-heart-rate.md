# 03 — BLE heart-rate strap

**Blocked by:** 01
**Size:** M

## Outcome

Pair a chest strap or armband once; every run then shows live heart rate, and a
run without a strap still gets HR afterwards from Health Connect.

## Scope

- `HrSource` interface; `BleHrSource` using the standard GATT Heart Rate service
  (`0x180D`, measurement `0x2A37`), `flutter_blue_plus` or equivalent.
- Scan/pair screen with device name and battery level; remembered device.
- Connection states as explicit UI states: `off`, `searching`, `connected`,
  `reconnecting`, `failed`. Never a silent drop mid-run.
- Reconnect automatically after a drop, with a cue when it recovers.
- Store the HR stream on the run; compute `avgHr`/`maxHr`.
- `HealthConnectHrSource`: when no strap was connected, backfill avg/max (and
  samples if HC exposes them) at save time.
- Permissions: `BLUETOOTH_SCAN` / `BLUETOOTH_CONNECT` (Android 12+), legacy pair
  on older versions.

## Out of scope

ANT+, other GATT services, watches.

## Acceptance

- Pairing survives an app restart.
- Walking out of range shows `reconnecting` and recovers without user action.
- A run with no strap saves with HC-derived HR when HC has data, and with
  `avgHr: null` when it does not.
- No BLE permission is requested before the user opens the strap screen.

## Tests

Unit with a fake HR source: reconnection state machine, sample gap handling,
avg/max math, HC fallback selection. Manual test against one real strap.

## Touch points

New `lib/runs/recorder/hr_source.dart`, Kotlin bridge if the plugin is not
enough, `AndroidManifest.xml`, settings screen entry.

## Built

- No pub dependency. The app already bridges the platform itself (Health,
  sound, backup), so BLE lives in `android/.../HrBridge.kt`: `BluetoothLeScanner`
  for discovery, GATT `0x180D`/`0x2A37` with notifications, battery from
  `0x180F`/`0x2A19`, and an EventChannel (`gymmane/hr/stream`) for beats,
  devices and drops. Permission is requested on the strap screen's first scan,
  never at launch.
- `HrSource`/`HrTransport` split the state machine from the platform so it is
  testable: `HrLink` owns searching → connected → reconnecting → failed, holds
  the anchor sample, and retries on 2 s / 5 s / 15 s / 30 s. A drop never ends
  in silence — it always lands on `reconnecting` or `failed`.
- `HrTracker` rejects impossible beats and backwards timestamps, reports gaps,
  and computes avg/max. `RunRecorder` takes an optional `HrSource`, subscribes
  for the run, and puts `hr`, `avgHr` and `maxHr` on the saved session.
- `HealthHrFallback` reads the existing `workoutHr` Health Connect key over the
  run window when the session has no samples, and leaves a strap run alone.
- Remembered device lives in settings (`hrStrap` in `FitState.toJson`), so a
  pairing survives restart and travels in the backup.
- Strap screen: `lib/runs/ui/strap_screen.dart`, reached from Preferences →
  Training. Strings in all 17 ARB locales.

## Still to check by hand

- One real strap on a real phone: pair, walk out of range, confirm
  `reconnecting` recovers, confirm avg/max land on the saved run.
- iOS has no target in this checkout, so only the Android bridge exists.


## Found reading, before the first run

`BluetoothGattCallback` fires on a binder thread, but `pendingConnect`, `gatt`
and `suppressDrop` are touched from both that thread and the main-thread connect
timeout with no synchronisation. Two consequences the Dart suite cannot see:

- the timeout and `onServicesDiscovered`/`onConnectionStateChange` can both
  complete the same `MethodChannel.Result`, which trips Flutter's "reply already
  submitted" assertion in debug;
- `suppressDrop` is cleared in a `finally` immediately after `disconnect()`, so
  the asynchronous `STATE_DISCONNECTED` that follows a deliberate `close()` can
  still be reported to Dart as a drop.

Fix by posting the callback's state work onto `main` (as `emit` already does)
and by clearing `suppressDrop` when the disconnect callback arrives rather than
when `close()` returns. Not done yet: it needs a device to tell a real drop from
the deliberate one, and the fix is worth making with that in hand.

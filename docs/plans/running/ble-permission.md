# The strap screen explains a Bluetooth refusal

Ticket: `docs/plans/running/issues/11-permissions-onboarding.md`.

## Why

The heart-rate bridge already reports why a scan could not start: a `drop`
event with the reason `permission` (the Bluetooth scan/connect permission was
denied) or `scan` (the scanner would not start, usually Bluetooth off). The
strap screen ignored the stream, so a denied scan left the button reading
"Stop scan" with no devices and no explanation.

## What changes

- **`android/.../HrBridge.kt`** — a missing or disabled adapter now emits a
  `scan` drop instead of starting nothing silently, and a scan that begins but
  throws a `SecurityException` emits `permission`.
- **`lib/runs/ui/strap_screen.dart`** — subscribes to the transport's drops and
  reacts only to `permission` and `scan` (a disconnect is not a scan failure),
  stops the scan state, and shows a card: the permission copy with a link to the
  app's settings page, the Bluetooth-off copy with a link to the system
  Bluetooth switch. Starting a scan or picking a device clears the card. The
  transport is injectable so a fake can drive the card in a test.
- **All 17 ARBs** — `hrStrapPermission` and `hrStrapBluetoothOff`.

## Decisions

- **Two destinations, not one.** A denied permission is fixed on the app's
  settings page; Bluetooth being off is fixed by the system switch.
- **The card does not block the screen.** The run feature works without a strap
  and the rest of the screen stays usable; the card explains, it does not gate.
- **The bridge already requests the permissions.** No new prompt is added here;
  this is the path back after a denial.
- **No new permission.** The manifest already declares Bluetooth scan and
  connect for Android 12+ and location below it.

## Tests

- `test/strap_screen_test.dart`: a permission drop shows the permission copy, a
  disconnect is ignored, and a scan drop shows the Bluetooth copy.
- `test/i18n_test.dart` for key parity and no hard-coded copy.
- The device pass still checks the denial end to end: deny Bluetooth once, open
  the strap screen, scan, and use the card's shortcut.
- A `permission` or `scan` drop while a run is connecting now surfaces the same
  copy on the live screen's HR row and stops further retries instead of
  sitting on "Searching…". `test/run_hr_link_test.dart` covers both reasons.

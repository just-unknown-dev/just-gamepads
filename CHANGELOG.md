# Changelog

All notable changes to just_gamepads will be documented in this file.

## [0.2.0] - 2026-11-05

A restructure into feature folders, the stick-press rename, fixes on Android, Windows and the web, and honest platform claims.

### Breaking changes

- `GamepadButton.leftStick` → `GamepadButton.leftStickPress` and `GamepadButton.rightStick` → `GamepadButton.rightStickPress`, so "stick" means the stick (`GamepadAxis.leftStickX`) and the click says so, as in just_inputs. The indices (10 and 11) and the wire protocol are unchanged.
- `GamepadBackend` is an `abstract interface class`: a fake implements it, and can no longer extend it.
- Files under `lib/src/` moved into feature folders (below). Only code that imported `src/` files directly is affected; everything public is still exported by `package:just_gamepads/just_gamepads.dart`, under the same names.

### Changed

- `lib/src/` has three feature folders with a barrel each, bottom to top: `models/` (the layout, states, events), `mapping/` (the controller database, the HID mapper, trigger normalization, and the internal wire protocol, browser readers and raw-axis filter) and `backend/` (the backend interface, `GamepadManager`, and the internal native and web backends). Helpers no barrel exports are `@internal`. `test/library_layout_test.dart` guards the layout and the layer order.
- Web: polling stops while no controller is connected and starts again on `gamepadconnected`. A controller whose `Gamepad.timestamp` has not moved since the last frame is not read again, once that browser has been seen to move it (browsers may leave it at 0). One frame callback is reused instead of a new one per frame.
- The README and the pubspec description say which platforms have been built and run with a controller: only Windows so far. Android builds; the web compiles; Linux, iOS and macOS have not been built yet.
- Tests mirror `lib/src/` (`test/models/`, `test/mapping/`, `test/backend/`). New tests cover the browser reading (as a pure function, on the VM), the web polling gate and `RawAxisRest` on its own.
- `test/native_sources_test.dart` checks every native backend's source: the wire keys and axis names it sends are ones the Dart parser reads, button indices stay inside the layout, the plugin classes the pubspec names exist where Flutter looks for them, every source file is in the CMake build, and the native versions follow the pubspec.
- Linux: the button, axis-range and stick/trigger choices moved into `linux/evdev_layout.h`, with gtests in `linux/test/` that the example app builds (`include_just_gamepads_tests`).
- Android: `GamepadEventMapper` has JUnit tests (`android/src/test/`). The unit-test setup is plain JUnit 4.
- The iOS and macOS podspecs and the Android library carry the package version (0.2.0).
- The Apple sources import Foundation explicitly.

### Fixed

- **Android: moving the left stick no longer presses the d-pad.** When nothing handles a joystick's motion, Android makes up `KEYCODE_DPAD_*` key events from the stick and hat (flagged `FLAG_FALLBACK`), and the plugin read them as d-pad presses. Fallback key events are now ignored; the hat is still read from the motion events.
- **Android: a stick or hat released while the app's window was unfocused no longer reads as held.** A window without focus gets no motion events, so a stick let go meanwhile kept its last value until it moved again. Losing focus now reports every controller at rest.
- **Windows: no use-after-free at shutdown.** Removing the WinRT Added/Removed handlers does not wait for a call already running on a WinRT thread, which could then reach a destroyed watcher. The handlers now go through a shared gate (`windows/handler_gate.h`) that `Stop()` closes, waiting for a call inside.
- **Web: triggers of controllers without the standard mapping read 0..1.** The browser reports every axis in -1..1, so such a trigger read -1 at rest and only crossed the trigger-button threshold three quarters of the way down. Axes 4 and 5 are now rescaled before the positional mapper, as every native backend sends them.

### Removed

- The Android test dependencies nothing used (`kotlin-test`, `mockito-core`) and the JUnit Platform test setup, which Gradle 9 could not have run without a launcher.

### Dependencies

- `meta: ^1.9.0`, for `@internal`.

## [0.1.1] - 2026-10-13

- **A controller the platform does not recognise no longer reads as held over while it sits idle.** On the raw path (a generic HID pad, or a wireless receiver whose pad is off or asleep) every axis can read pinned at one end until the device is used — 0 on Windows' 0..1 scale, -1 on a stick — so a game saw the left stick held fully left and walked its player off on its own. Each raw axis now reads 0 until it first moves away from the value it was first read at, as SDL does for joysticks it does not know (`RawAxisRest`, applied per device by the native backend).

## [0.1.0] - 2026-10-02

First release.

- `GamepadManager` reports every connected controller, its connects and disconnects, and full-state snapshots, in one standard layout (`GamepadButton`, `GamepadAxis`) on every platform.
- `GamepadManager.mostRecentlyActiveId` follows the controller a player touched last, ignoring stick drift on idle controllers.
- `GamepadType` and `GamepadDatabase` tell Xbox, PlayStation and Nintendo controllers apart for button glyphs.
- Platforms:
  - **Android:** key and motion events; triggers on either the trigger or the gas/brake axes.
  - **iOS, macOS:** Apple's GameController framework.
  - **Windows:** Windows.Gaming.Input. Xbox controllers through the Gamepad API; PlayStation, Switch and generic controllers through RawGameController, with PlayStation face buttons and axes remapped.
  - **Linux:** evdev with inotify hot-plug; no libraries beyond GTK/GLib.
  - **Web:** the browser Gamepad API, under both dart2js and dart2wasm.
- A hot restart starts the stream afresh: every connected pad is announced again, and on Windows nothing the last session had queued is delivered to the new listener.

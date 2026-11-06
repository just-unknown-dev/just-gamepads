package com.justunknown.justgamepads

import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent

/**
 * Android key codes and motion axes -> the package's standard
 * GamepadButton/GamepadAxis layout. Android's constants are already semantic
 * (KEYCODE_BUTTON_A is the bottom face button on every controller, mapped by
 * the OS key layout files), so every value here is a direct translation.
 */
object GamepadEventMapper {
    /** `SOURCE_GAMEPAD`/`SOURCE_JOYSTICK`, excluding virtual devices. */
    fun isGamepadDevice(device: InputDevice?): Boolean {
        if (device == null || device.isVirtual) return false
        val sources = device.sources
        return (sources and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD ||
            (sources and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK
    }

    /**
     * Whether a key event with these [flags] is a fallback the system made
     * up, not a key the device sent. When a joystick's motion goes unhandled,
     * Android synthesises `KEYCODE_DPAD_*` events from the stick and hat
     * (flagged [KeyEvent.FLAG_FALLBACK]); reading them would press the d-pad
     * whenever the left stick moves. The hat itself is read from the motion
     * events (see [dpadFromHat]).
     */
    fun isSynthesizedFallback(flags: Int): Boolean = (flags and KeyEvent.FLAG_FALLBACK) != 0

    /** GamepadButton.* index, or null for a keycode this layout has no slot for. */
    fun buttonIndexForKeyCode(keyCode: Int): Int? =
        when (keyCode) {
            KeyEvent.KEYCODE_BUTTON_A -> 0
            KeyEvent.KEYCODE_BUTTON_B -> 1
            KeyEvent.KEYCODE_BUTTON_X -> 2
            KeyEvent.KEYCODE_BUTTON_Y -> 3
            KeyEvent.KEYCODE_BUTTON_L1 -> 4
            KeyEvent.KEYCODE_BUTTON_R1 -> 5
            // L2/R2 are usually analog-only (AXIS_LTRIGGER/AXIS_RTRIGGER via
            // motion events, handled in axesForMotionEvent below, with the
            // shared Dart normalizeTriggerButtons deriving the digital
            // button from that) — but some controllers additionally report
            // literal key events for a full press, which these two lines
            // pass through directly when present.
            KeyEvent.KEYCODE_BUTTON_L2 -> 6
            KeyEvent.KEYCODE_BUTTON_R2 -> 7
            KeyEvent.KEYCODE_BUTTON_SELECT -> 8
            KeyEvent.KEYCODE_BUTTON_START -> 9
            KeyEvent.KEYCODE_BUTTON_THUMBL -> 10
            KeyEvent.KEYCODE_BUTTON_THUMBR -> 11
            // Fallback path: most gamepads report the dpad via AXIS_HAT_X/Y
            // motion events instead (see axesForMotionEvent), but a few
            // drivers send literal dpad key events — handling both means
            // either path works regardless of which a given device uses.
            KeyEvent.KEYCODE_DPAD_UP -> 12
            KeyEvent.KEYCODE_DPAD_DOWN -> 13
            KeyEvent.KEYCODE_DPAD_LEFT -> 14
            KeyEvent.KEYCODE_DPAD_RIGHT -> 15
            else -> null
        }

    /** Current axis snapshot from a generic motion event — see MotionEvent's
     * own semantics: each event already reports the *full current* reading
     * for every axis the device supports, not just whichever one changed. */
    fun axesForMotionEvent(event: MotionEvent): Map<String, Double> {
        val axes = HashMap<String, Double>()
        axes["leftStickX"] = event.getAxisValue(MotionEvent.AXIS_X).toDouble()
        // Android's joystick Y is already down-positive (MotionEvent.AXIS_Y),
        // like the wire protocol, so no sign flip.
        axes["leftStickY"] = event.getAxisValue(MotionEvent.AXIS_Y).toDouble()
        // Right stick is commonly reported on AXIS_Z/AXIS_RZ for HID
        // gamepads under Android's generic joystick mapping.
        axes["rightStickX"] = event.getAxisValue(MotionEvent.AXIS_Z).toDouble()
        axes["rightStickY"] = event.getAxisValue(MotionEvent.AXIS_RZ).toDouble()
        axes["leftTrigger"] = triggerValue(
            event.getAxisValue(MotionEvent.AXIS_LTRIGGER),
            event.getAxisValue(MotionEvent.AXIS_BRAKE),
        )
        axes["rightTrigger"] = triggerValue(
            event.getAxisValue(MotionEvent.AXIS_RTRIGGER),
            event.getAxisValue(MotionEvent.AXIS_GAS),
        )
        return axes
    }

    /**
     * One trigger's value. Many controllers (Xbox ones in particular) report
     * their triggers on AXIS_BRAKE/AXIS_GAS ([pedalAxis]) instead of, or as
     * well as, AXIS_LTRIGGER/AXIS_RTRIGGER ([triggerAxis]); whichever is
     * pressed further wins.
     */
    fun triggerValue(triggerAxis: Float, pedalAxis: Float): Double =
        maxOf(triggerAxis, pedalAxis).toDouble()

    /** Dpad-as-buttons derived from the hat axes of a motion event. */
    fun dpadFromMotionEvent(event: MotionEvent): DpadState =
        dpadFromHat(
            event.getAxisValue(MotionEvent.AXIS_HAT_X),
            event.getAxisValue(MotionEvent.AXIS_HAT_Y),
        )

    /** Dpad-as-buttons from hat axes: a direction counts past halfway. */
    fun dpadFromHat(hatX: Float, hatY: Float): DpadState =
        DpadState(
            up = hatY < -0.5f,
            down = hatY > 0.5f,
            left = hatX < -0.5f,
            right = hatX > 0.5f,
        )

    data class DpadState(val up: Boolean, val down: Boolean, val left: Boolean, val right: Boolean)
}

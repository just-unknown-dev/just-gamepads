package com.justunknown.justgamepads

import android.view.KeyEvent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The pure parts of [GamepadEventMapper]. The key codes and flags are
 * compile-time constants, so these run on the JVM without an Android
 * runtime.
 */
class GamepadEventMapperTest {
    private val standardButtons =
        mapOf(
            KeyEvent.KEYCODE_BUTTON_A to 0,
            KeyEvent.KEYCODE_BUTTON_B to 1,
            KeyEvent.KEYCODE_BUTTON_X to 2,
            KeyEvent.KEYCODE_BUTTON_Y to 3,
            KeyEvent.KEYCODE_BUTTON_L1 to 4,
            KeyEvent.KEYCODE_BUTTON_R1 to 5,
            KeyEvent.KEYCODE_BUTTON_L2 to 6,
            KeyEvent.KEYCODE_BUTTON_R2 to 7,
            KeyEvent.KEYCODE_BUTTON_SELECT to 8,
            KeyEvent.KEYCODE_BUTTON_START to 9,
            KeyEvent.KEYCODE_BUTTON_THUMBL to 10,
            KeyEvent.KEYCODE_BUTTON_THUMBR to 11,
            KeyEvent.KEYCODE_DPAD_UP to 12,
            KeyEvent.KEYCODE_DPAD_DOWN to 13,
            KeyEvent.KEYCODE_DPAD_LEFT to 14,
            KeyEvent.KEYCODE_DPAD_RIGHT to 15,
        )

    @Test
    fun keyCodesMapToTheStandardLayoutOnceEach() {
        for ((keyCode, index) in standardButtons) {
            assertEquals(index, GamepadEventMapper.buttonIndexForKeyCode(keyCode))
        }
        assertEquals((0..15).toSet(), standardButtons.values.toSet())
    }

    @Test
    fun otherKeyCodesHaveNoSlot() {
        assertNull(GamepadEventMapper.buttonIndexForKeyCode(KeyEvent.KEYCODE_BUTTON_MODE))
        assertNull(GamepadEventMapper.buttonIndexForKeyCode(KeyEvent.KEYCODE_BACK))
        assertNull(GamepadEventMapper.buttonIndexForKeyCode(KeyEvent.KEYCODE_A))
    }

    @Test
    fun systemMadeFallbackKeysAreRecognised() {
        // The d-pad keys Android synthesises from unhandled joystick motion.
        assertTrue(GamepadEventMapper.isSynthesizedFallback(KeyEvent.FLAG_FALLBACK))
        assertTrue(
            GamepadEventMapper.isSynthesizedFallback(
                KeyEvent.FLAG_FALLBACK or KeyEvent.FLAG_FROM_SYSTEM,
            ),
        )
        // Keys the device sent, including ones cancelled on focus loss.
        assertFalse(GamepadEventMapper.isSynthesizedFallback(0))
        assertFalse(GamepadEventMapper.isSynthesizedFallback(KeyEvent.FLAG_FROM_SYSTEM))
        assertFalse(GamepadEventMapper.isSynthesizedFallback(KeyEvent.FLAG_CANCELED))
    }

    @Test
    fun aHatDirectionCountsPastHalfway() {
        assertEquals(
            GamepadEventMapper.DpadState(up = false, down = false, left = false, right = false),
            GamepadEventMapper.dpadFromHat(0f, 0f),
        )
        assertEquals(
            GamepadEventMapper.DpadState(up = true, down = false, left = true, right = false),
            GamepadEventMapper.dpadFromHat(-1f, -1f),
        )
        assertEquals(
            GamepadEventMapper.DpadState(up = false, down = true, left = false, right = true),
            GamepadEventMapper.dpadFromHat(0.6f, 0.9f),
        )
        // Exactly halfway is not yet pressed.
        assertEquals(
            GamepadEventMapper.DpadState(up = false, down = false, left = false, right = false),
            GamepadEventMapper.dpadFromHat(0.5f, -0.5f),
        )
    }

    @Test
    fun aTriggerReadsWhicheverAxisIsPressedFurther() {
        assertEquals(0.75, GamepadEventMapper.triggerValue(0.75f, 0f), 0.0)
        assertEquals(1.0, GamepadEventMapper.triggerValue(0.25f, 1f), 0.0)
        assertEquals(0.0, GamepadEventMapper.triggerValue(0f, 0f), 0.0)
    }
}

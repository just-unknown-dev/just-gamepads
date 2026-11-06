#ifndef FLUTTER_PLUGIN_JUST_GAMEPADS_EVDEV_LAYOUT_H_
#define FLUTTER_PLUGIN_JUST_GAMEPADS_EVDEV_LAYOUT_H_

// Pure helpers for the evdev backend, kept free of GLib, Flutter and file
// descriptors so they can be unit tested on their own (see test/).

#include <linux/input.h>

#include <cstdint>

namespace just_gamepads {

constexpr int kSonyVendorId = 0x054C;
constexpr int kNintendoVendorId = 0x057E;

// Standard-layout index for a key code, or -1.
//
// evdev names its face buttons both by position (BTN_SOUTH/EAST/NORTH/WEST)
// and by Xbox letter (BTN_A/B/X/Y), but BTN_X is the same code as BTN_NORTH
// and BTN_Y the same as BTN_WEST. Drivers disagree on which meaning they
// use: xpad and Xbox-over-Bluetooth report the Xbox X button (left) as
// BTN_X, while the PlayStation and Nintendo drivers report positions. This
// is the same rule as SDL's Linux backend.
inline int ButtonIndexFor(int code, bool positional_face_buttons) {
  switch (code) {
    case BTN_SOUTH: return 0;
    case BTN_EAST: return 1;
    case BTN_NORTH: return positional_face_buttons ? 3 : 2;  // == BTN_X
    case BTN_WEST: return positional_face_buttons ? 2 : 3;   // == BTN_Y
    case BTN_TL: return 4;
    case BTN_TR: return 5;
    case BTN_TL2: return 6;
    case BTN_TR2: return 7;
    case BTN_SELECT: return 8;
    case BTN_START: return 9;
    case BTN_THUMBL: return 10;
    case BTN_THUMBR: return 11;
    case BTN_DPAD_UP: return 12;
    case BTN_DPAD_DOWN: return 13;
    case BTN_DPAD_LEFT: return 14;
    case BTN_DPAD_RIGHT: return 15;
    default: return -1;
  }
}

// Whether the face buttons of a device from this vendor are reported by
// position (see ButtonIndexFor).
inline bool UsesPositionalFaceButtons(int vendor_id) {
  return vendor_id == kSonyVendorId || vendor_id == kNintendoVendorId;
}

// Maps a raw value into -1..1 (sticks) or 0..1 (triggers) using the
// device's reported range; evdev reports integers in device units.
inline double Normalize(int32_t value, int32_t min, int32_t max,
                        bool signed_axis) {
  if (max <= min) return 0.0;
  double fraction = static_cast<double>(value - min) / (max - min);
  if (fraction < 0.0) fraction = 0.0;
  if (fraction > 1.0) fraction = 1.0;
  return signed_axis ? fraction * 2.0 - 1.0 : fraction;
}

// Which ABS codes play the stick and trigger roles (-1 = not present).
struct StickTriggerCodes {
  int left_x = -1;
  int left_y = -1;
  int right_x = -1;
  int right_y = -1;
  int left_trigger = -1;
  int right_trigger = -1;
};

// Picks the stick and trigger codes of a device with the standard gamepad
// buttons. `has_abs(code)` says whether the device has that ABS axis; it
// must have ABS_X (the caller checks).
//
// Sticks and triggers sit on different codes per driver; same guesses as
// SDL. xpad and the PlayStation drivers use RX/RY for the right stick and
// Z/RZ for the triggers; Xbox controllers over Bluetooth use Z/RZ for the
// right stick and BRAKE/GAS for the triggers.
template <typename HasAbs>
StickTriggerCodes ChooseStickTriggerCodes(HasAbs has_abs) {
  StickTriggerCodes codes;
  codes.left_x = ABS_X;
  codes.left_y = has_abs(ABS_Y) ? ABS_Y : -1;
  const bool right_on_rx = has_abs(ABS_RX) && has_abs(ABS_RY);
  if (right_on_rx) {
    codes.right_x = ABS_RX;
    codes.right_y = ABS_RY;
  } else if (has_abs(ABS_Z) && has_abs(ABS_RZ)) {
    codes.right_x = ABS_Z;
    codes.right_y = ABS_RZ;
  }
  if (right_on_rx && has_abs(ABS_Z)) {
    codes.left_trigger = ABS_Z;
  } else if (has_abs(ABS_BRAKE)) {
    codes.left_trigger = ABS_BRAKE;
  }
  if (right_on_rx && has_abs(ABS_RZ)) {
    codes.right_trigger = ABS_RZ;
  } else if (has_abs(ABS_GAS)) {
    codes.right_trigger = ABS_GAS;
  }
  return codes;
}

}  // namespace just_gamepads

#endif  // FLUTTER_PLUGIN_JUST_GAMEPADS_EVDEV_LAYOUT_H_

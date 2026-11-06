/// Reads one browser `Gamepad` into the standard layout, from plain Dart
/// values, so the mapping is tested on the VM (the web backend itself only
/// loads in a browser).
library;

import 'package:meta/meta.dart';

import '../models/gamepad_layout.dart';
import '../models/gamepad_state.dart';
import 'generic_hid_mapper.dart';
import 'trigger_normalization.dart';

/// One button of a browser `Gamepad`: whether it is pressed, and its analog
/// value from 0.0 to 1.0.
@internal
typedef WebGamepadButton = ({bool pressed, double value});

/// The state of a browser `Gamepad` with this [mapping], [axes] and
/// [buttons], in the standard layout.
///
/// A `'standard'` mapping already uses the W3C order the layout follows:
/// axes 0-3 are the sticks, buttons 0-15 map one to one, and the triggers'
/// analog values are those of buttons 6 and 7. Buttons past 15 (the Home
/// button, a touchpad click) have no slot and are dropped.
///
/// Any other mapping goes through [mapGenericHid]. The browser reports
/// every axis in -1.0..1.0, while the mapper expects the triggers (axes 4
/// and 5) in 0.0..1.0 like every native backend sends them, so those are
/// rescaled first: a trigger at rest (-1.0) reads 0.0.
///
/// Trigger buttons are derived with [normalizeTriggerButtons] either way.
@internal
GamepadState readWebGamepad({
  required String mapping,
  required List<double> axes,
  required List<WebGamepadButton> buttons,
}) {
  final GamepadState state;
  if (mapping == 'standard') {
    double axisAt(int i) => i < axes.length ? axes[i] : 0.0;
    state = GamepadState(
      axes: {
        GamepadAxis.leftStickX: axisAt(0),
        GamepadAxis.leftStickY: axisAt(1),
        GamepadAxis.rightStickX: axisAt(2),
        GamepadAxis.rightStickY: axisAt(3),
        if (buttons.length > 6) GamepadAxis.leftTrigger: buttons[6].value,
        if (buttons.length > 7) GamepadAxis.rightTrigger: buttons[7].value,
      },
      buttonsDown: {
        for (var i = 0; i < buttons.length && i <= GamepadButton.dpadRight; i++)
          if (buttons[i].pressed) i,
      },
    );
  } else {
    state = mapGenericHid(
      rawAxes: [
        for (var i = 0; i < axes.length; i++)
          i < 4 ? axes[i] : (axes[i] + 1.0) / 2.0,
      ],
      rawButtons: [for (final b in buttons) b.pressed],
    );
  }
  return normalizeTriggerButtons(state);
}

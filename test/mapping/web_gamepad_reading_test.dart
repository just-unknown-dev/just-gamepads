import 'package:flutter_test/flutter_test.dart';
import 'package:just_gamepads/just_gamepads.dart';
import 'package:just_gamepads/src/mapping/web_gamepad_reading.dart';

/// [count] released buttons, with the given ones changed.
List<WebGamepadButton> _buttons(
  int count, {
  Set<int> pressed = const {},
  Map<int, double> values = const {},
}) => [
  for (var i = 0; i < count; i++)
    (
      pressed: pressed.contains(i),
      value: values[i] ?? (pressed.contains(i) ? 1.0 : 0.0),
    ),
];

void main() {
  group('standard mapping', () {
    test('passes sticks and buttons straight through', () {
      final state = readWebGamepad(
        mapping: 'standard',
        axes: [0.1, -0.2, 0.3, -0.4],
        buttons: _buttons(
          17,
          pressed: {GamepadButton.a, GamepadButton.dpadLeft},
        ),
      );

      expect(state.axes[GamepadAxis.leftStickX], 0.1);
      expect(state.axes[GamepadAxis.leftStickY], -0.2);
      expect(state.axes[GamepadAxis.rightStickX], 0.3);
      expect(state.axes[GamepadAxis.rightStickY], -0.4);
      expect(state.buttonsDown, {GamepadButton.a, GamepadButton.dpadLeft});
    });

    test('triggers are the analog values of buttons 6 and 7', () {
      final state = readWebGamepad(
        mapping: 'standard',
        axes: [0, 0, 0, 0],
        buttons: _buttons(16, values: {6: 0.25, 7: 0.75}),
      );

      expect(state.axes[GamepadAxis.leftTrigger], 0.25);
      expect(state.axes[GamepadAxis.rightTrigger], 0.75);
      // Past the threshold, the trigger also counts as pressed.
      expect(state.buttonsDown, {GamepadButton.rightTriggerButton});
    });

    test('buttons past 15 (Home, touchpad) are dropped', () {
      final state = readWebGamepad(
        mapping: 'standard',
        axes: const [],
        buttons: _buttons(18, pressed: {15, 16, 17}),
      );

      expect(state.buttonsDown, {GamepadButton.dpadRight});
    });

    test('missing axes and trigger buttons read as nothing', () {
      final state = readWebGamepad(
        mapping: 'standard',
        axes: [0.5],
        buttons: _buttons(4),
      );

      expect(state.axes[GamepadAxis.leftStickX], 0.5);
      expect(state.axes[GamepadAxis.rightStickY], 0);
      expect(state.axes.containsKey(GamepadAxis.leftTrigger), isFalse);
      expect(state.buttonsDown, isEmpty);
    });
  });

  group('any other mapping', () {
    test('goes through the positional mapper', () {
      final state = readWebGamepad(
        mapping: '',
        axes: [0.5, -0.5, 0.25, -0.25],
        buttons: _buttons(12, pressed: {1, 11}),
      );

      expect(state.axes[GamepadAxis.leftStickX], 0.5);
      expect(state.axes[GamepadAxis.rightStickY], -0.25);
      expect(state.buttonsDown, {
        GamepadButton.b,
        GamepadButton.rightStickPress,
      });
    });

    test('rescales trigger axes from the browser\'s -1..1 to 0..1', () {
      // Browsers report every axis in -1..1, so a trigger at rest is -1.
      final atRest = readWebGamepad(
        mapping: '',
        axes: [0, 0, 0, 0, -1, -1],
        buttons: const [],
      );
      expect(atRest.axes[GamepadAxis.leftTrigger], 0);
      expect(atRest.axes[GamepadAxis.rightTrigger], 0);
      expect(atRest.buttonsDown, isEmpty);

      final pulled = readWebGamepad(
        mapping: '',
        axes: [0, 0, 0, 0, 0.2, 1],
        buttons: const [],
      );
      expect(pulled.axes[GamepadAxis.leftTrigger], closeTo(0.6, 1e-12));
      expect(pulled.axes[GamepadAxis.rightTrigger], 1);
      expect(pulled.buttonsDown, {
        GamepadButton.leftTriggerButton,
        GamepadButton.rightTriggerButton,
      });
    });
  });
}

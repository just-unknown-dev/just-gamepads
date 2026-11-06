import 'package:flutter_test/flutter_test.dart';
import 'package:just_gamepads/src/mapping/raw_axis_rest.dart';

void main() {
  test('every axis reads 0 until it moves away from its first value', () {
    final rest = RawAxisRest();
    expect(rest.apply([-1, -1, 1]), [0, 0, 0]);
    expect(rest.apply([-1, -1, 1]), [0, 0, 0]);
    // A wobble within the threshold is still rest.
    expect(rest.apply([-1 + RawAxisRest.moved / 2, -1, 1]), [0, 0, 0]);
  });

  test('a used axis reads as reported from then on, even back at its '
      'first value', () {
    final rest = RawAxisRest();
    rest.apply([-1, -1]);
    expect(rest.apply([0.3, -1]), [0.3, 0]);
    expect(rest.apply([-1, -1]), [-1, 0]);
  });

  test('an axis that appears later is held at rest from its first value', () {
    final rest = RawAxisRest();
    rest.apply([0.5]);
    // Axis 1 has no first value: it is live as soon as it shows up.
    expect(rest.apply([0.5, 0.7]), [0, 0.7]);
  });
}

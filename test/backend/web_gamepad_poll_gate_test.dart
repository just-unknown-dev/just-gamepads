import 'package:flutter_test/flutter_test.dart';
import 'package:just_gamepads/src/backend/web_gamepad_poll_gate.dart';

void main() {
  test('a pad is read the first time it is seen', () {
    expect(WebGamepadPollGate().shouldRead('0', 12), isTrue);
  });

  test('once its timestamp has moved, an unchanged timestamp skips it', () {
    final gate = WebGamepadPollGate();
    gate.shouldRead('0', 10);
    expect(gate.shouldRead('0', 11), isTrue);
    expect(gate.shouldRead('0', 11), isFalse);
    expect(gate.shouldRead('0', 11), isFalse);
    expect(gate.shouldRead('0', 12), isTrue);
  });

  test('a timestamp that never moves never skips the pad', () {
    // Browsers may leave it at 0; trusting it would freeze the pad.
    final gate = WebGamepadPollGate();
    for (var frame = 0; frame < 5; frame++) {
      expect(gate.shouldRead('0', 0), isTrue, reason: 'frame $frame');
    }
  });

  test('pads are tracked apart', () {
    final gate = WebGamepadPollGate();
    gate
      ..shouldRead('0', 1)
      ..shouldRead('0', 2)
      ..shouldRead('1', 5);
    expect(gate.shouldRead('0', 2), isFalse);
    expect(gate.shouldRead('1', 5), isTrue, reason: 'never seen moving');
  });

  test('a forgotten pad starts over, as does a cleared gate', () {
    final gate = WebGamepadPollGate();
    gate
      ..shouldRead('0', 1)
      ..shouldRead('0', 2)
      ..forget('0');
    // A new pad at the same index, with an old-looking timestamp.
    expect(gate.shouldRead('0', 2), isTrue);
    expect(gate.shouldRead('0', 2), isTrue, reason: 'not yet seen moving');

    gate
      ..shouldRead('0', 3)
      ..clear();
    expect(gate.shouldRead('0', 3), isTrue);
  });
}

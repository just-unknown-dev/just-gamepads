import 'package:meta/meta.dart';

/// Decides, per pad and animation frame, whether the web backend reads a
/// pad's buttons and axes again.
///
/// The Gamepad API's `Gamepad.timestamp` is the last time the pad's data was
/// updated, so an unchanged timestamp means unchanged data, and the pad can
/// be skipped without converting its arrays. But browsers are allowed to
/// leave it at 0, and a timestamp that never moves would freeze the pad. So
/// the gate trusts a pad's timestamp only once it has seen it change; until
/// then the pad is read every frame, as if there were no gate.
///
/// Plain Dart (no browser API), so it is tested on the VM.
@internal
final class WebGamepadPollGate {
  final Map<String, double> _lastTimestamp = {};
  final Set<String> _timestampMoves = {};

  /// Whether the pad [id], whose data was last updated at [timestamp], must
  /// be read this frame.
  bool shouldRead(String id, double timestamp) {
    final last = _lastTimestamp[id];
    _lastTimestamp[id] = timestamp;
    if (last == null) return true;
    if (timestamp != last) {
      _timestampMoves.add(id);
      return true;
    }
    return !_timestampMoves.contains(id);
  }

  /// Forgets the pad [id]: it disconnected, and the browser may give its
  /// index to another pad.
  void forget(String id) {
    _lastTimestamp.remove(id);
    _timestampMoves.remove(id);
  }

  /// Forgets every pad.
  void clear() {
    _lastTimestamp.clear();
    _timestampMoves.clear();
  }
}

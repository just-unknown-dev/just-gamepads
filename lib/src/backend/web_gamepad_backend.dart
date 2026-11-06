import 'dart:async';
import 'dart:js_interop';

import 'package:meta/meta.dart';
import 'package:web/web.dart' as web;

import '../mapping/gamepad_database.dart';
import '../mapping/web_gamepad_id.dart';
import '../mapping/web_gamepad_reading.dart';
import '../models/gamepad_events.dart';
import '../models/gamepad_info.dart';
import '../models/gamepad_state.dart';
import 'gamepad_backend.dart';
import 'web_gamepad_poll_gate.dart';

/// The backend for this platform.
@internal
GamepadBackend createPlatformBackend() => WebGamepadBackend();

/// Web backend (dart2js and dart2wasm): reads the browser Gamepad API
/// (`navigator.getGamepads()`) through `package:web`. No platform channel.
///
/// Controllers whose `mapping` is `'standard'` already use the package's
/// layout and pass straight through; anything else goes through the shared
/// positional mapper (see [readWebGamepad]).
///
/// The Gamepad API has no "state changed" event, so it is polled once per
/// animation frame while a pad is connected. With none, polling stops until
/// `gamepadconnected` brings one. Animation frames pause in background
/// tabs, which avoids wasted polling there. A pad whose data the browser
/// says is unchanged is not read again ([WebGamepadPollGate]), and only
/// changed states are emitted.
///
/// Browsers expose a controller only after the user presses a button on it
/// while the page has focus.
@internal
class WebGamepadBackend implements GamepadBackend {
  final _connections = StreamController<GamepadConnectionEvent>.broadcast();
  final _stateChanges = StreamController<GamepadStateEvent>.broadcast();
  final Map<String, GamepadInfo> _connected = {};
  final Map<String, GamepadState> _lastState = {};
  final _gate = WebGamepadPollGate();

  bool _started = false;
  bool _disposed = false;
  int? _frameCallbackId;
  // One JS function for every frame, not a new one per frame.
  late final JSFunction _onFrameCallback = _onFrame.toJS;
  web.EventListener? _onConnectListener;
  web.EventListener? _onDisconnectListener;

  @override
  Future<void> start() async {
    if (_disposed) {
      throw StateError('start() called on a disposed GamepadBackend.');
    }
    if (_started) return;
    _started = true;

    _onConnectListener = (web.Event event) {
      _connect((event as web.GamepadEvent).gamepad);
    }.toJS;
    _onDisconnectListener = (web.Event event) {
      _disconnect((event as web.GamepadEvent).gamepad.index.toString());
    }.toJS;
    web.window.addEventListener('gamepadconnected', _onConnectListener);
    web.window.addEventListener('gamepaddisconnected', _onDisconnectListener);

    // Pads that were exposed before start() never fire gamepadconnected
    // for this listener; this first poll picks them up.
    _poll();
    _keepPolling();
  }

  void _onFrame(num _) {
    _frameCallbackId = null;
    if (!_started) return;
    _poll();
    _keepPolling();
  }

  /// Asks for the next animation frame while a pad is connected and none is
  /// asked for yet.
  void _keepPolling() {
    if (!_started || _connected.isEmpty || _frameCallbackId != null) return;
    _frameCallbackId = web.window.requestAnimationFrame(_onFrameCallback);
  }

  void _poll() {
    final pads = web.window.navigator.getGamepads().toDart;
    for (final pad in pads) {
      if (pad == null || !pad.connected) continue;
      final id = pad.index.toString();
      if (!_connected.containsKey(id)) _connect(pad);
      if (!_gate.shouldRead(id, pad.timestamp)) continue;
      final state = readWebGamepad(
        mapping: pad.mapping,
        axes: [for (final v in pad.axes.toDart) v.toDartDouble],
        buttons: [
          for (final b in pad.buttons.toDart)
            (pressed: b.pressed, value: b.value),
        ],
      );
      if (state == _lastState[id]) continue;
      _lastState[id] = state;
      _stateChanges.add(GamepadStateEvent(gamepadId: id, state: state));
    }
  }

  void _connect(web.Gamepad pad) {
    final id = pad.index.toString();
    if (_connected.containsKey(id)) return;
    final parsed = parseWebGamepadId(pad.id);
    final info = GamepadInfo(
      id: id,
      name: parsed.name,
      type: GamepadDatabase.classify(
        vendorId: parsed.vendorId,
        productId: parsed.productId,
        nameHint: pad.id,
      ),
      vendorId: parsed.vendorId,
      productId: parsed.productId,
    );
    _connected[id] = info;
    _connections.add(GamepadConnectionEvent(info: info, connected: true));
    _keepPolling();
  }

  void _disconnect(String id) {
    _lastState.remove(id);
    _gate.forget(id);
    final info = _connected.remove(id);
    if (info == null) return;
    _connections.add(GamepadConnectionEvent(info: info, connected: false));
  }

  @override
  List<GamepadInfo> get connected => List.unmodifiable(_connected.values);

  @override
  Stream<GamepadConnectionEvent> get connections => _connections.stream;

  @override
  Stream<GamepadStateEvent> get stateChanges => _stateChanges.stream;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _started = false;
    final frame = _frameCallbackId;
    if (frame != null) web.window.cancelAnimationFrame(frame);
    _frameCallbackId = null;
    final onConnect = _onConnectListener;
    if (onConnect != null) {
      web.window.removeEventListener('gamepadconnected', onConnect);
    }
    final onDisconnect = _onDisconnectListener;
    if (onDisconnect != null) {
      web.window.removeEventListener('gamepaddisconnected', onDisconnect);
    }
    _onConnectListener = null;
    _onDisconnectListener = null;
    _connected.clear();
    _lastState.clear();
    _gate.clear();
    _connections.close();
    _stateChanges.close();
  }
}

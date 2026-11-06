// Static checks over the native backends (android/, ios/, macos/, linux/,
// windows/), read as text. They run on any host, so they guard the
// platforms this repository cannot build everywhere: the wire keys and
// axis names every backend sends are ones the Dart side reads, button
// indices stay inside the standard layout, the plugin classes the pubspec
// names exist where Flutter's tooling looks for them, every source file is
// built, and the native package versions follow the pubspec.
// They do not compile anything: a real build per platform still decides.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_gamepads/just_gamepads.dart';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

const _android =
    'android/src/main/kotlin/com/justunknown/justgamepads/'
    'JustGamepadsPlugin.kt';
const _androidMapper =
    'android/src/main/kotlin/com/justunknown/justgamepads/'
    'GamepadEventMapper.kt';
const _appleController =
    'just_gamepads/Sources/just_gamepads/GamepadController.swift';
const _applePlugin =
    'just_gamepads/Sources/just_gamepads/JustGamepadsPlugin.swift';
const _linuxSource = 'linux/evdev_gamepad_source.cc';
const _linuxLayout = 'linux/evdev_layout.h';
const _linuxPlugin = 'linux/just_gamepads_plugin.cc';
const _windowsWatcher = 'windows/gamepad_watcher.cpp';
const _windowsPlugin = 'windows/just_gamepads_plugin.cpp';

/// The quoted keys each backend writes into its event maps (axis names
/// included), by backend.
Map<String, Set<String>> _sentKeys() {
  Set<String> all(RegExp pattern, String text) => {
    for (final m in pattern.allMatches(text)) m.group(1)!,
  };
  final swift = RegExp(r'"(\w+)"\s*:');
  return {
    'android': all(
      RegExp(r'\w+\["(\w+)"\]\s*='),
      _read(_android),
    ).union(all(RegExp(r'\w+\["(\w+)"\]\s*='), _read(_androidMapper))),
    'ios': all(swift, _read('ios/$_appleController')),
    'macos': all(swift, _read('macos/$_appleController')),
    'linux': all(
      RegExp(r'(?:fl_value_set_string_take\(\w+,|put_axis\()\s*"(\w+)"'),
      _read(_linuxSource),
    ),
    'windows': all(
      RegExp(r'EncodableValue\("(\w+)"\)\]'),
      _read(_windowsWatcher),
    ),
  };
}

/// The integers [pattern]'s first group finds in [text], in order.
List<int> _ints(RegExp pattern, String text) => [
  for (final m in pattern.allMatches(text)) int.parse(m.group(1)!),
];

/// The value of [key] at the top level of a YAML-ish [text] block.
String? _field(String text, String key) =>
    RegExp('^\\s*$key:\\s*(\\S+)', multiLine: true).firstMatch(text)?.group(1);

void main() {
  final wire = _read('lib/src/mapping/gamepad_wire_protocol.dart');
  final readKeys = {
    for (final m in RegExp(r"raw\['(\w+)'\]").allMatches(wire)) m.group(1)!,
  };
  final sent = _sentKeys();

  test('the scan finds keys in every backend', () {
    for (final MapEntry(:key, :value) in sent.entries) {
      expect(value, contains('event'), reason: key);
      expect(value, contains('id'), reason: key);
    }
    expect(readKeys, containsAll(['event', 'id', 'axes', 'rawAxes']));
  });

  test('every backend sends only keys the Dart side reads', () {
    final known = {...readKeys, ...GamepadAxis.values};
    for (final MapEntry(:key, :value) in sent.entries) {
      expect(value.difference(known), isEmpty, reason: '$key sends them');
    }
  });

  test('every backend with semantic axes names all six standard axes', () {
    final axisNames = RegExp(r'^(left|right)(Stick[XY]|Trigger)$');
    for (final MapEntry(:key, :value) in sent.entries) {
      final axes = value.where(axisNames.hasMatch).toSet();
      expect(axes, GamepadAxis.values.toSet(), reason: key);
    }
  });

  test('every backend reports connects, disconnects and state', () {
    final events = {
      'android': _read(_android),
      'ios': _read('ios/$_appleController'),
      'macos': _read('macos/$_appleController'),
      'linux': _read(_linuxSource),
      'windows': _read(_windowsWatcher),
    };
    for (final MapEntry(:key, :value) in events.entries) {
      for (final name in ['connected', 'disconnected', 'state']) {
        expect(value, contains('"$name"'), reason: '$key: $name');
      }
    }
  });

  test('button indices stay inside the standard layout', () {
    final all = List.generate(16, (i) => i);

    final swift = _ints(
      RegExp(r'addIf\([^\n]*,\s*(\d+)\)'),
      _read('ios/$_appleController'),
    );
    expect(swift..sort(), all, reason: 'Apple: each button once');

    final mapper = _read(_androidMapper);
    final keyCodes = mapper.substring(
      mapper.indexOf('fun buttonIndexForKeyCode'),
      mapper.indexOf('else -> null'),
    );
    expect(
      _ints(RegExp(r'->\s*(\d+)'), keyCodes)..sort(),
      all,
      reason: 'Android: each button once',
    );

    final linux = _read(_linuxLayout);
    final buttonIndexFor = linux.substring(
      linux.indexOf('inline int ButtonIndexFor'),
      linux.indexOf('default: return -1;'),
    );
    expect(
      _ints(RegExp(r'(?:return|\?|:)\s*(\d+)\b'), buttonIndexFor).toSet(),
      all.toSet(),
      reason: 'Linux: every button reachable',
    );

    final windows = _ints(
      RegExp(r'add_if\(GamepadButtons_\w+,\s*(\d+)\)'),
      _read(_windowsWatcher),
    );
    expect(windows..sort(), [
      for (final i in all)
        // GamepadReading has no trigger buttons; Dart derives them.
        if (i != GamepadButton.leftTriggerButton &&
            i != GamepadButton.rightTriggerButton)
          i,
    ], reason: 'Windows: each button once');
  });

  test('the iOS and macOS GamepadController.swift are one file', () {
    expect(
      File('ios/$_appleController').readAsBytesSync(),
      File('macos/$_appleController').readAsBytesSync(),
    );
  });

  test('every backend uses the one event channel', () {
    const channel = "'just_gamepads/events'";
    expect(
      _read('lib/src/backend/native_gamepad_backend.dart'),
      contains(channel),
    );
    for (final path in [
      _android,
      'ios/$_applePlugin',
      'macos/$_applePlugin',
      _linuxPlugin,
      _windowsPlugin,
    ]) {
      expect(_read(path), contains('"just_gamepads/events"'), reason: path);
    }
  });

  group('the plugin classes the pubspec names exist', () {
    final pubspec = _read('pubspec.yaml');
    String platform(String name) {
      final start = pubspec.indexOf(RegExp('^      $name:\$', multiLine: true));
      expect(start, isNot(-1), reason: name);
      final end = pubspec.indexOf(
        RegExp(r'^      \w+:$', multiLine: true),
        start + 1,
      );
      return pubspec.substring(start, end == -1 ? pubspec.length : end);
    }

    String snake(String camel) => camel
        .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')
        .substring(1);

    test('android', () {
      final block = platform('android');
      final package = _field(block, 'package')!;
      final cls = _field(block, 'pluginClass')!;
      final path =
          'android/src/main/kotlin/${package.replaceAll('.', '/')}/$cls.kt';
      final source = _read(path);
      expect(source, contains('package $package\n'));
      expect(source, contains('class $cls :'));
    });

    for (final apple in ['ios', 'macos']) {
      test(apple, () {
        final cls = _field(platform(apple), 'pluginClass')!;
        expect(
          _read('$apple/$_applePlugin'),
          contains('public class $cls: NSObject, FlutterPlugin'),
        );
      });
    }

    test('linux', () {
      // Flutter includes <package>/<snake_case class>.h and calls
      // <snake_case class>_register_with_registrar.
      final cls = snake(_field(platform('linux'), 'pluginClass')!);
      final header = _read('linux/include/just_gamepads/$cls.h');
      expect(header, contains('void ${cls}_register_with_registrar('));
      expect(
        _read(_linuxPlugin),
        contains('void ${cls}_register_with_registrar('),
      );
    });

    test('windows', () {
      // Flutter includes <package>/<snake_case class>.h and calls
      // <class>RegisterWithRegistrar.
      final cls = _field(platform('windows'), 'pluginClass')!;
      final header = _read('windows/include/just_gamepads/${snake(cls)}.h');
      expect(header, contains('void ${cls}RegisterWithRegistrar('));
    });

    test('web', () {
      final block = platform('web');
      final source = _read('lib/${_field(block, 'fileName')}');
      expect(source, contains('class ${_field(block, 'pluginClass')} {'));
      expect(source, contains('static void registerWith(Registrar'));
    });
  });

  test('the native package versions follow the pubspec', () {
    final version = _field(_read('pubspec.yaml'), 'version');
    for (final apple in ['ios', 'macos']) {
      expect(
        _read('$apple/just_gamepads.podspec'),
        contains("s.version          = '$version'"),
        reason: apple,
      );
    }
    expect(_read('android/build.gradle.kts'), contains('version = "$version"'));
  });

  test('the Apple deployment targets agree between CocoaPods and SwiftPM', () {
    expect(_read('ios/just_gamepads.podspec'), contains(":ios, '13.0'"));
    expect(_read('ios/just_gamepads/Package.swift'), contains('.iOS("13.0")'));
    expect(_read('macos/just_gamepads.podspec'), contains(":osx, '10.15'"));
    expect(
      _read('macos/just_gamepads/Package.swift'),
      contains('.macOS("10.15")'),
    );
  });

  test('every Linux and Windows source file is in its build', () {
    for (final (dir, extensions) in [
      ('linux', ['.cc', '.h']),
      ('windows', ['.cpp', '.h']),
    ]) {
      final cmake = _read('$dir/CMakeLists.txt');
      for (final file in Directory(dir).listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!extensions.any(name.endsWith)) continue;
        expect(cmake, contains('"$name"'), reason: '$dir/$name');
      }
      for (final file in Directory('$dir/test').listSync().whereType<File>()) {
        expect(
          cmake,
          contains('test/${file.uri.pathSegments.last}'),
          reason: '$dir test runner',
        );
      }
    }
  });
}

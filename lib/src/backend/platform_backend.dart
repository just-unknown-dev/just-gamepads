// Picks the backend for the platform being compiled for: a conditional-export
// selector, not a barrel (library_layout_test allows it by name). Both
// targets are internal.
//
// `dart.library.js_interop` is the web check that holds for both dart2js and
// dart2wasm; `dart.library.html` is false under dart2wasm and would silently
// select the native EventChannel backend there.
export 'native_gamepad_backend.dart'
    if (dart.library.js_interop) 'web_gamepad_backend.dart';

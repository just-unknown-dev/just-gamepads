/// Platform data → the standard layout, shared by every backend: the
/// controller database, the positional mapper for unknown devices and the
/// trigger-button rule.
///
/// The wire protocol, the browser readers and the raw-axis rest filter are
/// internal and not exported.
library;

export 'gamepad_database.dart';
export 'generic_hid_mapper.dart';
export 'trigger_normalization.dart';

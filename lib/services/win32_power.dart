import 'dart:ffi';
import 'dart:io';

typedef _SetThreadExecutionStateNative = Uint32 Function(Uint32 esFlags);
typedef _SetThreadExecutionStateDart = int Function(int esFlags);

const int _esContinuous = 0x80000000;
const int _esSystemRequired = 0x00000001;
const int _esDisplayRequired = 0x00000002;

_SetThreadExecutionStateDart? _setExecutionState;
bool _initAttempted = false;

/// Evita que Windows apague la pantalla o suspenda el equipo mientras se reproduce.
void setKeepAwake({required bool active, bool keepDisplay = true}) {
  if (!Platform.isWindows) return;
  if (!_initAttempted) {
    _initAttempted = true;
    try {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      _setExecutionState = kernel32.lookupFunction<
          _SetThreadExecutionStateNative,
          _SetThreadExecutionStateDart>('SetThreadExecutionState');
    } catch (_) {
      _setExecutionState = null;
    }
  }
  final fn = _setExecutionState;
  if (fn == null) return;
  var flags = _esContinuous;
  if (active) {
    flags |= _esSystemRequired;
    if (keepDisplay) flags |= _esDisplayRequired;
  }
  fn(flags);
}

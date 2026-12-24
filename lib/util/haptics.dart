import '../data/device.dart';

/// Cada acción vibra distinto, de más suave a más fuerte.
enum Haptic {
  /// Teclas del teclado.
  tap,

  /// Cambiar de pestaña o de opción.
  select,

  /// Guardar, registrar un pago, cumplir una meta.
  success,

  /// Borrar.
  delete,

  /// Presupuesto superado.
  warning,

  /// PIN incorrecto o falta un dato.
  error,
}

abstract final class Haptics {
  /// Lo fija la app según los ajustes.
  static bool enabled = true;

  static void play(Haptic kind) {
    if (enabled) Device.vibrate(kind.name);
  }
}

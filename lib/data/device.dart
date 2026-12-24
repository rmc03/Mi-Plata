/// Notificaciones y vibración, según la plataforma.
library;

export 'device_io.dart' if (dart.library.js_interop) 'device_web.dart';

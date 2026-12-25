import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart';

import 'reminder.dart';

/// El navegador solo avisa mientras la app está abierta (o en otra pestaña):
/// con ella cerrada haría falta un servidor, y los datos no salen del equipo.
abstract final class Device {
  static bool get android => false;
  static bool get windows => false;
  static bool get vibrates => false;

  /// La web se actualiza sola al recargar.
  static String? get updateAsset => null;

  /// En iPhone solo existen las notificaciones con la app instalada.
  static bool get supported =>
      globalContext.has('Notification') &&
      window.navigator.has('serviceWorker');

  /// Un iPhone o iPad que la tiene abierta en el navegador, sin instalar.
  static bool get isIosBrowser {
    final agent = window.navigator.userAgent;
    final ios =
        RegExp('iPhone|iPad|iPod').hasMatch(agent) ||
        // El iPad se presenta como un Mac con pantalla táctil.
        (agent.contains('Macintosh') && window.navigator.maxTouchPoints > 1);
    return ios && !window.matchMedia('(display-mode: standalone)').matches;
  }

  static final _timers = <Timer>[];

  static Future<void> vibrate(String kind) async {}

  /// El navegador no deja bajar nada con la página suspendida.
  static Future<void> downloadRates(List<String>? urls) async {}

  static Future<String?> downloadedRates() async => null;

  /// El icono de la pestaña. El de la app ya instalada no se puede cambiar.
  static Future<void> setIcon(String palette) async {
    final link = document.querySelector('link[rel="icon"]');
    link?.setAttribute(
      'href',
      palette == 'billete' ? 'favicon.png' : 'iconos/$palette.png',
    );
  }

  static Future<void> schedule(List<Reminder> plan) async {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    if (!supported) return;
    final now = DateTime.now();
    for (final r in expandRepeats(plan, days: 7)) {
      final wait = r.when.difference(now);
      if (wait.isNegative || wait.inDays >= 7) continue;
      _timers.add(Timer(wait, () => _show(r.id, r.title, r.body)));
    }
  }

  static Future<bool> notificationsAllowed() async =>
      supported && Notification.permission == 'granted';

  /// Los navegadores solo preguntan al tocar un botón, así que con [once] (sin
  /// que nadie haya tocado nada) no se pide.
  static Future<bool> requestNotifications({bool once = false}) async {
    if (!supported) return false;
    if (!once && Notification.permission == 'default') {
      await Notification.requestPermission().toDart;
    }
    return Notification.permission == 'granted';
  }

  static Future<void> openNotificationSettings() async {}

  static Future<void> testNotification() => _show(
    1,
    'Así te avisará Mi Plata',
    'Los pagos, las deudas y las metas llegan como este aviso.',
  );

  static Future<void> _show(int id, String title, String body) async {
    if (!await notificationsAllowed()) return;
    final registration = await window.navigator.serviceWorker.ready.toDart;
    await registration
        .showNotification(
          title,
          NotificationOptions(
            body: body,
            tag: '$id',
            icon: 'icons/Icon-192.png',
          ),
        )
        .toDart;
  }
}

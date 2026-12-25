import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications_windows/flutter_local_notifications_windows.dart';
import 'package:timezone/timezone.dart' show TZDateTime;
import 'package:url_launcher/url_launcher.dart';

import 'reminder.dart';

/// En Android, el código está en android/app/src/main/kotlin. En Windows se
/// usan las notificaciones programadas del sistema.
abstract final class Device {
  static const channel = MethodChannel('mi_plata/device');

  static bool get android => defaultTargetPlatform == TargetPlatform.android;
  static bool get windows => Platform.isWindows;

  /// Si puede mostrar notificaciones.
  static bool get supported => android || windows;
  static bool get vibrates => android;

  /// El instalador que le toca a este equipo en cada publicación.
  static String? get updateAsset => android
      ? (Abi.current() == Abi.androidArm ? 'MiPlata-32bits.apk' : 'MiPlata.apk')
      : windows
      ? 'MiPlata-Setup.exe'
      : null;

  /// Solo tiene sentido en la web.
  static bool get isIosBrowser => false;

  static Future<T?> _call<T>(String method, [Object? args]) async {
    if (!android) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('$method: $e');
      return null;
    }
  }

  static Future<void> vibrate(String kind) => _call('vibrate', kind);

  /// Deja a Android bajando las tasas de [url] aunque la app no esté a la vista,
  /// o lo quita con null. En Windows la app sigue corriendo al minimizarla.
  static Future<void> downloadRates(List<String>? urls) =>
      _call('ratesSchedule', urls);

  /// Las que bajó así, como las dio el servidor.
  static Future<String?> downloadedRates() => _call<String>('ratesCached');

  /// Pone el icono del color del tema. En Windows el acceso directo no cambia.
  static Future<void> setIcon(String palette) => _call('icon', palette);

  /// Sustituye todos los avisos programados por estos.
  static Future<void> schedule(List<Reminder> plan) async {
    if (windows) return _scheduleWindows(plan);
    await _call('schedule', jsonEncode([for (final r in plan) r.toJson()]));
  }

  static Future<bool> notificationsAllowed() async =>
      windows || (await _call<bool>('allowed') ?? false);

  /// Muestra el diálogo de Android. Con [once], solo la primera vez.
  static Future<bool> requestNotifications({bool once = false}) async =>
      windows || (await _call<bool>('request', once) ?? false);

  static Future<void> openNotificationSettings() async {
    if (windows) {
      await launchUrl(Uri.parse('ms-settings:notifications'));
    } else {
      await _call('settings');
    }
  }

  static Future<void> testNotification() async {
    if (!windows) return _call('test');
    final toasts = await _toasts();
    await toasts?.show(
      id: 1,
      title: 'Así te avisará Mi Plata',
      body: 'Los pagos, las deudas y las metas llegan como este aviso.',
    );
  }

  // ------------------------------------------------------------------ Windows

  static FlutterLocalNotificationsWindows? _windows;

  static Future<FlutterLocalNotificationsWindows?> _toasts() async {
    if (_windows != null) return _windows;
    final plugin = FlutterLocalNotificationsWindows();
    final ready = await plugin.initialize(
      settings: const WindowsInitializationSettings(
        appName: 'Mi Plata',
        // El mismo que pone el instalador en el acceso directo.
        appUserModelId: 'rmc03.MiPlata',
        guid: '8f0c5a2e-6b1d-4c7a-9e43-2d5f7b90c1a6',
      ),
    );
    return ready ? _windows = plugin : null;
  }

  static Future<void> _scheduleWindows(List<Reminder> plan) async {
    final toasts = await _toasts();
    if (toasts == null) return;
    // Uno por uno: cancelAll también borraría los avisos ya mostrados.
    for (final old in await toasts.pendingNotificationRequests()) {
      await toasts.cancel(id: old.id);
    }
    for (final r in expandRepeats(plan)) {
      // Windows no admite horas pasadas.
      if (!r.when.isAfter(DateTime.now())) continue;
      final at = r.when.toUtc();
      await toasts.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: TZDateTime.utc(
          at.year,
          at.month,
          at.day,
          at.hour,
          at.minute,
          at.second,
        ),
      );
    }
  }
}

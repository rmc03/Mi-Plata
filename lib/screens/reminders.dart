import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/device.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import '../widgets/common.dart';

/// Qué avisa la app, a qué hora y cómo vibra.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen>
    with WidgetsBindingObserver {
  /// null mientras Android no contesta.
  bool? _allowed;

  static const _levels = [
    (Haptic.tap, 'Tecla'),
    (Haptic.select, 'Cambiar'),
    (Haptic.success, 'Guardar'),
    (Haptic.delete, 'Borrar'),
    (Haptic.warning, 'Aviso'),
    (Haptic.error, 'Error'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver de los ajustes de Android puede haber cambiado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final allowed = await Device.notificationsAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _allow() async {
    // Si Android ya no muestra el diálogo, solo quedan sus ajustes.
    if (!await Device.requestNotifications()) {
      await Device.openNotificationSettings();
    }
    await _check();
  }

  Future<void> _pickHour(int current, void Function(int hour) save) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current, minute: 0),
      initialEntryMode: TimePickerEntryMode.dialOnly,
      helpText: 'Hora del aviso (en punto)',
    );
    if (picked != null) save(picked.hour);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;

    Widget hourTile(String title, int hour, void Function(int) save) =>
        ListTile(
          leading: const Icon(AppIcons.calendarClock),
          title: Text(title),
          trailing: Text(
            TimeOfDay(hour: hour, minute: 0).format(context),
            style: context.text.bodyLarge,
          ),
          onTap: () => _pickHour(hour, save),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(Device.vibrates ? 'Avisos y vibración' : 'Avisos'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (!Device.supported)
            AppCard(
              child: Text(
                Device.isIosBrowser
                    ? 'En iPhone las notificaciones solo funcionan con la app '
                          'instalada en la pantalla de inicio.'
                    : 'Este navegador no permite notificaciones.',
              ),
            )
          else if (_allowed == false)
            AppCard(
              child: Row(
                children: [
                  Icon(AppIcons.triangleAlert, color: context.colors.error),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      kIsWeb
                          ? 'Las notificaciones están desactivadas. Si '
                                '«Permitir» no responde, actívalas en los '
                                'permisos del sitio.'
                          : 'Las notificaciones están desactivadas.',
                    ),
                  ),
                  TextButton(onPressed: _allow, child: const Text('Permitir')),
                ],
              ),
            ),
          const SectionTitle('Notificaciones'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Pagos, deudas y metas'),
                  subtitle: const Text(
                    'El día antes y el mismo día. También el respaldo del mes.',
                  ),
                  value: settings.reminders,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.reminders = v),
                ),
                if (settings.reminders)
                  hourTile(
                    'Hora del aviso',
                    settings.reminderHour,
                    (h) => store.updateSettings((s) => s.reminderHour = h),
                  ),
                SwitchListTile(
                  title: const Text('Recordarme anotar mis gastos'),
                  subtitle: const Text('Una vez al día'),
                  value: settings.dailyReminder,
                  onChanged: (v) {
                    store.updateSettings((s) => s.dailyReminder = v);
                    if (v && _allowed == false) _allow();
                  },
                ),
                if (settings.dailyReminder)
                  hourTile(
                    'Hora del recordatorio',
                    settings.dailyHour,
                    (h) => store.updateSettings((s) => s.dailyHour = h),
                  ),
                ListTile(
                  leading: const Icon(AppIcons.bell),
                  title: const Text('Probar una notificación'),
                  onTap: () async {
                    if (_allowed == false) await _allow();
                    await Device.testNotification();
                  },
                ),
                if (Device.android || Device.windows)
                  ListTile(
                    leading: const Icon(AppIcons.settings),
                    title: Text(
                      Device.android
                          ? 'Sonido y vibración de cada aviso'
                          : 'Notificaciones de Windows',
                    ),
                    subtitle: Text(
                      Device.android
                          ? 'En los ajustes de Android'
                          : 'Abrir la configuración',
                    ),
                    onTap: Device.openNotificationSettings,
                  ),
              ],
            ),
          ),
          if (Device.vibrates) ...[
            const SectionTitle('Vibración al usar la app'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Vibrar'),
                    subtitle: const Text(
                      'Más suave al teclear, más fuerte al borrar o fallar',
                    ),
                    value: settings.vibration,
                    onChanged: (v) =>
                        store.updateSettings((s) => s.vibration = v),
                  ),
                  if (settings.vibration)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (kind, label) in _levels)
                            ActionChip(
                              label: Text(label),
                              onPressed: () => Haptics.play(kind),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            kIsWeb
                ? 'En el navegador los avisos llegan solo mientras Mi Plata '
                      'está abierta. Con ella cerrada avisan las apps de '
                      'Android y Windows.'
                : 'Los avisos funcionan sin internet, con la app cerrada. Algunos '
                      'ahorradores de batería pueden retrasarlos.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

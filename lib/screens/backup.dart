import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../util/app_icons.dart';

void _say(ScaffoldMessengerState messenger, String text) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

String _fileName(Store store, String extension) =>
    'mi-plata-${store.now().toIso8601String().substring(0, 10)}.$extension';

/// Guarda en una carpeta elegida o envía por WhatsApp, Bluetooth, etc.
Future<void> _export(
  BuildContext context,
  String content,
  String extension,
  String mime, {
  required bool share,
  required bool isBackup,
}) async {
  final store = context.read<Store>();
  final messenger = ScaffoldMessenger.of(context);
  final name = _fileName(store, extension);
  final bytes = utf8.encode(content);
  try {
    if (share) {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: mime)],
          fileNameOverrides: [name],
        ),
      );
      if (result.status != ShareResultStatus.success) return;
    } else {
      final saved = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: mime,
      );
      // En la web la descarga no devuelve ruta.
      if (saved == null && !kIsWeb) return;
      _say(messenger, 'Archivo guardado: $name');
    }
    if (isBackup) {
      await store.updateSettings((s) => s.lastBackup = store.now());
    }
  } catch (e) {
    _say(messenger, 'No se pudo exportar: $e');
  }
}

Future<void> importBackup(BuildContext context) async {
  final store = context.read<Store>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final file = await FilePicker.pickFile();
    if (file == null || !context.mounted) return;
    final backup = Store.parseBackup(
      utf8.decode(await file.readAsBytes(), allowMalformed: true),
    );
    if (!context.mounted) return;
    final ok = await confirm(
      context,
      'Restaurar respaldo',
      'Contiene ${backup.accounts.length} billeteras y '
          '${backup.txs.length} movimientos. Sustituirá todo lo que hay '
          'ahora en la app.',
      action: 'Restaurar',
    );
    if (!ok) return;
    await store.restore(backup);
    _say(messenger, 'Respaldo restaurado');
  } on FormatException catch (e) {
    _say(messenger, e.message);
  } catch (e) {
    _say(messenger, 'No se pudo leer el archivo: $e');
  }
}

class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final last = store.settings.lastBackup;

    Widget option(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => ListTile(
      leading: Icon(icon, color: context.colors.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: onTap,
    );

    void backup({required bool share}) => _export(
      context,
      store.exportJson(),
      'json',
      'application/json',
      share: share,
      isBackup: true,
    );

    void csv({required bool share}) => _export(
      context,
      store.exportCsv(),
      'csv',
      'text/csv',
      share: share,
      isBackup: false,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Respaldo y exportar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            'Tus datos solo están en este ${kIsWeb ? 'navegador (si borras sus '
                      'datos, se pierden)' : 'dispositivo'}. Guarda un respaldo cada '
            'cierto tiempo y ponlo en otro lugar. El archivo no está cifrado: '
            'compártelo solo con quien confíes.',
            style: TextStyle(color: context.muted),
          ),
          const SectionTitle('Respaldo completo'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                option(
                  AppIcons.download,
                  kIsWeb ? 'Descargar respaldo' : 'Guardar en el dispositivo',
                  last == null
                      ? 'Aún no has hecho ninguno'
                      : 'Último: ${fullDate(last)}',
                  () => backup(share: false),
                ),
                option(
                  AppIcons.share2,
                  'Enviar respaldo',
                  'WhatsApp, Telegram, Bluetooth…',
                  () => backup(share: true),
                ),
                option(
                  AppIcons.rotateCcw,
                  'Restaurar un respaldo',
                  'Elige un archivo .json',
                  () => importBackup(context),
                ),
              ],
            ),
          ),
          const SectionTitle('Para Excel'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                option(
                  AppIcons.table,
                  'Guardar movimientos (CSV)',
                  '${store.data.txs.length} movimientos',
                  () => csv(share: false),
                ),
                option(
                  AppIcons.share,
                  'Enviar movimientos (CSV)',
                  'Para abrir en una hoja de cálculo',
                  () => csv(share: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

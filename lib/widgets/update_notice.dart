/// El aviso de versión nueva: una línea en el Resumen y, al tocarla, un cheque
/// para descargarla o dejarlo para después.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/device.dart';
import '../data/store.dart';
import '../data/update_sync.dart';
import '../data/updates.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/author.dart';
import '../util/haptics.dart';
import 'cheque.dart';
import 'common.dart';
import 'motion.dart';

/// Azul; en el tema azul, el otro tono, para que no se pierda entre lo demás.
Color _updateColor(BuildContext context) =>
    context.read<Store>().settings.palette == 'azul'
    ? context.wireColor
    : context.downColor;

class UpdateNotice extends StatelessWidget {
  const UpdateNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final update = pendingUpdate(
      store.settings,
      store.now(),
      asset: Device.updateAsset,
    );
    final color = _updateColor(context);
    return Reveal(
      visible: update != null,
      child: update == null
          ? const SizedBox()
          : Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  Haptics.play(Haptic.select);
                  showUpdate(context, update);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(AppIcons.download, size: 14, color: color),
                      Flexible(
                        child: Text(
                          'Nueva versión disponible',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// Ofrece descargar [update] o recordarlo en unos días. Cerrarlo sin elegir
/// deja el aviso donde está.
Future<void> showUpdate(BuildContext context, Update update) async {
  final store = context.read<Store>();
  final ink = _updateColor(context);
  final download = await showDialog<bool>(
    context: context,
    builder: (context) => _UpdateDialog(update, ink),
  );
  if (download == null) return;
  if (download) {
    if (context.mounted) await openLink(context, update.url);
  } else {
    await store.updateSettings(
      (s) => s.updateSnooze = store.now().add(UpdateSync.snooze),
    );
  }
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog(this.update, this.ink);

  final Update update;
  final Color ink;

  @override
  Widget build(BuildContext context) => ChequeDialog(
    label: 'Nueva versión',
    stamp: 'Mi Plata',
    stampColor: ink,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(
          'Hay una versión nueva',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: context.muted,
          ),
        ),
        Text(
          update.version,
          style: const TextStyle(
            fontSize: 46,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const ChequeRule(),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Tienes la $appVersion. Se instala encima y tus datos se '
            'conservan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: context.muted,
            ),
          ),
        ),
      ],
    ),
    actions: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(AppIcons.download, size: 18),
          label: const Text('Descargar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Recordar más tarde'),
        ),
      ],
    ),
  );
}

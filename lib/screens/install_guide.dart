import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/author.dart';
import '../widgets/common.dart';

/// Cómo dejar la web instalada en un iPhone, para usarla sin internet.
class InstallGuideScreen extends StatelessWidget {
  const InstallGuideScreen({super.key, this.firstRun = false});

  /// Se muestra sola la primera vez que se abre en Safari.
  final bool firstRun;

  static const appUrl = '$websiteUrl/app/';

  @override
  Widget build(BuildContext context) {
    Widget step(
      int number,
      IconData icon,
      String title,
      String text, [
      Widget? extra,
    ]) => AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(icon, context.colors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. $title',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(color: context.muted)),
                ?extra,
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Instalar en iPhone')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const Text(
            'Queda como una app, con su icono, y abre sin internet. '
            'Se hace una sola vez.',
          ),
          const SizedBox(height: 16),
          step(
            1,
            AppIcons.smartphone,
            'Abre Mi Plata en Safari',
            'Si llegaste desde otra aplicación, copia el enlace y pégalo en '
                'Safari.',
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: appUrl));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace copiado')),
                  );
                }
              },
              child: const Text('Copiar enlace'),
            ),
          ),
          step(
            2,
            AppIcons.iosShare,
            'Toca Compartir',
            'El cuadrado con una flecha hacia arriba, en la barra de Safari. '
                'Si no lo ves, está dentro del botón de los tres puntos.',
          ),
          step(
            3,
            AppIcons.circlePlus,
            'Añadir a pantalla de inicio',
            'Desliza hacia arriba hasta encontrarlo, tócalo y confirma con '
                '«Añadir».',
          ),
          step(
            4,
            AppIcons.wifiOff,
            'Ábrela desde el icono, con internet',
            'La primera vez déjala cargar unos segundos. Después abre aunque '
                'estés sin conexión o en modo avión.',
          ),
          Section(
            title: 'Importante',
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.triangleAlert, color: context.colors.error),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'La app instalada no ve lo que anotaste en Safari. Si ya '
                    'tienes datos, haz un respaldo (Más, «Respaldo y '
                    'exportar») e impórtalo en la app instalada. Si borras el '
                    'icono, se borran sus datos.',
                  ),
                ),
              ],
            ),
          ),
          if (firstRun) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.read<Store>().updateSettings(
                (s) => s.installGuideSeen = true,
              ),
              child: const Text('Seguir en el navegador'),
            ),
          ],
        ],
      ),
    );
  }
}

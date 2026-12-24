import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/author.dart';
import '../widgets/common.dart';

/// Abre el enlace en el navegador; si no se puede, lo deja copiado.
Future<void> _open(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // Sin navegador que lo abra: se copia abajo.
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: url));
  messenger.showSnackBar(const SnackBar(content: Text('Enlace copiado')));
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget link(String label, String url) => FieldRow(
      label,
      onTap: () => _open(context, url),
      child: Text(
        url.replaceFirst('https://', ''),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.colors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Acerca de')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          Center(child: Image.asset('assets/icono.png', width: 96, height: 96)),
          const SizedBox(height: 12),
          Text(
            'Mi Plata',
            textAlign: TextAlign.center,
            style: context.text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'Versión $appVersion',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 16),
          Text(
            'El control de tu dinero, pensado para Cuba. Sin internet y sin '
            'anuncios: tus datos no salen de tu dispositivo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 24),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                const FieldRow(
                  'Autor',
                  child: Text(
                    author,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                link('GitHub', authorUrl),
                const Divider(indent: 16, endIndent: 16),
                link('Web', websiteUrl),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(AppIcons.scale),
              title: const Text('Licencias'),
              trailing: const Icon(AppIcons.chevronRight, size: 18),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Mi Plata',
                applicationVersion: appVersion,
                applicationLegalese: '© 2026 $author',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

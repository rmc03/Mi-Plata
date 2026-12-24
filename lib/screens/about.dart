import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/device.dart';
import '../data/updates.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/author.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/logo.dart';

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
          const _Bill(),
          const SizedBox(height: 16),
          Text(
            'El control de tu dinero, pensado para Cuba. Funciona sin internet '
            'y sin anuncios: tus datos no salen de tu dispositivo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
          if (Device.updateAsset case final asset?) ...[
            const SizedBox(height: 20),
            _UpdateButton(asset),
          ],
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
          const _MiPyUtil(),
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

/// La cabecera: un billete del color del tema, con el icono de sello.
class _Bill extends StatelessWidget {
  const _Bill();

  @override
  Widget build(BuildContext context) {
    final fill = context.colors.primaryContainer;
    final ink = context.colors.onPrimaryContainer;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: Banknote(
            inner: ink.withValues(alpha: 0.6),
            side: BorderSide(color: fill),
          ),
        ),
        child: ColoredBox(
          color: fill,
          child: CustomPaint(
            painter: Waves(ink.withValues(alpha: 0.14)),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: ink.withValues(alpha: 0.6)),
                    ),
                    child: const AppLogo(84),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Mi Plata',
                    style: context.text.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  Text(
                    'Versión $appVersion',
                    style: TextStyle(color: ink.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Busca una versión nueva y, si la hay, ofrece descargarla.
class _UpdateButton extends StatefulWidget {
  const _UpdateButton(this.asset);

  final String asset;

  @override
  State<_UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends State<_UpdateButton> {
  var _searching = false;

  Future<void> _search() async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    setState(() => _searching = true);
    Update? update;
    var failed = false;
    try {
      update = await findUpdate(widget.asset);
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() => _searching = false);
    if (failed) return say('No se pudo comprobar. Revisa tu conexión.');
    if (update == null) return say('Ya tienes la última versión');

    final download = await confirm(
      context,
      'Hay una versión nueva',
      'Tienes la $appVersion y ya está la ${update.version}. Se instala '
          'encima y tus datos se conservan.',
      action: 'Descargar',
    );
    if (download && mounted) await _open(context, update.url);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: OutlinedButton(
      onPressed: _searching ? null : _search,
      child: Text(_searching ? 'Buscando…' : 'Buscar actualizaciones'),
    ),
  );
}

class _MiPyUtil extends StatelessWidget {
  const _MiPyUtil();

  @override
  Widget build(BuildContext context) {
    Widget contact(IconData icon, String label, Color color, String url) =>
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _open(context, url),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: color,
                    child: Icon(icon, size: 24, color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
        );

    return Section(
      title: 'Más aplicaciones',
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Image.asset('assets/mipyutil.webp', width: 56, height: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MiPyUtil',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Para tu negocio: inventario, ventas, turnos y cuadre '
                      'de caja, también sin internet.',
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              contact(
                AppIcons.globe,
                'Página web',
                const Color(0xFF2F6FB0),
                mipyutilUrl,
              ),
              contact(
                AppIcons.telegram,
                'Canal de Telegram',
                const Color(0xFF229ED9),
                mipyutilTelegramUrl,
              ),
              contact(
                AppIcons.whatsapp,
                'WhatsApp',
                const Color(0xFF1FA855),
                mipyutilWhatsappUrl,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

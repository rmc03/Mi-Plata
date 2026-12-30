import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/cloud_sync.dart';
import 'data/device.dart';
import 'data/store.dart';
import 'screens/install_guide.dart';
import 'screens/lock.dart';
import 'screens/onboarding.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'util/app_icons.dart';
import 'util/haptics.dart';

class MiPlataApp extends StatelessWidget {
  const MiPlataApp({super.key, required this.store, this.cloud});

  final Store store;

  /// Sin él se crea uno que solo habla con el servidor cuando se le pide.
  final CloudSync? cloud;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      if (cloud != null)
        ChangeNotifierProvider<CloudSync>.value(value: cloud!)
      else
        ChangeNotifierProvider<CloudSync>(create: (_) => CloudSync(store)),
    ],
    child: Consumer<Store>(
      builder: (context, store, _) {
        Haptics.enabled = store.settings.vibration;
        final palette = paletteOf(store.settings.palette);
        Device.setIcon(palette.id);
        return MaterialApp(
          title: 'Mi Plata',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light, palette),
          darkTheme: buildTheme(Brightness.dark, palette),
          themeMode: switch (store.settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Con ratón las listas horizontales también se arrastran.
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemBars(Theme.of(context)),
            child: _Frame(child: LockGate(child: child!)),
          ),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Device.isIosBrowser && !store.settings.installGuideSeen
                ? const InstallGuideScreen(firstRun: true)
                : store.settings.onboarded
                ? const Shell()
                : const OnboardingScreen(),
          ),
        );
      },
    ),
  );
}

/// En pantallas anchas se mantiene la forma de teléfono, centrada.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;

  static const width = 560.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= width) return child;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: SizedBox(
          width: width,
          child: ClipRect(
            child: MediaQuery(
              data: media.copyWith(size: Size(width, media.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Si los datos no se pueden leer se avisa, sin tocar los archivos.
class StartupError extends StatelessWidget {
  const StartupError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(AppIcons.circleAlert, size: 56),
              const SizedBox(height: 16),
              const Text(
                'No se pudo abrir Mi Plata. Tus archivos no se han '
                'modificado; no desinstales la app para no perderlos.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              SelectableText('$error', textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}

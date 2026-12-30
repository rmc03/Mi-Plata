# Mi Plata

Aplicación de finanzas personales hecha en Flutter, pensada para Cuba.
Funciona sin internet y los datos se quedan en el teléfono, salvo lo de las
billeteras que decidas compartir.

## Qué hace

- **Varias monedas:** CUP, saldo móvil, USD, EUR, Zelle, Bizum, Clásica, MLC, USDT, CAD y
  MXN, con la tasa que tú pongas. Cada movimiento guarda la tasa de su día.
- **Tasas de elTOQUE:** con internet trae las del mercado informal, dice cuánto
  subieron o bajaron desde ayer y las pone solas (se puede apagar). Sin internet
  quedan las últimas. En el Resumen, toca una moneda para ver a cómo está o
  despliega todas. Si la conexión falla, reintenta sola; en Android también las
  baja con la app minimizada. Si sin VPN no llega al servidor, usa una copia
  que GitHub guarda cada hora.
- **Billeteras:** efectivo, tarjetas, cuentas y billeteras digitales.
- **Compartir:** con una cuenta (opcional) se comparte una billetera con un
  código. Todos ven el saldo y anotan; cada quien cambia solo lo suyo. Sin
  conexión se anota igual y sube después.
- **Movimientos:** gastos, ingresos, transferencias y cambios de moneda, con
  comisiones.
- **Descuentos:** al pagar por transferencia pregunta si tuvo descuento y anota
  lo que de verdad salió de la cuenta.
- **Informes:** por mes o año, por categoría y evolución de ingresos y gastos.
- **Planificación:** presupuestos, metas de ahorro, deudas y pagos fijos.
- **Herramientas:** convertidor y contador de billetes.
- **Temas:** Billete (verde), Tinta, Tabaco, Carbón o Tradición (los colores de
  MiPyUtil), en claro, oscuro o automático, desde la bienvenida o en Ajustes.
- **Actualizaciones:** en Android y Windows la app mira cada 7 días si hay una
  versión nueva y lo dice en el Resumen; desde ahí se descarga o se deja para
  después. En «Acerca de» también se puede buscar a mano.
- **Resumen a tu gusto:** eliges qué cifras del mes se ven; cada una se explica al
  dejar el dedo encima.
- **Avisos:** pagos fijos, deudas, metas, respaldo del mes y, si quieres, un
  recordatorio diario. En Android y Windows llegan con la app cerrada; en la web,
  solo mientras está abierta. Sin servidores: los programa el propio equipo.
- **Vibración (Android):** un nivel distinto por acción.
- **Seguridad:** PIN, ocultar cantidades, respaldo completo y exportación a CSV.

## Descargar

Cada push a `master` ejecuta [el workflow](.github/workflows/release.yml), que
prueba la app, la compila y deja en **Releases** del repositorio:

| Archivo | Para |
| --- | --- |
| `MiPlata.apk` | Android de 64 bits (casi todos los actuales) |
| `MiPlata-32bits.apk` | Teléfonos Android antiguos, de 32 bits |
| `MiPlata-Setup.exe` | Windows 10 u 11 |
| `MiPlata-web.zip` | La versión web, para subirla a cualquier hosting |

Para una versión nueva, sube `version:` en `pubspec.yaml`.

### La web en Vercel

**https://mi-plata-seven.vercel.app** (la app, en `/app/`).

Vercel compila la web con cada push (`vercel.json` y `tool/vercel-build.sh`):
la página de presentación (`site/`) queda en `/` y la app en `/app/`. Después
de la primera visita la app abre sin conexión (`web/sw.js`). El dibujo del icono
está en `design/icono.svg`.

En iPhone la web se instala desde Safari (Compartir, «Añadir a pantalla de
inicio») y la app lo explica la primera vez.

En la web los datos se guardan en el navegador: si borras los datos del sitio
se pierden, así que haz respaldos.

### Firma de Android (una sola vez)

Android solo deja actualizar una app si el APK nuevo está firmado con la misma
clave que el anterior. Crea estos secrets en *Settings → Secrets and variables →
Actions*:

| Secret | Contenido |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | El archivo `.jks` en base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Contraseña del almacén |
| `ANDROID_KEY_ALIAS` | Alias de la clave |
| `ANDROID_KEY_PASSWORD` | Contraseña de la clave |

Guarda una copia del `.jks` y de sus contraseñas fuera de GitHub.

## Desarrollo

Flutter 3.50.4.

```sh
flutter pub get
flutter test
flutter run
```

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `lib/data` | Modelos, almacenamiento y lógica de cálculo |
| `lib/screens` | Pantallas |
| `lib/widgets` | Componentes y gráficos |
| `lib/util` | Formato de números y fechas |
| `test` | Pruebas de la lógica y de la interfaz |
| `worker` | El Cloudflare Worker de las tasas |
| `nhost` | El servidor de las billeteras compartidas |

La tipografía es Figtree (licencia OFL, ver `assets/fonts/OFL.txt`) y los iconos son de
Hugeicons (licencia MIT, ver `assets/fonts/LICENSE-Hugeicons.txt`); para añadir
uno, ver `tool/iconos.py`.

## Autor

[rmc03](https://github.com/rmc03)

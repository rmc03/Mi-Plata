# Mi Plata

Aplicación de finanzas personales hecha en Flutter, pensada para Cuba.
Funciona sin internet y los datos se quedan en el teléfono.

## Qué hace

- **Varias monedas:** CUP, MLC, USD, EUR, USDT, CAD y MXN, con la tasa que tú
  pongas. Cada movimiento guarda la tasa de su día.
- **Billeteras:** efectivo, tarjetas, cuentas y billeteras digitales.
- **Movimientos:** gastos, ingresos, transferencias y cambios de moneda, con
  comisiones. Teclado con suma, resta y multiplicación.
- **Reportes:** por mes o año, por categoría y evolución de ingresos y gastos.
- **Planificación:** presupuestos, metas de ahorro, deudas y pagos fijos.
- **Herramientas:** convertidor y contador de billetes.
- **Seguridad:** PIN, ocultar saldos, respaldo completo y exportación a CSV.

## Compilar

Hace falta Flutter 3.50 o más nuevo y el SDK de Android.

```sh
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

Los APK quedan en `build/app/outputs/flutter-apk/`. Para casi todos los
teléfonos actuales es `app-arm64-v8a-release.apk`; para los de 32 bits,
`app-armeabi-v7a-release.apk`.

### Firma

Android solo deja actualizar una app si el APK nuevo está firmado con la misma
clave que el anterior. Para usar la tuya, crea `android/key.properties` (no se
sube al repositorio):

```properties
storeFile=/ruta/a/mi-plata.jks
storePassword=...
keyAlias=miplata
keyPassword=...
```

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `lib/data` | Modelos, almacenamiento y lógica de cálculo |
| `lib/screens` | Pantallas |
| `lib/widgets` | Componentes y gráficos |
| `lib/util` | Formato de números y fechas, calculadora |
| `test` | Pruebas de la lógica y de la interfaz |

La tipografía es Plus Jakarta Sans (licencia OFL, ver `assets/fonts/OFL.txt`).

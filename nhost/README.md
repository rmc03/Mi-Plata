# El servidor de las billeteras compartidas

Un proyecto de [Nhost](https://nhost.io) (plan gratis) conectado a este
repositorio: con cada push a la rama de despliegue aplica las migraciones y los
permisos de esta carpeta.

Toda la lógica está en la función `mp_call` de la base de datos: compartir,
unirse, salir y sincronizar. La app no puede leer ni escribir las tablas por
otro camino.

## Ajuste en el panel de Nhost

En *Settings → Sign-In Methods → Email and Password*, desactivar la
verificación obligatoria del correo: la app entra nada más crear la cuenta.

## Probarlo en local

Con Postgres, Hasura (con esta carpeta) y `hasura-auth` en los puertos 8080 y
4000:

```sh
MP_CLOUD_TEST=1 flutter test test/cloud_e2e_test.dart
```

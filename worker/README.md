# Worker de tasas

`tasas.js` es el Cloudflare Worker que consulta la API de elTOQUE y entrega las
tasas a Mi Plata. La clave de elTOQUE vive solo en el Worker: no está en la app
ni en este repositorio.

Está en `https://mi-plata-tasas.rmc03.workers.dev/`.

Lo que necesita en Cloudflare:

- Un almacén KV enlazado como `TASAS`.
- Un secreto `ELTOQUE_TOKEN` con la clave (Workers & Pages → `mi-plata-tasas` →
  Settings → Variables and Secrets → Add → Secret).
- Un disparador cron `7 * * * *` (cada hora).

Responde `{ fuente, dia, actualizada, error, historial: [{ dia, tasas }] }`,
con las tasas en CUP por unidad. Sin clave o sin datos responde 503 con
`{ "error": "sin_clave" }`, `eltoque_401`, etc.

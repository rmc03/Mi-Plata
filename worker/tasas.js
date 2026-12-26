// Tasas de cambio del mercado informal (elTOQUE) para Mi Plata, en un
// Cloudflare Worker. La clave de elTOQUE vive aquí, como secreto
// ELTOQUE_TOKEN, y nunca va en la app: los teléfonos solo leen este JSON.
//
// Cada hora (cron) guarda la tasa de hoy y va rellenando los días pasados.
// Si al pedirlo la tasa está vieja, también se consulta en ese momento.
// Si elTOQUE falla se sigue sirviendo la última tasa buena con su hora.
//
// Después de cada hora pide a GitHub que copie las tasas a su repositorio
// (.github/workflows/tasas.yml), para quien no llega aquí sin VPN. Para eso
// hace falta el secreto GITHUB_TOKEN (o GITHUB-TOKEN), con permiso solo de
// Actions en él.

const API = 'https://tasas.eltoque.com/v1/trmi';
const DAYS = 30; // días de historial
const BACKFILL_PER_RUN = 4;
const PAUSE_MS = 1500; // elTOQUE limita la frecuencia
const STALE_MS = 65 * 60 * 1000;
const RETRY_MS = 5 * 60 * 1000;
const STORE_KEY = 'datos';
const COPY =
  'https://api.github.com/repos/rmc03/Mi-Plata/actions/workflows/tasas.yml/dispatches';
const COPY_REF = 'claude/magical-brahmagupta-il58j6'; // la rama principal

// Claves de elTOQUE → códigos de Mi Plata. Las demás pasan como vienen.
const NAMES = {
  ECU: 'EUR',
  USDT_TRC20: 'USDT',
  ZELLE: 'Zelle',
  CLA: 'Clásica',
  CLASICA: 'Clásica',
};

const HEADERS = {
  'Content-Type': 'application/json; charset=utf-8',
  'Access-Control-Allow-Origin': '*',
};

export default {
  async fetch(request, env) {
    if (request.method !== 'GET') return reply(405, { error: 'metodo' });
    if (new URL(request.url).pathname !== '/') {
      return reply(404, { error: 'no_existe' });
    }
    if (!token(env)) return reply(503, { error: 'sin_clave' });

    let data = await load(env);
    const now = Date.now();
    if (now - data.takenAt > STALE_MS && now - data.triedAt > RETRY_MS) {
      data = await refresh(env, data, false);
    }

    const days = Object.keys(data.days).sort();
    if (days.length === 0 || !data.takenAt) {
      return reply(503, { error: data.error ?? 'sin_tasa' });
    }
    return reply(200, {
      fuente: 'elTOQUE',
      dia: days.at(-1),
      actualizada: new Date(data.takenAt).toISOString(),
      error: data.error,
      historial: days.map((dia) => ({ dia, tasas: data.days[dia] })),
    });
  },

  async scheduled(event, env, ctx) {
    if (!token(env)) return;
    ctx.waitUntil(
      load(env)
        .then((data) => refresh(env, data, true))
        .then(() => copy(env)),
    );
  },
};

// Pide la copia. Si falla, queda en el registro del Worker y la próxima hora se
// vuelve a pedir.
async function copy(env) {
  // También con guion, que es fácil escribirlo así en el panel.
  const key = (env.GITHUB_TOKEN ?? env['GITHUB-TOKEN'] ?? '').trim();
  if (!key) return;
  try {
    const response = await fetch(COPY, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${key}`,
        Accept: 'application/vnd.github+json',
        // GitHub rechaza las peticiones sin él.
        'User-Agent': 'mi-plata-tasas',
      },
      body: JSON.stringify({ ref: COPY_REF }),
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) console.error(`copia_github_${response.status}`);
  } catch {
    console.error('copia_github_no_responde');
  }
}

// La clave, aunque se haya pegado con espacios o con «Bearer » delante.
function token(env) {
  return (env.ELTOQUE_TOKEN ?? '').trim().replace(/^Bearer\s+/i, '');
}

function reply(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...HEADERS,
      'Cache-Control': status === 200 ? 'public, max-age=300' : 'no-store',
    },
  });
}

async function load(env) {
  const saved = await env.TASAS.get(STORE_KEY, 'json');
  return { days: {}, empty: {}, takenAt: 0, triedAt: 0, error: null, ...saved };
}

async function refresh(env, data, backfill) {
  const today = cubaDay(new Date());
  data.triedAt = Date.now();

  const current = await ask(env);
  if (current.rates) {
    data.days[today] = current.rates;
    data.takenAt = Date.now();
    data.error = null;
  } else {
    data.error = current.error;
  }

  if (backfill && current.rates) {
    let asked = 0;
    for (let i = 1; i <= DAYS && asked < BACKFILL_PER_RUN; i++) {
      const day = addDays(today, -i);
      if (data.days[day] || data.empty[day]) continue;
      asked++;
      await new Promise((done) => setTimeout(done, PAUSE_MS));
      const past = await ask(env, day);
      if (past.rates) data.days[day] = past.rates;
      else if (past.error === 'sin_datos') data.empty[day] = true;
      else break; // límite o caída: se sigue la próxima hora
    }
  }

  const oldest = addDays(today, -DAYS);
  for (const map of [data.days, data.empty]) {
    for (const day of Object.keys(map)) if (day < oldest) delete map[day];
  }
  await env.TASAS.put(STORE_KEY, JSON.stringify(data));
  return data;
}

// Las tasas de ahora, o las de un día entero si se pasa `day`.
async function ask(env, day) {
  const url = new URL(API);
  if (day) {
    url.searchParams.set('date_from', `${day} 00:00:01`);
    url.searchParams.set('date_to', `${day} 23:59:01`);
  }
  try {
    const response = await fetch(url, {
      headers: {
        Authorization: `Bearer ${token(env)}`,
        Accept: 'application/json',
      },
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) return { error: `eltoque_${response.status}` };
    const body = await response.json();
    const rates = {};
    for (const [key, value] of Object.entries(body?.tasas ?? {})) {
      const n = Number(value);
      if (Number.isFinite(n) && n > 0) rates[NAMES[key] ?? key] = n;
    }
    return rates.USD ? { rates } : { error: 'sin_datos' };
  } catch {
    return { error: 'eltoque_no_responde' };
  }
}

// AAAA-MM-DD en la hora de Cuba.
function cubaDay(date) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Havana',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(date);
}

function addDays(day, n) {
  const date = new Date(`${day}T12:00:00Z`);
  date.setUTCDate(date.getUTCDate() + n);
  return date.toISOString().slice(0, 10);
}

// Fonction « signaler » (ADR 0031) : reçoit un signalement de l'appli,
// le vérifie, limite les abus (10 par installation et par jour) et
// l'enregistre « en attente » pour l'administrateur. Rien sur la personne :
// l'identifiant d'installation est remplacé par une empreinte salée.
import { withCors } from '../_shared/cors.js';
import {
  clientHash,
  DAILY_LIMIT,
  json,
  validateReport,
} from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const salt = Deno.env.get('SAFELINK_REPORT_SALT') ?? serviceKey.slice(-32);

const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

// Compte de la personne qui signale, si elle est connectée (ADR 0032).
async function account(request: Request): Promise<string | null> {
  const auth = request.headers.get('authorization');
  if (!auth?.startsWith('Bearer ') || auth === `Bearer ${anonKey}`) return null;
  const response = await fetch(`${url}/auth/v1/user`, {
    headers: { apikey: serviceKey, authorization: auth },
  });
  if (!response.ok) return null;
  const user = await response.json();
  return typeof user?.id === 'string' ? user.id : null;
}

const admin = {
  apikey: serviceKey,
  authorization: `Bearer ${serviceKey}`,
  'content-type': 'application/json',
};

Deno.serve(withCors(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  // Une capture (« photo ») porte le corps jusqu'à environ 3,4 Mo.
  if (Number(request.headers.get('content-length') ?? '0') > 3_500_000) {
    return json(413, { error: 'SIZE' });
  }
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const checked = validateReport(body);
  if (!checked.ok) return json(400, { error: checked.error });
  const { installation, ...report } = checked.value;
  const image = checked.image;
  const hash = await clientHash(installation, salt);

  const count = await fetch(`${url}/rest/v1/rpc/reports_last_day`, {
    method: 'POST',
    headers: admin,
    body: JSON.stringify({ hash }),
  });
  if (!count.ok) return json(503, { error: 'DATABASE' });
  if ((await count.json()) >= DAILY_LIMIT) return json(429, { error: 'LIMIT' });

  // Capture (chiffres floutés sur le téléphone) : rangée dans le dossier
  // privé `signalements`, lisible seulement par les administrateurs.
  let imagePath: string | null = null;
  if (image) {
    imagePath = `${crypto.randomUUID()}.${image.ext}`;
    const stored = await fetch(`${url}/storage/v1/object/signalements/${imagePath}`, {
      method: 'POST',
      headers: { apikey: serviceKey, authorization: `Bearer ${serviceKey}`, 'content-type': image.type },
      body: image.bytes,
    });
    if (!stored.ok) return json(503, { error: 'STORAGE' });
  }

  const insert = await fetch(`${url}/rest/v1/reports`, {
    method: 'POST',
    headers: { ...admin, prefer: 'return=minimal' },
    body: JSON.stringify({
      ...report,
      image_path: imagePath,
      client_hash: hash,
      user_id: await account(request),
    }),
  });
  if (!insert.ok) {
    if (imagePath) {
      await fetch(`${url}/storage/v1/object/signalements`, {
        method: 'DELETE',
        headers: admin,
        body: JSON.stringify({ prefixes: [imagePath] }),
      });
    }
    return json(503, { error: 'DATABASE' });
  }
  return json(201, { status: 'pending' });
}));

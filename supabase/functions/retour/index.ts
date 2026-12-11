// Fonction « retour » (étape 4b, ADR 0038) : reçoit un retour « Ce résultat
// est faux ? » de l'appli et le range pour l'équipe (console, onglet
// « Retours »). Comme l'ancien e-mail : type, verdict, noms de sites, codes
// des indices, versions et un commentaire facultatif masqué ; jamais un
// lien entier ni un message. 10 retours par installation et par jour.
import { withCors } from '../_shared/cors.js';
import {
  clientHash,
  FEEDBACK_DAILY_LIMIT,
  json,
  validateFeedback,
} from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const salt = Deno.env.get('SAFELINK_REPORT_SALT') ?? serviceKey.slice(-32);
const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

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
  if (Number(request.headers.get('content-length') ?? '0') > 20_000) {
    return json(413, { error: 'SIZE' });
  }
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const checked = validateFeedback(body);
  if (!checked.ok) return json(400, { error: checked.error });
  const { installation, ...feedback } = checked.value;
  const hash = await clientHash(installation, salt);

  const count = await fetch(`${url}/rest/v1/rpc/feedback_last_day`, {
    method: 'POST',
    headers: admin,
    body: JSON.stringify({ hash }),
  });
  if (!count.ok) return json(503, { error: 'DATABASE' });
  if ((await count.json()) >= FEEDBACK_DAILY_LIMIT) return json(429, { error: 'LIMIT' });

  const insert = await fetch(`${url}/rest/v1/feedback`, {
    method: 'POST',
    headers: { ...admin, prefer: 'return=minimal' },
    body: JSON.stringify({
      ...feedback,
      client_hash: hash,
      user_id: await account(request),
    }),
  });
  if (!insert.ok) return json(503, { error: 'DATABASE' });
  return json(201, { ok: true });
}));

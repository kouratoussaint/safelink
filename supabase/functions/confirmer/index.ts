// Fonction « confirmer » : « Je l'ai reçu aussi » sur une alerte. Une fois
// par installation (empreinte salée, comme `signaler`) ; le compte connecté
// est noté pour les points (étape 2).
import { withCors } from '../_shared/cors.js';
import { clientHash, json } from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
const salt = Deno.env.get('SAFELINK_REPORT_SALT') ?? serviceKey.slice(-32);
const service = {
  apikey: serviceKey,
  authorization: `Bearer ${serviceKey}`,
  'content-type': 'application/json',
};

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

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

Deno.serve(withCors(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const id = body.id;
  const installation = body.installation;
  if (typeof id !== 'string' || !UUID.test(id)) return json(400, { error: 'ID' });
  if (typeof installation !== 'string' || !/^[0-9a-f]{32,64}$/.test(installation)) {
    return json(400, { error: 'INSTALLATION' });
  }
  const response = await fetch(`${url}/rest/v1/rpc/alert_confirm`, {
    method: 'POST',
    headers: service,
    body: JSON.stringify({
      p_alert: id,
      p_hash: await clientHash(installation, salt),
      p_user: await account(request),
    }),
  });
  if (!response.ok) return json(503, { error: 'DATABASE' });
  const total = await response.json();
  if (total < 0) return json(404, { error: 'ALERT' });
  return json(200, { confirmations: total });
}));

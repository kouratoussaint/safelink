// Fonction « compte » (ADR 0032) : actions sur son propre compte qui
// demandent la clé de service. Pour l'instant : « supprimer » (exigé par
// Google Play pour les applis qui créent des comptes). Les signalements
// restent, sans lien avec le compte (clé étrangère « on delete set null »).
import { json } from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

async function caller(request: Request): Promise<string | null> {
  const auth = request.headers.get('authorization');
  if (!auth?.startsWith('Bearer ')) return null;
  const response = await fetch(`${url}/auth/v1/user`, {
    headers: { apikey: serviceKey, authorization: auth },
  });
  if (!response.ok) return null;
  const user = await response.json();
  return typeof user?.id === 'string' ? user.id : null;
}

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  const userId = await caller(request);
  if (!userId) return json(401, { error: 'ACCOUNT' });
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  if (body.action !== 'supprimer') return json(400, { error: 'ACTION' });
  const response = await fetch(`${url}/auth/v1/admin/users/${userId}`, {
    method: 'DELETE',
    headers: { apikey: serviceKey, authorization: `Bearer ${serviceKey}` },
  });
  return response.ok
    ? json(200, { status: 'deleted' })
    : json(503, { error: 'AUTH' });
});

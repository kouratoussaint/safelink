// Fonction « compte » (ADR 0032) : actions sur son propre compte qui
// demandent la clé de service.
// - « supprimer » (exigé par Google Play pour les applis qui créent des
//   comptes) : les signalements restent, sans lien avec le compte (clé
//   étrangère « on delete set null ») ; la photo de profil est effacée.
// - « photo » / « retirer_photo » : photo de profil (étape 2), rangée dans
//   le dossier privé `avatars` sous le nom du compte.
import { json, parseAccountAction } from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const service = {
  apikey: serviceKey,
  authorization: `Bearer ${serviceKey}`,
  'content-type': 'application/json',
};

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

async function removeAvatar(userId: string) {
  await fetch(`${url}/storage/v1/object/avatars`, {
    method: 'DELETE',
    headers: service,
    body: JSON.stringify({ prefixes: [`${userId}.png`, `${userId}.jpg`] }),
  });
}

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  if (Number(request.headers.get('content-length') ?? '0') > 1_500_000) {
    return json(413, { error: 'SIZE' });
  }
  const userId = await caller(request);
  if (!userId) return json(401, { error: 'ACCOUNT' });
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const parsed = parseAccountAction(body);
  if (!parsed.ok) return json(400, { error: parsed.error });
  const action = parsed.value;

  switch (action.action) {
    case 'supprimer': {
      await removeAvatar(userId);
      const response = await fetch(`${url}/auth/v1/admin/users/${userId}`, {
        method: 'DELETE',
        headers: service,
      });
      return response.ok
        ? json(200, { status: 'deleted' })
        : json(503, { error: 'AUTH' });
    }
    case 'photo': {
      const path = `${userId}.${action.image.ext}`;
      await removeAvatar(userId);
      const stored = await fetch(`${url}/storage/v1/object/avatars/${path}`, {
        method: 'POST',
        headers: {
          apikey: serviceKey,
          authorization: `Bearer ${serviceKey}`,
          'content-type': action.image.type,
          'x-upsert': 'true',
        },
        body: action.image.bytes,
      });
      if (!stored.ok) return json(503, { error: 'STORAGE' });
      const now = new Date().toISOString();
      const saved = await fetch(`${url}/rest/v1/profiles`, {
        method: 'POST',
        headers: { ...service, prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({ user_id: userId, avatar_path: path, updated_at: now }),
      });
      if (!saved.ok) return json(503, { error: 'DATABASE' });
      return json(200, { avatar_path: path, avatar_updated_at: now });
    }
    case 'retirer_photo': {
      await removeAvatar(userId);
      await fetch(`${url}/rest/v1/profiles`, {
        method: 'POST',
        headers: { ...service, prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({
          user_id: userId,
          avatar_path: null,
          updated_at: new Date().toISOString(),
        }),
      });
      return json(200, { avatar_path: null });
    }
  }
  return json(400, { error: 'ACTION' });
});

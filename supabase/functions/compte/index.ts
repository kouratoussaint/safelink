// Fonction « compte » (ADR 0032) : actions sur son propre compte qui
// demandent la clé de service.
// - « supprimer » (exigé par Google Play pour les applis qui créent des
//   comptes) : les signalements restent, sans lien avec le compte (clé
//   étrangère « on delete set null ») ; la photo de profil est effacée.
// - « photo » / « retirer_photo » : photo de profil (étape 2), rangée dans
//   le dossier privé `avatars` sous le nom du compte.
// - « modifier_signalement » / « archiver_signalement » /
//   « supprimer_signalement » (09/12/2026) : seulement ses propres
//   signalements. Modifier (en attente ou refusé) le renvoie en examen ;
//   supprimer efface aussi la capture ; une alerte déjà publiée reste.
// - « profil » (09/12/2026) : bio et ville, visibles de l'équipe seulement.
import { withCors } from '../_shared/cors.js';
import {
  EDITABLE_STATUSES,
  json,
  MAX_REPORT_EDITS,
  parseAccountAction,
} from '../_shared/signalements.js';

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

Deno.serve(withCors(async (request) => {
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
    case 'profil': {
      const saved = await fetch(`${url}/rest/v1/profiles`, {
        method: 'POST',
        headers: { ...service, prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({
          user_id: userId,
          bio: action.bio,
          city: action.city,
          updated_at: new Date().toISOString(),
        }),
      });
      return saved.ok ? json(200, { status: 'ok' }) : json(503, { error: 'DATABASE' });
    }
    case 'modifier_signalement':
    case 'archiver_signalement':
    case 'supprimer_signalement': {
      const found = await fetch(
        `${url}/rest/v1/reports?id=eq.${action.id}&user_id=eq.${userId}` +
          '&select=id,kind,status,edit_count,image_path',
        { headers: service },
      );
      const rows = found.ok ? await found.json() : [];
      const report = Array.isArray(rows) ? rows[0] : null;
      if (!report) return json(404, { error: 'REPORT' });
      const target = `${url}/rest/v1/reports?id=eq.${action.id}`;
      if (action.action === 'supprimer_signalement') {
        if (report.image_path) {
          await fetch(`${url}/storage/v1/object/signalements`, {
            method: 'DELETE',
            headers: service,
            body: JSON.stringify({ prefixes: [report.image_path] }),
          });
        }
        const deleted = await fetch(target, { method: 'DELETE', headers: service });
        return deleted.ok ? json(200, { status: 'deleted' }) : json(503, { error: 'DATABASE' });
      }
      let patch: Record<string, unknown>;
      if (action.action === 'archiver_signalement') {
        patch = { archived_at: action.archived ? new Date().toISOString() : null };
      } else {
        if (!EDITABLE_STATUSES.includes(report.status)) {
          return json(409, { error: 'STATUS' });
        }
        if ((report.edit_count ?? 0) >= MAX_REPORT_EDITS) {
          return json(429, { error: 'EDITS' });
        }
        patch = {
          motive: action.motive,
          comment: action.comment,
          status: 'pending',
          reviewed_at: null,
          reviewed_by: null,
          archived_at: null,
          edited_at: new Date().toISOString(),
          edit_count: (report.edit_count ?? 0) + 1,
        };
        // Capture : le texte corrigé devient l'élément et l'extrait.
        if (report.kind === 'photo' && action.text) {
          patch.element = action.text;
          patch.excerpt = action.text;
        }
      }
      const saved = await fetch(target, {
        method: 'PATCH',
        headers: { ...service, prefer: 'return=minimal' },
        body: JSON.stringify(patch),
      });
      return saved.ok ? json(200, { status: 'ok' }) : json(503, { error: 'DATABASE' });
    }
  }
  return json(400, { error: 'ACTION' });
}));

// Fonction « admin » (ADR 0033) : toutes les actions de la console
// d'administration, réservées aux comptes au rôle « admin » ou
// « moderateur » et inscrites au journal (`admin_log`). Lectures
// (statistiques, listes) : fonctions SQL `admin_stats`, `admin_reports`,
// `admin_users`, appelées par l'appli.
import { withCors } from '../_shared/cors.js';
import {
  alertFromReport,
  allowedFor,
  json,
  logEntry,
  needsReauth,
  parseAdminAction,
  pointsMessage,
  reviewedMessage,
  sendMessage,
  sendToAll,
} from '../_shared/signalements.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const service = {
  apikey: serviceKey,
  authorization: `Bearer ${serviceKey}`,
  'content-type': 'application/json',
};

type Admin = { id: string; email: string; role: string };

async function caller(request: Request): Promise<Admin | null> {
  const auth = request.headers.get('authorization');
  if (!auth?.startsWith('Bearer ')) return null;
  const response = await fetch(`${url}/auth/v1/user`, {
    headers: { apikey: serviceKey, authorization: auth },
  });
  if (!response.ok) return null;
  const user = await response.json();
  const role = user?.app_metadata?.role;
  return role === 'admin' || role === 'moderateur'
    ? { id: user.id, email: user.email ?? '', role }
    : null;
}

async function rest(path: string, init: RequestInit = {}) {
  return fetch(`${url}/rest/v1/${path}`, {
    ...init,
    headers: { ...service, prefer: 'return=representation', ...(init.headers ?? {}) },
  });
}

async function authAdmin(path: string, init: RequestInit = {}) {
  return fetch(`${url}/auth/v1/admin/${path}`, { ...init, headers: service });
}

async function notify(alert: Record<string, unknown>): Promise<boolean> {
  const secret = Deno.env.get('SAFELINK_FCM_SERVICE_ACCOUNT');
  if (!secret) return false;
  try {
    const sent = await sendToAll(alert, JSON.parse(secret), fetch, Math.floor(Date.now() / 1000));
    if (sent) {
      await rest(`alerts?id=eq.${alert.id}`, {
        method: 'PATCH',
        body: JSON.stringify({ notified_at: new Date().toISOString() }),
      });
    }
    return sent;
  } catch {
    return false;
  }
}

// « Bravo » aux comptes dont le signalement vient d'être validé (étape 2) ;
// [scoutId] : le premier à avoir signalé l'élément.
async function congratulate(userIds: string[], scoutId: string | null) {
  const secret = Deno.env.get('SAFELINK_FCM_SERVICE_ACCOUNT');
  if (!secret || userIds.length === 0) return;
  try {
    const account = JSON.parse(secret);
    const now = Math.floor(Date.now() / 1000);
    for (const id of new Set(userIds)) {
      await sendMessage(pointsMessage(id, { scout: id === scoutId }), account, fetch, now);
    }
  } catch {
    // Les points sont comptés de toute façon ; seule la notification manque.
  }
}

// Captures des signalements « photo » (étape 1b, choix A2 du porteur).
async function reviewed(userIds: string[]) {
  const secret = Deno.env.get('SAFELINK_FCM_SERVICE_ACCOUNT');
  if (!secret || userIds.length === 0) return;
  try {
    const account = JSON.parse(secret);
    const now = Math.floor(Date.now() / 1000);
    for (const id of new Set(userIds)) {
      await sendMessage(reviewedMessage(id), account, fetch, now);
    }
  } catch {
    // Le refus est fait ; la notification n'est qu'un plus.
  }
}

async function copyImage(path: string): Promise<string | null> {
  const r = await fetch(`${url}/storage/v1/object/copy`, {
    method: 'POST',
    headers: service,
    body: JSON.stringify({
      bucketId: 'signalements',
      sourceKey: path,
      destinationBucket: 'alertes',
      destinationKey: path,
    }),
  });
  return r.ok ? path : null;
}

async function deleteImages(bucket: string, paths: string[]) {
  if (paths.length === 0) return;
  await fetch(`${url}/storage/v1/object/${bucket}`, {
    method: 'DELETE',
    headers: service,
    body: JSON.stringify({ prefixes: paths }),
  });
}

// Images des contenus (lot 5b) : l'ancienne image est effacée quand une
// autre la remplace ou qu'elle est retirée.
async function previousImage(table: string, filter: string): Promise<string | null> {
  const r = await rest(`${table}?${filter}&select=image_path`);
  if (!r.ok) return null;
  const [row] = await r.json();
  return row?.image_path ?? null;
}

async function dropReplaced(bucket: string, before: string | null, after: unknown) {
  if (before && before !== after) await deleteImages(bucket, [before]);
}

function inList(ids: string[]) {
  return `in.(${ids.join(',')})`;
}

Deno.serve(withCors(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  const admin = await caller(request);
  if (!admin) return json(403, { error: 'ADMIN' });
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const parsed = parseAdminAction(body);
  if (!parsed.ok) return json(400, { error: parsed.error });
  const action = parsed.value;
  // Comptes et rôles : administrateurs seulement.
  if (!allowedFor(admin.role, action.action)) return json(403, { error: 'ROLE' });
  // Actions sensibles : connexion de moins de 10 minutes.
  const token = (request.headers.get('authorization') ?? '').slice(7);
  if (needsReauth(action.action, token, Math.floor(Date.now() / 1000))) {
    return json(401, { error: 'REAUTH' });
  }
  const now = new Date().toISOString();
  const ids: string[] = action.ids ?? [];
  let result: Record<string, unknown> = { status: 'ok' };
  let detail: Record<string, unknown> = {};

  switch (action.action) {
    case 'refuser': {
      const r = await rest(`reports?id=${inList(ids)}&status=eq.pending`, {
        method: 'PATCH',
        body: JSON.stringify({
          status: 'rejected',
          reviewed_at: now,
          reviewed_by: admin.id,
          reject_reason: action.reason,
          ...(action.note ? { admin_note: action.note } : {}),
        }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      const rows = await r.json();
      // Capture d'un signalement refusé : effacée, rien ne la publiera.
      await deleteImages(
        'signalements',
        rows.map((row: { image_path?: string }) => row.image_path).filter(Boolean),
      );
      // Avec un motif, les personnes qui ont signalé sont prévenues : la
      // réponse est dans « Mes signalements ».
      if (action.reason) {
        await reviewed(
          rows.map((row: { user_id?: string | null }) => row.user_id)
            .filter((id: unknown): id is string => typeof id === 'string'),
        );
      }
      result = { status: 'rejected', count: rows.length };
      detail = { count: rows.length, note: action.note ?? undefined, reason: action.reason ?? undefined };
      break;
    }
    case 'rouvrir': {
      const r = await rest(`reports?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({ status: 'pending', reviewed_at: null, reviewed_by: null, reject_reason: null }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      result = { status: 'pending' };
      break;
    }
    case 'note': {
      const r = await rest(`reports?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({ admin_note: action.note }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'valider': {
      const found = await rest(`reports?id=${inList(ids)}&select=*`);
      const [report] = found.ok ? await found.json() : [];
      if (!report) return json(404, { error: 'REPORT' });
      const alert = alertFromReport(report, { title: action.title, body: action.body });
      if (action.level) alert.level = action.level;
      if (report.kind === 'photo' && action.text) alert.excerpt = action.text;
      // Nombre de personnes qui ont signalé le même élément.
      const same = await rest(
        `reports?kind=eq.${encodeURIComponent(report.kind)}&element=eq.${encodeURIComponent(report.element)}&select=id`,
      );
      alert.reports_count = same.ok ? (await same.json()).length : 1;
      if (report.image_path && action.withImage) {
        alert.image_path = await copyImage(report.image_path);
      }
      const created = await rest('alerts', {
        method: 'POST',
        body: JSON.stringify({ ...alert, published_by: admin.id }),
      });
      if (!created.ok) {
        if (alert.image_path) await deleteImages('alertes', [alert.image_path]);
        return json(400, { error: 'ALERT' });
      }
      const [saved] = await created.json();
      // Les autres signalements du même élément sont validés avec lui.
      const others = await rest(
        `reports?kind=eq.${encodeURIComponent(report.kind)}&element=eq.${encodeURIComponent(report.element)}&status=eq.pending`,
        {
          method: 'PATCH',
          body: JSON.stringify({ status: 'validated', reviewed_at: now, reviewed_by: admin.id }),
        },
      );
      await rest(`reports?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({ status: 'validated', reviewed_at: now, reviewed_by: admin.id }),
      });
      // Points : un « Bravo » à chaque compte qui a signalé l'élément.
      const first = await rest(
        `reports?kind=eq.${encodeURIComponent(report.kind)}&element=eq.${encodeURIComponent(report.element)}&select=user_id&order=created_at.asc&limit=1`,
      );
      const [scout] = first.ok ? await first.json() : [];
      const validatedRows: { user_id?: string | null }[] = others.ok ? await others.json() : [];
      await congratulate(
        [report.user_id, ...validatedRows.map((r) => r.user_id)].filter(
          (id): id is string => typeof id === 'string',
        ),
        scout?.user_id ?? null,
      );
      const notified = action.notify ? await notify(saved) : false;
      result = { status: 'validated', alert: saved.id, notified };
      detail = { alert: saved.id, notified, image: alert.image_path ? true : undefined };
      break;
    }
    case 'creer': {
      const created = await rest('alerts', {
        method: 'POST',
        body: JSON.stringify({
          kind: action.kind,
          element: action.element,
          title: action.title,
          body: action.body,
          level: action.level,
          manual: true,
          published_by: admin.id,
          image_path: action.image_path ?? null,
          image_alt: action.image_alt ?? null,
        }),
      });
      if (!created.ok) return json(400, { error: 'ALERT' });
      const [saved] = await created.json();
      const notified = action.notify ? await notify(saved) : false;
      result = { status: 'created', alert: saved.id, notified };
      detail = { id: saved.id, title: action.title, notified };
      break;
    }
    case 'modifier': {
      const patch: Record<string, unknown> = { updated_at: now, updated_by: admin.id };
      if (action.title) patch.title = action.title;
      if (action.body) patch.body = action.body;
      if (action.level) patch.level = action.level;
      const imageChanged = Object.hasOwn(action, 'image_path');
      if (imageChanged) {
        patch.image_path = action.image_path;
        patch.image_alt = action.image_alt;
      }
      const before = imageChanged ? await previousImage('alerts', `id=eq.${ids[0]}`) : null;
      const r = await rest(`alerts?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify(patch),
      });
      if (!r.ok) return json(400, { error: 'ALERT' });
      if (imageChanged) await dropReplaced('alertes', before, action.image_path);
      detail = { title: action.title ?? undefined };
      break;
    }
    case 'retirer':
    case 'republier': {
      const r = await rest(`alerts?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({
          retracted_at: action.action === 'retirer' ? now : null,
          updated_at: now,
          updated_by: admin.id,
        }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'notifier': {
      const found = await rest(`alerts?id=${inList(ids)}&retracted_at=is.null&select=*`);
      const [alert] = found.ok ? await found.json() : [];
      if (!alert) return json(404, { error: 'ALERT' });
      const notified = await notify(alert);
      result = { status: notified ? 'notified' : 'not_notified', notified };
      detail = { notified };
      break;
    }
    case 'role': {
      if (ids[0] === admin.id && action.role !== 'admin') return json(400, { error: 'SELF' });
      const current = await authAdmin(`users/${ids[0]}`);
      if (!current.ok) return json(404, { error: 'USER' });
      const user = await current.json();
      const meta = { ...(user.app_metadata ?? {}) };
      if (action.role === 'aucun') delete meta.role;
      else meta.role = action.role;
      const r = await authAdmin(`users/${ids[0]}`, {
        method: 'PUT',
        body: JSON.stringify({ app_metadata: meta }),
      });
      if (!r.ok) return json(503, { error: 'AUTH' });
      detail = { admin: action.admin, role: action.role, email: user.email };
      break;
    }
    case 'epingler':
    case 'expiration': {
      const patch: Record<string, unknown> = { updated_at: now, updated_by: admin.id };
      if (action.action === 'epingler') patch.pinned = action.pinned;
      else patch.expires_at = action.expiresAt;
      const r = await rest(`alerts?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify(patch),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      detail = action.action === 'epingler' ? { pinned: action.pinned } : { expires_at: action.expiresAt };
      break;
    }
    case 'image_envoyer': {
      const path = `${crypto.randomUUID()}.${action.image.ext}`;
      const stored = await fetch(`${url}/storage/v1/object/${action.bucket}/${path}`, {
        method: 'POST',
        headers: {
          apikey: serviceKey,
          authorization: `Bearer ${serviceKey}`,
          'content-type': action.image.type,
        },
        body: action.image.bytes,
      });
      if (!stored.ok) return json(503, { error: 'STORAGE' });
      result = { status: 'stored', image_path: path };
      detail = { image: path, bucket: action.bucket };
      break;
    }
    case 'arnaque_enregistrer': {
      const before = await previousImage('scam_alerts', `id=eq.${encodeURIComponent(action.scam.id)}`);
      const r = await rest('scam_alerts', {
        method: 'POST',
        headers: { prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({ ...action.scam, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(400, { error: 'SCAM' });
      await dropReplaced('contenus', before, action.scam.image_path);
      result = { status: 'saved', id: action.scam.id };
      detail = { id: action.scam.id, title: action.scam.title };
      break;
    }
    case 'marque_enregistrer':
    case 'conseil_enregistrer':
    case 'quiz_enregistrer': {
      // Étape 4c : enregistré ou remplacé (même identifiant).
      const before = await previousImage(action.table, `id=eq.${encodeURIComponent(action.row.id)}`);
      const r = await rest(action.table, {
        method: 'POST',
        headers: { prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({ ...action.row, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(400, { error: 'CONTENT' });
      await dropReplaced('contenus', before, action.row.image_path);
      result = { status: 'saved', id: action.row.id };
      detail = { id: action.row.id, title: action.row.title ?? action.row.name ?? action.row.text };
      break;
    }
    case 'marque_retirer':
    case 'conseil_retirer':
    case 'quiz_retirer':
    case 'arnaque_retirer': {
      const r = await rest(`${action.table}?id=eq.${encodeURIComponent(ids[0])}`, {
        method: 'PATCH',
        body: JSON.stringify({ published: false, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'annonce_enregistrer': {
      const { id, ...fields } = action.announcement;
      const before = id ? await previousImage('announcements', `id=eq.${id}`) : null;
      const r = id
        ? await rest(`announcements?id=eq.${id}`, {
          method: 'PATCH',
          body: JSON.stringify({ published: true, ...fields, updated_at: now, updated_by: admin.id }),
        })
        : await rest('announcements', {
          method: 'POST',
          body: JSON.stringify({ ...fields, updated_by: admin.id }),
        });
      if (!r.ok) return json(400, { error: 'ANNOUNCEMENT' });
      await dropReplaced('contenus', before, fields.image_path);
      const [saved] = await r.json();
      result = { status: 'saved', id: saved?.id ?? id };
      detail = { id: saved?.id ?? id, title: fields.title };
      break;
    }
    case 'annonce_retirer': {
      const r = await rest(`announcements?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({ published: false, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'reglage': {
      const r = await rest('app_settings', {
        method: 'POST',
        headers: { prefer: 'resolution=merge-duplicates,return=minimal' },
        body: JSON.stringify({ key: action.key, value: action.setting, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      detail = { key: action.key, value: action.setting };
      break;
    }
    case 'courriels_regler': {
      const r = await rest('team_mail_settings?id=eq.1', {
        method: 'PATCH',
        body: JSON.stringify({ ...action.mail, updated_at: now, updated_by: admin.id }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      detail = action.mail;
      break;
    }
    case 'courriels_essai': {
      // E-mail d'essai à l'administrateur qui le demande.
      const r = await rest('rpc/courriel_ajouter', {
        method: 'POST',
        body: JSON.stringify({ p_kind: 'essai', p_payload: { email: admin.email }, p_actor: admin.id }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'retour_traiter':
    case 'retour_rouvrir': {
      const handled = action.action === 'retour_traiter';
      const r = await rest(`feedback?id=${inList(ids)}`, {
        method: 'PATCH',
        body: JSON.stringify({
          status: handled ? 'traite' : 'nouveau',
          handled_at: handled ? now : null,
          handled_by: handled ? admin.id : null,
          ...(handled && action.note ? { admin_note: action.note } : {}),
        }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      result = { status: handled ? 'traite' : 'nouveau' };
      break;
    }
    case 'photo_retirer': {
      // Photo de profil jugée inadaptée : effacée du dossier et du profil.
      const found = await rest(`profiles?user_id=eq.${ids[0]}&select=avatar_path`);
      const [profile] = found.ok ? await found.json() : [];
      if (!profile?.avatar_path) return json(404, { error: 'PHOTO' });
      await deleteImages('avatars', [profile.avatar_path]);
      const r = await rest(`profiles?user_id=eq.${ids[0]}`, {
        method: 'PATCH',
        body: JSON.stringify({ avatar_path: null, updated_at: now }),
      });
      if (!r.ok) return json(503, { error: 'DATABASE' });
      break;
    }
    case 'bloquer':
    case 'debloquer': {
      if (ids[0] === admin.id) return json(400, { error: 'SELF' });
      const r = await authAdmin(`users/${ids[0]}`, {
        method: 'PUT',
        body: JSON.stringify({ ban_duration: action.action === 'bloquer' ? '876000h' : 'none' }),
      });
      if (!r.ok) return json(503, { error: 'AUTH' });
      break;
    }
    case 'supprimer_compte': {
      if (ids[0] === admin.id) return json(400, { error: 'SELF' });
      const r = await authAdmin(`users/${ids[0]}`, { method: 'DELETE' });
      if (!r.ok) return json(503, { error: 'AUTH' });
      break;
    }
  }

  await rest('admin_log', {
    method: 'POST',
    headers: { prefer: 'return=minimal' },
    body: JSON.stringify(logEntry(admin, action, detail)),
  });
  return json(200, result);
}));

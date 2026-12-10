// Fonction « courriels » (09/12/2026) : appelée par la base (pg_net) à
// chaque évènement rangé dans `mail_outbox` ; envoie ce qui attend par
// l'API de Brevo. Accès : seulement avec le jeton gardé dans le coffre de la
// base (en-tête `x-safelink-jeton`). Secrets : `BREVO_API_KEY` (clé d'API
// Brevo, déposée par le porteur) et, au besoin, `SAFELINK_MAIL_FROM`
// (autre expéditeur validé dans Brevo ; par défaut DEFAULT_SENDER).
import { json, sendMessage } from '../_shared/signalements.js';
import {
  brevoBody,
  MAX_MAIL_AGE_MS,
  parseSender,
  renderMail,
  teamPushMessage,
} from '../_shared/courriels.js';

const url = Deno.env.get('SUPABASE_URL')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const brevoKey = Deno.env.get('BREVO_API_KEY') ?? '';
const sender = parseSender(Deno.env.get('SAFELINK_MAIL_FROM'));
const service = {
  apikey: serviceKey,
  authorization: `Bearer ${serviceKey}`,
  'content-type': 'application/json',
};

async function rpc(name: string, body: unknown) {
  return fetch(`${url}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: service,
    body: JSON.stringify(body),
  });
}

async function mark(id: number, fields: Record<string, unknown>) {
  await fetch(`${url}/rest/v1/mail_outbox?id=eq.${id}`, {
    method: 'PATCH',
    headers: { ...service, prefer: 'return=minimal' },
    body: JSON.stringify(fields),
  });
}

async function pushTeam(row: { kind: string; payload: Record<string, unknown>; actor: string | null }) {
  const secret = Deno.env.get('SAFELINK_FCM_SERVICE_ACCOUNT');
  if (!secret) return;
  try {
    const list = await rpc('equipe_push_destinataires', { p_kind: row.kind, p_exclure: row.actor });
    if (!list.ok) return;
    const ids = ((await list.json()) as { user_id: string }[]).map((r) => r.user_id);
    const account = JSON.parse(secret);
    const now = Math.floor(Date.now() / 1000);
    for (const id of ids) {
      const message = teamPushMessage(id, row.kind, row.payload);
      if (message) await sendMessage(message, account, fetch, now);
    }
  } catch {
    // L'e-mail part quand même.
  }
}

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  const jeton = request.headers.get('x-safelink-jeton') ?? '';
  if (jeton.length < 32) return json(401, { error: 'AUTH' });
  const check = await rpc('courriels_jeton_ok', { p_jeton: jeton });
  if (!check.ok || (await check.json()) !== true) return json(401, { error: 'AUTH' });

  const pending = await rpc('courriels_prendre', {});
  if (!pending.ok) return json(503, { error: 'DATABASE' });
  const rows = (await pending.json()) as {
    id: number;
    created_at: string;
    kind: string;
    payload: Record<string, unknown>;
    actor: string | null;
    attempts: number;
  }[];

  let sent = 0;
  for (const row of rows) {
    if (Date.now() - Date.parse(row.created_at) > MAX_MAIL_AGE_MS) {
      await mark(row.id, { attempts: 3, error: 'EXPIRED' });
      continue;
    }
    // Notifications sur le téléphone de l'équipe : une seule fois, au
    // premier passage, quel que soit le sort de l'e-mail.
    if (row.attempts <= 1 && row.kind !== 'essai') await pushTeam(row);
    if (!brevoKey) {
      await mark(row.id, { claimed_at: null, error: 'NO_KEY' });
      continue;
    }
    const mail = renderMail(row.kind, row.payload, row.created_at);
    if (!mail) {
      await mark(row.id, { attempts: 3, error: 'KIND' });
      continue;
    }
    const essai = row.kind === 'essai';
    const list = await rpc('courriels_destinataires', {
      p_exclure: essai ? null : row.actor,
      p_seul: essai ? row.actor : null,
      p_kind: row.kind,
    });
    const to = list.ok ? ((await list.json()) as { email: string }[]).map((r) => r.email) : [];
    if (to.length === 0) {
      await mark(row.id, { sent_at: new Date().toISOString(), error: 'NO_RECIPIENT' });
      continue;
    }
    const response = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: { 'api-key': brevoKey, 'content-type': 'application/json', accept: 'application/json' },
      body: JSON.stringify(brevoBody(mail, to, sender)),
    });
    if (response.ok) {
      sent++;
      await mark(row.id, { sent_at: new Date().toISOString(), error: null });
    } else {
      // Code seulement : jamais la clé ni les adresses dans la base.
      await mark(row.id, { claimed_at: null, error: `BREVO_${response.status}` });
    }
  }
  return json(200, { sent });
});

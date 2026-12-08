// Fonction « publier » (ADR 0031), réservée à l'administrateur : valide un
// signalement (alerte publiée, et envoyée à tous si demandé), le refuse,
// ou retire une alerte. Le compte de service Firebase est dans le secret
// SAFELINK_FCM_SERVICE_ACCOUNT, déposé par le porteur dans Supabase.
import {
  alertFromReport,
  json,
  sendToAll,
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
  return user?.app_metadata?.role === 'admin' ? user.id : null;
}

async function rest(path: string, init: RequestInit = {}) {
  return fetch(`${url}/rest/v1/${path}`, {
    ...init,
    headers: { ...service, prefer: 'return=representation', ...(init.headers ?? {}) },
  });
}

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json(405, { error: 'METHOD' });
  const adminId = await caller(request);
  if (!adminId) return json(403, { error: 'ADMIN' });
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'JSON' });
  }
  const now = new Date().toISOString();
  const id = String(body.id ?? '');
  if (!/^[0-9a-f-]{36}$/.test(id)) return json(400, { error: 'ID' });

  switch (body.action) {
    case 'refuser': {
      const r = await rest(`reports?id=eq.${id}&status=eq.pending`, {
        method: 'PATCH',
        body: JSON.stringify({ status: 'rejected', reviewed_at: now, reviewed_by: adminId }),
      });
      return r.ok ? json(200, { status: 'rejected' }) : json(503, { error: 'DATABASE' });
    }
    case 'retirer': {
      const r = await rest(`alerts?id=eq.${id}`, {
        method: 'PATCH',
        body: JSON.stringify({ retracted_at: now }),
      });
      return r.ok ? json(200, { status: 'retracted' }) : json(503, { error: 'DATABASE' });
    }
    case 'valider': {
      const found = await rest(`reports?id=eq.${id}&select=*`);
      const [report] = found.ok ? await found.json() : [];
      if (!report) return json(404, { error: 'REPORT' });
      const alert = alertFromReport(report, {
        title: body.title as string | undefined,
        body: body.body as string | undefined,
      });
      const created = await rest('alerts', {
        method: 'POST',
        body: JSON.stringify({ ...alert, published_by: adminId }),
      });
      if (!created.ok) return json(400, { error: 'ALERT' });
      const [saved] = await created.json();
      await rest(`reports?id=eq.${id}`, {
        method: 'PATCH',
        body: JSON.stringify({ status: 'validated', reviewed_at: now, reviewed_by: adminId }),
      });
      let notified = false;
      const secret = Deno.env.get('SAFELINK_FCM_SERVICE_ACCOUNT');
      if (body.notifier === true && secret) {
        try {
          notified = await sendToAll(saved, JSON.parse(secret), fetch, Math.floor(Date.now() / 1000));
        } catch {
          notified = false;
        }
        if (notified) {
          await rest(`alerts?id=eq.${saved.id}`, {
            method: 'PATCH',
            body: JSON.stringify({ notified_at: now }),
          });
        }
      }
      return json(201, { status: 'validated', alert: saved.id, notified });
    }
    default:
      return json(400, { error: 'ACTION' });
  }
});

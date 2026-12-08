// Logique des signalements de SafeLink (ADR 0031), sans dépendance : elle
// tourne dans les fonctions Supabase (Deno) et dans les tests (Node).

/** Ce qui peut être signalé. */
export const KINDS = ['link', 'phone', 'message', 'document', 'app'];

/** Motifs proposés dans l'appli. */
export const MOTIVES = [
  'mobile_money',
  'gain',
  'fake_site',
  'fake_app',
  'impersonation',
  'other',
];

/** Niveaux de l'avis de SafeLink acceptés pour un signalement. */
export const LEVELS = ['danger', 'attention', 'incertain'];

/** Signalements par installation sur 24 heures, au plus. */
export const DAILY_LIMIT = 10;

/** Titre d'une alerte, par motif, si l'administrateur n'en écrit pas. */
export const DEFAULT_TITLES = {
  mobile_money: 'Arnaque à l’argent mobile signalée',
  gain: 'Faux gain signalé',
  fake_site: 'Faux site signalé',
  fake_app: 'Fausse appli signalée',
  impersonation: 'Usurpation signalée',
  other: 'Arnaque signalée',
};

const CODE = /^[A-Z][A-Z0-9_]{1,59}$/;

/** Masque les numéros de téléphone et les codes d'un texte libre (8
 * chiffres ou plus, espaces compris), en gardant les deux derniers. */
export function maskDigits(text) {
  return text.replace(/(?:\+?\d[\s.-]?){8,}/g, (run) => {
    const digits = run.replace(/\D/g, '');
    return `•• •• •• ${digits.slice(-2)}`;
  });
}

/** Masque les adresses e-mail d'un texte libre. */
export function maskEmails(text) {
  return text.replace(/[\w.+-]+@[\w-]+\.[\w.-]+/g, '•••@•••');
}

function cleanText(value, max) {
  if (value == null) return null;
  if (typeof value !== 'string') return undefined;
  const text = value.replace(/\s+/g, ' ').trim();
  if (text.length === 0) return null;
  return text.length > max ? undefined : text;
}

/**
 * Vérifie et normalise un signalement envoyé par l'appli. Rend
 * `{ ok: true, value }` ou `{ ok: false, error }` (code court).
 */
export function validateReport(body) {
  if (body == null || typeof body !== 'object' || Array.isArray(body)) {
    return { ok: false, error: 'BODY' };
  }
  const { kind, element, excerpt, level, signals, motive, comment } = body;
  if (!KINDS.includes(kind)) return { ok: false, error: 'KIND' };
  if (!MOTIVES.includes(motive)) return { ok: false, error: 'MOTIVE' };
  if (!LEVELS.includes(level)) return { ok: false, error: 'LEVEL' };
  let item = cleanText(element, 500);
  if (!item) return { ok: false, error: 'ELEMENT' };
  if (kind === 'link') {
    item = normalizeLink(item);
    if (!item) return { ok: false, error: 'ELEMENT' };
  } else if (kind === 'phone') {
    const digits = item.replace(/[^\d+]/g, '');
    if (!/^\+?\d{8,15}$/.test(digits)) return { ok: false, error: 'ELEMENT' };
    item = digits;
  } else {
    item = maskEmails(maskDigits(item));
  }
  const quote = cleanText(excerpt, 600);
  if (quote === undefined) return { ok: false, error: 'EXCERPT' };
  const note = cleanText(comment, 500);
  if (note === undefined) return { ok: false, error: 'COMMENT' };
  const codes = signals ?? [];
  if (!Array.isArray(codes) || codes.length > 30 || !codes.every((c) => typeof c === 'string' && CODE.test(c))) {
    return { ok: false, error: 'SIGNALS' };
  }
  const installation = body.installation;
  if (typeof installation !== 'string' || !/^[0-9a-f]{32,64}$/.test(installation)) {
    return { ok: false, error: 'INSTALLATION' };
  }
  const version = cleanText(body.app_version, 40);
  return {
    ok: true,
    value: {
      kind,
      element: item,
      excerpt: quote == null ? null : maskEmails(maskDigits(quote)),
      level,
      signals: [...new Set(codes)],
      motive,
      comment: note == null ? null : maskEmails(maskDigits(note)),
      app_version: version ?? null,
      installation,
    },
  };
}

/**
 * Lien signalé, réduit à son adresse sans paramètres (ni jetons ni
 * identifiants) : « https://faux-site.top/chemin ». `null` s'il est
 * invalide.
 */
export function normalizeLink(text) {
  let candidate = text.trim();
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(candidate)) candidate = `https://${candidate}`;
  let url;
  try {
    url = new URL(candidate);
  } catch {
    return null;
  }
  if (!['http:', 'https:'].includes(url.protocol)) return null;
  if (!url.hostname.includes('.') || url.username || url.password) return null;
  const path = url.pathname === '/' ? '' : url.pathname;
  return `${url.protocol}//${url.hostname.toLowerCase()}${url.port ? `:${url.port}` : ''}${path}`.slice(0, 500);
}

/** Empreinte salée d'une installation (SHA-256 en hexadécimal). */
export async function clientHash(installation, salt) {
  const data = new TextEncoder().encode(`${salt}:${installation}`);
  const digest = await crypto.subtle.digest('SHA-256', data);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Alerte à publier à partir d'un signalement et des textes de
 * l'administrateur (titre et texte facultatifs). */
export function alertFromReport(report, { title, body } = {}) {
  const head = cleanText(title, 80) || DEFAULT_TITLES[report.motive] || DEFAULT_TITLES.other;
  const text = cleanText(body, 400) || defaultBody(report);
  return {
    report_id: report.id,
    kind: report.kind,
    element: report.element,
    title: head,
    body: text,
    level: report.level === 'danger' ? 'danger' : 'attention',
  };
}

function defaultBody(report) {
  const what = {
    link: `Le lien ${displayLink(report.element)}`,
    phone: `Le numéro ${report.element}`,
    message: 'Ce message',
    document: 'Ce document',
    app: 'Cette appli',
  }[report.kind];
  return `${what} a été signalé comme suspect par des utilisateurs de SafeLink. Ne cliquez pas, ne payez rien, ne donnez aucun code.`;
}

/** Lien affiché sans « https:// » et sans être cliquable (« faux-site[.]top »). */
export function displayLink(link) {
  return link.replace(/^https?:\/\//, '').replace(/\./g, '[.]');
}

/** Message FCM (API HTTP v1) d'une alerte, envoyé au sujet [topic]. */
export function fcmMessage(alert, topic = 'alertes') {
  return {
    message: {
      topic,
      notification: { title: alert.title, body: alert.body },
      data: { type: 'alerte', id: String(alert.id ?? '') },
      android: {
        priority: 'high',
        notification: {
          channel_id: 'safelink_alertes',
          tag: 'safelink_alerte',
          icon: 'ic_tile',
        },
      },
    },
  };
}

function base64url(bytes) {
  const binary = typeof bytes === 'string' ? bytes : String.fromCharCode(...new Uint8Array(bytes));
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/** Jeton signé (RS256) d'un compte de service Google, pour obtenir un
 * accès à FCM. */
export async function serviceAccountAssertion(account, nowSeconds) {
  const header = { alg: 'RS256', typ: 'JWT' };
  const claims = {
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  };
  const unsigned = `${base64url(JSON.stringify(header))}.${base64url(JSON.stringify(claims))}`;
  const pem = account.private_key
    .replace(/-----[^-]+-----/g, '')
    .replace(/\s+/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    'pkcs8',
    der,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  );
  return `${unsigned}.${base64url(signature)}`;
}

/** Envoie l'alerte à tous les téléphones abonnés au sujet [topic].
 * [fetchFn] est `fetch` (remplacé dans les tests). Rend `true` si FCM a
 * accepté l'envoi. */
export async function sendToAll(alert, account, fetchFn, nowSeconds, topic = 'alertes') {
  const assertion = await serviceAccountAssertion(account, nowSeconds);
  const tokenResponse = await fetchFn('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${assertion}`,
  });
  if (!tokenResponse.ok) return false;
  const { access_token: token } = await tokenResponse.json();
  const response = await fetchFn(
    `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
    {
      method: 'POST',
      headers: {
        authorization: `Bearer ${token}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify(fcmMessage(alert, topic)),
    },
  );
  return response.ok;
}

/** En-têtes des réponses (appli seulement : pas de navigateur). */
export const JSON_HEADERS = { 'content-type': 'application/json; charset=utf-8' };

/** Réponse JSON. */
export function json(status, body) {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

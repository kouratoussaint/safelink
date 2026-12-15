// Logique des signalements de SafeLink (ADR 0031), sans dépendance : elle
// tourne dans les fonctions Supabase (Deno) et dans les tests (Node).
import { parseMailSettings } from './courriels.js';

/** Ce qui peut être signalé. */
export const KINDS = ['link', 'phone', 'message', 'document', 'app', 'photo'];

/** Taille maximale d'une capture envoyée avec un signalement « photo »
 * (chiffres déjà floutés sur le téléphone). */
export const MAX_IMAGE_BYTES = 2_500_000;

/** Lit une capture envoyée en base64 : PNG ou JPEG seulement, taille
 * bornée. Rend `{ ok: true, bytes, type, ext }` ou `{ ok: false }`. */
export function decodeImage(base64) {
  if (typeof base64 !== 'string' || base64.length > Math.ceil(MAX_IMAGE_BYTES / 3) * 4 + 4) {
    return { ok: false };
  }
  let bytes;
  try {
    bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
  } catch {
    return { ok: false };
  }
  if (bytes.length < 64 || bytes.length > MAX_IMAGE_BYTES) return { ok: false };
  const png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (png.every((b, i) => bytes[i] === b)) {
    return { ok: true, bytes, type: 'image/png', ext: 'png' };
  }
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { ok: true, bytes, type: 'image/jpeg', ext: 'jpg' };
  }
  return { ok: false };
}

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
    // Garde l'espace (ou le point) qui suivait le numéro.
    const after = /[\s.-]$/.test(run) ? run.slice(-1) : '';
    return `•• •• •• ${digits.slice(-2)}${after}`;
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
 * Texte d'une alerte « photo » corrigé par la personne qui signale ou par
 * l'équipe (14/12/2026) : 500 caractères au plus, numéros et e-mails
 * masqués. `null` si vide, `undefined` si refusé.
 */
export function photoText(value) {
  const text = cleanText(value, 500);
  if (text == null) return text;
  return maskEmails(maskDigits(text));
}

const ANALYSIS_LEVELS = ['danger', 'attention', 'uncertain', 'nothing'];
const SEVERITIES = ['high', 'medium', 'low', 'info'];
/** Taille maximale de l'analyse jointe, une fois relue (caractères JSON). */
export const MAX_ANALYSIS_CHARS = 16000;

/**
 * Analyse vue par la personne, jointe au signalement (15/12/2026) : le
 * résultat, les raisons montrées, les phrases suspectes, les liens et l'avis
 * de l'IA. Chaque texte est raccourci et masqué (numéros, e-mails) ; les
 * entrées invalides sont ignorées. `null` si absente, `undefined` si refusée.
 */
export function parseAnalysis(value) {
  if (value == null) return null;
  if (typeof value !== 'object' || Array.isArray(value)) return undefined;
  if (JSON.stringify(value).length > MAX_ANALYSIS_CHARS * 2) return undefined;
  const text = (v, max) => {
    if (typeof v !== 'string') return null;
    const t = v.replace(/\s+/g, ' ').trim().slice(0, max);
    return t ? maskEmails(maskDigits(t)) : null;
  };
  const level = (v) => (ANALYSIS_LEVELS.includes(v) ? v : null);
  const severity = (v) => (SEVERITIES.includes(v) ? v : null);
  const list = (v, max, each) =>
    Array.isArray(v) ? v.slice(0, max).map(each).filter((x) => x != null) : [];
  const date = (v) => (typeof v === 'string' && !Number.isNaN(Date.parse(v)) ? new Date(v).toISOString() : null);
  const out = {
    v: 1,
    at: date(value.at),
    version: text(value.version, 60),
    level: level(value.level),
    summary: text(value.summary, 300),
    reasons: list(value.reasons, 12, (r) => {
      const title = text(r?.title, 160);
      return title ? { title, detail: text(r.detail, 400), severity: severity(r.severity) } : null;
    }),
    phrases: list(value.phrases, 6, (p) => {
      const quote = text(p?.text, 600);
      return quote ? { text: quote, meaning: text(p.meaning, 160), severity: severity(p.severity) } : null;
    }),
    links: list(value.links, 5, (l) => {
      const link = text(l?.url, 500);
      return link ? { url: link, level: level(l.level), summary: text(l.summary, 300) } : null;
    }),
    ai: null,
  };
  const ai = value.ai;
  if (ai && typeof ai === 'object' && !Array.isArray(ai)) {
    const strings = (v) => list(v, 3, (x) => text(x, 300));
    const advice = {
      level: level(ai.level),
      summary: text(ai.summary, 400),
      points: strings(ai.points),
      advice: strings(ai.advice),
      at: date(ai.at),
    };
    if (advice.summary || advice.points.length || advice.advice.length) out.ai = advice;
  }
  if (JSON.stringify(out).length > MAX_ANALYSIS_CHARS) return undefined;
  return out;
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
  // Une capture accompagne seulement un signalement « photo », et lui est
  // obligatoire.
  let image = null;
  if (kind === 'photo') {
    image = decodeImage(body.image);
    if (!image.ok) return { ok: false, error: 'IMAGE' };
  } else if (body.image != null) {
    return { ok: false, error: 'IMAGE' };
  }
  const version = cleanText(body.app_version, 40);
  const analysis = parseAnalysis(body.analyse);
  if (analysis === undefined) return { ok: false, error: 'ANALYSIS' };
  return {
    ok: true,
    image,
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
      analysis,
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

/** Retours « Ce résultat est faux ? » (étape 4b), par installation et par
 * jour, au plus. */
export const FEEDBACK_DAILY_LIMIT = 10;

const SITE = /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9_]([a-z0-9_-]*[a-z0-9_])?)+$/i;

/**
 * Vérifie un retour « Ce résultat est faux ? ». Comme l'ancien e-mail, il
 * ne porte que le type, le verdict, les noms de sites, les codes des
 * indices et les versions — jamais un lien entier, un message ou un
 * numéro ; le commentaire facultatif est masqué.
 */
export function validateFeedback(body) {
  if (body == null || typeof body !== 'object' || Array.isArray(body)) {
    return { ok: false, error: 'BODY' };
  }
  const { kind, level, direction } = body;
  if (!['lien', 'message', 'apk'].includes(kind)) return { ok: false, error: 'KIND' };
  if (typeof level !== 'string' || !/^[a-zA-Z]{2,20}$/.test(level)) return { ok: false, error: 'LEVEL' };
  if (!['faux_positif', 'faux_negatif', 'autre'].includes(direction)) {
    return { ok: false, error: 'DIRECTION' };
  }
  const list = (value, max, test) =>
    value == null ? [] : Array.isArray(value) && value.length <= max && value.every((v) => typeof v === 'string' && test(v))
      ? [...new Set(value)]
      : null;
  const sites = list(body.sites, 10, (v) => v.length <= 100 && SITE.test(v));
  if (!sites) return { ok: false, error: 'SITES' };
  const codes = list(body.codes, 40, (v) => CODE.test(v));
  if (!codes) return { ok: false, error: 'SIGNALS' };
  // Versions des règles : « url-1.2.0+psl.2026-11-27+unicode.18.0.0+marques.48 »
  // dépasse 40 caractères depuis l'ajout des marques (11/12/2026).
  const rules = list(body.rules, 5, (v) => v.length <= 120 && /^[\w.+-]+$/.test(v));
  if (!rules) return { ok: false, error: 'RULES' };
  const comment = cleanText(body.comment, 500);
  if (comment === undefined) return { ok: false, error: 'COMMENT' };
  const installation = body.installation;
  if (typeof installation !== 'string' || !/^[0-9a-f]{32,64}$/.test(installation)) {
    return { ok: false, error: 'INSTALLATION' };
  }
  return {
    ok: true,
    value: {
      kind,
      level,
      direction,
      sites: [...new Set(sites.map((v) => v.toLowerCase()))],
      codes,
      rules,
      comment: comment == null ? null : maskEmails(maskDigits(comment)),
      app_version: cleanText(body.app_version, 40) ?? null,
      installation,
    },
  };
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
    excerpt: report.excerpt ?? null,
    signals: Array.isArray(report.signals) ? report.signals.slice(0, 30) : [],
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
    photo: 'Cette capture',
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
          // Alertes « Danger » : canal des alertes urgentes (son du jeu B).
          // Une ancienne version sans ce canal les montre dans le canal par
          // défaut (« Alertes de la communauté »).
          channel_id: alert.level === 'danger' ? 'safelink_urgentes' : 'safelink_alertes',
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
  return sendMessage(fcmMessage(alert, topic), account, fetchFn, nowSeconds);
}

/** Sujet FCM propre à un compte (« Bravo » quand un signalement est
 * validé). */
export function accountTopic(userId) {
  return `compte-${userId}`;
}

/** Points gagnés par un signalement validé (choix C du porteur). */
export const POINTS = { validated: 10, scout: 5, confirmation: 2 };

/** Actions sensibles : elles demandent une connexion récente (mot de
 * passe ou Google redemandé dans la console, 10/12/2026). */
export const SENSITIVE_ACTIONS = ['role', 'supprimer_compte', 'reglage', 'bloquer'];

/** Délai pendant lequel une connexion reste « récente » (10 minutes). */
export const REAUTH_SECONDS = 600;

/** Heure (secondes) de la dernière connexion d'après le jeton [token]
 * (champ `amr` de Supabase) ; `null` si elle est inconnue. Le jeton a déjà
 * été vérifié par le serveur d'authentification. */
export function lastSignIn(token) {
  try {
    const part = token.split('.')[1];
    const json = JSON.parse(atob(part.replace(/-/g, '+').replace(/_/g, '/')));
    const times = (Array.isArray(json.amr) ? json.amr : [])
      .map((m) => Number(m?.timestamp))
      .filter((t) => Number.isFinite(t));
    return times.length ? Math.max(...times) : null;
  } catch {
    return null;
  }
}

/** Vrai si [action] demande une nouvelle connexion avec le jeton
 * [token] à l'heure [nowSeconds]. */
export function needsReauth(action, token, nowSeconds) {
  if (!SENSITIVE_ACTIONS.includes(action)) return false;
  const at = lastSignIn(token);
  return at === null || nowSeconds - at > REAUTH_SECONDS;
}

/** Motifs d'un refus ; la personne qui a signalé voit une phrase
 * bienveillante pour chacun (« Mes signalements »). */
export const REJECT_REASONS = ['not_scam', 'duplicate', 'not_enough', 'personal_info', 'other'];

/** Message au compte [userId] : son signalement a été examiné sans alerte
 * publiée ; la réponse de l'équipe est dans « Mes signalements ». */
export function reviewedMessage(userId) {
  return {
    message: {
      topic: accountTopic(userId),
      notification: {
        title: 'Votre signalement a été examiné',
        body: 'Merci ! Ouvrez « Mes signalements » pour voir la réponse de l’équipe.',
      },
      data: { type: 'examen' },
      android: {
        priority: 'high',
        notification: {
          channel_id: 'safelink_alertes',
          tag: 'safelink_examen',
          icon: 'ic_tile',
        },
      },
    },
  };
}

/** Message « Bravo » au compte [userId] : son signalement est validé,
 * [scout] s'il était le premier à le signaler. */
export function pointsMessage(userId, { scout = false } = {}) {
  const points = POINTS.validated + (scout ? POINTS.scout : 0);
  return {
    message: {
      topic: accountTopic(userId),
      notification: {
        title: 'Bravo ! Votre signalement est confirmé',
        body: scout
          ? `+${points} points : vous avez été le premier à le signaler. Merci de protéger les autres.`
          : `+${points} points. Merci de protéger les autres.`,
      },
      data: { type: 'points' },
      android: {
        priority: 'high',
        notification: {
          channel_id: 'safelink_alertes',
          tag: 'safelink_points',
          icon: 'ic_tile',
        },
      },
    },
  };
}

/** Envoie [message] (API HTTP v1). Rend `true` si FCM l'a accepté. */
export async function sendMessage(message, account, fetchFn, nowSeconds) {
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
      body: JSON.stringify(message),
    },
  );
  return response.ok;
}

/** Action d'une personne sur son propre compte (fonction `compte`). */
export function parseAccountAction(body) {
  if (body == null || typeof body !== 'object' || Array.isArray(body)) {
    return { ok: false, error: 'BODY' };
  }
  switch (body.action) {
    case 'supprimer':
    case 'retirer_photo':
      return { ok: true, value: { action: body.action } };
    case 'photo': {
      const image = decodeImage(body.image);
      if (!image.ok || image.bytes.length > MAX_AVATAR_BYTES) {
        return { ok: false, error: 'IMAGE' };
      }
      return { ok: true, value: { action: 'photo', image } };
    }
    // Mes signalements (09/12/2026) : modifier (repasse en examen),
    // archiver ou ressortir, supprimer.
    case 'modifier_signalement': {
      if (!UUID.test(body.id ?? '')) return { ok: false, error: 'ID' };
      if (!MOTIVES.includes(body.motive)) return { ok: false, error: 'MOTIVE' };
      const comment = typeof body.comment === 'string' ? body.comment.trim() : '';
      if (comment.length > 500) return { ok: false, error: 'COMMENT' };
      // Texte d'une capture, corrigé (facultatif ; vide : inchangé).
      const text = photoText(body.texte);
      if (text === undefined) return { ok: false, error: 'TEXT' };
      return {
        ok: true,
        value: {
          action: body.action,
          id: body.id,
          motive: body.motive,
          comment: comment || null,
          text,
        },
      };
    }
    case 'archiver_signalement': {
      if (!UUID.test(body.id ?? '')) return { ok: false, error: 'ID' };
      return {
        ok: true,
        value: { action: body.action, id: body.id, archived: body.archived !== false },
      };
    }
    case 'supprimer_signalement': {
      if (!UUID.test(body.id ?? '')) return { ok: false, error: 'ID' };
      return { ok: true, value: { action: body.action, id: body.id } };
    }
    // Profil (09/12/2026) : bio et ville, visibles de l'équipe seulement.
    case 'profil': {
      const bio = typeof body.bio === 'string' ? body.bio.trim() : '';
      const city = typeof body.city === 'string' ? body.city.trim() : '';
      if (bio.length > 160) return { ok: false, error: 'BIO' };
      if (city.length > 60) return { ok: false, error: 'CITY' };
      return { ok: true, value: { action: 'profil', bio: bio || null, city: city || null } };
    }
    default:
      return { ok: false, error: 'ACTION' };
  }
}

/** Modifications au plus d'un même signalement (évite les allers-retours). */
export const MAX_REPORT_EDITS = 5;

/** Statuts d'un signalement que son auteur peut encore modifier. */
export const EDITABLE_STATUSES = ['pending', 'rejected'];

/** Taille maximale d'une photo de profil (512 × 512 sur le téléphone). */
export const MAX_AVATAR_BYTES = 1_000_000;

/** En-têtes des réponses (appli seulement : pas de navigateur). */
export const JSON_HEADERS = { 'content-type': 'application/json; charset=utf-8' };

/** Réponse JSON. */
export function json(status, body) {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

// --- Console d'administration (ADR 0033) -----------------------------

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** Actions de la console et ce qu'elles visent. */
export const ADMIN_ACTIONS = {
  valider: 'report',
  refuser: 'report',
  rouvrir: 'report',
  note: 'report',
  creer: 'alert',
  modifier: 'alert',
  retirer: 'alert',
  republier: 'alert',
  notifier: 'alert',
  role: 'user',
  bloquer: 'user',
  debloquer: 'user',
  supprimer_compte: 'user',
  // Étape 4a : alertes épinglées ou datées, contenus, réglages à distance.
  epingler: 'alert',
  expiration: 'alert',
  arnaque_enregistrer: 'content',
  arnaque_retirer: 'content',
  annonce_enregistrer: 'content',
  annonce_retirer: 'content',
  reglage: 'settings',
  // Étape 4b : retours « résultat faux », photos de profil.
  retour_traiter: 'feedback',
  retour_rouvrir: 'feedback',
  photo_retirer: 'photo',
  // Étape 4c : marques et applis officielles (administrateurs), conseils et
  // quiz (équipe).
  marque_enregistrer: 'brand',
  marque_retirer: 'brand',
  conseil_enregistrer: 'content',
  conseil_retirer: 'content',
  quiz_enregistrer: 'content',
  quiz_retirer: 'content',
  // Lot 5b des « Retours du 09/12 » : une image pour chaque contenu.
  image_envoyer: 'content',
  // Courriels de l'équipe (09/12/2026) : administrateurs seulement.
  courriels_regler: 'mail',
  courriels_essai: 'mail',
};

/** Actions sans identifiant (création, réglage) ou avec un identifiant
 * lisible (arnaque du moment). */
const FREE_ID = [
  'creer',
  'arnaque_enregistrer',
  'annonce_enregistrer',
  'reglage',
  'arnaque_retirer',
  'marque_enregistrer',
  'marque_retirer',
  'conseil_enregistrer',
  'conseil_retirer',
  'quiz_enregistrer',
  'quiz_retirer',
  'image_envoyer',
  'courriels_regler',
  'courriels_essai',
];

/** Contenus à identifiant lisible : action « retirer » → table. */
export const SLUG_TABLES = {
  arnaque_retirer: 'scam_alerts',
  marque_retirer: 'official_brands',
  conseil_retirer: 'tip_sheets',
  quiz_retirer: 'quiz_questions',
};

const SLUG = /^[a-z][a-z0-9_-]{0,63}$/;

/** Image d'un contenu ou d'une alerte écrite à la main : nom tiré au sort
 * par la fonction « admin ». */
export const IMAGE_PATH = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg)$/;

/** Taille maximale d'une image de contenu (1 200 px de large au plus,
 * préparée sur le téléphone). */
export const MAX_CONTENT_IMAGE_BYTES = 1500000;

/** Dossiers où la console peut déposer une image. */
export const IMAGE_BUCKETS = ['contenus', 'alertes'];

/**
 * Image facultative d'un contenu : `image_path` (ou `null` pour la
 * retirer) et sa description `image_alt`, lue à voix haute, obligatoire
 * avec une image. Rend `{ image_path, image_alt }`, `{}` si [optional] et
 * absente du corps, ou `{ error }`.
 */
export function imageFields(body, { optional = false } = {}) {
  if (optional && !Object.hasOwn(body, 'image_path')) return {};
  const path = body.image_path ?? null;
  if (path === null) return { image_path: null, image_alt: null };
  if (typeof path !== 'string' || !IMAGE_PATH.test(path)) return { error: 'IMAGE' };
  const alt = cleanText(body.image_alt, 120);
  if (!alt || alt.length < 3) return { error: 'IMAGE_ALT' };
  return { image_path: path, image_alt: alt };
}

/** Identifiant lisible tiré d'un titre : « Faux bonus Orange ! » →
 * « faux-bonus-orange ». */
export function slugify(text) {
  const base = String(text ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 56)
    .replace(/-+$/g, '');
  return /^[a-z]/.test(base) ? base : `arnaque-${base}`.replace(/-+$/g, '');
}

/** Arnaque du moment écrite dans la console. */
function scamFields(body) {
  const title = cleanText(body.title, 80);
  const summary = cleanText(body.summary, 400);
  if (!title || title.length < 3) return { error: 'TITLE' };
  if (!summary || summary.length < 10) return { error: 'BODY' };
  const id = body.id == null ? slugify(title) : body.id;
  if (typeof id !== 'string' || !SLUG.test(id)) return { error: 'ID' };
  const signs = body.signs ?? [];
  if (!Array.isArray(signs) || signs.length > 5) return { error: 'SIGNS' };
  const cleanSigns = [];
  for (const sign of signs) {
    const text = cleanText(sign, 160);
    if (text === undefined) return { error: 'SIGNS' };
    if (text) cleanSigns.push(text);
  }
  const since = body.since ?? new Date().toISOString().slice(0, 10);
  if (typeof since !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(since) || Number.isNaN(Date.parse(since))) {
    return { error: 'DATE' };
  }
  const source = cleanText(body.source, 80);
  if (source === undefined) return { error: 'SOURCE' };
  const image = imageFields(body);
  if (image.error) return { error: image.error };
  // Publication programmée (console du 10/12/2026) ; brouillon : published
  // à false.
  const publishAt = futureDate(body.publish_at, Date.now());
  if (publishAt === undefined) return { error: 'DATE' };
  return {
    scam: {
      id,
      title,
      summary,
      signs: cleanSigns,
      since,
      source,
      published: body.published !== false,
      publish_at: publishAt,
      ...image,
    },
  };
}

/** Secteurs des marques (mêmes noms que `data/brands.json`). */
export const BRAND_CATEGORIES = [
  'bank', 'crypto', 'delivery', 'ecommerce', 'email', 'media', 'messaging',
  'money_transfer', 'payment', 'public_institution', 'social', 'tech', 'telecom',
];

const DOMAIN = /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$/;
const WORD = /^[a-z0-9]+$/;
const PACKAGE = /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/;

/** Liste de mots : chaîne (une valeur par ligne, ou séparées par des
 * virgules) ou tableau ; `null` si une valeur est invalide. */
function words(value, max, test) {
  if (value == null) return [];
  const items = typeof value === 'string' ? value.split(/[\n,;]+/) : value;
  if (!Array.isArray(items)) return null;
  const out = [];
  for (const item of items) {
    if (typeof item !== 'string') return null;
    const word = item.trim().toLowerCase();
    if (!word) continue;
    if (!test(word)) return null;
    if (!out.includes(word)) out.push(word);
  }
  return out.length > max ? null : out;
}

/** Empreinte SHA-256 d'un certificat : « AB:CD:… » ou hexadécimal. */
export function normalizeSha256(value) {
  if (typeof value !== 'string') return null;
  const hex = value.replace(/[\s:]/g, '').toLowerCase();
  return /^[0-9a-f]{64}$/.test(hex) ? hex : null;
}

/** Marque ou appli officielle ajoutée depuis la console. */
function brandFields(body) {
  const id = body.id;
  if (typeof id !== 'string' || !SLUG.test(id)) return { error: 'ID' };
  const name = cleanText(body.name, 80);
  if (!name || name.length < 2) return { error: 'NAME' };
  if (!BRAND_CATEGORIES.includes(body.category)) return { error: 'CATEGORY' };
  const domains = words(body.domains, 20, (w) => w.length <= 100 && DOMAIN.test(w));
  if (!domains) return { error: 'DOMAINS' };
  const keywords = words(body.keywords, 20, (w) => w.length >= 5 && w.length <= 40 && WORD.test(w));
  if (!keywords) return { error: 'KEYWORDS' };
  const tokens = words(body.tokens, 20, (w) => w.length >= 3 && w.length <= 40 && WORD.test(w));
  if (!tokens) return { error: 'TOKENS' };
  const apps = words(body.android_apps, 20, (w) => w.length <= 150 && PACKAGE.test(w));
  if (!apps) return { error: 'APPS' };
  if (domains.length === 0 && apps.length === 0) return { error: 'EMPTY' };
  const certificates = {};
  const given = body.certificates ?? {};
  if (typeof given !== 'object' || Array.isArray(given)) return { error: 'CERTIFICATES' };
  for (const [app, list] of Object.entries(given)) {
    if (!apps.includes(app)) return { error: 'CERTIFICATES' };
    const shas = (Array.isArray(list) ? list : [list]).map(normalizeSha256);
    if (shas.length === 0 || shas.length > 5 || shas.includes(null)) {
      return { error: 'CERTIFICATES' };
    }
    certificates[app] = [...new Set(shas)];
  }
  const source = cleanText(body.source, 300);
  if (!source || source.length < 10) return { error: 'SOURCE' };
  const verifiedOn = body.verified_on ?? new Date().toISOString().slice(0, 10);
  if (typeof verifiedOn !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(verifiedOn) || Number.isNaN(Date.parse(verifiedOn))) {
    return { error: 'DATE' };
  }
  const note = cleanText(body.note, 200);
  if (note === undefined) return { error: 'NOTE' };
  const image = imageFields(body);
  if (image.error) return { error: image.error };
  return {
    brand: {
      id,
      name,
      category: body.category,
      domains,
      keywords,
      tokens,
      android_apps: apps,
      certificates,
      source,
      verified_on: verifiedOn,
      note,
      published: body.published !== false,
      ...image,
    },
  };
}

/** Lignes courtes (signes, gestes) : 1 à 6, de 3 à 120 caractères. */
function lines(value) {
  const items = typeof value === 'string' ? value.split('\n') : value;
  if (!Array.isArray(items)) return null;
  const out = [];
  for (const item of items) {
    const text = cleanText(item, 120);
    if (text === undefined) return null;
    if (text) {
      if (text.length < 3) return null;
      out.push(text);
    }
  }
  return out.length >= 1 && out.length <= 6 ? out : null;
}

/** Fiche de conseils écrite dans la console. */
function tipFields(body) {
  const title = cleanText(body.title, 80);
  if (!title || title.length < 3) return { error: 'TITLE' };
  const trap = cleanText(body.trap, 300);
  if (!trap || trap.length < 10) return { error: 'BODY' };
  const signs = lines(body.signs);
  if (!signs) return { error: 'SIGNS' };
  const actions = lines(body.actions);
  if (!actions) return { error: 'ACTIONS' };
  const level = body.level ?? 'attention';
  if (!['danger', 'attention'].includes(level)) return { error: 'LEVEL' };
  const id = body.id == null ? slugify(title) : body.id;
  if (typeof id !== 'string' || !SLUG.test(id)) return { error: 'ID' };
  const image = imageFields(body);
  if (image.error) return { error: image.error };
  return {
    tip: { id, title, trap, signs, actions, level, published: body.published !== false, ...image },
  };
}

/** Question du quiz écrite dans la console. */
function quizFields(body) {
  const text = cleanText(body.text, 300);
  if (!text || text.length < 10) return { error: 'TEXT' };
  const explain = cleanText(body.explain, 400);
  if (!explain || explain.length < 10) return { error: 'BODY' };
  if (typeof body.scam !== 'boolean') return { error: 'ANSWER' };
  const id = body.id == null ? slugify(text) : body.id;
  if (typeof id !== 'string' || !SLUG.test(id)) return { error: 'ID' };
  const image = imageFields(body);
  if (image.error) return { error: image.error };
  return {
    question: { id, text, scam: body.scam, explain, published: body.published !== false, ...image },
  };
}

/** Annonce écrite dans la console. */
function announcementFields(body, now) {
  const title = cleanText(body.title, 80);
  const text = cleanText(body.body, 400);
  if (!title || title.length < 3) return { error: 'TITLE' };
  if (!text || text.length < 10) return { error: 'BODY' };
  const level = body.level ?? 'info';
  if (!['info', 'important'].includes(level)) return { error: 'LEVEL' };
  const endsAt = futureDate(body.ends_at, now);
  // Début programmé ; sans date, l'annonce commence tout de suite.
  const startsAt = futureDate(body.starts_at, now);
  if (startsAt === undefined) return { error: 'DATE' };
  if (endsAt === undefined) return { error: 'DATE' };
  if (body.id != null && (typeof body.id !== 'string' || !UUID.test(body.id))) {
    return { error: 'ID' };
  }
  const image = imageFields(body);
  if (image.error) return { error: image.error };
  return {
    announcement: {
      id: body.id ?? null,
      title,
      body: text,
      level,
      ends_at: endsAt,
      starts_at: startsAt ?? new Date(now).toISOString(),
      published: body.published !== false,
      ...image,
    },
  };
}

/** Date à venir (dans un an au plus) ; `null` si absente ; `undefined` si
 * invalide. */
function futureDate(value, now) {
  if (value == null) return null;
  if (typeof value !== 'string') return undefined;
  const at = Date.parse(value);
  if (Number.isNaN(at) || at <= now || at > now + 366 * 86400000) return undefined;
  return new Date(at).toISOString();
}

/** Réglages à distance et leur forme. */
export const SETTINGS = {
  maintenance: (v) =>
    typeof v?.active === 'boolean' && typeof (v.message ?? '') === 'string'
      ? { active: v.active, message: cleanText(v.message ?? '', 200) ?? '' }
      : null,
  min_version: (v) =>
    Number.isInteger(v?.build) && v.build >= 0 && v.build < 100000
      ? { build: v.build, message: cleanText(v.message ?? '', 200) ?? '' }
      : null,
  features: (v) => {
    const keys = ['signalements', 'audit_ia', 'photos'];
    if (v == null || typeof v !== 'object') return null;
    const out = {};
    for (const k of keys) {
      if (typeof v[k] !== 'boolean') return null;
      out[k] = v[k];
    }
    return out;
  },
};

/** Rôles de l'équipe (étape 3) : le modérateur examine les signalements
 * et gère les alertes ; l'administrateur fait tout, comptes compris. */
export const ROLES = ['admin', 'moderateur'];

/** Vrai si le rôle [role] peut faire l'action [action]. */
export function allowedFor(role, action) {
  if (role === 'admin') return Object.hasOwn(ADMIN_ACTIONS, action);
  if (role === 'moderateur') {
    return ['report', 'alert', 'content', 'feedback', 'photo'].includes(ADMIN_ACTIONS[action]);
  }
  return false;
}

/** Élément d'une alerte écrite à la main, normalisé comme un signalement. */
export function normalizeElement(kind, element) {
  const item = cleanText(element, 500);
  if (!item) return null;
  if (kind === 'link') return normalizeLink(item);
  if (kind === 'phone') {
    const digits = item.replace(/[^\d+]/g, '');
    return /^\+?\d{8,15}$/.test(digits) ? digits : null;
  }
  return maskEmails(maskDigits(item));
}

/** Titre, texte et niveau d'une alerte. */
function alertFields(body, { required }) {
  const title = cleanText(body.title, 80);
  const text = cleanText(body.body, 400);
  if (title === undefined || (title !== null && title.length < 3)) return { error: 'TITLE' };
  if (text === undefined || (text !== null && text.length < 10)) return { error: 'BODY' };
  if (required && (!title || !text)) return { error: title ? 'BODY' : 'TITLE' };
  const level = body.level ?? null;
  if (level !== null && !['danger', 'attention'].includes(level)) return { error: 'LEVEL' };
  return { title, body: text, level };
}

/**
 * Vérifie une action de la console. Rend `{ ok: true, value }` ou
 * `{ ok: false, error }`.
 */
export function parseAdminAction(body, now = Date.now()) {
  if (body == null || typeof body !== 'object' || Array.isArray(body)) {
    return { ok: false, error: 'BODY' };
  }
  const action = body.action;
  if (!Object.hasOwn(ADMIN_ACTIONS, action)) return { ok: false, error: 'ACTION' };
  const target = ADMIN_ACTIONS[action];
  const value = { action, target };
  if (action === 'refuser' && Array.isArray(body.ids)) {
    if (body.ids.length === 0 || body.ids.length > 100 || !body.ids.every((i) => UUID.test(i))) {
      return { ok: false, error: 'ID' };
    }
    value.ids = [...new Set(body.ids)];
  } else if (!FREE_ID.includes(action)) {
    if (typeof body.id !== 'string' || !UUID.test(body.id)) return { ok: false, error: 'ID' };
    value.ids = [body.id];
  }
  if (Object.hasOwn(SLUG_TABLES, action)) {
    if (typeof body.id !== 'string' || !SLUG.test(body.id)) return { ok: false, error: 'ID' };
    value.ids = [body.id];
    value.table = SLUG_TABLES[action];
  }
  if (action === 'marque_enregistrer') {
    const fields = brandFields(body);
    if (fields.error) return { ok: false, error: fields.error };
    value.row = fields.brand;
    value.table = 'official_brands';
    value.ids = [fields.brand.id];
  }
  if (action === 'conseil_enregistrer') {
    const fields = tipFields(body);
    if (fields.error) return { ok: false, error: fields.error };
    value.row = fields.tip;
    value.table = 'tip_sheets';
    value.ids = [fields.tip.id];
  }
  if (action === 'quiz_enregistrer') {
    const fields = quizFields(body);
    if (fields.error) return { ok: false, error: fields.error };
    value.row = fields.question;
    value.table = 'quiz_questions';
    value.ids = [fields.question.id];
  }
  if (action === 'epingler') {
    if (typeof body.pinned !== 'boolean') return { ok: false, error: 'PINNED' };
    value.pinned = body.pinned;
  }
  if (action === 'expiration') {
    const at = futureDate(body.expires_at, now);
    if (at === undefined) return { ok: false, error: 'DATE' };
    value.expiresAt = at;
  }
  if (action === 'arnaque_enregistrer') {
    const fields = scamFields(body);
    if (fields.error) return { ok: false, error: fields.error };
    value.scam = fields.scam;
    value.ids = [fields.scam.id];
  }
  if (action === 'annonce_enregistrer') {
    const fields = announcementFields(body, now);
    if (fields.error) return { ok: false, error: fields.error };
    value.announcement = fields.announcement;
    if (fields.announcement.id) value.ids = [fields.announcement.id];
  }
  if (action === 'reglage') {
    const check = Object.hasOwn(SETTINGS, body.key) ? SETTINGS[body.key] : null;
    const setting = check ? check(body.value) : null;
    if (!setting) return { ok: false, error: 'SETTING' };
    value.key = body.key;
    value.setting = setting;
  }
  if (action === 'courriels_regler') {
    const mail = parseMailSettings(body);
    if (!mail.ok) return mail;
    value.mail = mail.value;
  }
  if (action === 'retour_traiter') {
    const note = cleanText(body.note, 500);
    if (note === undefined) return { ok: false, error: 'NOTE' };
    value.note = note;
  }
  if (action === 'refuser' || action === 'note') {
    const note = cleanText(body.note, 500);
    if (note === undefined) return { ok: false, error: 'NOTE' };
    value.note = note;
  }
  if (action === 'refuser') {
    // Motif choisi en un geste (console du 10/12/2026) ; facultatif pour
    // les anciennes versions de la console.
    const reason = body.motif ?? null;
    if (reason !== null && !REJECT_REASONS.includes(reason)) {
      return { ok: false, error: 'REASON' };
    }
    value.reason = reason;
  }
  if (action === 'valider' || action === 'modifier' || action === 'creer') {
    const fields = alertFields(body, { required: action === 'creer' });
    if (fields.error) return { ok: false, error: fields.error };
    Object.assign(value, fields);
  }
  if (action === 'creer') {
    // Pas de capture pour une alerte écrite à la main.
    if (!KINDS.includes(body.kind) || body.kind === 'photo') return { ok: false, error: 'KIND' };
    const element = normalizeElement(body.kind, body.element);
    if (!element) return { ok: false, error: 'ELEMENT' };
    value.kind = body.kind;
    value.element = element;
    value.level = value.level ?? 'danger';
  }
  // Image d'une alerte écrite à la main ; « modifier » sans `image_path` :
  // l'image ne change pas.
  if (action === 'creer' || action === 'modifier') {
    const image = imageFields(body, { optional: true });
    if (image.error) return { ok: false, error: image.error };
    Object.assign(value, image);
  }
  if (action === 'image_envoyer') {
    const image = decodeImage(body.image);
    if (!image.ok || image.bytes.length > MAX_CONTENT_IMAGE_BYTES) {
      return { ok: false, error: 'IMAGE' };
    }
    const bucket = body.dossier ?? 'contenus';
    if (!IMAGE_BUCKETS.includes(bucket)) return { ok: false, error: 'BUCKET' };
    value.image = image;
    value.bucket = bucket;
  }
  if (action === 'valider' || action === 'creer') value.notify = body.notifier === true;
  // Capture d'un signalement « photo » : publiée avec l'alerte, sauf si
  // l'administrateur la retire (chiffre mal flouté, visage…).
  if (action === 'valider') {
    value.withImage = body.sans_image !== true;
    // Texte d'une alerte « photo », corrigé par l'équipe (vide : celui du
    // signalement).
    const text = photoText(body.texte);
    if (text === undefined) return { ok: false, error: 'TEXT' };
    value.text = text;
  }
  if (action === 'role') {
    // « role » : admin, moderateur ou aucun ; « admin » (booléen) : ancienne
    // console.
    let role;
    if (typeof body.role === 'string') role = body.role;
    else if (typeof body.admin === 'boolean') role = body.admin ? 'admin' : 'aucun';
    if (role !== 'aucun' && !ROLES.includes(role)) return { ok: false, error: 'ROLE' };
    value.role = role;
    value.admin = role === 'admin';
  }
  return { ok: true, value };
}

/** Ligne du journal d'une action réussie. */
export function logEntry(admin, parsed, detail = {}) {
  return {
    admin_id: admin.id,
    admin_email: admin.email,
    action: parsed.action,
    target_type: ['report', 'alert', 'user', 'feedback'].includes(parsed.target)
      ? parsed.target
      : parsed.target === 'photo'
        ? 'user'
        : null,
    target_id: parsed.ids?.join(',') ?? detail.id ?? null,
    detail,
  };
}

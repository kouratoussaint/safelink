// Courriels de l'équipe (choix du porteur, 09/12/2026) : un e-mail
// instantané à l'administrateur (ou à toute l'équipe, au choix dans la
// console) quand il se passe quelque chose côté serveur. Seulement ce que
// le serveur voit déjà (signalements, retours, comptes, alertes, journal de
// l'équipe) : les vérifications faites sur le téléphone ne lui parviennent
// jamais. Envoi par l'API de Brevo.

/** Évènements proposés, dans l'ordre de la console. */
export const MAIL_EVENTS = [
  'signalement',
  'signalement_renvoye',
  'retour',
  'compte_cree',
  'compte_supprime',
  'alerte_tres_recue',
  'action_moderateur',
];

/** Libellés de la console. */
export const MAIL_EVENT_LABELS = {
  signalement: 'Nouveau signalement',
  signalement_renvoye: 'Signalement modifié et renvoyé',
  retour: '« Ce résultat est faux ? »',
  compte_cree: 'Nouveau compte',
  compte_supprime: 'Compte supprimé',
  alerte_tres_recue: 'Alerte très reçue',
  action_moderateur: "Action d'un modérateur",
};

/** Destinataires : l'administrateur seul, ou toute l'équipe. */
export const MAIL_RECIPIENTS = ['admin', 'equipe'];

/** Paliers de « Je l'ai reçu aussi » qui déclenchent un e-mail (ensuite,
 * chaque millier). Repris dans la migration `courriels_equipe`. */
export const CONFIRMATION_STEPS = [10, 25, 50, 100, 250, 500, 1000];

/** Vrai si le nombre de confirmations passe un palier de [before] à
 * [after]. */
export function crossesStep(before, after) {
  for (const step of CONFIRMATION_STEPS) {
    if (before < step && after >= step) return true;
  }
  return after >= 1000 && Math.floor(after / 1000) > Math.floor(before / 1000);
}

/** Réglage reçu de la console (`courriels_regler`). */
export function parseMailSettings(body) {
  if (body == null || typeof body !== 'object') return { ok: false, error: 'BODY' };
  const { recipients, events } = body;
  if (!MAIL_RECIPIENTS.includes(recipients)) return { ok: false, error: 'RECIPIENTS' };
  if (!Array.isArray(events) || !events.every((e) => MAIL_EVENTS.includes(e))) {
    return { ok: false, error: 'EVENTS' };
  }
  return {
    ok: true,
    value: { recipients, events: MAIL_EVENTS.filter((e) => events.includes(e)) },
  };
}

const KINDS = {
  link: 'un lien',
  message: 'un message',
  phone: 'un numéro',
  qr: 'un QR code',
  document: 'un document',
  app: 'une appli',
  photo: 'une capture',
};
const KIND_TITLES = {
  link: 'lien',
  message: 'message',
  phone: 'numéro',
  qr: 'QR code',
  document: 'document',
  app: 'appli',
  photo: 'capture',
};
const LEVELS = { danger: 'Danger', attention: 'Attention', vigilance: 'Vigilance', aucun: 'Rien trouvé' };
const DIRECTIONS = {
  faux_positif: "SafeLink a vu un danger là où il n'y en a pas",
  faux_negatif: "SafeLink n'a pas vu une arnaque",
  autre: 'Autre remarque',
};
const ACTIONS = {
  valider: 'a validé un signalement (alerte publiée)',
  refuser: 'a refusé un signalement',
  rouvrir: 'a rouvert un signalement',
  note: 'a annoté un signalement',
  creer: 'a écrit une alerte',
  modifier: 'a modifié une alerte',
  retirer: 'a retiré une alerte',
  republier: 'a republié une alerte',
  notifier: 'a renvoyé la notification d\'une alerte',
  epingler: 'a épinglé ou détaché une alerte',
  expiration: "a changé la date de fin d'une alerte",
  arnaque_enregistrer: 'a enregistré une arnaque du moment',
  arnaque_retirer: 'a retiré une arnaque du moment',
  annonce_enregistrer: 'a enregistré une annonce',
  annonce_retirer: 'a retiré une annonce',
  conseil_enregistrer: 'a enregistré un conseil',
  conseil_retirer: 'a retiré un conseil',
  quiz_enregistrer: 'a enregistré une question du quiz',
  quiz_retirer: 'a retiré une question du quiz',
  image_envoyer: 'a envoyé une image',
  retour_traiter: 'a traité un retour « Ce résultat est faux ? »',
  retour_rouvrir: 'a rouvert un retour « Ce résultat est faux ? »',
  photo_retirer: 'a retiré une photo de profil',
};

/** Texte court, sur une ligne, liens rendus non cliquables. */
function short(text, max = 140) {
  if (typeof text !== 'string') return '';
  const flat = text
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/https?:\/\//gi, '')
    .replace(/\.(?=[a-z])/gi, '[.]');
  return flat.length > max ? `${flat.slice(0, max - 1)}…` : flat;
}

function plural(n, one, many) {
  return `${n} ${n > 1 ? many : one}`;
}

/** Sujet, titre et lignes « libellé : valeur » de l'e-mail d'un
 * évènement. */
export function mailContent(kind, p = {}) {
  switch (kind) {
    case 'signalement':
      return {
        subject: `Nouveau signalement : ${KIND_TITLES[p.kind] ?? 'élément'} suspect`,
        title: 'Nouveau signalement à examiner',
        intro: `Un utilisateur a signalé ${KINDS[p.kind] ?? 'un élément'} suspect.`,
        rows: [
          ['Niveau trouvé', LEVELS[p.level] ?? p.level],
          ['Aperçu', short(p.element || p.excerpt)],
          ['Capture jointe', p.has_image ? 'oui (floutée sur le téléphone)' : 'non'],
          ['Motif', short(p.motive, 80)],
          ['En attente', plural(p.pending ?? 1, 'signalement', 'signalements')],
        ],
      };
    case 'signalement_renvoye':
      return {
        subject: 'Signalement modifié et renvoyé',
        title: 'Un signalement repasse en examen',
        intro: `Son auteur a modifié son signalement (${KINDS[p.kind] ?? 'un élément'}) : il attend un nouvel examen.`,
        rows: [
          ['Aperçu', short(p.element || p.excerpt)],
          ['Modifications', String(p.edit_count ?? 1)],
          ['En attente', plural(p.pending ?? 1, 'signalement', 'signalements')],
        ],
      };
    case 'retour':
      return {
        subject: '« Ce résultat est faux ? » : nouveau retour',
        title: 'Un résultat de SafeLink est contesté',
        intro: DIRECTIONS[p.direction] ?? 'Nouveau retour sur un résultat.',
        rows: [
          ['Vérification', KIND_TITLES[p.kind] ?? p.kind],
          ['Verdict affiché', LEVELS[p.level] ?? p.level],
          ['Sites', (p.sites ?? []).map((s) => short(s, 60)).join(', ')],
          ['Commentaire', p.comment ? short(p.comment, 200) : 'aucun'],
          ['Version', p.app_version],
        ],
      };
    case 'compte_cree':
      return {
        subject: 'Nouveau compte SafeLink',
        title: 'Un compte vient d’être créé',
        intro: p.provider === 'google' ? 'Connexion avec Google.' : 'Inscription par e-mail.',
        rows: [
          ['Nom', p.name],
          ['Adresse', p.email],
          ['Comptes au total', String(p.total ?? '')],
        ],
      };
    case 'compte_supprime':
      return {
        subject: 'Compte SafeLink supprimé',
        title: 'Un compte a été supprimé',
        intro: 'Le compte et ses données liées ont été effacés.',
        rows: [
          ['Adresse', p.email],
          ['Créé le', p.created],
          ['Comptes restants', String(p.total ?? '')],
        ],
      };
    case 'alerte_tres_recue':
      return {
        subject: `Alerte très reçue : ${p.confirmations} « Je l'ai reçu aussi »`,
        title: 'Une alerte circule beaucoup',
        intro: `${plural(p.confirmations ?? 0, 'personne a', 'personnes ont')} touché « Je l'ai reçu aussi ».`,
        rows: [
          ['Alerte', short(p.title, 100)],
          ['Niveau', LEVELS[p.level] ?? p.level],
          ['Épinglée', p.pinned ? 'oui' : 'non'],
        ],
      };
    case 'action_moderateur':
      return {
        subject: `Modération : ${p.name || p.email} ${ACTIONS[p.action] ?? p.action}`,
        title: "Action d'un modérateur",
        intro: `${p.name || p.email} ${ACTIONS[p.action] ?? `a fait « ${p.action} »`}.`,
        rows: [
          ['Modérateur', [p.name, p.email].filter(Boolean).join(' · ')],
          ['Élément', short(p.target, 100)],
        ],
      };
    case 'essai':
      return {
        subject: "SafeLink : e-mail d'essai",
        title: "E-mail d'essai",
        intro: "Les courriels de l'équipe SafeLink arrivent bien à cette adresse.",
        rows: [['Demandé par', p.email]],
      };
    default:
      return null;
  }
}

function escape(text) {
  return String(text)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

/** E-mail complet (HTML et texte) d'un évènement, ou `null`. [at] : heure
 * de l'évènement (ISO). */
export function renderMail(kind, payload, at) {
  const c = mailContent(kind, payload);
  if (!c) return null;
  const rows = c.rows.filter(([, v]) => v != null && String(v).trim() !== '');
  const when = formatDate(at);
  const footer =
    "Vous recevez cet e-mail parce que vous faites partie de l'équipe SafeLink. " +
    'Pour choisir ces e-mails : SafeLink › Paramètres › Console › Courriels.';
  const text = [
    c.title,
    '',
    c.intro,
    '',
    ...rows.map(([k, v]) => `${k} : ${v}`),
    when ? `Heure : ${when}` : null,
    '',
    'Ouvrir : SafeLink › Paramètres › Console.',
    '',
    footer,
  ]
    .filter((l) => l !== null)
    .join('\n');
  const tableRows = rows
    .map(
      ([k, v]) =>
        `<tr><td style="padding:8px 12px 8px 0;color:#5B6576;white-space:nowrap;vertical-align:top">${escape(k)}</td>` +
        `<td style="padding:8px 0;color:#0E1A2B;font-weight:600">${escape(v)}</td></tr>`,
    )
    .join('');
  const html = `<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${escape(c.subject)}</title></head>
<body style="margin:0;background:#F6F8FB;font-family:Segoe UI,Roboto,Helvetica,Arial,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#F6F8FB;padding:24px 12px"><tr><td align="center">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#FFFFFF;border:1px solid #E6EAF0;border-radius:16px;overflow:hidden">
<tr><td style="background:#0F7A6C;padding:16px 24px;color:#FFFFFF;font-size:18px;font-weight:800">Safe<span style="color:#BFF0E6">Link</span> <span style="font-weight:600;font-size:13px;opacity:.85">· Équipe</span></td></tr>
<tr><td style="padding:24px">
<div style="font-size:20px;font-weight:800;color:#0E1A2B;margin:0 0 8px">${escape(c.title)}</div>
<div style="font-size:15px;color:#33405A;margin:0 0 16px;line-height:1.5">${escape(c.intro)}</div>
<table role="presentation" cellpadding="0" cellspacing="0" style="font-size:14px;border-top:1px solid #E6EAF0;width:100%">${tableRows}</table>
${when ? `<div style="font-size:13px;color:#5B6576;margin-top:12px">${escape(when)}</div>` : ''}
<div style="margin-top:20px;padding:12px 14px;background:#DDF4EE;border-radius:12px;color:#0B5E53;font-size:14px;font-weight:600">Ouvrir : SafeLink › Paramètres › Console</div>
</td></tr>
<tr><td style="padding:16px 24px;border-top:1px solid #E6EAF0;color:#5B6576;font-size:12px;line-height:1.5">${escape(footer)}</td></tr>
</table></td></tr></table></body></html>`;
  return { subject: c.subject, text, html };
}

/** Date en français, heure de Ouagadougou (UTC). */
export function formatDate(at) {
  if (!at) return '';
  const d = new Date(at);
  if (Number.isNaN(d.getTime())) return '';
  const months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  const hh = String(d.getUTCHours()).padStart(2, '0');
  const mm = String(d.getUTCMinutes()).padStart(2, '0');
  return `Le ${d.getUTCDate()} ${months[d.getUTCMonth()]} ${d.getUTCFullYear()} à ${hh} h ${mm}`;
}

/** Corps d'un envoi par l'API de Brevo (`POST /v3/smtp/email`). */
export function brevoBody(mail, to, sender) {
  return {
    sender,
    to: to.map((email) => ({ email })),
    subject: mail.subject,
    htmlContent: mail.html,
    textContent: mail.text,
    tags: ['safelink-equipe'],
  };
}

/** Expéditeur validé dans Brevo par le porteur (10/12/2026). */
export const DEFAULT_SENDER = 'SafeLink <kouratoussaint0@gmail.com>';

/** Expéditeur lu dans `SAFELINK_MAIL_FROM` (« Nom <adresse> » ou
 * l'adresse seule). */
export function parseSender(value, fallback = DEFAULT_SENDER) {
  const raw = (value ?? '').trim() || fallback;
  const m = raw.match(/^(.*)<([^>]+)>$/);
  if (m) return { name: m[1].trim().replace(/^"|"$/g, '') || 'SafeLink', email: m[2].trim() };
  return { name: 'SafeLink', email: raw };
}

/** Un évènement plus vieux que cela n'est plus envoyé (par exemple
 * accumulé avant que la clé de Brevo soit déposée). */
export const MAX_MAIL_AGE_MS = 24 * 3600 * 1000;

/** Notification sur le téléphone d'un membre de l'équipe [userId] pour
 * l'évènement [kind] (console › Notifications, 10/12/2026) : titre et
 * phrase de l'e-mail, sans les détails. `null` si l'évènement est inconnu. */
export function teamPushMessage(userId, kind, payload = {}) {
  const c = mailContent(kind, payload);
  if (!c) return null;
  return {
    message: {
      topic: `compte-${userId}`,
      notification: { title: c.title, body: c.intro },
      data: { type: 'equipe', kind },
      android: {
        priority: 'high',
        notification: {
          channel_id: 'safelink_equipe',
          tag: `safelink_equipe_${kind}`,
          icon: 'ic_tile',
        },
      },
    },
  };
}

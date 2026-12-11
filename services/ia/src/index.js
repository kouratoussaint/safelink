// Relais de SafeLink sur Cloudflare.
//
// POST /v1/avis avec {v, type, texte, moteur: {niveau, indices}} : « Avis
// de l'IA » (ADR 0028), le modèle Gemma de Workers AI donne un deuxième
// avis, contrôlé par avis.js.
// POST /v1/redirection avec {v, url} : destination d'un lien raccourci pour
// SafeLink Web (ADR 0042, lot W4), lue sans être suivie (redirection.js).
// Rien n'est enregistré ni écrit dans les journaux ; le contenu ne sert
// qu'à cette réponse (Workers AI : pas de conservation, pas
// d'entraînement). Le site de FasoSoft peut appeler le relais depuis un
// navigateur (cors.js).

import { avisDe, formeDe, lireDemande, messagesPour, temperaturePour, texteDe } from './avis.js';
import { entetesCors, prealable } from './cors.js';
import { lireRedirection, redirectionDe } from './redirection.js';

const TAILLE_MAX = 16 * 1024;
const CHEMINS = ['/v1/avis', '/v1/redirection'];

export default {
  async fetch(requete, env) {
    const sortie = await traiter(requete, env);
    const cors = entetesCors(requete);
    for (const [nom, valeur] of Object.entries(cors)) sortie.headers.set(nom, valeur);
    return sortie;
  },
};

async function traiter(requete, env) {
  const url = new URL(requete.url);
  if (!CHEMINS.includes(url.pathname)) return reponse(404, { erreur: 'INTROUVABLE' });
  if (requete.method === 'OPTIONS') return prealable(requete);
  if (requete.method !== 'POST') return reponse(405, { erreur: 'METHODE' });
  if (requete.headers.get('x-safelink') !== '1') return reponse(403, { erreur: 'CLIENT' });

  const limite = url.pathname === '/v1/avis' ? env.LIMITE : env.LIMITE_LIENS;
  if (limite) {
    const ip = requete.headers.get('cf-connecting-ip') ?? 'inconnu';
    const { success } = await limite.limit({ key: ip });
    if (!success) return reponse(429, { erreur: 'LIMITE' });
  }

  const longueur = Number(requete.headers.get('content-length') ?? '0');
  if (longueur > TAILLE_MAX) return reponse(413, { erreur: 'TAILLE' });
  let corps;
  try {
    const brut = await requete.text();
    if (brut.length > TAILLE_MAX) return reponse(413, { erreur: 'TAILLE' });
    corps = JSON.parse(brut);
  } catch {
    return reponse(400, { erreur: 'FORME' });
  }
  if (url.pathname === '/v1/redirection') return redirection(corps, env);
  return avis(corps, env);
}

async function redirection(corps, env) {
  const lu = lireRedirection(corps);
  if (!lu.ok) return reponse(400, { erreur: lu.erreur });
  try {
    const { statut, location } = await redirectionDe(lu.url, env.FETCH ?? fetch);
    return reponse(200, { v: 1, statut, location });
  } catch {
    // Raccourcisseur injoignable ou trop lent : l'appli garde l'avis du
    // lien raccourci lui-même.
    return reponse(502, { erreur: 'INJOIGNABLE' });
  }
}

async function avis(corps, env) {
  const lu = lireDemande(corps);
  if (!lu.ok) return reponse(400, { erreur: lu.erreur });

  let sortie;
  try {
    sortie = await env.AI.run(env.MODEL, {
      messages: messagesPour(lu.demande),
      // Gemma 4 peut réfléchir avant de répondre : de la marge pour que
      // la réponse elle-même ne soit pas coupée.
      max_completion_tokens: 2000,
      temperature: temperaturePour(lu.demande),
    });
  } catch {
    // Quota du jour épuisé ou modèle indisponible : l'appli garde le
    // résultat habituel.
    return reponse(503, { erreur: 'INDISPONIBLE' });
  }
  const resultat = avisDe(texteDe(sortie), lu.demande.moteur.niveau);
  if (resultat === null) {
    // Forme seulement, jamais le texte : aide à corriger le relais.
    return reponse(502, { erreur: 'REPONSE', forme: formeDe(sortie) });
  }
  return reponse(200, { v: 1, ...resultat });
}

function reponse(statut, corps) {
  return new Response(JSON.stringify(corps), {
    status: statut,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}


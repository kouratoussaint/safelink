// Relais « Avis de l'IA » de SafeLink (ADR 0028).
//
// POST /v1/avis avec {v, type, texte, moteur: {niveau, indices}} : le
// modèle Gemma de Workers AI donne un deuxième avis, contrôlé par avis.js.
// Rien n'est enregistré ni écrit dans les journaux ; le contenu ne sert
// qu'à cette réponse (Workers AI : pas de conservation, pas
// d'entraînement).

import { avisDe, formeDe, lireDemande, messagesPour, temperaturePour, texteDe } from './avis.js';

const TAILLE_MAX = 16 * 1024;

export default {
  async fetch(requete, env) {
    const url = new URL(requete.url);
    if (url.pathname !== '/v1/avis') return reponse(404, { erreur: 'INTROUVABLE' });
    if (requete.method !== 'POST') return reponse(405, { erreur: 'METHODE' });
    if (requete.headers.get('x-safelink') !== '1') return reponse(403, { erreur: 'CLIENT' });

    if (env.LIMITE) {
      const ip = requete.headers.get('cf-connecting-ip') ?? 'inconnu';
      const { success } = await env.LIMITE.limit({ key: ip });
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
    const avis = avisDe(texteDe(sortie), lu.demande.moteur.niveau);
    if (avis === null) {
      // Forme seulement, jamais le texte : aide à corriger le relais.
      return reponse(502, { erreur: 'REPONSE', forme: formeDe(sortie) });
    }
    return reponse(200, { v: 1, ...avis });
  },
};

function reponse(statut, corps) {
  return new Response(JSON.stringify(corps), {
    status: statut,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}


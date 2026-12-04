import assert from 'node:assert/strict';
import { test } from 'node:test';

import relais from '../src/index.js';

const corps = {
  v: 1,
  type: 'message',
  texte: 'Envoyez le code [code] au [numéro].',
  moteur: { niveau: 'danger', indices: ['Demande votre code'] },
};

function requete(body, { methode = 'POST', chemin = '/v1/avis', client = '1' } = {}) {
  return new Request(`https://ia.exemple${chemin}`, {
    method: methode,
    headers: { 'content-type': 'application/json', ...(client ? { 'x-safelink': client } : {}) },
    body: methode === 'POST' ? JSON.stringify(body) : undefined,
  });
}

function env(reponse, { limite = true } = {}) {
  const appels = [];
  return {
    appels,
    MODEL: '@cf/google/gemma-4-26b-a4b-it',
    AI: {
      run: async (modele, entree) => {
        appels.push({ modele, entree });
        if (reponse instanceof Error) throw reponse;
        return reponse;
      },
    },
    LIMITE: { limit: async () => ({ success: limite }) },
  };
}

test('avis rendu, modèle Gemma appelé une fois', async () => {
  const e = env({ response: '{"niveau":"danger","resume":"Arnaque au code.","points":["Il demande votre code."],"conseils":["Ne donnez pas le code."]}' });
  const r = await relais.fetch(requete(corps), e);
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('cache-control'), 'no-store');
  const avis = await r.json();
  assert.equal(avis.niveau, 'danger');
  assert.equal(avis.v, 1);
  assert.equal(e.appels.length, 1);
  assert.equal(e.appels[0].modele, '@cf/google/gemma-4-26b-a4b-it');
});

test('refus : chemin, méthode, client, limite, forme', async () => {
  const e = env({ response: '{}' });
  assert.equal((await relais.fetch(requete(corps, { chemin: '/' }), e)).status, 404);
  assert.equal((await relais.fetch(requete(corps, { methode: 'GET' }), e)).status, 405);
  assert.equal((await relais.fetch(requete(corps, { client: null }), e)).status, 403);
  assert.equal((await relais.fetch(requete(corps), env({}, { limite: false }))).status, 429);
  assert.equal((await relais.fetch(requete({ v: 1 }), e)).status, 400);
  assert.equal(e.appels.length, 0);
});

test('modèle indisponible ou réponse inutilisable', async () => {
  assert.equal((await relais.fetch(requete(corps), env(new Error('quota')))).status, 503);
  assert.equal((await relais.fetch(requete(corps), env({ response: 'bonjour' }))).status, 502);
});

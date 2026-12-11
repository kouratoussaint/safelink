import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import relais from '../src/index.js';
import { estRaccourcisseur, lireRedirection, RACCOURCISSEURS } from '../src/redirection.js';

function requete(corps, { methode = 'POST', origine = null, chemin = '/v1/redirection' } = {}) {
  return new Request(`https://ia.exemple${chemin}`, {
    method: methode,
    headers: {
      'content-type': 'application/json',
      'x-safelink': '1',
      ...(origine ? { origin: origine } : {}),
    },
    body: methode === 'POST' ? JSON.stringify(corps) : undefined,
  });
}

function env(reponses, { limite = true } = {}) {
  const appels = [];
  return {
    appels,
    LIMITE_LIENS: { limit: async () => ({ success: limite }) },
    AI: { run: async () => assert.fail("pas d'IA pour un lien") },
    FETCH: async (url, init) => {
      appels.push({ url, init });
      const r = reponses.shift();
      if (r instanceof Error) throw r;
      return new Response('<html>ne doit pas être lu</html>', r);
    },
  };
}

test('redirection lue, jamais suivie', async () => {
  const e = env([{ status: 301, headers: { location: 'https://orange-verif.top/login' } }]);
  const r = await relais.fetch(requete({ v: 1, url: 'https://bit.ly/3abc' }), e);
  assert.equal(r.status, 200);
  assert.deepEqual(await r.json(), { v: 1, statut: 301, location: 'https://orange-verif.top/login' });
  assert.equal(e.appels.length, 1);
  assert.equal(e.appels[0].url, 'https://bit.ly/3abc');
  assert.equal(e.appels[0].init.redirect, 'manual');
  assert.match(e.appels[0].init.headers['user-agent'], /Android/);
});

test('pas de redirection : statut sans adresse', async () => {
  const e = env([{ status: 200 }]);
  const r = await relais.fetch(requete({ v: 1, url: 'https://tinyurl.com/x' }), e);
  assert.deepEqual(await r.json(), { v: 1, statut: 200, location: null });
});

test("seulement les raccourcisseurs, en HTTPS, sans rien d'autre", async () => {
  const e = env([]);
  for (const [url, erreur] of [
    ['https://orange-verif.top/login', 'HOTE'],
    ['https://bit.ly.exemple.com/x', 'HOTE'],
    ['http://bit.ly/x', 'URL'],
    ['https://user:mdp@bit.ly/x', 'URL'],
    ['https://bit.ly:8443/x', 'URL'],
    ['pas une adresse', 'URL'],
    [`https://bit.ly/${'a'.repeat(2100)}`, 'URL'],
  ]) {
    const r = await relais.fetch(requete({ v: 1, url }), e);
    assert.equal(r.status, 400, url);
    assert.equal((await r.json()).erreur, erreur, url);
  }
  assert.equal((await relais.fetch(requete({ url: 'https://bit.ly/x' }), e)).status, 400);
  assert.equal(e.appels.length, 0);
  assert.ok(estRaccourcisseur('monappli.app.link'));
  assert.ok(lireRedirection({ v: 1, url: 'https://T.CO/abc' }).ok);
});

test('limite et raccourcisseur injoignable', async () => {
  assert.equal(
    (await relais.fetch(requete({ v: 1, url: 'https://bit.ly/x' }), env([], { limite: false }))).status,
    429,
  );
  const r = await relais.fetch(requete({ v: 1, url: 'https://bit.ly/x' }), env([new Error('délai')]));
  assert.equal(r.status, 502);
});

test('site de FasoSoft : demande préalable et réponse', async () => {
  for (const chemin of ['/v1/redirection', '/v1/avis']) {
    const p = await relais.fetch(requete(null, { methode: 'OPTIONS', origine: 'https://fasosoft.com', chemin }), env([]));
    assert.equal(p.status, 204, chemin);
    assert.equal(p.headers.get('access-control-allow-origin'), 'https://fasosoft.com');
    assert.match(p.headers.get('access-control-allow-headers'), /x-safelink/);
  }
  const refuse = await relais.fetch(requete(null, { methode: 'OPTIONS', origine: 'https://ailleurs.com' }), env([]));
  assert.equal(refuse.status, 403);
  assert.equal(refuse.headers.get('access-control-allow-origin'), null);

  const e = env([{ status: 302, headers: { location: 'https://exemple.bf/' } }]);
  const r = await relais.fetch(requete({ v: 1, url: 'https://bit.ly/x' }, { origine: 'https://www.fasosoft.com' }), e);
  assert.equal(r.headers.get('access-control-allow-origin'), 'https://www.fasosoft.com');
  const android = await relais.fetch(requete({ v: 1, url: 'https://bit.ly/x' }), env([{ status: 200 }]));
  assert.equal(android.headers.get('access-control-allow-origin'), null);
});

test("même liste de raccourcisseurs que le moteur de l'appli", () => {
  const source = readFileSync(
    new URL('../../../packages/safelink_engine/lib/src/url/url_rules.dart', import.meta.url),
    'utf8',
  );
  const bloc = source.match(/static const shorteners = \{([^}]*)\}/)[1];
  const moteur = [...bloc.matchAll(/'([^']+)'/g)].map((m) => m[1]).sort();
  assert.deepEqual([...RACCOURCISSEURS].sort(), moteur);
});

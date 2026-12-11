import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { WEB_ORIGINS, withCors } from '../functions/_shared/cors.js';

const handler = withCors(async () =>
  new Response(JSON.stringify({ ok: true }), {
    status: 201,
    headers: { 'content-type': 'application/json' },
  }),
);

const request = (method, origin, extra = {}) =>
  new Request('https://exemple.supabase.co/functions/v1/signaler', {
    method,
    headers: { ...(origin ? { origin } : {}), ...extra },
    body: method === 'POST' ? '{}' : undefined,
  });

test('demande préalable du site acceptée', async () => {
  const response = await handler(
    request('OPTIONS', 'https://fasosoft.com', {
      'access-control-request-method': 'POST',
      'access-control-request-headers': 'apikey, authorization, content-type',
    }),
  );
  assert.equal(response.status, 204);
  assert.equal(response.headers.get('access-control-allow-origin'), 'https://fasosoft.com');
  assert.match(response.headers.get('access-control-allow-methods'), /POST/);
  for (const name of ['authorization', 'apikey', 'content-type']) {
    assert.match(response.headers.get('access-control-allow-headers'), new RegExp(name));
  }
  assert.equal(response.headers.get('access-control-allow-credentials'), null);
});

test('autre site refusé, réponse sans en-tête CORS', async () => {
  const preflight = await handler(request('OPTIONS', 'https://faux-fasosoft.com'));
  assert.equal(preflight.status, 403);
  assert.equal(preflight.headers.get('access-control-allow-origin'), null);
  const post = await handler(request('POST', 'https://faux-fasosoft.com'));
  assert.equal(post.status, 201);
  assert.equal(post.headers.get('access-control-allow-origin'), null);
});

test('réponse au site : origine ajoutée, corps et statut gardés', async () => {
  const response = await handler(request('POST', 'https://www.fasosoft.com'));
  assert.equal(response.status, 201);
  assert.equal(response.headers.get('access-control-allow-origin'), 'https://www.fasosoft.com');
  assert.match(response.headers.get('vary'), /Origin/);
  assert.equal(response.headers.get('content-type'), 'application/json');
  assert.deepEqual(await response.json(), { ok: true });
});

test("appli Android (sans origine) : réponse inchangée", async () => {
  const response = await handler(request('POST', null));
  assert.equal(response.status, 201);
  assert.equal(response.headers.get('access-control-allow-origin'), null);
});

test('seulement FasoSoft, en HTTPS', () => {
  assert.deepEqual(WEB_ORIGINS, ['https://fasosoft.com', 'https://www.fasosoft.com']);
});

test('fonctions appelées par le site enveloppées', () => {
  for (const name of ['signaler', 'confirmer', 'retour', 'compte', 'admin']) {
    const source = readFileSync(new URL(`../functions/${name}/index.ts`, import.meta.url), 'utf8');
    assert.match(source, /Deno\.serve\(withCors\(async \(request\) => \{/, name);
    assert.match(source.trimEnd(), /\}\)\);$/, name);
  }
});

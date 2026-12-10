import assert from 'node:assert/strict';
import { generateKeyPairSync, createVerify } from 'node:crypto';
import { test } from 'node:test';

import {
  alertFromReport,
  clientHash,
  DEFAULT_TITLES,
  displayLink,
  fcmMessage,
  maskDigits,
  normalizeLink,
  sendToAll,
  serviceAccountAssertion,
  validateReport,
} from '../functions/_shared/signalements.js';

const installation = 'a'.repeat(32);
const base = {
  kind: 'link',
  element: 'https://Orange-Bonus.top/retrait?id=123&token=secret',
  level: 'danger',
  motive: 'mobile_money',
  signals: ['URL_BRAND_LOOKALIKE', 'MSG_PAYMENT_REQUEST'],
  installation,
  app_version: '0.1.0',
};

test('lien : réduit à son adresse, sans paramètres', () => {
  const r = validateReport(base);
  assert.equal(r.ok, true);
  assert.equal(r.value.element, 'https://orange-bonus.top/retrait');
  assert.deepEqual(r.value.signals, ['URL_BRAND_LOOKALIKE', 'MSG_PAYMENT_REQUEST']);
  assert.equal(normalizeLink('orange-bonus.top'), 'https://orange-bonus.top');
  assert.equal(normalizeLink('javascript:alert(1)'), null);
  assert.equal(normalizeLink('https://user:pw@x.top'), null);
  assert.equal(normalizeLink('pas un lien'), null);
});

test('numéro signalé : chiffres seuls ; textes libres masqués', () => {
  const phone = validateReport({ ...base, kind: 'phone', element: '+226 70 12 34 56' });
  assert.equal(phone.value.element, '+22670123456');
  const message = validateReport({
    ...base,
    kind: 'message',
    element: 'Envoyez votre code au 70 12 34 56',
    excerpt: 'Mon numéro est le 76 00 11 22, écrivez à moi@exemple.bf',
    comment: 'Reçu de 25 11 22 33 44',
  });
  assert.equal(message.ok, true);
  assert.doesNotMatch(message.value.element, /12 34/);
  assert.doesNotMatch(message.value.excerpt, /00 11|moi@exemple/);
  assert.doesNotMatch(message.value.comment, /11 22 33/);
  assert.equal(maskDigits('Payez 25 000 F'), 'Payez 25 000 F');
});

test('refus : champs manquants, trop longs ou inconnus', () => {
  const cases = [
    [null, 'BODY'],
    [{ ...base, kind: 'email' }, 'KIND'],
    [{ ...base, motive: 'x' }, 'MOTIVE'],
    [{ ...base, level: 'rien' }, 'LEVEL'],
    [{ ...base, element: '' }, 'ELEMENT'],
    [{ ...base, kind: 'phone', element: '123' }, 'ELEMENT'],
    [{ ...base, comment: 'x'.repeat(501) }, 'COMMENT'],
    [{ ...base, signals: ['bad code'] }, 'SIGNALS'],
    [{ ...base, installation: 'court' }, 'INSTALLATION'],
  ];
  for (const [body, error] of cases) {
    assert.deepEqual(validateReport(body), { ok: false, error }, JSON.stringify(body));
  }
});

test('empreinte : stable, salée, sans l’identifiant', async () => {
  const a = await clientHash(installation, 'sel');
  assert.match(a, /^[0-9a-f]{64}$/);
  assert.equal(a, await clientHash(installation, 'sel'));
  assert.notEqual(a, await clientHash(installation, 'autre'));
  assert.ok(!a.includes(installation));
});

test('alerte : textes par défaut prudents, ou ceux de l’administrateur', () => {
  const report = { id: 'r1', ...validateReport(base).value };
  const alert = alertFromReport(report);
  assert.equal(alert.title, DEFAULT_TITLES.mobile_money);
  assert.match(alert.body, /orange-bonus\[\.\]top/);
  assert.match(alert.body, /signalé comme suspect/);
  for (const word of ['sûr', 'garanti', '100']) assert.doesNotMatch(alert.body, new RegExp(word));
  const edited = alertFromReport(report, { title: 'Faux bonus Orange', body: 'Un faux site promet un bonus : ne payez rien.' });
  assert.equal(edited.title, 'Faux bonus Orange');
  assert.equal(displayLink('https://a.b.top/x'), 'a[.]b[.]top/x');
});

test('message FCM : sujet, canal et remplacement de la précédente', () => {
  const m = fcmMessage({ id: 'x', title: 'T', body: 'B' });
  assert.equal(m.message.topic, 'alertes');
  assert.equal(m.message.android.notification.channel_id, 'safelink_alertes');
  assert.equal(m.message.android.notification.tag, 'safelink_alerte');
  assert.deepEqual(m.message.data, { type: 'alerte', id: 'x' });
  const urgent = fcmMessage({ id: 'y', title: 'T', body: 'B', level: 'danger' });
  assert.equal(urgent.message.android.notification.channel_id, 'safelink_urgentes');
  const attention = fcmMessage({ id: 'z', title: 'T', body: 'B', level: 'attention' });
  assert.equal(attention.message.android.notification.channel_id, 'safelink_alertes');
});

test('compte de service : jeton RS256 vérifiable, puis envoi FCM', async () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const account = {
    client_email: 'envoi@safelink.iam.gserviceaccount.com',
    project_id: 'safelink-bf',
    private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }),
  };
  const jwt = await serviceAccountAssertion(account, 1_800_000_000);
  const [h, c, s] = jwt.split('.');
  const verifier = createVerify('RSA-SHA256');
  verifier.update(`${h}.${c}`);
  assert.ok(verifier.verify(publicKey, Buffer.from(s, 'base64url')));
  const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
  assert.equal(claims.scope, 'https://www.googleapis.com/auth/firebase.messaging');

  const calls = [];
  const fetchFn = async (url, init) => {
    calls.push([url, init]);
    if (url.includes('oauth2')) return { ok: true, json: async () => ({ access_token: 'jeton' }) };
    return { ok: true, json: async () => ({}) };
  };
  const ok = await sendToAll({ id: 'a1', title: 'T', body: 'B' }, account, fetchFn, 1_800_000_000);
  assert.equal(ok, true);
  assert.equal(calls[1][0], 'https://fcm.googleapis.com/v1/projects/safelink-bf/messages:send');
  assert.equal(calls[1][1].headers.authorization, 'Bearer jeton');
  assert.equal(JSON.parse(calls[1][1].body).message.notification.title, 'T');
});

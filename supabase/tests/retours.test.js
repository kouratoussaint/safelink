import assert from 'node:assert/strict';
import { test } from 'node:test';

import { allowedFor, parseAdminAction, validateFeedback } from '../functions/_shared/signalements.js';

const base = {
  kind: 'lien',
  level: 'danger',
  direction: 'faux_positif',
  sites: ['Orange.bf', 'orange.bf'],
  codes: ['URL_BRAND_LOOKALIKE'],
  rules: ['2026.12.1'],
  installation: 'c'.repeat(32),
  app_version: '0.1.0',
};

test('retour « résultat faux » : seulement des noms de sites et des codes', () => {
  const r = validateFeedback({ ...base, comment: 'C’est le vrai site, appelez le 70 12 34 56' });
  assert.equal(r.ok, true);
  assert.deepEqual(r.value.sites, ['orange.bf']);
  assert.equal(r.value.comment.includes('70 12 34 56'), false);
  // Jamais un lien entier ni un message.
  assert.equal(validateFeedback({ ...base, sites: ['https://orange.bf/x?id=1'] }).error, 'SITES');
  assert.equal(validateFeedback({ ...base, direction: 'peut-etre' }).error, 'DIRECTION');
  assert.equal(validateFeedback({ ...base, kind: 'photo' }).error, 'KIND');
  // Identifiant d'appli (APK) accepté comme « site ».
  assert.equal(validateFeedback({ ...base, kind: 'apk', sites: ['com.wave.personal'] }).ok, true);
});

test('modération : retours et photos de profil, modérateurs compris', () => {
  const ID = '11111111-1111-1111-1111-111111111111';
  assert.equal(parseAdminAction({ action: 'retour_traiter', id: ID, note: 'Corrigé' }).value.note, 'Corrigé');
  assert.equal(parseAdminAction({ action: 'photo_retirer', id: ID }).ok, true);
  assert.equal(parseAdminAction({ action: 'photo_retirer', id: 'x' }).error, 'ID');
  assert.equal(allowedFor('moderateur', 'photo_retirer'), true);
  assert.equal(allowedFor('moderateur', 'retour_traiter'), true);
});

test('journal : retours et photos rangés avec leur cible', async () => {
  const { logEntry } = await import('../functions/_shared/signalements.js');
  const admin = { id: 'a', email: 'a@b.c' };
  const ID = '11111111-1111-1111-1111-111111111111';
  assert.equal(logEntry(admin, parseAdminAction({ action: 'retour_traiter', id: ID }).value).target_type, 'feedback');
  assert.equal(logEntry(admin, parseAdminAction({ action: 'photo_retirer', id: ID }).value).target_type, 'user');
  assert.equal(logEntry(admin, parseAdminAction({ action: 'reglage', key: 'maintenance', value: { active: false } }).value ?? { action: 'reglage', target: 'settings' }).target_type, null);
});

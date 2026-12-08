import assert from 'node:assert/strict';
import { test } from 'node:test';

import { allowedFor, logEntry, parseAdminAction, slugify } from '../functions/_shared/signalements.js';

const ID = '11111111-1111-1111-1111-111111111111';
const NOW = Date.parse('2026-12-08T22:00:00Z');

test('épingler et dater une alerte', () => {
  assert.equal(parseAdminAction({ action: 'epingler', id: ID, pinned: true }).value.pinned, true);
  assert.equal(parseAdminAction({ action: 'epingler', id: ID }).error, 'PINNED');
  const at = parseAdminAction({ action: 'expiration', id: ID, expires_at: '2026-12-15T00:00:00Z' }, NOW);
  assert.equal(at.value.expiresAt, '2026-12-15T00:00:00.000Z');
  assert.equal(parseAdminAction({ action: 'expiration', id: ID, expires_at: null }, NOW).value.expiresAt, null);
  // Passée ou trop lointaine : refusée.
  assert.equal(parseAdminAction({ action: 'expiration', id: ID, expires_at: '2026-12-01T00:00:00Z' }, NOW).error, 'DATE');
  assert.equal(parseAdminAction({ action: 'expiration', id: ID, expires_at: '2028-12-01T00:00:00Z' }, NOW).error, 'DATE');
});

test('arnaque du moment : identifiant tiré du titre, signes bornés', () => {
  const parsed = parseAdminAction({
    action: 'arnaque_enregistrer',
    title: 'Faux bonus Orange Money !',
    summary: 'Un SMS promet un bonus : ne composez aucun code.',
    signs: ['Un bonus inattendu', '  ', 'Un code à composer'],
    source: 'BCLCC, 8 décembre 2026',
  });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.scam.id, 'faux-bonus-orange-money');
  assert.deepEqual(parsed.value.scam.signs, ['Un bonus inattendu', 'Un code à composer']);
  assert.match(parsed.value.scam.since, /^\d{4}-\d{2}-\d{2}$/);
  assert.equal(slugify('Élection 2027 : faux SMS'), 'election-2027-faux-sms');
  assert.equal(slugify('2027 arnaque'), 'arnaque-2027-arnaque');
  assert.equal(
    parseAdminAction({ action: 'arnaque_enregistrer', title: 'Titre', summary: 'Un résumé assez long.', signs: Array(6).fill('x') }).error,
    'SIGNS',
  );
  assert.equal(parseAdminAction({ action: 'arnaque_retirer', id: 'faux-bonus' }).value.ids[0], 'faux-bonus');
  assert.equal(parseAdminAction({ action: 'arnaque_retirer', id: 'Faux Bonus' }).error, 'ID');
});

test('annonce : niveau, date de fin à venir', () => {
  const parsed = parseAdminAction(
    { action: 'annonce_enregistrer', title: 'Maintenance', body: 'Les alertes reviennent ce soir.', level: 'important', ends_at: '2026-12-09T08:00:00Z' },
    NOW,
  );
  assert.equal(parsed.value.announcement.level, 'important');
  assert.equal(parsed.value.announcement.id, null);
  assert.equal(parseAdminAction({ action: 'annonce_enregistrer', title: 'Titre', body: 'Un texte assez long.', level: 'urgent' }, NOW).error, 'LEVEL');
});

test('réglages à distance : forme vérifiée, administrateurs seulement', () => {
  const ok = parseAdminAction({ action: 'reglage', key: 'maintenance', value: { active: true, message: 'Retour à 20 h' } });
  assert.deepEqual(ok.value.setting, { active: true, message: 'Retour à 20 h' });
  assert.equal(parseAdminAction({ action: 'reglage', key: 'min_version', value: { build: 9 } }).value.setting.build, 9);
  assert.equal(parseAdminAction({ action: 'reglage', key: 'features', value: { signalements: true } }).error, 'SETTING');
  assert.equal(parseAdminAction({ action: 'reglage', key: 'tout', value: {} }).error, 'SETTING');
  assert.equal(allowedFor('moderateur', 'reglage'), false);
  assert.equal(allowedFor('moderateur', 'arnaque_enregistrer'), true);
  assert.equal(allowedFor('moderateur', 'epingler'), true);
  assert.equal(allowedFor('admin', 'reglage'), true);
  // Journal : cible « contenu » non typée (la table n'accepte que trois types).
  assert.equal(logEntry({ id: ID, email: 'a@b' }, ok.value).target_type, null);
});

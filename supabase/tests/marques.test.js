import assert from 'node:assert/strict';
import { test } from 'node:test';

import { allowedFor, normalizeSha256, parseAdminAction } from '../functions/_shared/signalements.js';

const SHA = 'AB:CD:' + 'ef:'.repeat(29) + '01';

test('marque : domaines, applis et empreintes vérifiés', () => {
  const r = parseAdminAction({
    action: 'marque_enregistrer',
    id: 'wave',
    name: 'Wave',
    category: 'money_transfer',
    domains: 'wave.com\nWAVE.com',
    android_apps: ['com.wave.business'],
    certificates: { 'com.wave.business': [SHA] },
    source: 'Relevé sur le téléphone du porteur (« Copier la fiche »)',
  });
  assert.equal(r.ok, true);
  assert.deepEqual(r.value.row.domains, ['wave.com']);
  assert.deepEqual(r.value.row.certificates['com.wave.business'], [normalizeSha256(SHA)]);
  assert.equal(r.value.table, 'official_brands');
  assert.equal(normalizeSha256(SHA).length, 64);
  // Empreinte pour une appli absente, source manquante, domaine invalide.
  const base = { action: 'marque_enregistrer', id: 'x', name: 'Banque X', category: 'bank', source: 'Site officiel de la banque' };
  assert.equal(parseAdminAction({ ...base, android_apps: ['com.a.b'], certificates: { 'com.c.d': [SHA] } }).error, 'CERTIFICATES');
  assert.equal(parseAdminAction({ ...base, domains: ['x.bf'], source: '' }).error, 'SOURCE');
  assert.equal(parseAdminAction({ ...base, domains: ['https://x.bf/'] }).error, 'DOMAINS');
  assert.equal(parseAdminAction({ ...base }).error, 'EMPTY');
  assert.equal(parseAdminAction({ ...base, domains: ['x.bf'], category: 'casino' }).error, 'CATEGORY');
});

test('marques : administrateurs seulement ; conseils et quiz : équipe', () => {
  assert.equal(allowedFor('moderateur', 'marque_enregistrer'), false);
  assert.equal(allowedFor('admin', 'marque_retirer'), true);
  assert.equal(allowedFor('moderateur', 'conseil_enregistrer'), true);
  assert.equal(allowedFor('moderateur', 'quiz_retirer'), true);
});

test('fiche de conseils et question du quiz', () => {
  const tip = parseAdminAction({
    action: 'conseil_enregistrer',
    title: 'Faux recrutement à l’armée',
    trap: 'On vous demande de payer pour être recruté.',
    signs: 'Paiement demandé\nNuméro inconnu',
    actions: ['Ne payez rien'],
    level: 'danger',
  });
  assert.equal(tip.ok, true);
  assert.equal(tip.value.row.id, 'faux-recrutement-a-l-armee');
  assert.deepEqual(tip.value.row.signs, ['Paiement demandé', 'Numéro inconnu']);
  assert.equal(parseAdminAction({ action: 'conseil_enregistrer', title: 'Abc', trap: 'Assez long ici', signs: [], actions: ['x y z'] }).error, 'SIGNS');

  const q = parseAdminAction({
    action: 'quiz_enregistrer',
    text: 'Un « agent » vous demande votre code secret.',
    scam: true,
    explain: 'Aucun agent ne demande votre code.',
  });
  assert.equal(q.ok, true);
  assert.equal(q.value.table, 'quiz_questions');
  assert.equal(parseAdminAction({ action: 'quiz_enregistrer', text: 'Question assez longue', explain: 'Explication longue', scam: 'oui' }).error, 'ANSWER');
  assert.equal(parseAdminAction({ action: 'quiz_retirer', id: 'Mauvais id' }).error, 'ID');
  assert.equal(parseAdminAction({ action: 'quiz_retirer', id: 'agent-code' }).value.table, 'quiz_questions');
});

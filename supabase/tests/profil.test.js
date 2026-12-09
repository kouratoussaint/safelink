import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  accountTopic,
  MAX_AVATAR_BYTES,
  parseAccountAction,
  EDITABLE_STATUSES,
  MAX_REPORT_EDITS,
  pointsMessage,
} from '../functions/_shared/signalements.js';

const USER = '33333333-3333-3333-3333-333333333333';
const png = (size) =>
  Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    Buffer.alloc(size, 1),
  ]).toString('base64');

test('« Bravo » : au compte seulement, points du barème', () => {
  const m = pointsMessage(USER).message;
  assert.equal(m.topic, `compte-${USER}`);
  assert.equal(accountTopic(USER), m.topic);
  assert.match(m.notification.body, /^\+10 points/);
  assert.equal(m.data.type, 'points');
  // Premier à signaler : +10 et +5.
  assert.match(pointsMessage(USER, { scout: true }).message.notification.body, /^\+15 points/);
  // Jamais de promesse.
  for (const word of ['sûr', 'garanti', '100']) {
    assert.equal(JSON.stringify(m).toLowerCase().includes(word), false, word);
  }
});

test('actions du compte : photo bornée, actions connues', () => {
  assert.equal(parseAccountAction({ action: 'photo', image: png(100) }).value.image.ext, 'png');
  assert.equal(parseAccountAction({ action: 'photo', image: png(MAX_AVATAR_BYTES) }).error, 'IMAGE');
  assert.equal(parseAccountAction({ action: 'photo' }).error, 'IMAGE');
  assert.equal(parseAccountAction({ action: 'retirer_photo' }).ok, true);
  assert.equal(parseAccountAction({ action: 'supprimer' }).ok, true);
  assert.equal(parseAccountAction({ action: 'tout_effacer' }).error, 'ACTION');
});

test('Mes signalements : modifier, archiver, supprimer', () => {
  const id = '11111111-1111-4111-8111-111111111111';
  const edit = parseAccountAction({
    action: 'modifier_signalement',
    id,
    motive: 'impersonation',
    comment: '  Reçu sur WhatsApp  ',
  });
  assert.equal(edit.ok, true);
  assert.equal(edit.value.comment, 'Reçu sur WhatsApp');
  assert.equal(
    parseAccountAction({ action: 'modifier_signalement', id, motive: 'x' }).error,
    'MOTIVE',
  );
  assert.equal(
    parseAccountAction({ action: 'modifier_signalement', id: 'abc', motive: 'other' }).error,
    'ID',
  );
  assert.equal(
    parseAccountAction({
      action: 'modifier_signalement',
      id,
      motive: 'other',
      comment: 'x'.repeat(501),
    }).error,
    'COMMENT',
  );
  assert.equal(parseAccountAction({ action: 'archiver_signalement', id }).value.archived, true);
  assert.equal(
    parseAccountAction({ action: 'archiver_signalement', id, archived: false }).value.archived,
    false,
  );
  assert.equal(parseAccountAction({ action: 'supprimer_signalement', id }).ok, true);
  assert.deepEqual(EDITABLE_STATUSES, ['pending', 'rejected']);
  assert.equal(MAX_REPORT_EDITS, 5);
});

test('profil : bio et ville bornées, vides acceptées', () => {
  const ok = parseAccountAction({ action: 'profil', bio: '  Vigilant  ', city: 'Ouagadougou' });
  assert.deepEqual(ok.value, { action: 'profil', bio: 'Vigilant', city: 'Ouagadougou' });
  assert.deepEqual(parseAccountAction({ action: 'profil' }).value, {
    action: 'profil',
    bio: null,
    city: null,
  });
  assert.equal(parseAccountAction({ action: 'profil', bio: 'x'.repeat(161) }).error, 'BIO');
  assert.equal(parseAccountAction({ action: 'profil', city: 'x'.repeat(61) }).error, 'CITY');
});

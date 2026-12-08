import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  accountTopic,
  MAX_AVATAR_BYTES,
  parseAccountAction,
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

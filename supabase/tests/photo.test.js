import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  decodeImage,
  MAX_IMAGE_BYTES,
  parseAdminAction,
  validateReport,
} from '../functions/_shared/signalements.js';

const ID = '11111111-1111-1111-1111-111111111111';
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.alloc(200, 1),
]).toString('base64');
const photo = {
  kind: 'photo',
  element: 'Envoyez 5 000 F au 70 12 34 56',
  level: 'danger',
  motive: 'mobile_money',
  installation: 'b'.repeat(32),
  image: png,
};

test('capture : PNG ou JPEG seulement, taille bornée', () => {
  assert.equal(decodeImage(png).type, 'image/png');
  const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(100)]);
  assert.equal(decodeImage(jpeg.toString('base64')).ext, 'jpg');
  assert.equal(decodeImage(Buffer.alloc(200, 7).toString('base64')).ok, false);
  assert.equal(decodeImage('pas du base64 !').ok, false);
  assert.equal(decodeImage(null).ok, false);
  const big = Buffer.concat([Buffer.from(png, 'base64'), Buffer.alloc(MAX_IMAGE_BYTES)]);
  assert.equal(decodeImage(big.toString('base64')).ok, false);
});

test('signalement « photo » : capture obligatoire, texte masqué', () => {
  const r = validateReport(photo);
  assert.equal(r.ok, true);
  assert.equal(r.image.type, 'image/png');
  assert.equal(r.value.kind, 'photo');
  assert.equal(r.value.element, 'Envoyez 5 000 F au •• •• •• 56');
  assert.equal('image' in r.value, false);
  assert.equal(validateReport({ ...photo, image: undefined }).error, 'IMAGE');
  // Pas de capture jointe à un autre type de signalement.
  assert.equal(
    validateReport({ ...photo, kind: 'phone', element: '70123456' }).error,
    'IMAGE',
  );
});

test('valider une photo : capture publiée sauf « sans_image »', () => {
  assert.equal(parseAdminAction({ action: 'valider', id: ID }).value.withImage, true);
  assert.equal(
    parseAdminAction({ action: 'valider', id: ID, sans_image: true }).value.withImage,
    false,
  );
  // Pas d'alerte « photo » écrite à la main (aucune capture).
  assert.equal(
    parseAdminAction({
      action: 'creer',
      kind: 'photo',
      element: 'x',
      title: 'Titre',
      body: 'Un texte assez long.',
    }).error,
    'KIND',
  );
});

test('texte d’une capture corrigé : masqué, 500 caractères au plus (14/12/2026)', async () => {
  const { parseAccountAction, photoText } = await import('../functions/_shared/signalements.js');
  assert.equal(photoText('  Faux   compte : appelez le 70 12 34 56  '), 'Faux compte : appelez le •• •• •• 56');
  assert.equal(photoText(''), null);
  assert.equal(photoText(undefined), null);
  assert.equal(photoText('x'.repeat(501)), undefined);
  // À la publication, par l'équipe.
  const ok = parseAdminAction({ action: 'valider', id: ID, texte: 'Faux compte qui promet un bonus' });
  assert.equal(ok.value.text, 'Faux compte qui promet un bonus');
  assert.equal(parseAdminAction({ action: 'valider', id: ID }).value.text, null);
  assert.equal(parseAdminAction({ action: 'valider', id: ID, texte: 'x'.repeat(600) }).error, 'TEXT');
  // Dans « Mes signalements › Modifier ».
  const edit = parseAccountAction({
    action: 'modifier_signalement',
    id: ID,
    motive: 'impersonation',
    texte: 'Écrivez à faux@exemple.com',
  });
  assert.equal(edit.value.text, 'Écrivez à •••@•••');
  assert.equal(
    parseAccountAction({ action: 'modifier_signalement', id: ID, motive: 'other', texte: 5 }).error,
    'TEXT',
  );
});

import assert from 'node:assert/strict';
import { test } from 'node:test';

import { allowedFor, imageFields, parseAdminAction } from '../functions/_shared/signalements.js';

// Lot 5b des « Retours du 09/12 » : une image (facultative) pour chaque
// contenu, avec sa description lue à voix haute.

const PATH = '22222222-2222-2222-2222-222222222222.jpg';
const ID = '11111111-1111-1111-1111-111111111111';
const PNG = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.alloc(100),
]).toString('base64');

test('image d’un contenu : chemin tiré au sort, description obligatoire', () => {
  assert.deepEqual(imageFields({}), { image_path: null, image_alt: null });
  assert.deepEqual(imageFields({ image_path: PATH, image_alt: ' Un faux SMS ' }), {
    image_path: PATH,
    image_alt: 'Un faux SMS',
  });
  assert.equal(imageFields({ image_path: PATH }).error, 'IMAGE_ALT');
  assert.equal(imageFields({ image_path: '../avatars/x.png', image_alt: 'Une image' }).error, 'IMAGE');
  assert.deepEqual(imageFields({}, { optional: true }), {});
});

test('chaque contenu garde son image', () => {
  const image = { image_path: PATH, image_alt: 'Capture du faux SMS' };
  const scam = parseAdminAction({
    action: 'arnaque_enregistrer',
    title: 'Fausse vente de motos',
    summary: 'On demande des frais d’inscription par WhatsApp.',
    ...image,
  });
  assert.equal(scam.value.scam.image_path, PATH);
  const tip = parseAdminAction({
    action: 'conseil_enregistrer',
    title: 'Code secret',
    trap: 'Un faux agent demande le code reçu par SMS.',
    signs: ['Un appel inattendu'],
    actions: ['Ne donnez jamais le code'],
    ...image,
  });
  assert.equal(tip.value.row.image_alt, 'Capture du faux SMS');
  const quiz = parseAdminAction({
    action: 'quiz_enregistrer',
    text: 'Ce message est-il une arnaque ?',
    scam: true,
    explain: 'On vous demande un code : arnaque.',
    ...image,
  });
  assert.equal(quiz.value.row.image_path, PATH);
  const announcement = parseAdminAction({
    action: 'annonce_enregistrer',
    title: 'Nouveauté',
    body: 'Vérifiez vos applis chaque mois.',
    ...image,
  });
  assert.equal(announcement.value.announcement.image_path, PATH);
  // Sans image : la colonne est vidée (l'ancienne image sera effacée).
  const none = parseAdminAction({
    action: 'arnaque_enregistrer',
    title: 'Fausse vente de motos',
    summary: 'On demande des frais d’inscription par WhatsApp.',
  });
  assert.equal(none.value.scam.image_path, null);
});

test('alerte écrite à la main : image à la création, inchangée si absente', () => {
  const created = parseAdminAction({
    action: 'creer',
    kind: 'phone',
    element: '70 12 34 56',
    title: 'Faux agent',
    body: 'Il demande votre code secret.',
    image_path: PATH,
    image_alt: 'Capture de l’appel',
  });
  assert.equal(created.value.image_path, PATH);
  const edited = parseAdminAction({ action: 'modifier', id: ID, title: 'Faux agent Orange' });
  assert.equal(Object.hasOwn(edited.value, 'image_path'), false);
  const removed = parseAdminAction({ action: 'modifier', id: ID, image_path: null });
  assert.equal(removed.value.image_path, null);
});

test('envoi d’une image : PNG ou JPEG, dossier connu, équipe', () => {
  const sent = parseAdminAction({ action: 'image_envoyer', image: PNG });
  assert.equal(sent.ok, true);
  assert.equal(sent.value.bucket, 'contenus');
  assert.equal(sent.value.image.ext, 'png');
  assert.equal(parseAdminAction({ action: 'image_envoyer', image: PNG, dossier: 'alertes' }).value.bucket, 'alertes');
  assert.equal(parseAdminAction({ action: 'image_envoyer', image: PNG, dossier: 'avatars' }).error, 'BUCKET');
  assert.equal(parseAdminAction({ action: 'image_envoyer', image: 'pas une image' }).error, 'IMAGE');
  assert.equal(allowedFor('moderateur', 'image_envoyer'), true);
});

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { logEntry, normalizeElement, parseAdminAction } from '../functions/_shared/signalements.js';

const ID = '11111111-1111-1111-1111-111111111111';

test('actions inconnues ou sans identifiant refusées', () => {
  assert.deepEqual(parseAdminAction({ action: 'effacer_tout' }), { ok: false, error: 'ACTION' });
  assert.deepEqual(parseAdminAction({ action: 'retirer', id: 'abc' }), { ok: false, error: 'ID' });
  assert.deepEqual(parseAdminAction(null), { ok: false, error: 'BODY' });
});

test('refuser en lot : identifiants dédoublonnés, note gardée', () => {
  const parsed = parseAdminAction({ action: 'refuser', ids: [ID, ID], note: '  Doublon  ' });
  assert.equal(parsed.ok, true);
  assert.deepEqual(parsed.value.ids, [ID]);
  assert.equal(parsed.value.note, 'Doublon');
  assert.equal(parseAdminAction({ action: 'refuser', ids: [] }).ok, false);
});

test('valider : titre et texte facultatifs, mais bornés', () => {
  const ok = parseAdminAction({ action: 'valider', id: ID, notifier: true });
  assert.equal(ok.value.notify, true);
  assert.equal(ok.value.title, null);
  assert.equal(parseAdminAction({ action: 'valider', id: ID, title: 'x' }).error, 'TITLE');
  assert.equal(parseAdminAction({ action: 'valider', id: ID, level: 'sûr' }).error, 'LEVEL');
});

test('créer une alerte : élément normalisé, titre et texte obligatoires', () => {
  const parsed = parseAdminAction({
    action: 'creer',
    kind: 'link',
    element: 'faux-bonus.top/gain?id=42',
    title: 'Faux bonus',
    body: 'Un faux site promet un bonus : ne payez rien.',
    notifier: true,
  });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.element, 'https://faux-bonus.top/gain');
  assert.equal(parsed.value.level, 'danger');
  assert.equal(parsed.value.notify, true);
  assert.equal(parseAdminAction({ action: 'creer', kind: 'link', element: 'a.bf', title: 'Titre' }).error, 'BODY');
  assert.equal(normalizeElement('phone', '70 12 34 56'), '70123456');
  assert.equal(normalizeElement('phone', '12'), null);
});

test('rôle : booléen exigé ; journal avec la cible', () => {
  assert.equal(parseAdminAction({ action: 'role', id: ID }).error, 'ROLE');
  const parsed = parseAdminAction({ action: 'role', id: ID, admin: true });
  const entry = logEntry({ id: 'a', email: 'admin@x.bf' }, parsed.value, { admin: true });
  assert.deepEqual(entry, {
    admin_id: 'a',
    admin_email: 'admin@x.bf',
    action: 'role',
    target_type: 'user',
    target_id: ID,
    detail: { admin: true },
  });
});

test('alerte d’un signalement : extrait et indices gardés pour l’affichage', async () => {
  const { alertFromReport } = await import('../functions/_shared/signalements.js');
  const alert = alertFromReport({
    id: 'r',
    kind: 'message',
    element: 'Maman c’est moi, envoie •• •• •• 48',
    excerpt: 'Maman c’est moi',
    signals: ['MSG_FAKE_RELATIVE', 'MSG_MONEY_ASK'],
    motive: 'impersonation',
    level: 'danger',
  });
  assert.equal(alert.excerpt, 'Maman c’est moi');
  assert.deepEqual(alert.signals, ['MSG_FAKE_RELATIVE', 'MSG_MONEY_ASK']);
  assert.equal(alert.level, 'danger');
});

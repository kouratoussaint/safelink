import { test } from 'node:test';
import assert from 'node:assert/strict';
import { logEntry, normalizeElement, parseAdminAction, reviewedMessage } from '../functions/_shared/signalements.js';

const ID = '11111111-1111-1111-1111-111111111111';

test('actions inconnues ou sans identifiant refusées', () => {
  assert.deepEqual(parseAdminAction({ action: 'effacer_tout' }), { ok: false, error: 'ACTION' });
  assert.deepEqual(parseAdminAction({ action: 'retirer', id: 'abc' }), { ok: false, error: 'ID' });
  assert.deepEqual(parseAdminAction(null), { ok: false, error: 'BODY' });
});

test('refuser avec un motif : motifs connus seulement', () => {
  const parsed = parseAdminAction({ action: 'refuser', id: ID, motif: 'duplicate' });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.value.reason, 'duplicate');
  assert.equal(parseAdminAction({ action: 'refuser', id: ID }).value.reason, null);
  assert.equal(parseAdminAction({ action: 'refuser', id: ID, motif: 'nimporte' }).error, 'REASON');
  const message = reviewedMessage(ID);
  assert.equal(message.message.topic, `compte-${ID}`);
  assert.equal(message.message.data.type, 'examen');
  for (const word of ['sûr', 'garanti', '100']) {
    assert.doesNotMatch(message.message.notification.body, new RegExp(word));
  }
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

test('rôles : modérateur pour les signalements et les alertes seulement', async () => {
  const { allowedFor } = await import('../functions/_shared/signalements.js');
  for (const action of ['valider', 'refuser', 'note', 'creer', 'retirer', 'notifier']) {
    assert.equal(allowedFor('moderateur', action), true, action);
  }
  for (const action of ['role', 'bloquer', 'debloquer', 'supprimer_compte']) {
    assert.equal(allowedFor('moderateur', action), false, action);
    assert.equal(allowedFor('admin', action), true, action);
  }
  assert.equal(allowedFor(undefined, 'valider'), false);
  assert.equal(allowedFor('admin', 'effacer_tout'), false);
});

test('changer de rôle : administrateur, modérateur ou aucun', () => {
  const ID2 = '22222222-2222-2222-2222-222222222222';
  assert.equal(parseAdminAction({ action: 'role', id: ID2, role: 'moderateur' }).value.role, 'moderateur');
  assert.equal(parseAdminAction({ action: 'role', id: ID2, role: 'aucun' }).value.role, 'aucun');
  assert.equal(parseAdminAction({ action: 'role', id: ID2, role: 'roi' }).error, 'ROLE');
  // Ancienne console : booléen « admin ».
  assert.equal(parseAdminAction({ action: 'role', id: ID2, admin: false }).value.role, 'aucun');
  assert.equal(parseAdminAction({ action: 'role', id: ID2 }).error, 'ROLE');
});

test('connexion récente exigée pour les actions sensibles', async () => {
  const { needsReauth, lastSignIn } = await import('../functions/_shared/signalements.js');
  const token = (amr) => `x.${Buffer.from(JSON.stringify({ amr })).toString('base64url')}.y`;
  const now = 1_800_000_000;
  const recent = token([{ method: 'password', timestamp: now - 60 }]);
  const old = token([{ method: 'password', timestamp: now - 3600 }]);
  assert.equal(lastSignIn(recent), now - 60);
  assert.equal(needsReauth('role', recent, now), false);
  assert.equal(needsReauth('role', old, now), true);
  assert.equal(needsReauth('supprimer_compte', 'abc', now), true);
  // Les autres actions ne demandent rien.
  assert.equal(needsReauth('valider', old, now), false);
});

test('arnaque programmée, annonce en brouillon', () => {
  const later = new Date(Date.now() + 86_400_000).toISOString();
  const scam = parseAdminAction({
    action: 'arnaque_enregistrer',
    title: 'Faux recrutement',
    summary: 'On vous demande de payer une formation.',
    publish_at: later,
  });
  assert.equal(scam.ok, true);
  assert.equal(scam.value.scam.publish_at, later);
  assert.equal(parseAdminAction({
    action: 'arnaque_enregistrer', title: 'Faux recrutement',
    summary: 'On vous demande de payer une formation.', publish_at: '2020-01-01T00:00:00Z',
  }).error, 'DATE');
  const draft = parseAdminAction({
    action: 'annonce_enregistrer',
    title: 'Mise à jour',
    body: 'Une nouvelle version arrive bientôt.',
    published: false,
    starts_at: later,
  });
  assert.equal(draft.value.announcement.published, false);
  assert.equal(draft.value.announcement.starts_at, later);
});

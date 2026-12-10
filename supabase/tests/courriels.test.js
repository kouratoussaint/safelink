import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import {
  brevoBody,
  CONFIRMATION_STEPS,
  crossesStep,
  MAIL_EVENTS,
  mailContent,
  parseMailSettings,
  parseSender,
  renderMail,
} from '../functions/_shared/courriels.js';
import { allowedFor, parseAdminAction } from '../functions/_shared/signalements.js';

const migration = readFileSync(
  new URL('../migrations/20261209200000_courriels_equipe.sql', import.meta.url),
  'utf8',
);

test('chaque évènement a un e-mail, sans promesse de sécurité', () => {
  for (const kind of [...MAIL_EVENTS, 'essai']) {
    const mail = renderMail(kind, { kind: 'link', level: 'danger', confirmations: 50 }, '2026-12-09T22:15:00Z');
    assert.ok(mail, kind);
    assert.ok(mail.subject.length > 5 && mail.subject.length < 90, kind);
    assert.match(mail.html, /^<!DOCTYPE html>/);
    assert.match(mail.text, /Paramètres › Console/);
    for (const word of ['sûr', 'garanti', '100 %', 'sans danger']) {
      assert.equal(mail.text.toLowerCase().includes(word), false, `${kind} : ${word}`);
    }
  }
  assert.equal(renderMail('inconnu', {}), null);
});

test('liens rendus non cliquables, HTML échappé', () => {
  const mail = renderMail('signalement', {
    kind: 'link',
    element: 'https://orange-money.top/gain',
    excerpt: '<script>x</script>',
  });
  assert.match(mail.text, /orange-money\[\.\]top\/gain/);
  assert.equal(mail.text.includes('https://'), false);
  const html = renderMail('signalement', { kind: 'message', excerpt: '<b>gros</b>' }).html;
  assert.equal(html.includes('<b>gros</b>'), false);
  assert.match(html, /&lt;b&gt;gros/);
});

test('heure de Ouagadougou en français', () => {
  assert.match(renderMail('essai', {}, '2026-12-09T22:05:00Z').text, /Le 9 décembre 2026 à 22 h 05/);
});

test('paliers de « Je l\'ai reçu aussi »', () => {
  assert.equal(crossesStep(9, 10), true);
  assert.equal(crossesStep(10, 11), false);
  assert.equal(crossesStep(49, 50), true);
  assert.equal(crossesStep(1999, 2000), true);
  assert.equal(crossesStep(2000, 2001), false);
  // Mêmes paliers dans la migration.
  assert.match(migration, new RegExp(`array\\[${CONFIRMATION_STEPS.join(', ')}\\]`));
});

test('réglage de la console', () => {
  assert.deepEqual(parseMailSettings({ recipients: 'equipe', events: ['retour', 'signalement'] }), {
    ok: true,
    value: { recipients: 'equipe', events: ['signalement', 'retour'] },
  });
  assert.equal(parseMailSettings({ recipients: 'tous', events: [] }).ok, false);
  assert.equal(parseMailSettings({ recipients: 'admin', events: ['pistage'] }).ok, false);
  // Les évènements par défaut de la migration sont ceux de la console.
  for (const e of MAIL_EVENTS) assert.match(migration, new RegExp(`'${e}'`));
});

test('actions de la console : administrateurs seulement', () => {
  const regler = parseAdminAction({ action: 'courriels_regler', recipients: 'admin', events: ['signalement'] });
  assert.equal(regler.ok, true);
  assert.deepEqual(regler.value.mail, { recipients: 'admin', events: ['signalement'] });
  assert.equal(parseAdminAction({ action: 'courriels_essai' }).ok, true);
  for (const a of ['courriels_regler', 'courriels_essai']) {
    assert.equal(allowedFor('admin', a), true);
    assert.equal(allowedFor('moderateur', a), false);
  }
});

test('envoi par Brevo', () => {
  assert.deepEqual(parseSender('SafeLink <alertes@fasosoft.com>'), { name: 'SafeLink', email: 'alertes@fasosoft.com' });
  assert.deepEqual(parseSender(''), { name: 'SafeLink', email: 'kouratoussaint0@gmail.com' });
  const mail = renderMail('essai', { email: 'a@b.c' });
  const body = brevoBody(mail, ['x@y.z', 'w@y.z'], parseSender(''));
  assert.deepEqual(body.to, [{ email: 'x@y.z' }, { email: 'w@y.z' }]);
  assert.equal(body.subject, mail.subject);
});

test('le modérateur ne reçoit pas sa propre action, adresses masquées', () => {
  assert.match(migration, /p_exclure is null or u\.id <> p_exclure/);
  assert.match(migration, /courriel_masque\(new\.email\)/);
  assert.match(migration, /courriel_masque\(old\.email\)/);
  assert.ok(mailContent('compte_cree', { provider: 'google' }).intro.includes('Google'));
});

test('un réglage pour l\'administrateur, un pour les modérateurs', () => {
  const second = readFileSync(
    new URL('../migrations/20261210090000_courriels_par_public.sql', import.meta.url),
    'utf8',
  );
  // Mêmes évènements connus que la console.
  for (const e of MAIL_EVENTS) assert.match(second, new RegExp(`'${e}'`));
  assert.match(second, /p_kind = any \(s\.events\)/);
  assert.match(second, /p_kind = any \(s\.moderator_events\)/);
  assert.match(second, /if not public\.is_admin\(\)/);
});

test('notification de l’équipe : titre et phrase de l’e-mail, sans détail', async () => {
  const { teamPushMessage } = await import('../functions/_shared/courriels.js');
  const m = teamPushMessage('abc', 'signalement', { kind: 'link', level: 'danger', element: 'faux.top' });
  assert.equal(m.message.topic, 'compte-abc');
  assert.equal(m.message.data.type, 'equipe');
  assert.equal(m.message.android.notification.channel_id, 'safelink_equipe');
  assert.doesNotMatch(JSON.stringify(m.message.notification), /faux\.top/);
  assert.equal(teamPushMessage('abc', 'inconnu'), null);
});

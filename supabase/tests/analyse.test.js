import assert from 'node:assert/strict';
import { test } from 'node:test';

import { MAX_ANALYSIS_CHARS, parseAnalysis, validateReport } from '../functions/_shared/signalements.js';

// Signalement complet (15/12/2026) : l'analyse vue par la personne part avec.
const base = {
  kind: 'link',
  element: 'https://faux.top/a',
  level: 'danger',
  motive: 'fake_site',
  installation: 'a'.repeat(32),
};

test('analyse jointe : gardée, masquée, sans clés inconnues', () => {
  const checked = validateReport({
    ...base,
    analyse: {
      at: '2026-12-15T07:30:00Z',
      version: '0.3.0 (abc1234)',
      level: 'danger',
      summary: 'Ce lien mène vers un faux site.',
      reasons: [
        { title: 'Imite Orange Money', detail: 'Écrivez au 70 12 34 56 ou à faux@ex.com', severity: 'high', pirate: 1 },
        { title: '', detail: 'vide' },
        'texte',
      ],
      phrases: [{ text: 'Envoyez 5 000 F', meaning: 'Demande d’argent', severity: 'medium' }],
      links: [{ url: 'orange-money-bonus.top/connexion', level: 'danger', summary: 'Page qui demande le code' }],
      ai: { level: 'danger', summary: 'Faux site.', points: ['a', 'b', 'c', 'd'], advice: ['N’ouvrez pas'], at: 'pas une date' },
      secret: 'jamais',
    },
  });
  assert.ok(checked.ok);
  const a = checked.value.analysis;
  assert.equal(a.v, 1);
  assert.equal(a.at, '2026-12-15T07:30:00.000Z');
  assert.equal(a.reasons.length, 1);
  assert.deepEqual(a.reasons[0], {
    title: 'Imite Orange Money',
    detail: 'Écrivez au •• •• •• 56 ou à •••@•••',
    severity: 'high',
  });
  assert.equal(a.phrases[0].meaning, 'Demande d’argent');
  assert.equal(a.links[0].level, 'danger');
  assert.equal(a.ai.points.length, 3);
  assert.equal(a.ai.at, null);
  assert.equal(a.secret, undefined);
});

test('analyse absente, refusée ou trop grande', () => {
  assert.equal(validateReport(base).value.analysis, null);
  assert.equal(validateReport({ ...base, analyse: [1] }).error, 'ANALYSIS');
  assert.equal(validateReport({ ...base, analyse: 'texte' }).error, 'ANALYSIS');
  assert.equal(parseAnalysis({ reasons: Array(20).fill({ title: 'x'.repeat(200), detail: 'y'.repeat(500) }) }).reasons.length, 12);
  const huge = { summary: 'x'.repeat(MAX_ANALYSIS_CHARS * 3) };
  assert.equal(parseAnalysis(huge), undefined);
  // Un avis de l'IA vide n'est pas gardé.
  assert.equal(parseAnalysis({ ai: { level: 'danger' } }).ai, null);
});

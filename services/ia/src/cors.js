// En-têtes CORS du relais pour SafeLink Web (ADR 0042, lot W4) : seul le
// site de FasoSoft peut l'appeler depuis un navigateur. L'appli Android
// n'envoie pas d'origine.

export const ORIGINES = ['https://fasosoft.com', 'https://www.fasosoft.com'];

/** Origine autorisée de [requete], ou `null`. */
export function origineDe(requete) {
  const origine = requete.headers.get('origin');
  return origine !== null && ORIGINES.includes(origine) ? origine : null;
}

/** Réponse à la demande préalable du navigateur. */
export function prealable(requete) {
  const origine = origineDe(requete);
  if (origine === null) {
    return new Response(null, { status: 403, headers: { vary: 'Origin' } });
  }
  return new Response(null, {
    status: 204,
    headers: {
      'access-control-allow-origin': origine,
      'access-control-allow-methods': 'POST, OPTIONS',
      'access-control-allow-headers': 'content-type, x-safelink',
      'access-control-max-age': '86400',
      vary: 'Origin',
    },
  });
}

/** En-têtes à ajouter à une réponse pour [requete]. */
export function entetesCors(requete) {
  const origine = origineDe(requete);
  return origine === null ? {} : { 'access-control-allow-origin': origine, vary: 'Origin' };
}

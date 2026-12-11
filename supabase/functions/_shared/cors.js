// En-têtes CORS de SafeLink Web (ADR 0042, lot W4) : le site
// https://fasosoft.com/projets/safelink/app/ appelle les fonctions depuis
// le navigateur. Seules les origines de FasoSoft sont acceptées ; l'appli
// Android n'envoie pas d'origine et n'est pas concernée. Le navigateur
// n'envoie jamais de cookie (pas de `allow-credentials`).

/** Origines du site. */
export const WEB_ORIGINS = ['https://fasosoft.com', 'https://www.fasosoft.com'];

/** En-têtes que l'appli envoie aux fonctions. */
export const ALLOWED_HEADERS = 'authorization, apikey, content-type, x-client-info';

/** Origine autorisée de [request], ou `null`. */
export function allowedOrigin(request, origins = WEB_ORIGINS) {
  const origin = request.headers.get('origin');
  return origin !== null && origins.includes(origin) ? origin : null;
}

/** Enveloppe [handler] : répond aux demandes préalables (OPTIONS) du
 * navigateur et ajoute l'origine autorisée aux réponses. */
export function withCors(handler, origins = WEB_ORIGINS) {
  return async (request) => {
    const origin = allowedOrigin(request, origins);
    if (request.method === 'OPTIONS') {
      if (origin === null) {
        return new Response(null, { status: 403, headers: { vary: 'Origin' } });
      }
      return new Response(null, {
        status: 204,
        headers: {
          'access-control-allow-origin': origin,
          'access-control-allow-methods': 'POST, OPTIONS',
          'access-control-allow-headers': ALLOWED_HEADERS,
          'access-control-max-age': '86400',
          vary: 'Origin',
        },
      });
    }
    const response = await handler(request);
    if (origin === null) return response;
    const headers = new Headers(response.headers);
    headers.set('access-control-allow-origin', origin);
    headers.append('vary', 'Origin');
    return new Response(response.body, {
      status: response.status,
      statusText: response.statusText,
      headers,
    });
  };
}

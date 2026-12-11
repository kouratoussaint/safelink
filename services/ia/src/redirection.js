// Liens raccourcis vus par SafeLink Web (ADR 0042, lot W4) : dans un
// navigateur, la page ne peut pas lire une redirection sans la suivre. Le
// relais pose donc la question au raccourcisseur (bit.ly, tinyurl.com…) à
// la place du téléphone : une seule demande, la redirection est lue et
// jamais suivie, la destination n'est jamais contactée. Seuls les
// raccourcisseurs connus de l'appli sont acceptés ; rien n'est gardé.

/** Raccourcisseurs : copie de `UrlRules.shorteners` du moteur (un test
 * vérifie qu'elles restent identiques). */
export const RACCOURCISSEURS = [
  'app.link', 'bit.do', 'bit.ly', 'buff.ly', 'cutt.ly', 'goo.gl', 'is.gd',
  'lnkd.in', 'onelink.me', 'onelink.to', 'ow.ly', 'rb.gy', 'rebrand.ly',
  's.id', 'shorturl.at', 't.co', 't.ly', 'tiny.cc', 'tinyurl.com', 'urlz.fr',
  'v.gd',
];

/** Navigateur d'un téléphone Android, comme l'appli
 * (`ShortLinkResolver.androidBrowser`) : la destination qu'aurait le
 * téléphone de l'utilisateur. */
export const NAVIGATEUR_ANDROID =
  'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
  + '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

const LONGUEUR_MAX = 2048;

/** Vrai si [hote] est un raccourcisseur connu ou l'un de ses
 * sous-domaines (liens `xyz.app.link`). */
export function estRaccourcisseur(hote) {
  const h = hote.toLowerCase().replace(/\.$/, '');
  return RACCOURCISSEURS.some((d) => h === d || h.endsWith(`.${d}`));
}

/** Lit `{v: 1, url}` : adresse HTTPS d'un raccourcisseur, sans
 * identifiants ni port. */
export function lireRedirection(corps) {
  if (corps === null || typeof corps !== 'object' || corps.v !== 1) {
    return { ok: false, erreur: 'FORME' };
  }
  const texte = corps.url;
  if (typeof texte !== 'string' || texte.length === 0 || texte.length > LONGUEUR_MAX) {
    return { ok: false, erreur: 'URL' };
  }
  let url;
  try {
    url = new URL(texte);
  } catch {
    return { ok: false, erreur: 'URL' };
  }
  if (url.protocol !== 'https:' || url.username || url.password || url.port) {
    return { ok: false, erreur: 'URL' };
  }
  if (!estRaccourcisseur(url.hostname)) return { ok: false, erreur: 'HOTE' };
  return { ok: true, url: url.href };
}

/** Pose la question au raccourcisseur : statut et adresse de redirection,
 * sans la suivre ni lire la page. */
export async function redirectionDe(url, fetchImpl = fetch, delaiMs = 6000) {
  const reponse = await fetchImpl(url, {
    method: 'GET',
    redirect: 'manual',
    headers: { 'user-agent': NAVIGATEUR_ANDROID, accept: 'text/html' },
    signal: AbortSignal.timeout(delaiMs),
  });
  try {
    await reponse.body?.cancel();
  } catch {
    // Corps déjà fermé.
  }
  const location = reponse.headers.get('location');
  return {
    statut: reponse.status,
    location: location && location.length <= LONGUEUR_MAX ? location : null,
  };
}

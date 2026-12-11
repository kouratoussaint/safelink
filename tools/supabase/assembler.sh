#!/usr/bin/env bash
# Assemble une fonction Supabase en un seul fichier (esbuild, version
# épinglée) : index.ts et le code partagé de _shared/ qu'elle utilise,
# sans les types. C'est ce fichier qui est déployé (connecteur Supabase,
# nom « index.ts », sans vérification JWT par la passerelle).
#
#   tools/supabase/assembler.sh confirmer > /tmp/confirmer.js
set -euo pipefail
nom="${1:?nom de la fonction}"
racine="$(cd "$(dirname "$0")/../.." && pwd)"
source="$racine/supabase/functions/$nom/index.ts"
test -f "$source"
printf '// Fonction « %s » (SafeLink) : un seul fichier assemblé par esbuild\n' "$nom"
printf '// depuis supabase/functions/%s/index.ts et _shared/ (dépôt\n' "$nom"
printf '// kouratoussaint/safelink, tools/supabase/assembler.sh).\n\n'
npx --yes esbuild@0.25.12 "$source" --bundle --format=esm --platform=neutral \
  --legal-comments=none --log-level=error

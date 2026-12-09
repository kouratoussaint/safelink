"""Construit index.html (page de présentation, un seul fichier) à partir de
index.template.html, des captures (img/), des polices (fonts/) et des
illustrations de l'appli."""
import base64, pathlib, re, sys

here = pathlib.Path(__file__).resolve().parent
root = here.parents[2]  # racine du dépôt
ill = root / 'app/assets/illustrations'
mark = root / 'app/assets/brand/safelink_mark_on_light.svg'
play = 'https://play.google.com/store/apps/details?id=com.fasosoft.safelink'

def uri(path, mime):
    return f'data:{mime};base64,' + base64.b64encode(path.read_bytes()).decode()

html = (here / 'index.template.html').read_text(encoding='utf-8')
html = html.replace('{{play_url}}', play)
html = html.replace('{{mark_uri}}', uri(mark, 'image/svg+xml'))
# --apercu : un seul fichier (images et polices incluses), pour relire la
# page ; sinon index.html renvoie aux dossiers img/ et fonts/, à copier à
# côté sur le site (page plus légère, images chargées une seule fois).
preview = '--apercu' in sys.argv
if preview:
    html = re.sub(r'\{\{font:(\w+)\}\}', lambda m: uri(here.parent / f'fonts/jakarta-{m[1]}.woff2', 'font/woff2'), html)
    html = re.sub(r'\{\{img:([\w-]+)\}\}', lambda m: uri(here.parent / f'img/{m[1]}.webp', 'image/webp'), html)
else:
    html = re.sub(r'\{\{font:(\w+)\}\}', r'fonts/jakarta-\1.woff2', html)
    html = re.sub(r'\{\{img:([\w-]+)\}\}', r'img/\1.webp', html)
def svg(m):
    s = (ill / f'{m[1]}.svg').read_text(encoding='utf-8')
    return re.sub(r'\s(width|height)="\d+"', '', s, count=2)
html = re.sub(r'\{\{svg:(\w+)\}\}', svg, html)
assert '{{' not in html, re.findall(r'\{\{[^}]+\}\}', html)
out = here / 'apercu.html' if preview else here.parent / 'index.html'
out.write_text(html, encoding='utf-8')
print(out, len(html) // 1024, 'Ko')

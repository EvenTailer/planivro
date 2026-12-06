"""Assemble the portable review HTML from the editable source files."""
import base64
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT.parent / 'planivro-creative-week.html'
html = (ROOT / 'index.html').read_text(encoding='utf-8')
font = base64.b64encode((ROOT / 'assets/Manrope.ttf').read_bytes()).decode('ascii')
for filename in ['base.css', 'screens.css']:
    css = (ROOT / filename).read_text(encoding='utf-8')
    css = css.replace("url('assets/Manrope.ttf')", f"url('data:font/ttf;base64,{font}')")
    html = html.replace(f'<link rel="stylesheet" href="{filename}">', f'<style>\n{css}\n</style>')
for filename in ['icons.js', 'data.js', 'screens.js', 'app.js']:
    javascript = (ROOT / filename).read_text(encoding='utf-8')
    html = html.replace(f'<script src="{filename}"></script>', f'<script>\n{javascript}\n</script>')
license_text = (ROOT / 'assets/OFL-Manrope.txt').read_text(encoding='utf-8')
credit = '<!-- Generated from prototype/creative-week sources. Do not edit this assembled file.\n'
credit += 'Manrope font license: SIL Open Font License 1.1.\n' + license_text + '\n'
credit += 'Design process: Unslop by Damir Sokolovsky, CC BY 4.0, https://heydamir.design/unslop\n-->'
html = html.replace('<!doctype html>', '<!doctype html>\n' + credit)
OUTPUT.write_text(html, encoding='utf-8')
print(f'Built {OUTPUT.name}: {OUTPUT.stat().st_size:,} bytes')

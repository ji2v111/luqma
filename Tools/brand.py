#!/usr/bin/env python3
"""Checks that the web app, the iPhone app and the logo files use the colors of brand/tokens.json, and no others."""
import glob, json, re, sys
T = json.load(open('brand/tokens.json')); bad = []
css = open('web/src/app.css').read(); swift = open('App/Sources/Theme.swift').read()
light, dark = re.search(r':root\{(.*?)\}', css, re.S)[1], re.search(r'\.dark\{(.*?)\}', css, re.S)[1]
six = lambda c: ('#' + ''.join(x * 2 for x in c[1:]) if len(c) == 4 else c).upper()
var = lambda block, n: (lambda m: m and six(m[1]))(re.search(rf'--{n}:(#[0-9A-Fa-f]+)', block))
def same(where, name, got, want):
    if got != want.upper(): bad.append(f'{where}: {name} is {got}, the brand says {want}')
for name, t in T['ui'].items():
    same('app.css light', name, var(light, t['css']), t['light']); same('app.css dark', name, var(dark, t['css']), t['dark'])
    m = re.search(rf"static let {t['swift']} = Color\(light: 0x(\w{{6}}), dark: 0x(\w{{6}})\)", swift)
    same('Theme.swift light', name, m and '#' + m[1].upper(), t['light']); same('Theme.swift dark', name, m and '#' + m[2].upper(), t['dark'])
for name, t in T['fixed'].items():
    m = re.search(rf"static let {t['swift']} = Color\(hex: 0x(\w{{6}})\)", swift)
    same('app.css', name, var(light, t['css']), t['hex']); same('Theme.swift', name, m and '#' + m[1].upper(), t['hex'])
known = {c.upper() for t in T['ui'].values() for c in (t['light'], t['dark'])} | {t['hex'].upper() for t in T['fixed'].values()} | {c.upper() for g in ('gradients', 'families') for l in T[g].values() for c in l}
# The sky has its own table by hour, which the two apps share. Logos of AI companies keep their own colors.
for f in glob.glob('web/src/*') + glob.glob('App/Sources/*.swift') + glob.glob('brand/*/*.svg') + ['web/public/manifest.webmanifest', 'web/public/index.html', 'Tools/altstore.py']:
    if f.endswith(('sky.js', 'Dunes.swift', 'app-icon-tinted.svg')): continue
    for n, line in enumerate(open(f), 1):
        if re.search(r'TINT = \[|tints: \[UInt32\]', line): continue
        for c in re.findall(r'(?:#|0x)([0-9A-Fa-f]{6})\b', line):
            if '#' + c.upper() not in known: bad.append(f'{f}:{n}: #{c.upper()} is not a brand color')
print('\n'.join(sorted(set(bad))) or f'{len(known)} brand colors, the same in both apps and the logo files')
sys.exit(bool(bad))

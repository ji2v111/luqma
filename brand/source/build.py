#!/usr/bin/env python3
"""Draws every Luqma logo file from one set of measures and the colors of tokens.json.

    pip install skia-pathops uharfbuzz fonttools
    python3 brand/source/build.py && node brand/source/raster.cjs

The unit u is 28. Rings are 3u wide with 1u between them, and the bite sits at 45 degrees.
"""
import json, math, os
import pathops, uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

HERE = os.path.dirname(os.path.abspath(__file__)); BRAND = os.path.dirname(HERE); ROOT = os.path.dirname(BRAND)
T = json.load(open(f'{BRAND}/tokens.json')); G = T['gradients']; F = {k: v['hex'] for k, v in T['fixed'].items()}
UI = T['ui']; GREEN = UI['brand']['light']; INK = UI['ink']['light']
U = 28

# ---- shapes ----
def arc(p, cx, cy, r, a0, a1, move=False):
    """Clockwise turns from 12 o'clock, as cubic curves."""
    n = max(1, math.ceil(abs(a1 - a0) * 8)); st = (a1 - a0) / n
    pt = lambda a: (cx + r * math.sin(2 * math.pi * a), cy - r * math.cos(2 * math.pi * a))
    k = 4 / 3 * math.tan(math.pi * st / 2) * r
    if move: p.moveTo(*pt(a0))
    for i in range(n):
        a, b = a0 + st * i, a0 + st * (i + 1); (x0, y0), (x1, y1) = pt(a), pt(b)
        t = lambda q: (math.cos(2 * math.pi * q), math.sin(2 * math.pi * q))
        (ax, ay), (bx, by) = t(a), t(b)
        p.cubicTo(x0 + k * ax, y0 + k * ay, x1 - k * bx, y1 - k * by, x1, y1)
def circle(cx, cy, r):
    p = pathops.Path(); arc(p, cx, cy, r, 0, 1, True); p.close(); return p
def tube(r, w, a0, a1):
    """A piece of a ring with round ends."""
    p = pathops.Path(); h = w / 2
    end = lambda a: (r * math.sin(2 * math.pi * a), -r * math.cos(2 * math.pi * a))
    arc(p, 0, 0, r + h, a0, a1, True); arc(p, *end(a1), h, a1, a1 + .5)
    arc(p, 0, 0, r - h, a1, a0); arc(p, *end(a0), h, a0 + .5, a0 + 1); p.close(); p.simplify(); return p
def band(r, w): return cut(circle(0, 0, r + w / 2), circle(0, 0, r - w / 2))
def cut(a, b): return pathops.op(a, b, pathops.PathOp.DIFFERENCE)
def join(*ps):
    out = pathops.Path()
    for p in ps: out = pathops.op(out, p, pathops.PathOp.UNION)
    return out
def d(path, m=(1, 0, 0, 1, 0, 0)):
    pen = SVGPathPen(None, lambda v: f'{v:.1f}'.rstrip('0').rstrip('.')); path.draw(TransformPen(pen, m)); return pen.getCommands()

OUT, INN, W, CORE = 326, 326 - 4 * U, 3 * U, 326 - 4 * U - 1.5 * U - U   # 326, 214, 84, 144
BITE = (266, -266, 172)
def teeth(r=52, n=15, turn=.1):
    x, y, R = BITE
    return join(circle(x, y, R), *[circle(x + R * math.cos(i * 2 * math.pi / n + turn), y + R * math.sin(i * 2 * math.pi / n + turn), r) for i in range(n)])
MOUTH = teeth()
MARK = {'track1': cut(band(OUT, W), MOUTH), 'track2': cut(band(INN, W), MOUTH),
        'carbs': cut(tube(OUT, W, .12, .86), MOUTH), 'protein': cut(tube(INN, W, .12, .74), MOUTH),
        'core': cut(circle(0, 0, CORE), MOUTH), 'crumb1': circle(294, -240, 33), 'crumb2': circle(364, -314, 19)}
# For 32 px and less: thicker, one crumb, and a bite without teeth.
SMALL_MOUTH = circle(BITE[0], BITE[1], 214)
SMALL = {'track1': cut(band(316, 104), SMALL_MOUTH), 'track2': cut(band(186, 100), SMALL_MOUTH), 'carbs': cut(tube(316, 104, .12, .86), SMALL_MOUTH), 'protein': cut(tube(186, 100, .12, .74), SMALL_MOUTH),
         'core': cut(circle(0, 0, 98), SMALL_MOUTH), 'crumb1': circle(318, -270, 50)}

_ids = [0]
def grad(name, stops, y0, y1):
    return f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="0" y1="{y0:g}" x2="0" y2="{y1:g}"><stop stop-color="{stops[0]}"/><stop offset="1" stop-color="{stops[1]}"/></linearGradient>'
def mark(style, cx=0, cy=0, s=1, shapes=MARK):
    """style: dark (on green), light (on a light surface), or one color for everything."""
    _ids[0] += 1; k = _ids[0]; m = (s, 0, 0, s, cx, cy)
    if style in ('dark', 'light'):
        tr = ('#FFFFFF', .14) if style == 'dark' else (GREEN, .12); core = F['cream'] if style == 'dark' else GREEN
        fill = {'track1': tr, 'track2': tr, 'carbs': (f'url(#c{k})', 1), 'protein': (f'url(#p{k})', 1), 'core': (core, 1), 'crumb1': (core, 1), 'crumb2': (F['saffron'] if style == 'dark' else UI['carbs']['light'], 1)}
        defs = '<defs>' + grad(f'c{k}', G['carbs'], cy - 368 * s, cy + 368 * s) + grad(f'p{k}', G['protein'], cy - 256 * s, cy + 256 * s) + '</defs>'
    else:
        fill = {n: (style, 1) for n in shapes if not n.startswith('track')}; defs = ''
    return defs + ''.join(f'<path d="{d(p, m)}" fill="{fill[n][0]}"' + (f' fill-opacity="{fill[n][1]}"' if fill[n][1] != 1 else '') + '/>' for n, p in shapes.items() if n in fill)

# ---- words, as outlines, so no font is needed to open a file ----
_blob = hb.Blob.from_file_path(f'{ROOT}/design/Alexandria.ttf')
def words(text, weight=700, rtl=False):
    font = hb.Font(hb.Face(_blob)); font.set_variations({'wght': weight})
    buf = hb.Buffer(); buf.add_str(text); buf.guess_segment_properties(); hb.shape(font, buf)
    out, x = [], 0
    for i, p in zip(buf.glyph_infos, buf.glyph_positions):
        path = pathops.Path(); font.draw_glyph_with_pen(i.codepoint, TransformPen(path.getPen(), (1, 0, 0, -1, x + p.x_offset, -p.y_offset)))
        out.append((i.cluster, path)); x += p.x_advance
    return out
def contours(path):
    out = []
    for c in path.contours:
        q = pathops.Path(); c.draw(q.getPen()); out.append(q)
    return out
def stack(paths):
    """Letters overlap a little where they join. They share one color, so they are laid over each other as they are."""
    out = pathops.Path()
    for p in paths: p.draw(out.getPen())
    return out
def box(paths):
    b = [p.bounds for p in paths]; return min(x[0] for x in b), min(x[1] for x in b), max(x[2] for x in b), max(x[3] for x in b)
def arabic():
    """The two dots of the qaf are the two crumbs."""
    body, dots = [], []
    for cluster, g in words('لقمة'):
        g.simplify()
        if cluster == 1:
            cs = sorted(contours(g), key=lambda c: (c.bounds[2] - c.bounds[0]) * (c.bounds[3] - c.bounds[1]))
            small = [c for c in cs if c.bounds[3] - c.bounds[1] < 220 and c.bounds[3] < -520]
            dots += sorted(small, key=lambda c: -c.bounds[0]); body.append(stack([c for c in cs if c not in small]))
        else: body.append(g)
    assert len(dots) == 2, len(dots)
    return stack(body), dots
AR, DOTS = arabic(); EN = stack([g for _, g in words('Luqma')])
AB = box([AR, *DOTS]); EB = box([EN])
def word(lang, x, y, h, style):
    """Places a word with its left edge at x and its middle at y. h is the size of the letters' em."""
    s = h / 1000; ink, a, b = {'dark': ('#FFFFFF', F['saffron'], UI['protein']['dark']), 'light': (GREEN, UI['carbs']['light'], UI['protein']['light'])}.get(style, (style,) * 3)
    bb = AB if lang == 'ar' else EB; m = (s, 0, 0, s, x - bb[0] * s, y)
    if lang == 'en': return f'<path d="{d(EN, m)}" fill="{ink}"/>', (bb[2] - bb[0]) * s
    return f'<path d="{d(AR, m)}" fill="{ink}"/><path d="{d(DOTS[0], m)}" fill="{a}"/><path d="{d(DOTS[1], m)}" fill="{b}"/>', (bb[2] - bb[0]) * s

def svg(w, h, body, bg='', title='Luqma'):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:g} {h:g}" width="{w:g}" height="{h:g}" role="img" aria-label="{title}"><title>{title}</title>{bg}{body}</svg>\n'
def save(path, text): open(f'{BRAND}/{path}', 'w').write(text)

# The mark spans -368..368 across, and the crumbs reach 383 to the right.
STYLES = {'on-dark': 'dark', 'on-light': 'light', 'ink': INK, 'white': '#FFFFFF'}
for name, st in STYLES.items():
    save(f'logo/symbol-{name}.svg', svg(800, 800, mark(st, 392, 416)))
    for lang in ('ar', 'en'):
        w, n = word(lang, 40, {'ar': 400, 'en': 400}[lang], 560, st); bb = AB if lang == 'ar' else EB
        top, bottom = bb[1] * .56, bb[3] * .56; w, n = word(lang, 40, 40 - top, 560, st)
        save(f'logo/wordmark-{lang}-{name}.svg', svg(n + 80, bottom - top + 80, w, title='لقمة' if lang == 'ar' else 'Luqma'))
    # Side by side: the symbol leads, so it is on the right in Arabic and on the left in English.
    # The letters' middle sits on the middle of the rings.
    H, S = 480, .54; sw = 751 * S; mid = 254; aw, ew = 460, 350
    w, n = word('ar', 48, mid - (AB[1] + AB[3]) / 2 * aw / 1000, aw, st); save(f'logo/lockup-ar-{name}.svg', svg(48 + n + 84 + sw + 48, H, w + mark(st, 48 + n + 84 + 368 * S, mid, S), title='لقمة'))
    w, n = word('en', 48 + sw + 70, mid - EB[1] / 2 * ew / 1000, ew, st); save(f'logo/lockup-en-{name}.svg', svg(48 + sw + 70 + n + 48, H, mark(st, 48 + 368 * S, mid, S) + w))
    # Both names under the symbol, on one baseline.
    a, an = word('ar', 0, 0, 316, st); e, en = word('en', 0, 0, 236, st); gap = 48; X = 60; Wd = an + en + 2 * gap + 5 + 2 * X; by = 812
    a, _ = word('ar', X + en + 2 * gap + 5, by, 316, st); e, _ = word('en', X, by, 236, st)
    rule = f'<rect x="{X + en + gap:.1f}" y="{by - 178}" width="5" height="190" rx="2.5" fill="{"#FFFFFF" if st == "dark" else GREEN if st == "light" else st}" fill-opacity=".3"/>'
    save(f'logo/stacked-{name}.svg', svg(Wd, 922, mark(st, Wd / 2 - 4, 292, .64) + e + rule + a, title='لقمة Luqma'))

# ---- icons ----
def tile(stops, r=0): return f'<defs>{grad("bg", stops, 0, 1024)}</defs><rect width="1024" height="1024" rx="{r}" fill="url(#bg)"/>'
C = (506, 520)
save('icon/app-icon.svg', svg(1024, 1024, mark('dark', *C), tile(G['forest'])))
save('icon/app-icon-rounded.svg', svg(1024, 1024, mark('dark', *C), tile(G['forest'], 229)))
save('icon/app-icon-dark.svg', svg(1024, 1024, mark('dark', *C), tile([UI['card']['dark'], UI['page']['dark']])))
def gray():
    m = (1, 0, 0, 1, *C); f = {'track1': ('#FFF', .16), 'track2': ('#FFF', .16), 'carbs': ('#D9D9D9', 1), 'protein': ('#A6A6A6', 1), 'core': ('#FFF', 1), 'crumb1': ('#FFF', 1), 'crumb2': ('#D9D9D9', 1)}
    return ''.join(f'<path d="{d(MARK[n], m)}" fill="{c}" fill-opacity="{o}"/>' for n, (c, o) in f.items())
save('icon/app-icon-tinted.svg', svg(1024, 1024, gray(), '<rect width="1024" height="1024" fill="#000"/>'))
# Android cuts icons to a circle, so the mark stays inside the middle 80%.
save('icon/maskable.svg', svg(1024, 1024, mark('dark', 507, 519, .8), tile(G['forest'])))
save('icon/favicon.svg', svg(1024, 1024, mark('dark', 494, 532, 1.12, {n: p for n, p in SMALL.items() if n != 'track2'}), tile(G['forest'], 229)))
save('icon/launch.svg', svg(800, 800, mark('light', 392, 416)))
save('icon/launch-dark.svg', svg(800, 800, mark('dark', 392, 416)))
# ---- the opening move: the rings draw, the bite lands, two crumbs fly off ----
def moving(style):
    """style 'auto' follows the reader's light or dark look."""
    g = lambda n, c, r: grad(n, c, -r, r); light, dark = UI['brand']['light'], F['cream']
    look = f'.k{{fill:{light}}}.t{{stroke:{light};stroke-opacity:.12}}.y{{fill:{UI["carbs"]["light"]}}}'; night = f'.k{{fill:{dark}}}.t{{stroke:#fff;stroke-opacity:.14}}.y{{fill:{F["saffron"]}}}'
    css = {'auto': look + f'@media(prefers-color-scheme:dark){{{night}}}', 'light': look, 'dark': night}[style]
    at = lambda r, a: f'{r * math.sin(2 * math.pi * a):.1f} {-r * math.cos(2 * math.pi * a):.1f}'
    draw = lambda r, a1, n, c, t: f'<circle class="t" r="{r}"/><path class="r" d="M{at(r, .12)}A{r} {r} 0 1 1 {at(r, a1)}" stroke="url(#{c})" pathLength="1" stroke-dasharray="1 2" style="animation-delay:{t}s"/>'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-392 -416 800 800" width="800" height="800" role="img" aria-label="Luqma"><title>Luqma</title><style>{css}.t,.r{{fill:none;stroke-width:{W}}}.r{{stroke-linecap:round;animation:draw .7s cubic-bezier(.3,.7,.2,1) both}}.k,.y{{transform-box:fill-box;transform-origin:center}}.core{{animation:pop .5s .15s cubic-bezier(.3,1.5,.5,1) both}}.mouth{{transform-origin:{BITE[0]}px {BITE[1]}px;animation:bite .16s .82s cubic-bezier(.5,0,.9,.6) both}}.c1{{animation:fly .55s .94s cubic-bezier(.2,1.5,.4,1) both;--x:-70px;--y:80px}}.c2{{animation:fly .65s .98s cubic-bezier(.2,1.5,.4,1) both;--x:-130px;--y:150px}}@keyframes draw{{from{{stroke-dasharray:0 2;opacity:0}}20%{{opacity:1}}}}@keyframes pop{{from{{transform:scale(0)}}}}@keyframes bite{{from{{transform:scale(0)}}}}@keyframes fly{{from{{transform:translate(var(--x),var(--y)) scale(0)}}}}@media(prefers-reduced-motion:reduce){{*{{animation:none!important}}}}</style><defs>{g('c', G['carbs'], 368)}{g('p', G['protein'], 256)}<mask id="m" maskUnits="userSpaceOnUse" x="-400" y="-420" width="820" height="820"><rect x="-400" y="-420" width="820" height="820" fill="#fff"/><path class="mouth" d="{d(MOUTH)}"/></mask></defs><g mask="url(#m)">{draw(OUT, .86, 'o', 'c', 0)}{draw(INN, .74, 'i', 'p', .1)}<circle class="k core" r="{CORE}"/></g><circle class="k c1" cx="294" cy="-240" r="33"/><circle class="y c2" cx="364" cy="-314" r="19"/></svg>\n'''
for st in ('auto', 'light', 'dark'): save(f'logo/symbol-moving{"" if st == "auto" else "-on-" + st}.svg', moving(st))

# ---- loading: the outer ring turns once, then the inner ring, then the center, and again ----
LAP = 2.4   # seconds for the three turns
def laps(style):
    light, dark = UI['brand']['light'], F['cream']
    look = f'.k{{fill:{light}}}.t{{fill:{light};fill-opacity:.12}}.y{{fill:{UI["carbs"]["light"]}}}'; night = f'.k{{fill:{dark}}}.t{{fill:#fff;fill-opacity:.14}}.y{{fill:{F["saffron"]}}}'
    css = {'auto': look + f'@media(prefers-color-scheme:dark){{{night}}}', 'light': look, 'dark': night}[style]
    move = LAPS.replace('.spin ', '').replace('var(--lap)', f'{LAP}s') + '@media(prefers-reduced-motion:reduce){svg *{animation:none!important}}'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-392 -416 800 800" width="800" height="800" role="img" aria-label="Luqma"><title>Luqma</title><style>{css}{move}</style><defs>{grad('c', G['carbs'], -368, 368)}{grad('p', G['protein'], -256, 256)}</defs>{rings(MARK, CORE, 'url(#c)', 'url(#p)')}{CRUMBS}</svg>\n'''
def rings(shapes, core, carbs, protein):
    return f'<g class="l1"><path class="t" d="{d(shapes["track1"])}"/><path class="o" d="{d(shapes["carbs"])}" fill="{carbs}"/></g><g class="l2"><path class="t" d="{d(shapes["track2"])}"/><path class="i" d="{d(shapes["protein"])}" fill="{protein}"/></g><circle class="k l3" r="{core}"/>'
# Each ring carries its own bite around. The center has no edge to follow, so it shrinks and runs a lap inside its place.
def dot(a, r, s): return f'transform:rotate({a}deg) translateY({r}px) scale({s})'
# The outer ring would run over the crumbs, so they hide while it turns and fly off again when its bite is back.
CRUMBS = f'<g class="cr"><path class="k" d="{d(MARK["crumb1"])}"/><path class="y" d="{d(MARK["crumb2"])}"/></g>'
LAPS = ('.spin .l1{animation:lap1 var(--lap) cubic-bezier(.55,0,.25,1) infinite}.spin .l2{animation:lap2 var(--lap) cubic-bezier(.55,0,.25,1) infinite}.spin .l3{animation:lap3 var(--lap) linear infinite}.spin .cr{transform-origin:214px -190px;animation:crumbs var(--lap) linear infinite}'
        '@keyframes crumbs{0%{transform:none;animation-timing-function:ease-in}4%,29%{transform:scale(0);animation-timing-function:cubic-bezier(.2,1.5,.4,1)}38%,to{transform:none}}'
        '@keyframes lap1{0%{transform:rotate(0)}34%,to{transform:rotate(1turn)}}@keyframes lap2{0%,32%{transform:rotate(0)}66%,to{transform:rotate(1turn)}}'
        f'@keyframes lap3{{0%,64%{{{dot(0, 0, 1)};animation-timing-function:cubic-bezier(.5,0,.8,.6)}}72%{{{dot(60, -76, .46)}}}90%{{{dot(300, -76, .46)};animation-timing-function:cubic-bezier(.2,.4,.4,1)}}98%,to{{{dot(360, 0, 1)}}}}}')
for st in ('auto', 'light', 'dark'): save(f'logo/symbol-loading{"" if st == "auto" else "-on-" + st}.svg', laps(st))
# The web app draws the same thing: large while it opens, and small wherever something is being fetched.
open(f'{ROOT}/web/src/mark.js', 'w').write('// Written by brand/source/build.py. The rings of the logo, for the loading sign.\nexport const RINGS = ' + json.dumps({n: d(SMALL[n]) for n in ('track1', 'carbs', 'track2', 'protein')}, separators=(',', ':')) + ';\n')
page = open(f'{ROOT}/web/public/index.html').read(); a, b = '<div id="app">', '</div>\n<noscript>'; i, j = page.index(a) + len(a), page.index(b)
boot = f'<svg class="boot spin color" viewBox="-392 -416 800 800" width="128" height="128" aria-hidden="true"><defs>{grad("bc", G["carbs"], -368, 368)}{grad("bp", G["protein"], -256, 256)}</defs>{rings(MARK, CORE, "url(#bc)", "url(#bp)")}{CRUMBS}</svg>'
open(f'{ROOT}/web/public/index.html', 'w').write(page[:i] + boot + page[j:])
css = open(f'{ROOT}/web/src/app.css').read(); a, b = '/* laps */', '/* end laps */'; i, j = css.index(a) + len(a), css.index(b)
open(f'{ROOT}/web/src/app.css', 'w').write(css[:i] + f'.spin{{--lap:{LAP}s}}' + LAPS + css[j:])
json.dump({'mark': {n: d(p) for n, p in MARK.items()}, 'mouth': d(MOUTH)}, open(f'{HERE}/mark.json', 'w'))
print(len([f for _, _, fs in os.walk(BRAND) for f in fs if f.endswith('.svg')]), 'svg files')

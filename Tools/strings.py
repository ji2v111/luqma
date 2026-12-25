#!/usr/bin/env python3
"""Lists Arabic text the English version still lacks, and unused lines in App/Resources/en.json.
Every on-screen sentence is written in Arabic as L("...") or shown with tr(...)."""
import json, re, sys, glob, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
AR = re.compile('[\u0600-\u06ff]')

def literals(src):
    """Yields (key, wrapped_in_L, line) for each string literal, turning interpolations into %@ and also reading inside them."""
    out, i, n = [], 0, len(src)
    def read(i):  # i is just after the opening quote
        key = ''
        while src[i] != '"':
            if src[i] == '\\':
                if src[i + 1] == '(':
                    j, depth = i + 2, 1
                    while depth:
                        c = src[j]
                        if c == '"': j = lit(j); continue
                        depth += (c == '(') - (c == ')'); j += 1
                    key += '%@'; i = j; continue
                key += {'n': '\n', '"': '"', '\\': '\\', 't': '\t'}.get(src[i + 1], ''); i += 2; continue
            key += src[i]; i += 1
        return key, i + 1
    def lit(i):
        key, end = read(i + 1)
        out.append((key, src[max(0, i - 2):i] == 'L(' or src[max(0, i - 3):i] == 'tr(', src.count('\n', 0, i) + 1))
        return end
    while i < n:
        if src.startswith('//', i): i = src.find('\n', i) if '\n' in src[i:] else n
        elif src.startswith('"""', i): i = src.find('"""', i + 3) + 3
        elif src[i] == '"': i = lit(i)
        else: i += 1
    return out

used, bare = {}, []
for f in sorted(glob.glob(str(root / 'App/Sources/*.swift')) + glob.glob(str(root / 'Packages/LuqmaCore/Sources/LuqmaCore/*.swift'))):
    name = pathlib.Path(f).name
    if name in ('DishArt.swift', 'PhraseParser.swift', 'FoodDatabase.swift', 'Localization.swift', 'Demo.swift'): continue
    for key, ok, line in literals(open(f, encoding='utf8').read()):
        if AR.search(key):
            used.setdefault(key, f'{name}:{line}')
            if not ok: bare.append((name, line, key))
# Text kept in the data: exercises are read as bare literals above; recipes come from the catalogue block.
src = open(root / 'Packages/LuqmaCore/Sources/LuqmaCore/Planner.swift', encoding='utf8').read()
for row in src.split('static let source = """')[1].split('"""')[0].strip().split('\n'):
    p = row.strip().split('|')
    for s in [p[0], *p[1].split(','), *[x.split('=')[0] for x in p[4].split(';')], *p[5].split(';')]: used.setdefault(s, 'recipe')
table = json.load(open(root / 'App/Resources/en.json', encoding='utf8')) if (root / 'App/Resources/en.json').exists() else {}
# Kept in Arabic on purpose: the language's own name, the decimal mark, and text sent to Claude rather than shown.
keep = ('العربية', 'ع', '٫', 'الإنجليزية', 'حدد الأطعمة', 'أنت مدرب', '\nملاحظة من', '%@ سعرة، بروتين %@غ، كارب')
missing = {k: w for k, w in used.items() if k not in table and k not in keep and not k.startswith(keep[4:])}
bad = [k for k, v in table.items() if k.count('%@') != v.count('%@')]
if '--bare' in sys.argv:
    for b in bare: print(*b, sep='\t')
elif '--json' in sys.argv: print(json.dumps(list(missing), ensure_ascii=False, indent=0))
else:
    for k, w in missing.items(): print(f'{w}: no English for: {k!r}')
    for k in bad: print('different number of %@ in:', repr(k))
    print(len(used), 'texts,', len(missing), 'missing')
    sys.exit(bool(missing or bad))

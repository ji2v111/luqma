#!/usr/bin/env python3
"""Lists Arabic text the English version still lacks, and unused lines in App/Resources/en.json.
Every on-screen sentence is written in Arabic as L("...") or shown with tr(...)."""
import json, re, sys, glob, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
AR = re.compile('[\u0600-\u06ff]')

def web(src):
    """Yields (key, inside L() or tr(), line) for each Arabic string in a script: 'text', "text" and `text`."""
    out, i, n = [], 0, len(src)
    def code(i, end):
        while i < n and src[i] != end:
            c = src[i]
            if src.startswith('//', i) and src[i - 1] not in ':\\/': i = src.find('\n', i) if '\n' in src[i:] else n
            elif src.startswith('/*', i): i = src.find('*/', i) + 2
            elif c in '\'"`': i = text(i)
            elif c == '/' and re.search(r'[(,=:!&|?;{}\[]\s*$|=>\s*$|return\s*$', src[max(0, i - 12):i]): i = regex(i)
            elif c == '{': i = code(i + 1, '}')
            else: i += 1
        return i + 1
    def regex(i):
        i += 1; group = False
        while group or src[i] != '/':
            group = src[i] == '[' or group and src[i] != ']'
            i += 2 if src[i] == '\\' else 1
        return i + 1
    def text(i):
        q, start, key = src[i], i, ''; i += 1
        while src[i] != q:
            if src[i] == '\\': key += {'n': '\n'}.get(src[i + 1], src[i + 1]); i += 2
            elif q == '`' and src.startswith('${', i): key += '\0'; i = code(i + 2, '}')
            else: key += src[i]; i += 1
        wrapped = re.search(r'\b(L|tr)\($', src[max(0, start - 4):start]) is not None
        for part in [key] if wrapped else re.split('[\0<>]', key):
            if AR.search(part): out.append((part, wrapped, src.count('\n', 0, start) + 1))
        return i + 1
    code(0, '')
    return out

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
    if name in ('DishArt.swift', 'PhraseParser.swift', 'FoodDatabase.swift', 'Localization.swift', 'Demo.swift', 'Cooking.swift', 'NameRepair.swift', 'PlanRules.swift'): continue
    text = re.sub(r'(static let (?:mealIdeas|faces) = ).*', r'\1[]', open(f, encoding='utf8').read())  # food names, translated in the database
    for key, ok, line in literals(text):
        if AR.search(key) and (ok or name != 'Ask.swift'):   # patterns and text for the AI, not for the screen
            used.setdefault(key, f'{name}:{line}')
            if not ok: bare.append((name, line, key))
for f in sorted(glob.glob(str(root / 'web/src/*.js'))):
    name = pathlib.Path(f).name
    for key, ok, line in web(open(f, encoding='utf8').read()):
        if ok: used.setdefault(key, f'{name}:{line}')
        else: bare.append((name, line, key))
# Text kept in the data: exercises are read as bare literals above; recipes come from the catalogue block.
src = open(root / 'Packages/LuqmaCore/Sources/LuqmaCore/Recipes.swift', encoding='utf8').read()
for row in src.split('static let source = """')[1].split('"""')[0].strip().split('\n'):
    p = row.strip().split('|')
    for s in [p[0], *p[1].split(','), p[2], *[x.split('=')[0] for x in p[5].split(';')], p[6], *p[7].split(';')]: used.setdefault(s, 'recipe')
for l in open(root / 'Tools/dishes_world.tsv', encoding='utf8'):
    if l.startswith('## '): used.setdefault(l[3:].split('\t')[0].strip(), 'kitchen')
table = json.load(open(root / 'App/Resources/en.json', encoding='utf8')) if (root / 'App/Resources/en.json').exists() else {}
# Kept in Arabic on purpose: the language's own name, the decimal mark, and text sent to Claude rather than shown.
keep = ('العربية', 'ع', '٫', 'الإنجليزية', 'حدد الأطعمة', 'أنت مدرب', 'عدّل هذي الوصفة حسب الطلب', '\nملاحظة من', '. وفي seen', '%@ سعرة، بروتين %@غ، كارب')
missing = {k: w for k, w in used.items() if k not in table and k not in keep and not k.startswith(keep[4:])}
bad = [k for k, v in table.items() if k.count('%@') != v.count('%@')]
# Text on screen ends without a full stop.
dotted = [t for t in {*used, *table, *table.values()} if re.search(r'(?<!\.)\.\Z', t)]
if '--bare' in sys.argv:
    for b in bare: print(*b, sep='\t')
elif '--json' in sys.argv: print(json.dumps(list(missing), ensure_ascii=False, indent=0))
else:
    for k, w in missing.items(): print(f'{w}: no English for: {k!r}')
    for k in bad: print('different number of %@ in:', repr(k))
    for k in dotted: print('ends with a full stop:', repr(k))
    print(len(used), 'texts,', len(missing), 'missing')
    sys.exit(bool(missing or bad or dotted))

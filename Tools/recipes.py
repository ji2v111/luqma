"""Builds App/Resources/recipes.txt, the big recipe book, from the short notes in Tools/recipes.

usage: recipes.py            check and write
       recipes.py --count    also show how many recipes each kitchen has and how they are spread
       recipes.py --pantry   add the pantry's new foods to basics_usda.tsv (run extend_food_db.py after it)

A recipe in Tools/recipes/book-*.txt is one line:
  name | English name | kitchens | kind | minutes | servings | food=grams food=grams | about | English about | step; step
Foods and words come from pantry.txt, steps from steps.txt: "fry onion,garlic oil 6" becomes a full sentence in both languages.
Two steps joined with "&" become one sentence. A step of its own words is ">Arabic<English".
"""
import collections, glob, json, pathlib, re, sqlite3, sys
root = pathlib.Path(__file__).resolve().parent.parent
here = root / 'Tools/recipes'
KITCHENS = {'sa': 'سعودي', 'ye': 'يمني', 'ae': 'إماراتي', 'kw': 'كويتي وبحريني وقطري', 'om': 'عماني', 'iq': 'عراقي', 'sy': 'سوري', 'lb': 'لبناني', 'ps': 'فلسطيني وأردني', 'eg': 'مصري', 'ma': 'مغربي', 'dz': 'جزائري وتونسي وليبي', 'sd': 'سوداني', 'tr': 'تركي', 'ir': 'إيراني', 'af': 'أفغاني', 'in': 'هندي', 'pk': 'باكستاني وبنغالي', 'lk': 'سريلانكي ونيبالي', 'cn': 'صيني', 'jp': 'ياباني', 'kr': 'كوري', 'th': 'تايلندي', 'vn': 'فيتنامي', 'id': 'إندونيسي وماليزي وسنغافوري', 'ph': 'فلبيني', 'uz': 'وسط آسيا والقوقاز', 'it': 'إيطالي', 'es': 'إسباني وبرتغالي', 'fr': 'فرنسي', 'gb': 'بريطاني وإيرلندي', 'de': 'ألماني ونمساوي وسويسري', 'ru': 'شرق أوروبي', 'se': 'إسكندنافي وهولندي وبلجيكي', 'gr': 'يوناني', 'us': 'أمريكي', 'mx': 'مكسيكي', 'br': 'لاتيني وكاريبي', 'et': 'إثيوبي وإريتري', 'ng': 'غرب أفريقي', 'ke': 'شرق وجنوب أفريقي', 'au': 'أسترالي ونيوزيلندي', 'hl': 'صحي ونباتي', 'cf': 'مشروبات وحلويات مقاهي'}
KINDS = {'b': 'فطور', 'm': 'وجبة رئيسية', 'n': 'سناك', 's': 'شوربات', 'l': 'سلطات', 'w': 'حلويات', 'd': 'مشروبات'}
MEAT = set('chix thigh hen wing lamb goat beef mince lmince veal liver cliver kidney tripe duck quail turkey saus bsaus past fish snap bass mack mullet carp catf tila salm sard tuna anch shr squid crab broth bbroth'.split())
rows = lambda f: [l.rstrip('\n') for l in open(f, encoding='utf8') if l.strip() and l[0] != '#']
pantry = {}
for l in rows(here / 'pantry.txt'):
    p = l.split('|')
    if p[0] in pantry: sys.exit(f'pantry: {p[0]} twice')
    pantry[p[0]] = p
steps = {p[0]: p[1:] for p in (l.split('|') for l in rows(here / 'steps.txt'))}
MEAT |= {c for c, p in pantry.items() if len(p) > 5 and p[5] == 'meat'}

if '--pantry' in sys.argv:
    f = root / 'Tools/basics_usda.tsv'; have = {l.split('\t')[0] for l in open(f, encoding='utf8')}
    en = json.load(open(root / 'App/Resources/en.json', encoding='utf8'))
    with open(f, 'a', encoding='utf8') as o:
        for p in pantry.values():
            if len(p) > 4 and p[4]:
                u, unit, g = p[4].rsplit(';', 2)
                if p[1] not in have: o.write('\t'.join([p[1], u, unit, g]) + '\n'); have.add(p[1])
    for p in pantry.values():
        if p[1] != '-' and p[1] not in en: en[p[1]] = p[3][0].upper() + p[3][1:]
    open(root / 'App/Resources/en.json', 'w', encoding='utf8').write(json.dumps(en, ensure_ascii=False, indent=0) + '\n'); sys.exit()

db = sqlite3.connect(root / 'App/Resources/foods.sqlite')
food = {}
for c, p in pantry.items():
    if p[1] != '-':
        r = db.execute('select calories,protein,fat,carbs from food where name=? and src<2 order by src limit 1', [p[1]]).fetchone()
        if not r: sys.exit(f'pantry: no food "{p[1]}" in the database')
        food[c] = r

time_ar = lambda n: f'{n} دقائق' if 2 <= n <= 10 else f'{n} دقيقة'
time_en = lambda n: f'{n} minute' + ('' if n == 1 else 's')
hour_ar = lambda n: {1: 'ساعة', 2: 'ساعتين'}.get(n) or (f'{n} ساعات' if n <= 10 else f'{n} ساعة')
def after_b(s): return 'ب' + s
def sentence(code, seen):
    """One coded step in both languages."""
    if code.startswith('>'):
        a, e = code[1:].split('<'); return a.strip(), e.strip()
    w = code.split(); t = steps.get(w[0])
    if not t: raise ValueError(f'no step "{w[0]}"')
    lists, mins, val = [], [], {}
    for x in w[1:]:
        if re.fullmatch(r'\d+', x): mins.append(int(x))
        elif re.fullmatch(r'\d+t', x): val['t'] = (x[:-1] + '°',) * 2
        elif re.fullmatch(r'\d+h', x): val['h'] = (hour_ar(int(x[:-1])), x[:-1] + (' hour' if x == '1h' else ' hours'))
        elif re.fullmatch(r'x\d+', x): val['x'] = (x[1:],) * 2
        elif re.fullmatch(r'[\d.]+[cs]', x): val['w'] = ('{' + x + '}',) * 2
        else:
            c = x.split(',')
            for k in c:
                if k not in pantry: raise ValueError(f'no food or word "{k}" in "{code}"')
            seen.update(c); lists.append(c)
    for k, n in zip('nm', mins): val[k] = (time_ar(n), time_en(n))
    for i, c in enumerate(lists):
        ar, en = [pantry[k][2] for k in c], [pantry[k][3] for k in c]
        a = ' و'.join(ar); e = 'the ' + (en[0] if len(en) == 1 else ', '.join(en[:-1]) + ' and ' + en[-1])
        e = e.replace('the a pinch', 'a pinch'); val[str(i)] = (a, e); val['ب' + str(i)] = (after_b(a), e)
    out = []
    for side in (0, 1):
        def put(m):
            if m[1] not in val: raise ValueError(f'"{code}" needs {m[0]}')
            return val.get(m[1])[side]
        out.append(re.sub(r'\{([^}]+)\}', put, t[side]))
    need = set(re.findall(r'\{ب?([^}]+)\}', t[0])); extra = {k for k in val if not k.startswith('ب')} - need
    if extra: raise ValueError(f'"{code}" gives {extra} for nothing')
    return tuple(out)
def step(code, seen):
    parts = [sentence(c.strip(), seen) for c in code.split('&')]
    return ' ثم '.join(p[0] for p in parts), ', then '.join([parts[0][1]] + [p[1][0].lower() + p[1][1:] for p in parts[1:]])

old = {l.strip().split('|')[0] for l in open(root / 'Packages/LuqmaCore/Sources/LuqmaCore/Recipes.swift', encoding='utf8') if l.count('|') == 7}
out, bad, warn, names, ennames = [], [], [], {n: 'Recipes.swift' for n in old}, {}
count, spread = collections.Counter(), collections.defaultdict(collections.Counter)
for f in sorted(here.glob('book-*.txt')):
    for n, l in enumerate(open(f, encoding='utf8'), 1):
        if not l.strip() or l[0] == '#': continue
        where = f'{f.name}:{n}'
        try:
            p = [x.strip() for x in l.rstrip('\n').split('|')]
            if len(p) != 10: raise ValueError(f'{len(p)} columns')
            name, en, places, kind, minutes, servings, ing, about, about_en, how = p
            if name in names: raise ValueError(f'"{name}" is already in {names[name]}')
            if en.lower() in ennames: raise ValueError(f'"{en}" is already in {ennames[en.lower()]}')
            names[name] = ennames[en.lower()] = where
            ing = [(k, float(g)) for k, g in (x.split('=') for x in ing.split())]
            codes = [k for k, _ in ing]
            if len(set(codes)) != len(codes): raise ValueError('a food twice')
            for k in codes:
                if k not in food: raise ValueError(f'"{k}" is not a food')
            seen = set(); text = [step(s.strip(), seen) for s in how.split(';') if s.strip()]
            own = ' '.join(a + ' ' + e.lower() for (a, e), s in zip(text, how.split(';')) if '>' in s)
            unused = [k for k in codes if k not in seen and pantry[k][3].split()[-1].rstrip('s') not in own]
            if unused: raise ValueError(f'never used in the steps: {unused}')
            lost = [k for k in seen if k in food and k not in codes and not (k in ('oil',) )]
            if lost: raise ValueError(f'in the steps but not in the foods: {lost}')
            s = int(servings); k, pr, fa, ca = (sum(food[c][i] * g / 100 for c, g in ing) / s for i in range(4))
            g = sum(g for _, g in ing) / s; low, high = {'d': (0, 420), 'l': (30, 650), 's': (40, 650), 'n': (30, 650), 'w': (90, 650), 'b': (120, 900), 'm': (180, 950)}[kind[-1] if kind[0] != 'b' else 'b']
            if not low <= k <= high: raise ValueError(f'{k:.0f} kcal a serving, {g:.0f} g')
            if not (1 if 'd' in kind else 15) <= g <= 900: raise ValueError(f'{g:.0f} g a serving')
            if len(text) < 3: raise ValueError('fewer than 3 steps')
            work = sum(int(x) for a, _ in text for x in re.findall(r'(\d+) دق', a))
            if work > int(minutes) * 1.15: minutes = str((work + 4) // 5 * 5)   # the time on the card covers what the steps say
            tags = [KINDS[c] for c in kind]
            if pr * 4 >= k * .25 and pr >= 20: tags.append('بروتين عالي')
            if not MEAT & set(codes): tags.append('نباتي')
            if int(minutes) <= 20: tags.append('سريعة')
            for x in (name, en, about, about_en, *(y for t in text for y in t)):
                if re.search(r'[|]|\.$', x): raise ValueError(f'bad ending or mark: {x}')
            at = [KITCHENS[c] for c in places.split(',')]
            for c in at: count[c] += 1; spread[c][kind] += 1
            out.append('|'.join([name, ','.join(tags), ','.join(at), minutes, servings, ';'.join(f'{pantry[k][1]}={g:g}' for k, g in ing), about, ';'.join(a for a, _ in text), en, about_en, ';'.join(e for _, e in text)]))
            if ';' in about or any(';' in y for t in text for y in t): raise ValueError('a ; inside a text')
        except Exception as e: bad.append(f'{where}: {e if isinstance(e, ValueError) else repr(e)}')
for b in bad: print(b)
for w in warn: print('note', w)
if bad: sys.exit(f'{len(bad)} to fix')
text = '\n'.join(out) + '\n'
if '--check' in sys.argv:
    if (root / 'App/Resources/recipes.txt').read_text(encoding='utf8') != text: sys.exit('App/Resources/recipes.txt is not up to date: run Tools/recipes.py')
else: (root / 'App/Resources/recipes.txt').write_text(text, encoding='utf8')
if '--count' in sys.argv:
    first = collections.Counter()
    for l in open(root / 'Packages/LuqmaCore/Sources/LuqmaCore/Recipes.swift', encoding='utf8'):
        if l.count('|') == 7:
            for c in l.split('|')[2].split(','): first[c] += 1
    for c in KITCHENS.values(): print(f'{count[c] + first[c]:4} {c}  new: ' + ' '.join(f'{k}{v}' for k, v in sorted(spread[c].items())))
print(len(out), 'recipes', len(text.encode()) // 1024, 'KB')

"""Builds App/Resources/foods.sqlite.

usage: build_food_db.py <usda.parquet> <openfoodfacts food.parquet> <out.sqlite>

Sources: USDA FoodData Central (public domain) and Open Food Facts (ODbL).
USDA's cleaned dump mixes kJ and kcal in one column, so energy is checked
against the Atwater estimate (4/9/4) and converted where it is clearly kJ.
"""
import os, re, sqlite3, sys, unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
KEYS = ["calories","protein","fat","carbs","fiber","sugar","saturatedFat","transFat","cholesterol","sodium","potassium","calcium","iron","vitaminC","vitaminA"]

def norm(s):
    s = unicodedata.normalize("NFKD", s.lower())
    s = "".join(ch for ch in s if not unicodedata.combining(ch))
    s = re.sub("[أإآٱ]", "ا", s).replace("ة", "ه").replace("ى", "ي").replace("ـ", "")
    s = s.replace("ؤ", "و").replace("ئ", "ي")
    s = s.translate(str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789"))
    return re.sub(r"[^\w]+", " ", s).strip()

def atwater(p, f, c): return 4*(p or 0) + 9*(f or 0) + 4*(c or 0)

def fix_energy(e, p, f, c):
    a = atwater(p, f, c)
    if e is None: return a
    return e/4.184 if a > 2 and e/a > 1.6 else e   # fibre can only lower the real figure

def lines(name):
    return [l.rstrip("\n").split("\t") for l in open(f"{HERE}/{name}", encoding="utf8") if l.strip() and not l.startswith("# ")]

def dish_rows():
    """Yields name, English name, kitchen, serving, its grams and the values per 100 g."""
    kitchen = dict(lines("kitchens.tsv"))
    for x in lines("dishes_estimated.tsv"):
        v = [float(i) for i in x[2:10]]
        a = atwater(v[1], v[2], v[3]); b = a - 2*v[4]
        assert min(abs(a-v[0]), abs(b-v[0])) <= max(12, .12*a), (x[0], v[0], a)
        yield x[0], x[1], kitchen.get(x[0]), x[10], float(x[11]), v[:7]+[None,None,v[7]]+[None]*5
    now = None
    for x in lines("dishes_world.tsv"):
        if x[0].startswith("## "): now = x[0][3:]; continue
        p, f, c, fiber, sodium = map(float, x[2:7])
        yield x[0], x[1], now, x[7], float(x[8]), [round(atwater(p, f, c) - 2*fiber), p, f, c, fiber, None, None, None, None, sodium]+[None]*5

def main(usda, off, out):
    if os.path.exists(out): os.remove(out)
    db = sqlite3.connect(out)
    db.executescript(f"""
      pragma page_size=4096;
      create table food(id integer primary key, ref text, name text not null, name_en text, brand text, barcode text,
        src integer not null, pop integer not null, serving text, grams real, {", ".join(k+" real" for k in KEYS)});
      create index food_name on food(name) where src<2;
      create index food_kitchen on food(brand) where src=1;
      create virtual table food_fts using fts5(t, content='', tokenize='unicode61 remove_diacritics 2', prefix='2 3');
    """)
    n = 0
    def add(ref, name, en, brand, code, src, pop, serving, grams, vals):
        nonlocal n; n += 1
        vals = [None if v is None else round(float(v), 2) for v in vals]
        db.execute(f"insert into food values({','.join('?'*(10+len(KEYS)))})", [n, ref, name, en, brand, code, src, pop, serving, grams, *vals])
        db.execute("insert into food_fts(rowid,t) values(?,?)", [n, norm(" ".join(x for x in (name, en, brand) if x))])

    import duckdb
    c = duckdb.connect()
    c.execute("""create table g as select fdc_id, food_item n, data_type dt, serving_gram_weight w, Energy e, Protein p, "Total lipid (fat)" f,
      "Carbohydrate, by difference" c, "Fiber, total dietary" fi, "Fatty acids, total saturated" sf, "Fatty acids, total trans" tf, Cholesterol ch,
      "Sodium, Na" na, "Potassium, K" k, "Calcium, Ca" ca, "Iron, Fe" fe from read_parquet(?)
      where data_type<>'branded_food' and Protein is not null and "Total lipid (fat)" is not null and "Carbohydrate, by difference" is not null""", [usda])
    def vals(r):  # r = fdc_id,n,dt,w,e,p,f,c,fi,sf,tf,ch,na,k,ca,fe
        return [fix_energy(r[4], *r[5:8]), r[5], r[6], r[7], r[8], None, *r[9:16], None, None]
    used, missing = set(), []
    # 1: curated Arabic names over USDA values
    for l in open(f"{HERE}/basics_usda.tsv", encoding="utf8"):
        if not l.strip(): continue
        ar, pat, unit, grams = l.rstrip("\n").split("\t")
        like = "%" in pat.replace("80%","").replace("20%","").replace("3.25%","").replace("1%","").replace("2%","").replace("65%","").replace("85%","")
        r = c.execute("select * from g where " + ("n ilike ?" if like else "lower(n)=lower(?)") + " and e is not null order by length(n), fdc_id limit 1", [pat]).fetchone()
        if not r: missing.append(ar); continue
        used.add(r[0]); add("usda:"+r[0], ar, r[1], None, None, 0, 1000, unit, float(grams), vals(r))
    assert not missing, missing
    # 2: Arabic dishes, estimated
    for ar, en, kitchen, unit, grams, v in dish_rows():
        add("dish:"+en, ar, en, kitchen, None, 1, 900, unit, grams, v)
    # 3: the rest of USDA's generic foods
    for r in c.execute("select * from g where e is not null order by fdc_id").fetchall():
        if r[0] in used or re.search(r"alcoholic|babyfood|infant formula|\bpork\b|\bbacon\b|\bham\b|\bbeer\b|\bwine\b|lard", r[1], re.I): continue
        add("usda:"+r[0], r[1], None, None, None, 2, 300 if r[2]=="sr_legacy_food" else 350, None, r[3] if r[3] and r[3] != 100 else None, vals(r))
    print("generic foods", n)
    # 4: packaged products
    names = {"calories":"energy-kcal","protein":"proteins","fat":"fat","carbs":"carbohydrates","fiber":"fiber","sugar":"sugars","saturatedFat":"saturated-fat",
             "transFat":"trans-fat","cholesterol":"cholesterol","sodium":"sodium","potassium":"potassium","calcium":"calcium","iron":"iron","vitaminC":"vitamin-c","vitaminA":"vitamin-a"}
    c.execute("set preserve_insertion_order=false; set memory_limit='10GB'")
    arab = ["en:"+x for x in "saudi-arabia united-arab-emirates kuwait qatar bahrain oman egypt jordan lebanon iraq yemen palestinian-territories syria".split()]
    q = f"""
      select code, list_filter(product_name, lambda x: x.lang='ar')[1]."text", list_filter(product_name, lambda x: x.lang='en')[1]."text",
        list_filter(product_name, lambda x: x.lang='main')[1]."text", brands, coalesce(unique_scans_n,0),
        try_cast(serving_quantity as double), list_has_any(countries_tags, {arab!r}) ar,
        {", ".join(f"list_filter(nutriments, lambda x: x.name='{v}')[1].\"100g\"" for v in names.values())}
      from read_parquet(?) where length(code) between 8 and 14 and coalesce(obsolete,false)=false
        and (list_has_any(countries_tags, {arab!r}) or coalesce(unique_scans_n,0)>=5)"""
    seen = set()
    for r in c.execute(q, [off]).fetchall():
        code, ar, en, mainn, brand, scans, sq, is_ar, *v = r
        name = (ar or en or mainn or "").strip()[:90]
        if not name or None in v[:4] or code in seen: continue
        kcal, p, f, cb = v[:4]
        a = atwater(p, f, cb)
        if not (0 <= kcal <= 900 and p+f+cb <= 105 and min(p,f,cb) >= 0): continue
        if a > 40 and not .6 < kcal/a < 1.4: continue   # label typed in wrong
        if any(x is not None and (x < 0 or x > 100) for x in v): v = v[:4]+[None]*(len(v)-4)
        v = [x if i < 8 or x is None else x*1000 for i, x in enumerate(v)]       # g -> mg
        if v[-1] is not None: v[-1] *= 1000                                       # vitamin A g -> µg
        seen.add(code)
        b = (brand or "").split(",")[0].strip()[:40] or None
        e2 = en.strip()[:90] if ar and en else None
        add("off:"+code, name, e2, b, code.lstrip("0"), 3, min(250, 40+scans//4) + (200 if is_ar else 0), None, sq if sq and 0 < sq <= 1000 else None, v)
    db.execute("create index food_barcode on food(barcode) where barcode is not null")
    db.execute("insert into food_fts(food_fts) values('optimize')")
    db.commit(); db.execute("vacuum"); db.close()
    print("total", n, "size MB", os.path.getsize(out)/1e6)

if __name__ == "__main__": main(*sys.argv[1:4])

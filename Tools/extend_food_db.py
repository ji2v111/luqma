"""Applies new rows of basics_usda.tsv and the dish lists to an existing foods.sqlite.

usage: extend_food_db.py [foods.sqlite]     (safe to run again; needs no source downloads)
"""
import os, sqlite3, sys
from build_food_db import HERE, KEYS, atwater, dish_rows, norm

db = sqlite3.connect(sys.argv[1] if len(sys.argv) > 1 else f"{HERE}/../App/Resources/foods.sqlite")
text = lambda *x: norm(" ".join(i for i in x if i))

# energy that USDA's cleaned dump left in kJ
for i, n, e, p, f, c in db.execute("select id,name,calories,protein,fat,carbs from food where src in (0,2)").fetchall():
    a = atwater(p, f, c)
    if a > 2 and e/a > 1.6 and "alcohol" not in n:
        print("kJ -> kcal", n, e); db.execute("update food set calories=? where id=?", [round(e/4.184, 2), i])

have = {n for n, in db.execute("select name from food where src<2")}
added = 0
for l in open(f"{HERE}/basics_usda.tsv", encoding="utf8"):
    if not l.strip(): continue
    ar, en, unit, grams = l.rstrip("\n").split("\t")
    if ar in have: continue
    r = db.execute("select * from food where src in (0,2) and (name=? or name_en=?) order by src desc", [en, en]).fetchone()
    if not r: print("missing", ar, "<-", en); continue
    if r[6] == 2:      # rename the English row
        db.execute("insert into food_fts(food_fts,rowid,t) values('delete',?,?)", [r[0], text(r[2], r[3], r[4])])
        db.execute("update food set name=?, name_en=?, src=0, pop=1000, serving=?, grams=? where id=?", [ar, en, unit, float(grams), r[0]])
        i = r[0]
    else:              # that row already has an Arabic name: add a second one
        i = db.execute("select max(id)+1 from food").fetchone()[0]
        db.execute(f"insert into food values({','.join('?'*(10+len(KEYS)))})", [i, r[1]+":"+unit+grams, ar, en, None, None, 0, 1000, unit, float(grams), *r[10:]])
    db.execute("insert into food_fts(rowid,t) values(?,?)", [i, text(ar, en)]); added += 1
db.execute("create index if not exists food_name on food(name) where src<2")
db.execute("create index if not exists food_kitchen on food(brand) where src=1")
for ar, en, kitchen, unit, grams, v in dish_rows():
    if ar in have:
        i, old = db.execute("select id,brand from food where name=? and src=1", [ar]).fetchone()
        if kitchen and old != kitchen:
            db.execute("insert into food_fts(food_fts,rowid,t) values('delete',?,?)", [i, text(ar, en, old)])
            db.execute("update food set brand=? where id=?", [kitchen, i])
            db.execute("insert into food_fts(rowid,t) values(?,?)", [i, text(ar, en, kitchen)])
        continue
    i = db.execute("select max(id)+1 from food").fetchone()[0]
    db.execute(f"insert into food values({','.join('?'*(10+len(KEYS)))})", [i, "dish:"+en, ar, en, kitchen, None, 1, 900, unit, grams, *v])
    db.execute("insert into food_fts(rowid,t) values(?,?)", [i, text(ar, en, kitchen)]); added += 1
db.execute("insert into food_fts(food_fts) values('optimize')"); db.commit(); db.execute("vacuum")
print("added", added, "| by source", db.execute("select src,count(*) from food group by src").fetchall())
print("duplicate refs", db.execute("select ref,count(*) from food group by ref having count(*)>1").fetchall())

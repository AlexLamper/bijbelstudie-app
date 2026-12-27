#!/usr/bin/env python3
"""Zet goedgekeurde lessen in de app: een compact bestand per studie en de Dart-index."""
import collections, json, os
from keur import H, alle, keur
from tekst import BOEKEN, load
APP = os.path.join(H, '../bijbelstudie_mobile')
per = collections.defaultdict(dict); weg = wacht = 0
# Only what a second reader has been through goes into the app.
nagelezen = {('boek-markus', 1), ('boek-markus', 2), ('boek-markus', 3), ('boek-leviticus', 16), ('boek-romeinen', 8), ('boek-openbaring', 12), ('boek-spreuken', 10)}
for p in load('pakketten.json'):
    if os.path.exists(f'{H}/controle/{p["id"]}.md'): nagelezen |= {(p['studie'], d) for d in p['lessen']}
for s, d in alle():
    if (s, d) not in nagelezen: wacht += 1; continue
    if keur(s, d)[0]: weg += 1; continue
    per[s][d] = json.load(open(f'{H}/uit/{s}/{d}.json'))
boek = {b['studie']: b['boek'] for b in BOEKEN}
volgorde = [b['studie'] for b in BOEKEN]
regels = []; titels = []
for s in volgorde:
    if s not in per: continue
    lessen = {str(d): per[s][d] for d in sorted(per[s])}
    doc = {'v': 3, 'book': boek.get(s) or next(iter(lessen.values()))['book'], 'studyId': s, 'lessons': lessen}
    json.dump(doc, open(f'{APP}/assets/leerpad/{s}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
    regels.append(f"  '{s}': {{{', '.join(map(str, sorted(per[s])))}}},")
    titels.append(f"  '{s}': {{\n" + ''.join(f"    {d}: {json.dumps(per[s][d]['title'], ensure_ascii=False)},\n" for d in sorted(per[s])) + '  },')
open(f'{APP}/lib/features/leerpad/data/leerpad_index.g.dart', 'w').write(
    "// Written by lessen/bouw.py. Do not edit.\n\n/// Study id to the days that have an interactive lesson.\n"
    "const leerpadIndex = <String, Set<int>>{\n" + '\n'.join(regels) + '\n};\n')
open(f'{APP}/lib/features/leerpad/data/leerpad_titles.g.dart', 'w').write(
    "// Written by lessen/bouw.py. Do not edit.\n\n/// Study id to the title of every lesson, by day. Kept apart from the lessons\n"
    "/// themselves so the path and the chapter choice need not load a whole book.\n"
    "const leerpadTitles = <String, Map<int, String>>{\n" + '\n'.join(titels).replace('$', '\\$') + '\n};\n')
print(sum(map(len, per.values())), 'lessen in de app,', wacht, 'wachten op controle,', weg, 'afgekeurd')

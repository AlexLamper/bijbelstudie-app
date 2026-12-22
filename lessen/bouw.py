#!/usr/bin/env python3
"""Zet goedgekeurde lessen in de app: een compact bestand per studie en de Dart-index."""
import collections, json, os
from keur import H, alle, keur
from tekst import BOEKEN, load
APP = os.path.join(H, '../bijbelstudie_mobile')
per = collections.defaultdict(dict); weg = 0
for s, d in alle():
    if keur(s, d)[0]: weg += 1; continue
    per[s][d] = json.load(open(f'{H}/uit/{s}/{d}.json'))
boek = {b['studie']: b['boek'] for b in BOEKEN}
volgorde = [b['studie'] for b in BOEKEN] + [t['study'] for t in load('themas.json')]
regels = []
for s in volgorde:
    if s not in per: continue
    lessen = {str(d): per[s][d] for d in sorted(per[s])}
    doc = {'v': 3, 'book': boek.get(s) or next(iter(lessen.values()))['book'], 'studyId': s, 'lessons': lessen}
    json.dump(doc, open(f'{APP}/assets/leerpad/{s}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
    regels.append(f"  '{s}': {{{', '.join(map(str, sorted(per[s])))}}},")
open(f'{APP}/lib/features/leerpad/data/leerpad_index.g.dart', 'w').write(
    "// Written by lessen/bouw.py. Do not edit.\n\n/// Study id to the days that have an interactive lesson.\n"
    "const leerpadIndex = <String, Set<int>>{\n" + '\n'.join(regels) + '\n};\n')
print(sum(map(len, per.values())), 'lessen in de app,', weg, 'afgekeurd en overgeslagen')

#!/usr/bin/env python3
"""Zet de inzichten in de app: assets/leerpad/inzichten/<studie>.json, een bestand per studie.
Alleen wat keur_inzicht.py goedkeurt gaat mee. Heeft dezelfde bronnen nodig als bron.py."""
import collections, json, os, re
from bron import BRON, EN, H, JSON, NAMEN, bron_van, grond, les_verzen, ref, verzen
from keur_inzicht import alles, keur
UIT = f'{H}/../bijbelstudie_mobile/assets/leerpad/inzichten'

def vorm(s):
    """Het woord zoals het in het vers staat, zonder zangtekens, scheidingen en leestekens."""
    return re.sub(r'[\u0591-\u05af\u05bd\u05c0\u05c3\u05c6/\\.,;:·¶\[\]()]', '', s).strip().strip('·')

def telling(boek, h): return max(map(int, JSON(f'{BRON}/original/{EN[NAMEN.index(boek)]}/{h}.json')))

os.makedirs(UIT, exist_ok=True)
per = collections.defaultdict(dict); fout = n = 0
for p, studie, doc in alles():
    for les, lijst in doc.items():
        if keur(studie, int(les), lijst): fout += 1; print('niet mee:', studie, les); continue
        boek, h, _, _ = les_verzen(studie, int(les)); schoon = []
        for x in sorted(lijst, key=lambda x: x['vers']):
            v = x['vers']; y = {'s': x['s'], 'c': h, 'v': v, 'ref': ref(boek, h, v)}
            if x['s'] == 'gr':
                woord = next(w for w in grond(boek, h)[v] if w['s'][:5] == x['strong'])
                y.update(w=x['woorden'], g=vorm(woord['h']), tr=x['translit'], l=x['letterlijk'], t=x['waarom'])
                # De grondtekst telt psalmverzen zonder het opschrift.
                og = v - (max(verzen(boek, h)) - telling(boek, h))
                if og != v: y['o'] = og
            else:
                y.update(t=x['kort'], q=x['citaat'], ref=bron_van(x['s'], boek, h, v)[1])
            schoon.append(y); n += 1
        per[studie][les] = schoon
for s, lessen in per.items():
    json.dump({'book': les_verzen(s, 1)[0], 'lessons': {k: lessen[k] for k in sorted(lessen, key=int)}},
              open(f'{UIT}/{s}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print(sum(map(len, per.values())), 'lessen,', n, 'inzichten,', fout, 'lessen niet mee')

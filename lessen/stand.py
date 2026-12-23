#!/usr/bin/env python3
"""Wat is klaar en wat is het volgende werk.  python3 lessen/stand.py [A|B] [aantal]"""
import json, os, sys
H = os.path.dirname(os.path.abspath(__file__))
P = json.load(open(f'{H}/pakketten.json'))
klaar = lambda p, d: os.path.exists(f'{H}/uit/{p["studie"]}/{d}.json')
na = lambda p: os.path.exists(f'{H}/controle/{p["id"]}.md')
wie = [a for a in sys.argv[1:] if a in 'AB']; n = next((int(a) for a in sys.argv[1:] if a.isdigit()), 8)
for acc in 'AB':
    q = [p for p in P if p['account'] == acc]; L = [(p, d) for p in q for d in p['lessen']]
    print(f'Account {acc}: {sum(klaar(*x) for x in L)} van {len(L)} lessen geschreven, {sum(map(na, q))} van {len(q)} pakketten gecontroleerd')
for g in sorted({p['groep'] for p in P if 'groep' in p}) if 'B' in wie else []:
    q = [p for p in P if p.get('groep') == g]; L = [(p, d) for p in q for d in p['lessen']]; c = sum(map(na, q))
    print(f'Groep {g}: {sum(klaar(*x) for x in L)}/{len(L)} geschreven, {c}/{len(q)} gecontroleerd{" - KLAAR" if c == len(q) else ""}:', *dict.fromkeys(p['studie'] for p in q))
for acc in wie:
    q = [p for p in P if p['account'] == acc]
    print('Te controleren:', ' '.join(p['id'] for p in q if all(klaar(p, d) for d in p['lessen']) and not na(p)) or '-')
    for p in [p for p in q if not all(klaar(p, d) for d in p['lessen'])][:n]:
        print('Te schrijven:', p['id'], p['studie'], *[d for d in p['lessen'] if not klaar(p, d)])

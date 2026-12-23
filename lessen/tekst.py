#!/usr/bin/env python3
"""Alles wat je nodig hebt voor een les.  python3 lessen/tekst.py <studie> <les> [<les> ...]
Eerste regel per boek: gegevens over het boek. Daarna per les de bijbeltekst (Statenvertaling)
en de plaatsen die op de kaart mogen."""
import gzip, json, os, sys
H = os.path.dirname(os.path.abspath(__file__))
load = lambda n: json.load(open(os.path.join(H, n)))
BIJBEL = json.load(gzip.open(os.path.join(H, 'statenvertaling.json.gz'), 'rt'))
BOEKEN = load('boeken.json')
PLAATSEN = json.load(open(os.path.join(H, '../bijbelstudie_mobile/assets/leerpad/places.json')))

def les(studie, dag):
    """-> (boek, hoofdstuk, van, tot, themales of None)"""
    for b in BOEKEN:
        if b['studie'] == studie:
            return b['boek'], dag, 1, max(map(int, BIJBEL[b['boek']][str(dag)])), None
    for t in []:  # theme studies were dropped
        if t['study'] == studie:
            l = next(l for l in t['lessons'] if l['day'] == dag)
            alles = max(map(int, BIJBEL[l['book']][str(l['chapter'])]))
            v = str(l.get('verseRange') or f'1-{alles}').replace(' ', '').split(',')[0].split('-')
            return l['book'], l['chapter'], int(v[0]), int(v[-1]), l
    raise SystemExit(f'onbekende studie {studie}')

def kaart_ok(naam, boek, hoofdstuk):
    """De app zoekt een plaats alleen op naam en neemt de eerste. Klopt die plek (binnen ca. 10 km) voor dit hoofdstuk?"""
    i = [b['boek'] for b in BOEKEN].index(boek); zelfde = [p for p in PLAATSEN if p[0] == naam]
    hier = [p for p in zelfde if any(int(d.split(':')[0]) == i and str(hoofdstuk) in d.split(':')[1].split(',') for d in p[3].split(';'))]
    return len(zelfde) < 2 or not hier or any(abs(p[1] - zelfde[0][1]) < .1 and abs(p[2] - zelfde[0][2]) < .1 for p in hier)

def plaatsen(boek, hoofdstuk):
    i = [b['boek'] for b in BOEKEN].index(boek)
    uit = []
    for naam, _, _, refs in PLAATSEN:
        for deel in refs.split(';'):
            b, c = deel.split(':')
            if int(b) == i and str(hoofdstuk) in c.split(','):
                if naam not in uit and kaart_ok(naam, boek, hoofdstuk): uit.append(naam)
    return uit

if __name__ == '__main__':
    studie, gezien = sys.argv[1], set()
    for dag in map(int, sys.argv[2:]):
        boek, c, van, tot, thema = les(studie, dag)
        if boek not in gezien:
            gezien.add(boek)
            b = next(b for b in BOEKEN if b['boek'] == boek)
            print(json.dumps({k: b[k] for k in ('boek', 'soort', 'schrijver', 'geschreven', 'thema', 'samenvatting', 'indeling')}, ensure_ascii=False))
        print(f'\n=== {studie} les {dag}: {boek} {c}:{van}-{tot}' + (f' - "{thema["title"]}" - {thema.get("focus", "")}' if thema else ''))
        for v, t in BIJBEL[boek][str(c)].items():
            if van <= int(v) <= tot: print(v, t)
        print('PLAATSEN:', ', '.join(plaatsen(boek, c)) or '(geen)')

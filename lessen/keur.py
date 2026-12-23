#!/usr/bin/env python3
"""Keurt lessen technisch.  python3 lessen/keur.py [<studie> [<les> ...]]   (niets = alles)"""
import collections, glob, json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tekst import BIJBEL, H, PLAATSEN, kaart_ok, les, load, plaatsen
ICONEN = set('book pen people calendar water dove desert fish heal pray house road crown cross mountain food crowd warning question family hand scroll search heart grain bed star'.split())
STAGES = {'Context', 'Verhaallijn', 'Gedachtegang', 'Lezen', 'Begrip', 'Verdieping'}
NAMEN = {p[0] for p in PLAATSEN}
VAN_B = {p['studie'] for p in load('pakketten.json') if p['account'] == 'B'}
LANG = {'title': 70, 'q': 150, 'reply': 230, 'exp': 260, 'value': 130, 'label': 32, 'wise': 200, 'body': 330, 'text': 330, 'desc': 130}

def keur(studie, dag):
    fout = []; f = fout.append
    pad = f'{H}/uit/{studie}/{dag}.json'
    try: ruw = open(pad).read(); l = json.loads(ruw)
    except Exception as e: return [f'niet leesbaar: {e}'], []
    boek, hoofdstuk, van, tot, _ = les(studie, dag)
    if l.get('chapter') != hoofdstuk: f(f'chapter moet {hoofdstuk} zijn')
    if l.get('book', boek) != boek: f(f'book moet {boek} zijn')
    if re.search('[–—]', ruw): f('lang streepje gebruikt, moet - zijn')
    if re.search(r'[Vv]ul (het|in)|ontbrekend|\.\.\.\.|___', ruw): f('invulvraag is verboden')

    def passage(p, waar):
        b, c = p.get('book', boek), str(p.get('chapter'))
        verzen = set(map(int, BIJBEL.get(b, {}).get(c, {})))
        a, z = p.get('from'), p.get('to', p.get('from'))
        if not isinstance(a, int) or not isinstance(z, int) or a > z or not set(range(a, z + 1)) <= verzen:
            f(f'{waar}: vers bestaat niet: {p}')
    def keuze(o, waar, vak):
        opt = o.get('options', [])
        if not 2 <= len(opt) <= 4 or len(set(opt)) != len(opt): f(f'{waar}: 2-4 verschillende opties nodig')
        if not isinstance(o.get('answer'), int) or not 0 <= o['answer'] < len(opt): f(f'{waar}: answer wijst niets aan'); return
        if not o.get(vak): f(f'{waar}: {vak} ontbreekt')
        if any(len(x) > 95 for x in opt): f(f'{waar}: optie langer dan 95 tekens')
        rest = [len(x) for i, x in enumerate(opt) if i != o['answer']]
        if len(opt) > 2 and len(opt[o['answer']]) > 1.9 * max(rest) and len(opt[o['answer']]) > 40: f(f'{waar}: het goede antwoord verraadt zich door zijn lengte')
    def lengtes(o, waar):
        if isinstance(o, dict):
            if 'icon' in o and o['icon'] not in ICONEN: f(f'{waar}: onbekend icoon {o["icon"]}')
            for k, v in o.items():
                if isinstance(v, str) and len(v) > LANG.get(k, 9999): f(f'{waar}: {k} is {len(v)} tekens, max {LANG[k]}: {v[:50]}')
                lengtes(v, waar)
        elif isinstance(o, list):
            for x in o: lengtes(x, waar)

    def plek(n, waar):
        if studie in VAN_B and n in NAMEN and not kaart_ok(n, boek, hoofdstuk): f(f'{waar}: de app toont bij {n} een andere plaats met dezelfde naam, gebruik deze niet op de kaart')
    steps = l.get('steps', []); ids, posities, soorten, verteld = [], [], collections.Counter(), ''
    if not 10 <= len(steps) <= 16: f(f'{len(steps)} stappen, moet 10-16 zijn')
    for n, s in enumerate(steps):
        t = s.get('t'); w = f'stap {n + 1} ({t})'; soorten[t] += 1; lengtes(s, w)
        if s.get('stage') not in STAGES: f(f'{w}: stage {s.get("stage")}')
        if t == 'info':
            if not s.get('title') or not (s.get('body') or s.get('facts')): f(f'{w}: titel en body of facts nodig')
            if len(s.get('facts', [])) > 4: f(f'{w}: max 4 facts')
            for p in s.get('passages', []): passage(p, w)
        elif t == 'outline':
            if not 2 <= len(s['parts']) <= 7 or not 0 <= s['current'] < len(s['parts']): f(f'{w}: 2-7 delen, current binnen de delen')
            for p in s['parts']:
                if not re.fullmatch(r'\d+(-\d+)?', p['range']): f(f'{w}: range moet "1" of "1-8" zijn: {p["range"]}')
        elif t == 'journey':
            sc = s['scenes']
            if not 3 <= len(sc) <= 6: f(f'{w}: 3-6 scenes')
            vragen = 0
            for c in sc:
                q = f'{w} "{c.get("title")}"'; ks = [b.get('k') for b in c['beats']]
                naam = 'Psalm ' if boek == 'Psalmen' else boek
                if not c.get('ref', '').startswith(naam): f(f'{q}: ref begint met {naam}')
                if not 2 <= len(ks) <= 7: f(f'{q}: 2-7 beats')
                if ks.count('ask') > 1: f(f'{q}: max 1 ask'); 
                if 'ask' in ks and ks.index('ask') < 2: f(f'{q}: ask pas na minstens 2 beats')
                if ks and ks[-1] == 'ask' and len(ks) < 3: f(f'{q}: te kort')
                vragen += ks.count('ask')
                if c.get('visual') not in ('map', 'photo', 'none'): f(f'{q}: visual map, photo of none')
                if c.get('visual') != 'none' and not c.get('place'): f(f'{q}: {c["visual"]} zonder place')
                for p in [c.get('place')] + c.get('mapPlaces', []):
                    if p and p not in NAMEN: f(f'{q}: onbekende plaats {p}')
                    if p: plek(p, q)
                for b in c['beats']:
                    if b['k'] == 'verse':
                        passage(b['passage'], q)
                        if b['passage'].get('to', b['passage']['from']) - b['passage']['from'] > 3: f(f'{q}: max 4 verzen per beat')
                    elif b['k'] == 'ask': keuze(b, q, 'reply'); posities.append((b['answer'], len(b['options'])))
                    elif b['k'] != 'text': f(f'{q}: onbekende beat {b["k"]}')
            if vragen < 2: f(f'{w}: minstens 2 asks in de verhaallijn')
        elif t == 'map':
            if len(s['focus']) < 2: f(f'{w}: minstens 2 plaatsen, anders geen kaartstap')
            for p in s['focus'] + list(s['notes']) + s.get('also', []):
                if p not in NAMEN: f(f'{w}: onbekende plaats {p}')
                plek(p, w)
            for k in s.get('tasks', []):
                if k['place'] not in s['focus']: f(f'{w}: {k["place"]} staat niet in focus')
            if not 1 <= len(s.get('tasks', [])) <= 3: f(f'{w}: 1-3 tasks')
        elif t == 'order':
            if not 3 <= len(s['items']) <= 4 or len(set(s['items'])) != len(s['items']): f(f'{w}: 3-4 verschillende items')
            if any(len(x) > 60 for x in s['items']): f(f'{w}: item langer dan 60 tekens')
        elif t == 'read':
            if not 1 <= len(s['passages']) <= 3: f(f'{w}: 1-3 stukken')
            for p in s['passages']: passage(p, w)
            if sum(p.get('to', p['from']) - p['from'] + 1 for p in s['passages']) > 24: f(f'{w}: samen max 24 verzen')
        elif t == 'mc':
            keuze(s, w, 'exp')
            if s.get('kind') not in ('Meerkeuze', 'Waar of onwaar', 'Denkvraag', 'Wie is het?', 'Wie zei het tegen wie'): f(f'{w}: kind')
            if s.get('kind') == 'Waar of onwaar' and s['options'] != ['Waar', 'Onwaar']: f(f'{w}: opties Waar, Onwaar')
            if s.get('kind') != 'Waar of onwaar': posities.append((s['answer'], len(s['options'])))
        elif t == 'match':
            if len(s['pairs']) != 3 or len({p[0] for p in s['pairs']}) != 3 or len({p[1] for p in s['pairs']}) != 3: f(f'{w}: 3 verschillende paren')
            if any(len(x) > 45 for p in s['pairs'] for x in p): f(f'{w}: paar-tekst langer dan 45 tekens')
        elif t != 'reflect': f(f'{w}: onbekende stap')
        if t in ('mc', 'match', 'order'):
            if not str(s.get('id', '')).startswith(f'{studie}_{dag}_'): f(f'{w}: id begint met {studie}_{dag}_')
            ids.append(s.get('id')); passage(s.get('passage', {}), w)
            if not s.get('exp'): f(f'{w}: exp ontbreekt')
    if len(set(ids)) != len(ids): f('dubbele id')
    for t, a, b in (('journey', 1, 1), ('read', 1, 1), ('mc', 4, 6), ('order', 0, 1), ('map', 0, 1), ('match', 1, 1), ('reflect', 1, 1), ('outline', 0, 1), ('info', 2, 3)):
        if not a <= soorten[t] <= b: f(f'{soorten[t]}x {t}, moet {a}-{b} zijn')
    if steps and steps[-1].get('t') != 'reflect': f('laatste stap moet reflect zijn')
    if len(posities) >= 5:
        i, n = collections.Counter(p for p, _ in posities).most_common(1)[0]
        if n > .67 * len(posities): f(f'het goede antwoord staat {n} van de {len(posities)} keer op plek {i + 1}, wissel af')
    return fout, ids

def alle():
    for p in sorted(glob.glob(f'{H}/uit/*/*.json')): yield p.split('/')[-2], int(p.split('/')[-1][:-5])

if __name__ == '__main__':
    a = sys.argv[1:]
    werk = list(alle()) if not a else [(a[0], int(d)) for d in a[1:]] or [x for x in alle() if x[0] == a[0]]
    slecht = 0
    for s, d in werk:
        fout, _ = keur(s, d)
        if fout:
            slecht += 1
            print(f'FOUT {s} {d}'); [print('  -', x) for x in fout]
    print(f'{len(werk) - slecht} van {len(werk)} goed'); sys.exit(slecht > 0)

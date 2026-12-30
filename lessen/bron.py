#!/usr/bin/env python3
"""Bronnen voor de inzichten in de lestekst: kanttekeningen, Matthew Henry, Calvijn en de grondtekst.

  python3 lessen/bron.py <studie> <les> [<les> ...]        alles wat je nodig hebt voor die lessen
  python3 lessen/bron.py --mh <studie> <les> <vers>        het hele stuk Matthew Henry bij dat vers
  python3 lessen/bron.py --vers <studie> <les> <vers>      alle grondwoorden van dat vers
  python3 lessen/bron.py --woord G4434                     waar dit grondwoord nog meer staat

De bronnen staan niet in deze repo. Zet INZICHT_BRONNEN op een map met daarin (links naar):
  bijbelapi-data/  de private datarepo      original/  public/data/original van de website
  TBESG.txt, TBESH.txt  de woordenboeken van STEPBible.org (CC BY 4.0)"""
import functools, json, math, os, re, sys, unicodedata
from tekst import BIJBEL, BOEKEN, H

BRON = os.environ.get('INZICHT_BRONNEN', '/home/claude/work/bronnen')
EN = ('Genesis Exodus Leviticus Numbers Deuteronomy Joshua Judges Ruth 1_Samuel 2_Samuel 1_Kings 2_Kings 1_Chronicles '
      '2_Chronicles Ezra Nehemiah Esther Job Psalms Proverbs Ecclesiastes Song_of_Solomon Isaiah Jeremiah Lamentations Ezekiel '
      'Daniel Hosea Joel Amos Obadiah Jonah Micah Nahum Habakkuk Zephaniah Haggai Zechariah Malachi Matthew Mark Luke John Acts '
      'Romans 1_Corinthians 2_Corinthians Galatians Ephesians Philippians Colossians 1_Thessalonians 2_Thessalonians 1_Timothy '
      '2_Timothy Titus Philemon Hebrews James 1_Peter 2_Peter 1_John 2_John 3_John Jude Revelation').split()
NAMEN = [b['boek'] for b in BOEKEN]
STUDIE = {b['studie']: b['boek'] for b in BOEKEN}
KALE = lambda s: ''.join(c for c in unicodedata.normalize('NFD', s) if not unicodedata.combining(c))
JSON = functools.lru_cache(None)(lambda p: json.load(open(p)) if os.path.exists(p) else {})

def norm(s):
    """Voor het vergelijken van een citaat met de bron: zonder opmaak, dubbele spaties en soorten aanhalingstekens."""
    s = re.sub(r'<sup>.*?</sup>', '', s); s = re.sub(r'<[^>]+>', '', s)
    s = s.replace('*', '').replace('’', "'").replace('‘', "'").replace('“', '"').replace('”', '"')
    s = s.replace('–', '-').replace('—', '-').replace('\xa0', ' ')
    return re.sub(r'\s+([,.;:!?])', r'\1', re.sub(r'\s+', ' ', s)).strip()

def verzen(boek, h): return {int(v): t for v, t in BIJBEL[boek][str(h)].items()}

def les_verzen(studie, les):
    """De verzen uit het eigen hoofdstuk die de les op een kaart laat zien."""
    l = json.load(open(f'{H}/uit/{studie}/{les}.json')); uit = set(); l.setdefault('book', STUDIE[studie])
    def loop(x):
        if isinstance(x, dict):
            if 'from' in x and 'chapter' in x and x['chapter'] == l['chapter'] and x.get('book', l['book']) == l['book']:
                uit.update(range(x['from'], x.get('to', x['from']) + 1))
            for y in x.values(): loop(y)
        elif isinstance(x, list):
            for y in x: loop(y)
    loop(l['steps']); return l['book'], l['chapter'], sorted(uit), l['title']

# ---------------------------------------------------------------- uitleggers
_map = functools.lru_cache(None)(lambda p: {KALE(n).lower(): n for n in os.listdir(p)})
def kanttekeningen(boek, h):
    """vers -> [noot, ...] zonder losse verwijzingen en zonder de uitgeschreven verwijsteksten."""
    p = f'{BRON}/bijbelapi-data/bijbelstudie/data/commentaries/kanttekeningen'
    naam = _map(p).get(EN[NAMEN.index(boek)].replace('_', ' ').lower())
    data = JSON(f'{p}/{naam}/{naam}{h}.json'); uit = {}
    vol = '|'.join(sorted(set(map(re.escape, NAMEN + ['Psalm', '1 Corinthiërs', '2 Corinthiërs', '2 Corinthiër', 'Colossenzen'])), key=len, reverse=True))
    for v, t in data.items():
        for n in re.findall(r'<p>(.*?)</p>', t, re.S):
            if re.match(r'\s*<sup>[a-z]+</sup>', n): continue
            n = re.split(rf'(?<=[.;,]) ?(?={vol} \d+:\d+(-\d+)? :)', norm(n))[0]
            if len(n) > 25: uit.setdefault(int(v), []).append(n)
    return uit

def henry(boek, h):
    """[(van, tot, tekst)]"""
    d = JSON(f'{BRON}/bijbelapi-data/data/commentaries/matthew_henry_nl.json')['books'][EN[NAMEN.index(boek)].replace('_', ' ')]['chapters'].get(str(h), {})
    k = sorted(int(x) for x in d if int(x) > 0); eind = max(verzen(boek, h))
    return [(a, (k[i + 1] - 1 if i + 1 < len(k) else eind), norm(d[str(a)])) for i, a in enumerate(k)]

def calvijn(boek, h):
    d = JSON(f'{BRON}/bijbelapi-data/data/commentaries/calvijn_nl.json')['books'][EN[NAMEN.index(boek)].replace('_', ' ')]['chapters'].get(str(h), {})
    # Calvijn telt een psalmopschrift niet mee, de Statenvertaling wel.
    g = JSON(f'{BRON}/original/{EN[NAMEN.index(boek)]}/{h}.json') if boek == 'Psalmen' else {}
    schuif = max(verzen(boek, h)) - max(map(int, g)) if g else 0
    return {int(v) + schuif: norm(t) for v, t in d.items() if int(v) > 0 and 'nog niet in het Nederlands' not in t}

def bron_van(s, boek, h, vers):
    """-> (tekst waarin het citaat moet staan, verwijzing)"""
    if s == 'kt': return ' '.join(kanttekeningen(boek, h).get(vers, [])), f'Kanttekening bij {ref(boek, h, vers)}'
    if s == 'cal': return calvijn(boek, h).get(vers, ''), f'Calvijn bij {ref(boek, h, vers)}'
    for a, b, t in henry(boek, h):
        if a <= vers <= b: return t, f'Matthew Henry bij {ref(boek, h, a)}' + (f'-{b}' if b > a else '')
    return '', ''

def ref(boek, h, v): return f'{"Psalm" if boek == "Psalmen" else boek} {h}:{v}'

def zinnen(tekst, woorden, n):
    """De best passende losse zinnen, met de zin ervoor als context."""
    z = [x.strip() for x in re.split(r'(?<=[.!?])\s+(?=[A-ZÉ"\'])', tekst)]; kans = []
    for i, x in enumerate(z):
        if not 60 <= len(x) <= 230 or re.search(r'\d+:\d+|vers \d|^\w{1,4}\.', x): continue
        w = {KALE(a).lower() for a in re.findall(r'\w{4,}', x)}
        kans.append((len(w & woorden) / (6 + len(w)) - i / (12 * len(z)), i))
    return [(z[i - 1][-140:] if i else '', z[i]) for _, i in sorted(sorted(kans, reverse=True)[:n], key=lambda k: k[1])]

# ---------------------------------------------------------------- grondtekst
@functools.lru_cache(None)
def lexicon():
    uit = {}
    for f in ('TBESG', 'TBESH'):
        for r in open(f'{BRON}/{f}.txt', encoding='utf-8'):
            d = r.rstrip('\n').split('\t')
            if len(d) < 7 or not re.match(r'[GH]\d{4}', d[0]): continue
            s = re.match(r'[GH]\d{4}', d[0])[0]
            uit.setdefault(s, []).append({'lemma': d[3].split(',')[0].strip(), 'tr': KALE(d[4].split(',')[0]).replace('.', '').strip(), 'soort': d[5], 'gloss': d[6],
                               'uitleg': re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', d[7] if len(d) > 7 else ''))[:260]})
    return uit

def woord(strong, e):
    """De woordenboekregel die past bij de vertaling [e] in het vers; een nummer kan meer dan een woord dekken."""
    lijst = lexicon().get(strong) or []
    st = lambda t: {a[:5] for a in re.findall(r'[a-z]{3,}', t.lower())}
    return max(lijst, key=lambda l: (3 * len(st(l['gloss']) & st(e)) + len(st(l['uitleg']) & st(e)) - 2 * bool(re.match('N:N', l['soort'])), -lijst.index(l)), default=None)

def grond(boek, h):
    """vers (Statenvertaling) -> [{h, t, e, s}], of {} als de telling niet zeker gelijk loopt."""
    d = JSON(f'{BRON}/original/{EN[NAMEN.index(boek)]}/{h}.json')
    if not d: return {}
    sv, og = max(verzen(boek, h)), max(map(int, d)); schuif = sv - og
    if schuif and not (boek == 'Psalmen' and schuif in (1, 2)): return {}
    return {int(v) + schuif: w for v, w in d.items()}

@functools.lru_cache(None)
def concordantie():
    uit = {}
    for b in NAMEN:
        for h in BIJBEL[b]:
            for v, ws in grond(b, int(h)).items():
                for w in ws:
                    l = uit.setdefault(w['s'][:5], [])
                    if not l or l[-1] != (b, int(h), v): l.append((b, int(h), v))
    return uit

def toon(studie, les):
    boek, h, mag, titel = les_verzen(studie, les); sv = verzen(boek, h)
    print(f'\n===== {studie} les {les}: {boek} {h} - "{titel}"\nVERZEN IN DE LES (alleen hier mag een inzicht bij):')
    toon_v = mag if len(mag) <= 26 else mag[:: len(mag) // 24 + 1]
    mag = toon_v
    for v in mag: print(v, sv.get(v, ''))
    kt = kanttekeningen(boek, h)
    lijst = sorted(((v, n) for v in mag for n in kt.get(v, [])), key=lambda x: (0 if 70 <= len(x[1]) <= 420 else 1, -min(len(x[1]), 300)))[:6]
    print('KANTTEKENINGEN (kt):')
    for v, n in sorted(lijst): print(f'  {v}| {n[:320]}')
    ca = calvijn(boek, h)
    if ca:
        print('CALVIJN (cal):')
        for v in [v for v in mag if v in ca][:4]:
            for voor, x in zinnen(ca[v], {KALE(a).lower() for a in re.findall(r'\w{4,}', sv.get(v, ''))}, 2): print(f'  {v}| ({voor}) >> {x}')
    print('MATTHEW HENRY (mh), de zin ervoor staat tussen haakjes:')
    stuk = [(a, b, t) for a, b, t in henry(boek, h) if any(a <= v <= b for v in mag)][:5]
    for a, b, t in stuk:
        w = {KALE(x).lower() for v in mag if a <= v <= b for x in re.findall(r'\w{4,}', sv.get(v, ''))}
        for voor, x in zinnen(t, w, max(1, 5 // len(stuk))): print(f'  {a}-{b}| ({voor}) >> {x}')
    g, con = grond(boek, h), concordantie(); kans = {}
    for v in mag:
        for w in g.get(v, []):
            s = w['s'][:5]; l = woord(s, w['e']); n = len(con.get(s, []))
            if not l or s in kans or n > 1100 or re.search(r'-[PLT]\b|N:N|:(T|D|C|Conj|Prep|Part|P|R)\b', l['soort']) or w['e'][:1].isupper() and l['gloss'][:1].isupper(): continue
            kans[s] = (v, w, l, n)
    print('GRONDWOORDEN (vers| strong lemma translit = betekenis; hier: vorm = vertaling; aantal verzen):' if g else 'GRONDWOORDEN: geen, de verstelling loopt hier niet gelijk. Gebruik alleen uitleggers.')
    per = {}
    for s, k in sorted(kans.items(), key=lambda k: abs(math.log(k[1][3] / 50) if k[1][3] else 9)): per.setdefault(k[0], []).append((s, k))
    beste = [x for rang in range(4) for v in sorted(per) for x in per[v][rang:rang + 1]][:20]
    for s, (v, w, l, n) in sorted(beste, key=lambda k: k[1][0]): print(f"  {v}| {s} {l['lemma']} {l['tr']} = {l['gloss']}; hier: {w['h']} = {w['e']}; {n}x")

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == '--woord':
        for s in a[1:]:
            print(s, lexicon().get(s)); r = concordantie().get(s, []); print(len(r), 'verzen')
            for b, h, v in r[:: max(1, len(r) // 25)][:28]: print('  ', ref(b, h, v), verzen(b, h).get(v, '')[:130])
    elif a[0] == '--vers':
        b, h, _, _ = les_verzen(a[1], int(a[2]))
        for v in map(int, a[3:]):
            print(ref(b, h, v), verzen(b, h).get(v, ''))
            for w in grond(b, h).get(v, []):
                l = woord(w['s'][:5], w['e']) or {}
                print(f"  {w['s'][:5]} {l.get('lemma')} {l.get('tr')} = {l.get('gloss')}; hier: {w['e']}; {len(concordantie().get(w['s'][:5], []))}x")
    elif a[0] == '--mh':
        b, h, _, _ = les_verzen(a[1], int(a[2])); print(bron_van('mh', b, h, int(a[3]))[0][:9000])
    else:
        for l in a[1:]: toon(a[0], int(l))

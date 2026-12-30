#!/usr/bin/env python3
"""Controleert inzichten.  python3 lessen/keur_inzicht.py [<bestand> ...]   (zonder bestand: alles)
Elk citaat moet letterlijk in de bron staan en elk grondwoord in het genoemde vers."""
import glob, json, os, re, sys
from bron import KALE, NAMEN, H, bron_van, concordantie, grond, les_verzen, lexicon, norm, verzen, ref

MAP = f'{H}/inzichten'
VELD = {'kt': {'s', 'vers', 'kort', 'citaat', 'woorden'}, 'gr': {'s', 'vers', 'strong', 'woorden', 'letterlijk', 'waarom', 'translit'}}
VELD['mh'] = VELD['cal'] = VELD['kt']
VERWIJS = re.compile('(' + '|'.join(sorted(map(re.escape, NAMEN + ['Psalm']), key=len, reverse=True)) + r') (\d+):(\d+)')

def plat(s): return re.sub(r'\W+', ' ', KALE(norm(s)).lower()).strip()
def in_vers(woord, tekst): return f' {plat(woord)} ' in f' {plat(tekst)} '

def keur(studie, les, lijst):
    f = []; boek, h, mag, _ = les_verzen(studie, les); sv = verzen(boek, h); per = {}; gezien = set()
    if not 1 <= len(lijst) <= 4: f.append(f'{len(lijst)} inzichten, 1 tot 4 mag')
    for i, x in enumerate(lijst, 1):
        fout = lambda t: f.append(f'inzicht {i}: {t}')
        s, v = x.get('s'), x.get('vers')
        if s not in VELD: fout(f'onbekende bron {s}'); continue
        if set(x) - VELD[s]: fout(f'onbekend veld {set(x) - VELD[s]}')
        if v not in mag: fout(f'vers {v} staat niet op een kaart in deze les'); continue
        per[v] = per.get(v, 0) + 1
        if per[v] > 2: fout(f'meer dan twee bij vers {v}')
        eigen = {k: t for k, t in x.items() if k in ('kort', 'letterlijk', 'waarom', 'translit')}
        for k, t in eigen.items():
            if re.search('[–—!]|\\*|<', t): fout(f'{k}: geen lang streepje, uitroepteken of opmaak')
            if re.search(r'\bzelfs dus\b|Volgens mij|\bje moet\b', t): fout(f'{k}: niet zo')
        w = x.get('woorden') or []
        if w and not in_vers(w[0], sv[v]): fout(f'"{w[0]}" staat niet zo in {ref(boek, h, v)} (Statenvertaling)')
        if len(w) > 7: fout('hooguit 7 woorden')
        if s == 'gr':
            st = x.get('strong', '')
            if (v, st) in gezien: fout('hetzelfde grondwoord twee keer')
            gezien.add((v, st))
            if st not in lexicon(): fout(f'onbekend nummer {st}')
            if st not in {g['s'][:5] for g in grond(boek, h).get(v, [])}: fout(f'{st} staat niet in {ref(boek, h, v)}')
            if not w: fout('woorden ontbreekt')
            if not 3 <= len(x.get('letterlijk', '')) <= 80: fout(f"letterlijk is {len(x.get('letterlijk', ''))} tekens, 3-80 mag")
            if not 50 <= len(x.get('waarom', '')) <= 240: fout(f"waarom is {len(x.get('waarom', ''))} tekens, 50-240 mag")
            for b, c, d in VERWIJS.findall(x.get('waarom', '')):
                b = 'Psalmen' if b == 'Psalm' else b
                if (b, int(c), int(d)) not in concordantie().get(st, []): fout(f'{st} staat niet in {b} {c}:{d}')
        else:
            bron, _ = bron_van(s, boek, h, v); q = x.get('citaat', '')
            if not 40 <= len(x.get('kort', '')) <= 210: fout(f"kort is {len(x.get('kort', ''))} tekens, 40-210 mag")
            if not 35 <= len(q) <= 280: fout(f'citaat is {len(q)} tekens, 35-280 mag')
            for stuk in filter(None, (d.strip() for d in q.split('...'))):
                if norm(stuk) not in bron: fout(f'citaat staat niet letterlijk in de bron: "{stuk[:60]}"')
    return f

def alles(bestanden=None):
    for p in sorted(bestanden or glob.glob(f'{MAP}/*/*.json')):
        yield p, os.path.basename(os.path.dirname(os.path.abspath(p))), json.load(open(p))

if __name__ == '__main__':
    n = fouten = 0
    for p, studie, doc in alles(sys.argv[1:]):
        for les, lijst in doc.items():
            n += 1
            for x in keur(studie, int(les), lijst): fouten += 1; print(f'{studie} {les}: {x}')
    print(f'{n} lessen, {fouten} fouten')

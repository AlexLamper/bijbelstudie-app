#!/usr/bin/env python3
"""Een les als leesbare tekst, om na te lezen.  python3 lessen/lees.py <studie> <les> ..."""
import json, sys
from tekst import H
p = lambda x: f"{x.get('book', '')} {x['chapter']}:{x['from']}-{x.get('to', x['from'])}".strip()
def opties(o): return ' | '.join(('*' if i == o['answer'] else '') + x for i, x in enumerate(o['options']))
for d in sys.argv[2:]:
    l = json.load(open(f'{H}/uit/{sys.argv[1]}/{d}.json')); print(f"\n##### {sys.argv[1]} {d}: {l['title']}")
    for s in l['steps']:
        t = s['t']; print(f"[{t} {s.get('stage', '')}]", s.get('title', ''), s.get('body', ''))
        for f in s.get('facts', []): print('   -', f['label'] + ':', f['value'])
        if s.get('passages'): print('   verzen:', ', '.join(map(p, s['passages'])), s.get('wise', ''))
        for x in s.get('parts', []): print('   -', x['range'], x['title'] + ':', x['desc'])
        for c in s.get('scenes', []):
            print(f"  ## {c['title']} ({c['ref']}) {c['visual']} {c.get('place') or ''}")
            for b in c['beats']:
                print('    ', b['text'] if b['k'] == 'text' else '[vers ' + p(b['passage']) + ']' if b['k'] == 'verse' else f"? {b['q']} {opties(b)} -> {b['reply']}")
        if t == 'map': print('  ', s['notes'], [(k['q'], k['place'], k['exp']) for k in s['tasks']])
        if t == 'order': print('  ', s['q'], s['items'], s['exp'])
        if t == 'mc': print(f"   {s['kind']}: {s['q']} {opties(s)} -> {s['exp']} ({p(s['passage'])})")
        if t == 'match': print('  ', s['pairs'], s['exp'])
        if t == 'reflect': print('  ', s['q'])

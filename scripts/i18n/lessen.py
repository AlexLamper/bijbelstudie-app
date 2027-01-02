#!/usr/bin/env python3
"""Copies the website's lessons and place names into the app, per language.

    python3 scripts/i18n/lessen.py <path to the website repo>

A study the website has not written yet in a language is skipped: the app shows
it in English (`leerpad_data.dart`, `lesson_titles.dart`). Run again once it is
there. Place names the website lacks come from scripts/i18n/places/.

Writes assets/leerpad/<language>/ and lib/features/leerpad/data/leerpad_titles_intl.g.dart.
Dutch lessons keep coming from lessen/bouw.py.
"""
import json, os, re, shutil, sys

app = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../bijbelstudie_mobile')
web = sys.argv[1]
# In the order of the Dutch titles: that is the order of the books.
order = re.findall(r"^  '([^']+)': ", open(f'{app}/lib/features/leerpad/data/leerpad_titles.g.dart', encoding='utf-8').read(), re.M)
dutch = [f'{study}.json' for study in order]
out = ['// Written by scripts/i18n/lessen.py. Do not edit.', '',
       '/// The lesson titles of `leerpad_titles.g.dart` in the other languages.',
       'const leerpadTitlesIntl = <String, Map<String, Map<int, String>>>{']
missing = {}
for lang in ('de', 'en', 'es', 'pt', 'fr'):
    target = f'{app}/assets/leerpad/{lang}'
    os.makedirs(target, exist_ok=True)
    out.append(f"  '{lang}': {{")
    for name, study in zip(dutch, order):
        source = f'{web}/lib/leerpad/lessons.{lang}/{name}'
        if not os.path.exists(source):
            missing[lang] = missing.get(lang, 0) + 1
            continue
        lessons = json.load(open(source, encoding='utf-8'))['lessons']
        want = json.load(open(f'{app}/assets/leerpad/{name}', encoding='utf-8'))['lessons']
        if set(lessons) != set(want):
            sys.exit(f'{lang}/{name}: andere lessen dan in het Nederlands')
        shutil.copyfile(source, f'{target}/{name}')
        out.append(f"    '{study}': {{")
        for day in sorted(lessons, key=int):
            title = json.dumps(lessons[day]['title'], ensure_ascii=False).replace('$', '\\$')
            out.append(f'      {day}: {title},')
        out.append('    },')
    out.append('  },')
    places = f'{web}/lib/i18n/places/{lang}.json'
    if not os.path.exists(places):
        places = os.path.join(os.path.dirname(os.path.abspath(__file__)), f'places/{lang}.json')
    shutil.copyfile(places, f'{target}/places-names.json')
out.append('};')
open(f'{app}/lib/features/leerpad/data/leerpad_titles_intl.g.dart', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print(len(dutch), 'studies per taal; nog niet op de website:', missing or 'niets')

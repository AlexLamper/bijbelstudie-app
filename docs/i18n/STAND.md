# De app in andere talen (BibleLeap) - stand en vervolg

Lees dit eerst in elke sessie. Doel: de Nederlandse app blijft precies zoals hij is, dezelfde code kan ook een andere
taal tonen. Duits was de eerste. De website doet hetzelfde, zie `docs/i18n/STAND.md` in de repo van de website.

Werk op de branch `i18n/bibleleap`. Nooit naar `main` pushen zonder ja van Alex: dat bouwt en uploadt naar de winkels.

## Hoe het werkt

- `lib/i18n/i18n.dart`: `tr('sleutel', {'veld': waarde})`. De taal wordt een keer gekozen, als eerste in `main()`, en
  verandert daarna niet meer. Daarom mag `tr` overal staan, ook buiten een widget.
- Nederlands, Duits, Engels, Spaans, Portugees (Brazilië) en Frans staan aan. Volgorde: `--dart-define=APP_LOCALE=de`, dan de keuze in Instellingen
  (`app.locale`, geldt na opnieuw openen), dan de taal van het toestel; een onbekende taal krijgt Engels.
- Wie de app al gebruikte toen er alleen Nederlands was, blijft Nederlands tot hij zelf kiest (zelfde account en notities).
- Per taal (`lib/i18n/content.dart`, naast `content.ts` en `brand.ts` van de website): merk, server
  (`<taal>.bibleleap.app`), standaardbijbel, commentaren, bibliotheek, socials, inzichten, Joel en Maleachi.
  Elke taal heeft een eigen server en dus eigen accounts en tokens.
- Lessen, lestitels en plaatsnamen: `python3 scripts/i18n/lessen.py <website-repo>` kopieert ze van de website.
- Buiten Dart: `ios/*/{nl,de,en,es,pt,fr}.lproj`, `res/values{,-nl,-de,-es,-pt,-fr}`, en de widgets (`app_language`).
- Winkelteksten: `docs/i18n/winkel/`.
- `assets/i18n/nl.json` is de bron. Het script schrijft er `lib/i18n/nl.g.dart` van, dat in de app zit: Nederlands
  wacht op geen bestand. Andere talen zijn een asset (regel in `pubspec.yaml`); wat daar ontbreekt is Nederlands.
- `books.dart`: de Nederlandse boeknaam blijft overal de sleutel, `bookLabel` / `refLabel` maken hem leesbaar
  (`Johannes 3:16` wordt `Johannes 3,16`). Lesverwijzingen en het dagvers
  van de server blijven Nederlands: toon ze altijd via `refLabel`, ook bij kopieren. De Android- en iOS-widget hebben hun
  eigen lijst boeknamen (`test_i18n/books_test.dart` vergelijkt ze). Een veld dat `book`, `bookName`, `ref`, `reference` of `passage` heet, gaat er vanzelf doorheen.
- `format.dart`: datums en getallen. Prijzen komen kant-en-klaar van de winkel. De teksten van Flutter zelf volgen de taal.

## Draaien

```bash
cd bijbelstudie_mobile && flutter pub get
flutter run --dart-define=APP_LOCALE=de          # Duits bekijken
flutter test test_i18n                           # taalkeuze, boeknamen, datums, schermen
cd ../scripts/i18n && dart pub get
dart run bin/extract.dart                        # wat staat er nog vast in de code? (0 = klaar)
dart run bin/extract.dart --doubt                # ook wat hij overslaat maar op tekst lijkt
dart run bin/extract.dart --write                # nieuwe tekst naar nl.json
dart run bin/prove.dart                          # is elke Nederlandse tekst nog gelijk aan origin/main?
dart run bin/translate.dart de --web <website>/lib/i18n/dict --todo te-vertalen.json
dart run bin/translate.dart de --in vertaald.json   # vertaalde teksten inlezen (sleutel: tekst)
dart run bin/translate.dart de --check              # 0 ontbrekend, 0 kapot: eis voordat een taal aan gaat
```

Schermen vergelijken: `SCREENS_OUT=/tmp/nieuw.json flutter test test_i18n/screens_test.dart`, hetzelfde in een kopie van `main`
(daar met een lege `prepare`), en de bestanden naast elkaar leggen. Met `SCREENS_LANG=proef` krijgt elke tekst uit het
woordenboek `<haken>`: wat er geen heeft staat nog vast, of is inhoud.

## Regels

1. Na elke `git merge origin/main`: `extract.dart --write`, `prove.dart`, `flutter analyze`, `flutter test test_i18n`.
   Bij een conflict in een scherm: neem de versie van `main` en laat het script zijn werk doen. Let op de bestanden die
   met de hand bewerkt zijn (`prove.dart --list`).
   `prove.dart` vergelijkt met `origin/main`. Staat daar nieuwe tekst die hier nog niet is samengevoegd, dan meldt hij
   die ook: voeg eerst samen, of geef `--from <commit>` mee.
2. Nieuwe schermtekst mag gewoon in het Nederlands in de code; het script verplaatst hem.
3. Nooit `tr` in een `const`, een standaardwaarde of een enum. Enum: veld `labelKey` met een getter `label => tr(labelKey)`;
   het script zet dan de sleutel in het argument. Standaardwaarde: maak het veld leeg en gebruik `veld ?? 'Tekst'`.
4. Vergelijk nooit met een schermtekst. Het script noemt zulke plekken ("met de hand te doen").
5. `// i18n-ignore` bij een regel, `// i18n-off` ... `// i18n-on` om een stuk, `// i18n-text` als een woord dat ook waarde is toch tekst is.

## Klaar (2 januari 2027)

- [x] 2.749 vindplaatsen in 2.655 sleutels; het script vindt niets meer
- [x] Bewijs: 168 bestanden onaangeraakt, 192 op elk teken gelijk na terugzetten, 47 met de hand bewerkt en per tekst nagekeken
- [x] 38 routes met voorbeeldgegevens: alle teksten en voorleeslabels gelijk aan `main`. Van ongeveer 11 daarvan
      (lespad, lessen, een studie, bibliotheek) is zonder server alleen het laden te zien; daar geldt alleen `prove.dart`
- [x] `flutter analyze`: 6 meldingen, dezelfde als op `main`
- [x] Duits: alle 2.656 sleutels (1.307 van de website, de rest met de hand); `--check` is groen
- [x] Engels: `en.json` is volledig; `--check` is groen

- [x] Spaans, Portugees en Frans: woordenboek volledig (1.301 sleutels van de website, de rest met de hand), `--check` groen
- [x] Standaardbijbels Reina-Valera 1909, Bíblia Livre en Louis Segond 1910
- [x] Versnummers van `luther1912`, `bsb`, `rv1909`, `blivre` en `lsg1910` uit de tabellen van de website (`telling.g.dart`, opnieuw
      maken met `python3 scripts/i18n/telling.py <website-repo>`), ook de verwijzingen boven de scènes
- [x] Winkelteksten `docs/i18n/winkel/{es,pt,fr}.md`; plaatsnamen in `scripts/i18n/places/` (de website heeft ze nog niet)

- [x] "Studie" heet in het Engels overal "Study" (beide tabbladen, paginatitel van Mijn pad en van een studie).
      "Leap" hoort alleen bij de merknaam: het opstartscherm toont in elke andere taal "BibleLeap", ook in het Duits.
      es, pt en fr hadden al het gewone woord; Duits gebruikt terecht "Studie"

## Nog te doen

- [ ] **Eerst:** de `<taal>.bibleleap.app`-sites bestaan nog niet (de en en gaven 404). Zonder die sites kan een
      anderstalige app niets laden: niet samenvoegen met `main` voor ze live zijn, met `/api/v1`, `/api/bible/daytext` en inloggen
      met Google en Apple
- [ ] De Android- en iOS-code (widgets, `Info.plist`, `project.pbxproj`) is niet gebouwd: hier is geen SDK
- [ ] Portugese en Franse lessen zijn op de website nog niet compleet; ontbrekende studies toont de app in het Engels.
      Draai `lessen.py` opnieuw zodra ze af zijn, en dien de winkelteksten pas daarna in
- [ ] Spaans, Portugees en Frans laten nalezen door iemand die de taal spreekt
- [ ] Op een echt toestel kijken in elke taal: lange woorden, afgebroken knoppen, appnaam, widget
- [ ] Overgenomen Duitse teksten nalezen op hun plek
- [ ] Gedeelde links (App Links / Universal Links) voor de bibleleap-adressen; nu openen die in de browser
- [ ] Het filmpje van de widget-uitleg (`assets/videos/`) is Nederlands; ook winkelschermafbeeldingen ontbreken
- [ ] "{kind} bij {reference} verwijderen" krijgt de soort in kleine letters (`note_row.dart`)
- [ ] `friend_suggestions_section.dart` kort "gezamenlijke vrienden" alleen in het Nederlands in

Bewust Nederlands gebleven: het beheer, voorbeeldgegevens, meldingen over een vraag en de prijsdiagnose (die gaan naar Alex).

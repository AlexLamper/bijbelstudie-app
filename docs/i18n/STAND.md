# De app in andere talen (BibleLeap) - stand en vervolg

Lees dit eerst in elke sessie. Doel: de Nederlandse app blijft precies zoals hij is, dezelfde code kan ook een andere
taal tonen. Eerst Duits. De website doet hetzelfde, zie `docs/i18n/STAND.md` in de repo van de website.

Werk op de branch `i18n/bibleleap`. Nooit naar `main` pushen zonder ja van Alex: dat bouwt en uploadt naar de winkels.

## Hoe het werkt

- `lib/i18n/i18n.dart`: `tr('sleutel', {'veld': waarde})`. De taal wordt een keer gekozen, als eerste in `main()`, en
  verandert daarna niet meer. Daarom mag `tr` overal staan, ook buiten een widget.
- Volgorde: `--dart-define=APP_LOCALE=de`, dan de opgeslagen keuze (`app.locale`), dan de taal van het toestel, dan Nederlands.
- Alleen Nederlands staat aan (`_released` in `app_locale.dart`). Opgeslagen keuze en toesteltaal tellen pas mee voor een
  taal die aan staat, of met de testvlag `--dart-define=I18N_PREVIEW=true`. Een gebruiker ziet dus nooit ineens Duits.
- `assets/i18n/nl.json` is de bron. Het script schrijft er `lib/i18n/nl.g.dart` van, dat in de app zit: Nederlands
  wacht op geen bestand. Andere talen zijn een asset (regel in `pubspec.yaml`); wat daar ontbreekt is Nederlands.
- `books.dart`: de Nederlandse boeknaam blijft overal de sleutel, `bookLabel` / `refLabel` maken hem leesbaar
  (`Johannes 3:16` wordt `Johannes 3,16`). Een veld dat `book`, `bookName`, `ref`, `reference` of `passage` heet, gaat er vanzelf doorheen.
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

## Nog te doen

- [ ] Overgenomen Duitse teksten nalezen op hun plek: de website kan een kort woord anders bedoelen
- [ ] "{kind} bij {reference} verwijderen" krijgt de soort in kleine letters (`note_row.dart`); in het Duits staat hij daarom tussen haakjes
- [ ] Op een echt toestel kijken in het Duits: lange woorden, afgebroken knoppen
- [ ] Server: de app praat met `www.bijbelstudie.io` en die antwoordt Nederlands. Duits vraagt een eigen adres
      (`API_BASE_URL`, `SITE_URL`, `PRIVACY_POLICY_URL`, `TERMS_OF_SERVICE_URL`). Daar komen ook vandaan: studietitels,
      knoptekst op het lespad, weekdagen in de reeks, foutmeldingen, meldingen
- [ ] Vaste adressen in tekst en code die naar bijbelstudie.io wijzen: uitnodiging, delen, `AppConfig`
- [ ] Inhoud per taal: `assets/leerpad/` en `leerpad_titles.g.dart` (1.189 lessen), inzichten, plaatsen op de kaart
- [ ] Standaardbijbel (`statenvertaling`) en standaardcommentaar (`kingcomments_nl`) per taal; rechten eerst nakijken
- [ ] Versnummering: `verse_numbering.dart` rekent om naar Nederlandse vertalingen
- [ ] Buiten Dart: widget op iOS (`ios/VerseWidget`) en Android (`strings_widget.xml`), toestemmingsteksten in `Info.plist`, app-naam, winkelteksten
- [ ] Een keuze voor de taal in Instellingen; `storeLocale` bestaat al, er roept nog niets hem aan
- [ ] `friend_suggestions_section.dart` kort "gezamenlijke vrienden" in door woorden te vervangen; in een andere taal staat daar de lange tekst
- [ ] Voorlezen: de app heeft geen voorleesstem in de code. Komt die er, gebruik dan `appLocale.tag`

Bewust Nederlands gebleven: het beheer, voorbeeldgegevens, meldingen over een vraag en de prijsdiagnose (die gaan naar Alex).

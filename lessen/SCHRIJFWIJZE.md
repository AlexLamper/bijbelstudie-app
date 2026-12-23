# Zo schrijf je een les

Je schrijft per bijbelhoofdstuk een interactieve les van ongeveer 5 minuten voor de app BijbelStudie.
De lezer is een Nederlandse beginner (denk aan iemand van 16 of 60 die de Bijbel nog niet kent) en wil het
hoofdstuk **begrijpen**, niet uit het hoofd leren. De les legt eerst uit en vraagt daarna.

## Werk

1. `python3 lessen/tekst.py <studie> <les> ...` geeft de boekgegevens, de bijbeltekst en de toegestane plaatsen.
2. Bekijk een keer het voorbeeld `lessen/uit/boek-markus/2.json`: dat is de norm voor toon en opbouw.
3. Schrijf `lessen/uit/<studie>/<les>.json` (per les een bestand, met de Write-tool).
4. `python3 lessen/keur.py <studie> <les> ...` en herstel tot alles goed is.

## Regels voor de inhoud

- **Alleen wat er staat.** Elke bewering over het hoofdstuk moet in de tekst staan, met het juiste vers. Niets
  verzinnen: geen gedachten, gevoelens of details die er niet staan.
- **Eerst vertellen, dan vragen.** Elk antwoord moet letterlijk of duidelijk al in de les verteld zijn, voor de vraag.
  Vraag nooit iets wat alleen in een nog niet getoond vers staat.
- **Begrip, geen geheugen.** Vraag naar wie, waarom, wat betekent dit. Nooit naar getallen, jaartallen of losse
  woorden. **Geen invulvragen** met een ontbrekend woord.
- Foute opties zijn geloofwaardig maar echt fout volgens de tekst, ongeveer even lang als het goede antwoord,
  nooit flauw. Wissel de plek van het goede antwoord af.
- **Achtergrond** (geschiedenis, gebruiken) alleen als het breed aanvaard is. Is iets onder uitleggers omstreden
  (schrijver, datering, doop, uitverkiezing, eindtijd, schepping in dagen), kies dan geen kant: "veel uitleggers
  denken", "christenen lezen dit verschillend". Schrijvers en datering: gebruik de boekgegevens.
- Het publiek is breed christelijk, ook reformatorisch. Schrijf eerbiedig. God en Jezus: Hij, Hem, Zijn blijft "zijn",
  zoals in het voorbeeld. Gebruik geen verkondiging of druk op de lezer ("jij moet").
- Oude Testament: leg het hoofdstuk eerst uit in zijn eigen tijd. Een lijn naar Jezus alleen als het Nieuwe Testament
  die zelf legt, en dan in Verdieping met die tekst als passage.
- Geweld, seksualiteit en straf: eerlijk, sober en kort. Geen details. Geen grappen.

- Vertalingen verschillen soms (een bijzin die ontbreekt, een vers dat anders telt). Laat een vraag nooit hangen aan een
  woord of zin die in een moderne vertaling anders kan zijn.

## Fouten die de controle het vaakst vond

- Een vraag waarvan het antwoord nog niet verteld was. Loop aan het eind elke `ask`, `mc`, `order` en `match` na en wijs
  voor jezelf de zin aan waar het antwoord al stond.
- Een `ask` in een scene waarvan het antwoord pas in de beat erna, in `reply` of in een `verse`-beat staat. Vertel het in een
  `text`-beat ervoor.
- Een verwijzing naar een ander bijbelboek uit het hoofd. Lees die verzen eerst na (`lessen/statenvertaling.json.gz`, via `BIJBEL` in `tekst.py`).
- Een foute optie die half waar is, of een kijktip (`wise`) over iets wat niet in het gekozen leesstuk staat.
- Dezelfde verwijzing in elke les (Job 42:7, Jakobus 5:11). Kies per les iets wat bij dit hoofdstuk hoort.
- Een vraag over een regel die vertalingen verschillend lezen. Zoek een regel die overal hetzelfde betekent.
- Een naam of beeld in `match` of `order` die in de verhaallijn nooit genoemd is. Elk paar moet al verteld zijn.
- Een detail dat niet in de tekst staat ("met gebogen hoofd", "die nacht"). Schrap het.
- Flauwe foute opties ("Hij wil boer worden"). Een foute optie is iets wat een beginner echt zou kunnen denken.
- Lessen die op elkaar lijken: steeds dezelfde leestip ("Lees rustig. Let op"), dezelfde slotvraag, dezelfde facts.
  Bekijk de titels, `wise` en `reflect` van de twee lessen ervoor en kies iets anders.

## Regels voor de taal

- Korte zinnen in de tegenwoordige tijd, taalniveau B1. Leg een moeilijk woord meteen uit ("Vasten is een tijd niet eten").
- Eigen woorden. **Citeer nooit bijbeltekst in jouw tekst**: gebruik een `verse`-beat, dan toont de app de vertaling
  van de lezer. De Statenvertaling die jij ziet is oud Nederlands, neem die woorden niet over.
- Namen zoals in de app: Mozes, Kapernaüm, Mattheüs, Farao als "de farao". God: "de HEER" mag, wees per boek gelijk.
- Alleen het gewone streepje `-`, nooit – of —. Geen emoji, geen uitroeptekens.

## Vier vormen

De techniek is gelijk, de invulling van de `journey` verschilt:

| Soort | `stage` en titel van de journey | Scenes |
|---|---|---|
| Verhaal (Genesis, Koningen, evangelien, Handelingen) | `Verhaallijn`, "Loop mee door Genesis 22" | De gebeurtenissen, een per scene |
| Psalm en wijsheid | `Gedachtegang`, "Stap voor stap door Psalm 23" | De stukken van het lied: wie spreekt, welk beeld, wat het betekent. Spreuken: 3-5 thema's uit het hoofdstuk |
| Profeet en wet | `Gedachtegang`, "Stap voor stap door Jesaja 40" | De situatie van toen, dan per stuk: wat wordt gezegd, tegen wie, waarom |
| Brief en Openbaring | `Gedachtegang`, "Stap voor stap door Romeinen 8" | De redenering: elke scene een stap, met een alledaags voorbeeld waar dat helpt |

Lange hoofdstukken: kies de hoofdlijn, sla de rest in een zin over. Lijsten en geslachtsregisters: vertel waarom de
lijst er staat en kies 3-4 namen of punten die ertoe doen.

## Opbouw (10-16 stappen, in deze volgorde)

1. `info` Context: wat moet je weten voor je begint. 2-4 `facts`. Les 1 van een boek: schrijver, eerste lezers, tijd, stijl.
2. `outline` (stage Context): alleen in les 1 van een boek en bij een nieuw deel. `current` telt vanaf 0.
3. `mc` met stage `Context`: een vraag over stap 1.
4. `journey`: 3-6 scenes van 2-6 beats, 2-4 `ask` in totaal. Lees de beats alsof iemand het je vertelt.
5. `map`: alleen als minstens 2 plaatsen in het hoofdstuk echt iets uitleggen. Anders weglaten.
6. `order`: alleen als er een echte volgorde is (gebeurtenissen of redenering). 3-4 korte items, in de goede volgorde.
7. `read`: 1-3 stukken om zelf te lezen, samen hooguit 24 verzen, met een kijktip in `wise`.
8. Stage `Begrip`: 3-5 keer `mc` (waarvan hooguit een `Waar of onwaar` en een `Denkvraag`) en een `match` met 3 paren.
9. `info` Verdieping: 1-2 stuks, iets wat het hoofdstuk echt dieper maakt.
10. `reflect` (stage Verdieping): een open vraag aan de lezer.

Beelden: per scene hooguit een, en alleen als het iets toevoegt. `visual`: `map` (met `place`, als de plek ertoe doet),
`photo` (een bekende plek die je vandaag nog kunt zien) of `none`. De meeste scenes hebben `none`.

## Precieze grenzen (keur.py let hierop)

- 4-6 keer `mc` in totaal, de Context-vraag meegeteld. `kind`: `Meerkeuze`, `Waar of onwaar`, `Denkvraag` of `Wie is het?`.
- Lengte in tekens: `text` en `body` 330 (liever 120-220), `q` 150, optie 95, `reply` 230, `exp` 260, fact-`value` 130,
  fact-`label` 32, order-item 60, match-tekst 45, `wise` 200.
- `order` en `map` krijgen dezelfde `stage` als de journey. Een `verse`-beat is hooguit 4 verzen.
- `ref` zoals een mens het leest: "Psalm 23:1-2", "Romeinen 8:5-13". In `book` staat altijd de boeknaam ("Psalmen").
- Geen plek? `"place":null`. Wijkt de spelling van een plaats af (Moriah, Kapernaum), dan alleen in `place`, `focus` en
  `notes`; in de lestekst schrijf je het gewone Nederlands (Moria, Kapernaüm).
- Gelijknamige plaatsen: de app neemt de plaats die bij dit hoofdstuk hoort. Gebruik daarom alleen namen uit de lijst PLAATSEN.
- Versnummers volgen de Statenvertaling uit `tekst.py`. Telt een vertaling anders, dan rekent de app ze zelf om.
- `outline`: in les 1 en bij het hoofdstuk waar een nieuw deel van de `indeling` begint.
- Hoofdlettergebruik: God en Jezus met Hij, Hem en Hij-vormen met hoofdletter, "zijn" klein ("bij zijn volk").
- Nieuwe Testament aanhalen in Verdieping mag bij een letterlijke aanhaling of een duidelijke, algemeen erkende verwijzing.

## Vorm

```json
{"title":"Korte titel, max 45 tekens","chapter":2,"book":"Markus","steps":[
 {"t":"info","stage":"Context","title":"","body":"","facts":[{"icon":"scroll","label":"","value":""}]},
 {"t":"outline","stage":"Context","title":"","body":"","current":0,"parts":[{"icon":"road","title":"","range":"1-8","desc":""}]},
 {"t":"mc","stage":"Context","id":"boek-markus_2_context","kind":"Meerkeuze","q":"","options":["","",""],"answer":1,"exp":"","passage":{"chapter":2,"from":16,"to":17}},
 {"t":"journey","stage":"Verhaallijn","title":"Loop mee door Markus 2","scenes":[
  {"title":"","ref":"Markus 2:1-5","icon":"bed","place":"Kapernaum","visual":"map","mapPlaces":[],"beats":[
   {"k":"text","text":""},{"k":"verse","passage":{"chapter":2,"from":5,"to":5}},
   {"k":"ask","q":"","options":["",""],"answer":0,"reply":""}]}]},
 {"t":"map","stage":"Verhaallijn","title":"","focus":["A","B"],"notes":{"A":"","B":""},"tasks":[{"q":"","place":"A","exp":""}]},
 {"t":"order","stage":"Verhaallijn","id":"boek-markus_2_volgorde","q":"","items":["","","",""],"exp":"","passage":{"chapter":2,"from":1,"to":28}},
 {"t":"read","stage":"Lezen","wise":"","passages":[{"chapter":2,"from":3,"to":12}]},
 {"t":"match","stage":"Begrip","id":"boek-markus_2_koppel","pairs":[["",""],["",""],["",""]],"exp":"","passage":{"chapter":2,"from":4,"to":7}},
 {"t":"info","stage":"Verdieping","title":"","body":"","passages":[{"book":"Mattheüs","chapter":9,"from":9,"to":9}]},
 {"t":"reflect","stage":"Verdieping","q":""}]}
```

- `id` = `<studie>_<les>_<woord>`, uniek. `place` en kaartplaatsen precies zoals in de lijst PLAATSEN van `tekst.py`.
- Iconen: book pen people calendar water dove desert fish heal pray house road crown cross mountain food crowd warning
  question family hand scroll search heart grain bed star. (`dove` tekent een waterdruppel.)

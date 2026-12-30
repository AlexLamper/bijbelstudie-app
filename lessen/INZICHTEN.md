# Zo schrijf je een inzicht

Een inzicht is een klein extraatje in de les: een onderstreept woord (de grondtekst) of een klein rond bolletje (een
uitlegger) bij een bijbeltekst. De lezer tikt erop als hij wil. Het moet in tien seconden iets toevoegen wat hij zonder
dit niet had gezien. De lezer is een Nederlandse beginner, breed christelijk en ook reformatorisch.

## Werk

1. `python3 lessen/bron.py <studie> <les> <les> ...` geeft per les de verzen, de uitleggers en de grondwoorden.
   Doe er 6 tot 8 tegelijk. De lijst met grondwoorden is een greep: mis je een woord, dan geeft
   `--vers <studie> <les> <vers>` alle woorden van een vers. Verder: `--mh <studie> <les> <vers>` (heel lang, zelden doen) en `--woord G4434`.
2. Schrijf `lessen/inzichten/<studie>/<van>-<tot>.json` (drie cijfers: `001-028.json`) met een object: les -> lijst.
3. `python3 lessen/keur_inzicht.py <bestand>` en herstel tot er 0 fouten zijn.

## Hoeveel

Per les 2 of 3 inzichten, liefst bij verschillende verzen: een of twee grondwoorden en een uitlegger. Alleen 1 als er
echt niets beters is, 4 alleen als ze alle vier sterk zijn. Is er voor een les geen grondtekst, dan twee uitleggers.
Elke les krijgt er minstens een.

## Vorm

```json
{"5": [
 {"s":"gr","vers":3,"strong":"G4434","woorden":["armen","arm"],"translit":"ptochos","letterlijk":"iemand die niets heeft en moet bedelen",
  "waarom":"Het Grieks heeft ook een woord voor wie weinig heeft en hard moet werken. Dat staat hier niet. Jezus kiest het woord voor een bedelaar: iemand met lege handen."},
 {"s":"kt","vers":3,"kort":"Arm van geest gaat hier niet over geld. Het zijn mensen die het van God verwachten en niet van zichzelf.",
  "citaat":"nederigen en gebrokenen van hart, die hun nietigheid verstaande, een klein gevoel van zichzelven hebben"}
]}
```

- `s`: `gr` (grondtekst, ook Hebreeuws en Aramees), `kt` (kanttekeningen), `mh` (Matthew Henry), `cal` (Calvijn).
- `woorden` (alleen bij `gr`): het eerste is het woord precies zoals het in de Statenvertaling van dat vers staat. Daarna
  hoe andere vertalingen (HSV, NBG, NBV) het waarschijnlijk schrijven. Losse woorden, geen "de" of "het" ervoor.
- `letterlijk`: wat het woord zelf betekent, kort, zonder hoofdletter en punt (3-80 tekens).
- `waarom` (50-240): wat je hierdoor in DIT vers ziet. Niet alleen de betekenis herhalen.
- `translit`: de gangbare schrijfwijze, kleine letters, zonder accenten: chesed, avon, sjaloom, pistis.
- `kort` (40-210): wat de uitlegger zegt, in jouw gewone taal. `citaat` (35-280): zijn woorden, letterlijk uit de bron.
  Weglaten mag met `...` ertussen. Een citaat is een lopende zin die je los kunt begrijpen, zonder opsomcijfers.

## Regels

- **Niets verzinnen.** Een uitlegger zegt alleen wat in het citaat staat. Staat het daar niet, dan schrijf je het niet.
- Grondtekst: blijf bij de gangbare woordenboekbetekenis. Geen woordspelletjes ("dynamiet"), geen betekenis die uit de
  losse delen van een woord is afgeleid, niet "eigenlijk staat er iets heel anders". Weet je het niet zeker, kies een ander woord.
- Beweer nooit "dit woord staat alleen hier" of "ook in ..." zonder het met `--woord` te hebben gezien. Een verwijzing in
  `waarom` ("Johannes 1:14") mag alleen als hetzelfde grondwoord daar staat; `keur_inzicht.py` kijkt dat na.
- Woorden die het aankijken waard zijn: waar het Nederlands iets verbergt (een beeld, een herhaling, twee betekenissen).
  Niet: namen, gewone woorden als zeggen, gaan, komen, huis, tenzij er echt iets te zien is.
- Omstreden uitleg (doop, uitverkiezing, eindtijd, Israël): kies een ander punt, of schrijf "Matthew Henry leest dit als".
  Geen citaten die neerbuigend zijn over Joden, Rome of andere mensen.
- Taal: korte zinnen, tegenwoordige tijd, niveau B1, eigen woorden. God en Jezus: Hij, Hem met hoofdletter. "De HEER" mag.
  Alleen het gewone streepje, geen uitroeptekens. Geen preek ("jij moet").
- Wissel af tussen lessen: niet vijf keer achter elkaar hetzelfde woord (chesed, heilig, genade) of steeds dezelfde zinsbouw.
  Hetzelfde grondwoord mag in een boek terugkomen, maar dan met een nieuw punt dat bij dat vers hoort.

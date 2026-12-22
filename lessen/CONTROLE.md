# Zo controleer je een pakket

Je hebt deze lessen niet geschreven. Lees eerst `SCHRIJFWIJZE.md`, dan per les de bijbeltekst
(`python3 lessen/tekst.py <studie> <les>`) en daarna `lessen/uit/<studie>/<les>.json`. Zoek fouten, herstel ze zelf in het bestand.

1. Klopt elke bewering, elk versnummer en elke `ref` met de tekst? Ook de foute opties: zijn ze echt fout?
2. Is precies een antwoord goed? Wijst `answer` (telt vanaf 0) het goede aan? Klopt `exp`?
3. Is het antwoord op elke vraag al verteld voordat de vraag komt?
4. Staat `order` in de volgorde van de tekst? Klopt elk paar in `match`, en kan geen ander paar ook goed zijn?
5. Omstreden punten: geen kant gekozen? Niets verzonnen, niets oneerbiedig?
6. Leest het als gewoon, warm Nederlands? Herschrijf stijve of vertaalde zinnen en overgenomen oud Nederlands.

Draai daarna `python3 lessen/keur.py <studie> <les> ...` tot alles goed is en schrijf `lessen/controle/<pakket>.md`:
per les een regel met wat je hersteld hebt, of "goed". Twijfels over de inhoud begin je met `TWIJFEL:`.

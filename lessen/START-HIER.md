# Opdracht voor Claude: alle bijbellessen van BijbelStudie

Dit bestand is voor een Claude-sessie met toegang tot GitHub-repo `AlexLamper/bijbelstudie-app`, branch `lessen`.
Alex heeft twee Claude-accounts. Het werk is verdeeld in twee helften die elkaar niet raken:

- **Account A**: Nieuwe Testament, Genesis, Exodus, Jozua, Ruth, Psalmen, Spreuken, Daniël, Jona en de themastudies.
- **Account B**: de rest van het Oude Testament.

Alex zegt welk account jij bent. Zegt hij niets, dan ben je **account B**.

**Staat de repo nog niet in je sessie?** Voeg `AlexLamper/bijbelstudie-app` toe (met schrijfrechten) en clone hem. Lukt dat niet, dan
moet Alex GitHub koppelen aan dit Claude-account; meld hem dat en stop.

## Jouw rol

Jij stuurt aan (Opus). Sonnet-agents schrijven en controleren, met `model: "sonnet"`. Lees `SCHRIJFWIJZE.md`, `CONTROLE.md` en
het voorbeeld `uit/boek-markus/2.json` een keer zelf. Vraag Alex niets tenzij je echt vastloopt.

1. `git fetch origin lessen && git checkout lessen && git pull --rebase origin lessen`
2. `python3 lessen/stand.py <A of B> 12` toont wat al klaar is en wat het volgende werk is.
3. Start per pakket een schrijf-agent, zoveel tegelijk als het account toelaat (begin met 6). Opdracht aan de agent:
   > Werk in `<pad van de repo>`. Lees `lessen/SCHRIJFWIJZE.md` en volg het precies. Schrijf pakket `<id>`: studie `<studie>`,
   > lessen `<nummers>`. Raak alleen die bestanden in `lessen/uit/` aan. Geen git. Meld in twee zinnen wat klaar is en waar je twijfelt.
4. Is een pakket geschreven, start dan een **andere** Sonnet-agent:
   > Werk in `<pad van de repo>`. Lees `lessen/CONTROLE.md` en controleer pakket `<id>`: studie `<studie>`, lessen `<nummers>`. Geen git.
5. Lees zelf uit elk vijfde pakket een les na en alle regels met `TWIJFEL:`. Zie je een fout die vaker voorkomt, scherp
   dan `SCHRIJFWIJZE.md` aan.
6. Sla vaak op, minstens na elke ronde:
   `python3 lessen/keur.py && git add lessen && git commit -m "Lessen: <pakketten>" && git pull --rebase origin lessen && git push origin lessen`
7. Ga door tot `stand.py` voor jouw account alles geschreven en gecontroleerd meldt.

Raakt de limiet op: sla op met stap 6 en stop. Een nieuwe sessie begint gewoon weer bij stap 1; `stand.py` weet waar je was.

## Niet doen

- **Niet naar `main` pushen** en geen builds starten. Account A voegt de lessen samen en maakt de builds.
- Geen pakketten van het andere account doen, geen bestanden buiten `lessen/` wijzigen.

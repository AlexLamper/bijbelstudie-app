# Opdracht voor Claude: de rest van de bijbellessen van BijbelStudie

Dit bestand is voor een Claude-sessie met schrijftoegang tot de GitHub-repo's `AlexLamper/bijbelstudie-app` (de lessen, branch
`lessen`) en `AlexLamper/BijbelStudie` (de website, branch `main`).

Alex heeft twee Claude-accounts. **Account A is klaar** en staat live: Nieuwe Testament, Genesis, Exodus, Jozua, Ruth, Psalmen,
Spreuken, Daniël en Jona. **Jij bent account B**: de rest van het Oude Testament, 613 lessen in 81 pakketten en 8 groepen.
Jij schrijft, laat controleren en zet elke groep zelf live.

**Staan de repo's nog niet in je sessie?** Voeg ze allebei toe met schrijfrechten en clone ze. Lukt dat niet, dan moet Alex GitHub
koppelen aan dit Claude-account; meld hem dat en stop.

## Jouw rol

Jij stuurt aan (Opus) en schrijft zelf geen lessen. **Alle schrijvers en controleurs zijn agents met `model: "sonnet"`.** Alex
heeft gevraagd om dit met agents te doen. Lees `SCHRIJFWIJZE.md`, `CONTROLE.md` en het voorbeeld `uit/boek-markus/2.json` een
keer zelf. Vraag Alex niets tenzij je echt vastloopt.

1. `git fetch origin && git checkout lessen && git pull --rebase origin lessen`
2. `python3 lessen/stand.py B 12` toont de groepen, wat klaar is en wat het volgende werk is. Houd die volgorde aan: de meest
   gelezen boeken staan vooraan.
3. Start per pakket een schrijf-agent, 6 tegelijk (meer mag als het goed gaat). Opdracht aan de agent:
   > Werk in `<pad van de repo>`. Lees `lessen/SCHRIJFWIJZE.md` en volg het precies. Schrijf pakket `<id>`: studie `<studie>`,
   > lessen `<nummers>`. Raak alleen die bestanden in `lessen/uit/` aan. Geen git. Meld in twee zinnen wat klaar is en waar je twijfelt.
4. Is een pakket geschreven, start dan een **andere** Sonnet-agent. De schrijver controleert nooit zijn eigen werk:
   > Werk in `<pad van de repo>`. Lees `lessen/CONTROLE.md` en controleer pakket `<id>`: studie `<studie>`, lessen `<nummers>`. Geen git.
5. Lees zelf uit elk vijfde pakket een les na en alle regels met `TWIJFEL:`. Zie je een fout die vaker voorkomt, scherp
   dan `SCHRIJFWIJZE.md` aan.
6. Sla vaak op, minstens na elke ronde:
   `python3 lessen/keur.py && git add lessen && git commit -m "Lessen: <pakketten>" && git pull --rebase origin lessen && git push origin lessen`
7. Meldt `stand.py` een groep als KLAAR, zet hem dan live (hieronder) en ga door met de volgende groep, tot alle 8 klaar zijn.

Raakt de limiet op: sla op met stap 6 en stop. Een nieuwe sessie begint gewoon weer bij stap 1; `stand.py` weet waar je was.

## Een groep live zetten

Alex heeft toestemming gegeven om elke groep na de controle direct live te zetten, met een nieuwe app-build.

1. Alles opgeslagen (stap 6)? Dan: `bash lessen/naar-live.sh <pad van de website-repo> "<boeken van de groep>"`.
   Eerst droog oefenen kan met `PROEF=1` ervoor; zet daarna beide repo's terug met `git reset --hard` als er niets anders open staat.
2. Dit pusht naar `main` van de app (start vanzelf de iOS- en Android-build) en naar `main` van de website (Vercel zet het live).
   Alleen lessen die een controleur heeft nagelezen gaan mee; de rest houdt de gewone les.
3. Controleer met `gh run list --repo AlexLamper/bijbelstudie-app --limit 4` dat de builds slagen, en dat de Vercel-deploy van de
   website groen is. Meld Alex daarna in twee zinnen welke boeken live staan.
4. Zet een groep in een keer live, niet per boek: elke push naar `main` van de app kost een build.

## Niet doen

- In de app-repo alleen bestanden in `lessen/` wijzigen; de rest doet `naar-live.sh`. In de website-repo zelf niets wijzigen.
- Geen lessen van account A herschrijven. Nooit `git push --force`.

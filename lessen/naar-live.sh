#!/usr/bin/env bash
# Zet alle gecontroleerde lessen live: app (main = TestFlight + Play) en website (main = Vercel).
# Gebruik: bash lessen/naar-live.sh <pad naar de website-repo> "<boeken>"
# Eerst alles op branch `lessen` committen en pushen. Bij een fout stopt het script en gaat er niets half live.
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"; WEB="$(cd "$1" && pwd)"; WAT="$2"
[ "$(git -C "$APP" branch --show-current)" = lessen ] || { echo "Sta op branch lessen"; exit 1; }
[ -z "$(git -C "$APP" status --porcelain)" ] || { echo "App-repo heeft losse wijzigingen, commit die eerst"; exit 1; }
[ -z "$(git -C "$WEB" status --porcelain)" ] || { echo "Website-repo heeft losse wijzigingen"; exit 1; }

# App: het nieuwste main erbij, bouwen, controleren, en dan pas naar main.
cd "$APP"
# Een ondiepe kloon kent de gezamenlijke geschiedenis niet en kan dan niet samenvoegen.
for r in "$APP" "$WEB"; do
  if [ "$(git -C "$r" rev-parse --is-shallow-repository)" = true ]; then git -C "$r" fetch --unshallow origin; fi
done
git fetch origin
git merge --no-edit origin/main
python3 lessen/bouw.py
git add bijbelstudie_mobile/assets/leerpad bijbelstudie_mobile/lib/features/leerpad/data/leerpad_index.g.dart
git diff --cached --quiet && { echo "Niets nieuws om live te zetten"; exit 0; }
git diff --cached --name-only | grep -q 'places.json\|basemap.json' && { echo "Kaartbestanden horen niet te wijzigen"; exit 1; }
for f in bijbelstudie_mobile/assets/leerpad/*.json; do python3 -m json.tool "$f" > /dev/null; done

# Website: dezelfde bestanden, ongewijzigd gekopieerd.
git -C "$WEB" fetch origin
git -C "$WEB" checkout -q main
git -C "$WEB" merge --ff-only origin/main
for f in bijbelstudie_mobile/assets/leerpad/*.json; do
  case "$(basename "$f")" in basemap.json|places.json) ;; *) cp "$f" "$WEB/lib/leerpad/lessons/";; esac
done
git -C "$WEB" add lib/leerpad/lessons

[ -n "${PROEF:-}" ] && { echo "PROEF: niets gecommit of gepusht"; git diff --cached --stat | tail -3; git -C "$WEB" diff --cached --stat | tail -3; exit 0; }
git commit -m "Lessons live: $WAT"
git push origin lessen
git push origin HEAD:main
git -C "$WEB" diff --cached --quiet || { git -C "$WEB" commit -m "Lessons live: $WAT"; git -C "$WEB" push origin main; }
echo "Live gezet: $WAT"

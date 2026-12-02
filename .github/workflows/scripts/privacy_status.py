"""Read-only: print the App Privacy ("nutrition label") declarations.

These live in App Store Connect, not in the repo, so a feature that starts
collecting something new (a profile photo, a searchable name) does not update
them. This prints what Apple currently has on file so the gap is visible
before a submission.

The App Privacy endpoints have moved around between API versions, so each
shape is tried in turn and the first one that answers wins. A failure here is
never fatal: it only means the labels have to be read in the web UI.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from submit_review import call, log  # noqa: E402

bundle_id = os.environ["BUNDLE_ID"]
apps = [a for a in call("GET", f"apps?filter[bundleId]={bundle_id}")["data"]
        if a["attributes"]["bundleId"] == bundle_id]
if not apps:
    log(f"::error::No app found for {bundle_id}")
    sys.exit(1)
app_id = apps[0]["id"]
log(f"== App Privacy for {apps[0]['attributes']['name']} ({bundle_id})")

CANDIDATES = [
    f"apps/{app_id}/appDataUsages?include=category,dataProtection,purpose&limit=200",
    f"appDataUsages?filter[app]={app_id}&include=category,dataProtection,purpose&limit=200",
    f"apps/{app_id}/dataUsages?limit=200",
]

payload = None
for path in CANDIDATES:
    try:
        payload = call("GET", path)
        log(f"(read via {path.split('?')[0]})")
        break
    except Exception as exc:  # noqa: BLE001
        log(f"(not available: {path.split('?')[0]} -> {type(exc).__name__})")

if payload is None:
    log("::warning::Could not read the App Privacy declarations over the API. "
        "Check them by hand: App Store Connect -> App Privacy.")
    sys.exit(0)

names = {}
for inc in payload.get("included", []):
    attrs = inc.get("attributes", {})
    label = attrs.get("deletedDate") and "(deleted)" or ""
    names[(inc["type"], inc["id"])] = (
        attrs.get("name") or attrs.get("identifier") or inc["id"]) + label

rows = payload.get("data", [])
if not rows:
    log("NOTHING DECLARED: App Store Connect has no data-collection entries on file.")
else:
    log(f"{len(rows)} declaration(s) on file:")
    for row in rows:
        rel = row.get("relationships", {})
        parts = []
        for key in ("category", "dataProtection", "purpose"):
            ref = (rel.get(key, {}).get("data") or {})
            if ref:
                parts.append(f"{key}={names.get((ref['type'], ref['id']), ref['id'])}")
        log("  - " + (", ".join(parts) or json.dumps(row.get("attributes", {}))[:200]))

try:
    pub = call("GET", f"apps/{app_id}/appDataUsagesPublishState")
    log(f"Published: {pub.get('data', {}).get('attributes', {}).get('published')}")
except Exception as exc:  # noqa: BLE001
    log(f"(publish state not readable: {type(exc).__name__})")

log("")
log("REMINDER: this release adds uploaded profile photos (user content) and")
log("makes accounts searchable by name. If 'User Content / Photos' is not in")
log("the list above, the label is out of date and has to be set in the web UI.")

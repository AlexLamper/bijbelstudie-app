# BijbelStudie — Flutter iOS/Android app

Flutter client for www.bijbelstudie.io. The Flutter project is
`bijbelstudie_mobile/`; the repo root only holds docs, screenshots and CI.
The Next.js backend it talks to is a **separate repo** at `C:\Projects\bijbelstudie`
— it is not here, so don't go looking for `/api/v1` handlers in this tree.

## Layout

Feature-first clean architecture under `bijbelstudie_mobile/lib/`:

- `core/` — `api/api_client.dart` (Dio + bearer refresh), `config/app_config.dart`
  (base URLs, dart-defines), `router/app_router.dart` (go_router, all routes),
  `theme/app_theme.dart`, `ui/` (shared widgets), `db/content_cache.dart` (sqflite
  chapter cache), `data/bible_books.dart`, `notifications/`, `preview/`.
- `features/<name>/` — each with `data/` (repositories, models, local storage),
  `domain/` (entities), `present/` (screens + Riverpod providers).
  Features: `ai auth bible commentary daily_goal dashboard feedback groups notes progress_tree
  onboarding premium profile resources search settings studies study`.
- `features/daily_goal/` is the Duolingo-style daily goal (5/10/15/20 minutes, stored
  server-side at `/api/v1/daily-goal`), the reading clock that counts foreground time
  on reading screens, and Start's progress strip (goal ring + level + XP bar).
  Reminder frequency is decided by `core/notifications/reminder_policy.dart`
  (cap 2/day, 1 for readers who ignore them; at most 5 armed per open, 3 for them).
- `features/progress_tree/` holds level, XP, streak, freezes and badges (`treeStateProvider`,
  the XP bus, the level-up card). Only the name is left of the progress tree: the tree, its
  scenes and its studio were scrapped in Dec 2026 for the learning path, so never show or
  mention a tree ("je boom") to the reader; `/profile/boom` redirects to `/profile`.
  `domain/level_curve.dart` must keep the server's numbers. The word `levensboom` stays in the
  payload key and the `/levensboom` endpoint, `tree_*` in analytics ids and notification types:
  wire and history. The server still sends tree fields; `TreeState.fromJson` ignores them.
- `features/leerpad/` holds the interactive lessons inside "Mijn pad": one JSON per study in
  `assets/leerpad/<studyId>.json` plus `data/leerpad_index.g.dart`, both WRITTEN BY
  `python3 lessen/bouw.py` - edit the lesson in `lessen/uit/<studyId>/<chapter>.json` and rebuild.
  Only lessons with a report in `lessen/controle/` go in; `lessen/keur.py` checks them.
  `/studie/:studyId/:day` opens the lesson, else the classic one. The app offers Bible books only
  (`isBookStudy`), no theme studies. Path, energy, XP and completion stay the server's. Maps are
  drawn offline from `basemap.json` (Natural Earth) with places from `places.json` (OpenBible.info).
  Lessons count verses like the Statenvertaling; `domain/verse_numbering.dart` turns them into the
  numbering of the reader's translation (mirror of `lib/leerpad/verseNumbering.ts` on the website,
  edit both; the own Bible of
  another language follows `telling.g.dart`, made by `scripts/i18n/telling.py`). Places share names: `PlacesIndex.byName` needs the book and chapter.
- `features/learn/present/path_art/` holds the moving drawings beside "Mijn pad" (Dart
  canvas code, no image files). `art_kit.dart` is the palette and motion, `art_for.dart` maps
  every bible chapter to a drawing, `art_layout.dart` places them. Never draw God or Jesus.
- `test/` — test files plus `screenshot_fixtures.dart`. **Gitignored** (local-only,
  not on GitHub); keep writing tests there, they just are not committed.

Screen ↔ file mapping is 1:1 by feature name: the Start tab is
`features/dashboard/present/dashboard_screen.dart`, the split reader is
`features/study/present/study_screen.dart`, the reader is
`features/bible/present/read_screen.dart`.

## Stack

Riverpod 3 (state) · go_router 17 (routing) · Dio + http (network) ·
sqflite + shared_preferences + flutter_secure_storage (persistence) ·
purchases_flutter / RevenueCat (subscriptions) · google_sign_in +
sign_in_with_apple (auth).

## Conventions

- UI strings are **Dutch**. Code, comments and identifiers are English.
- Providers live beside their screens in `present/`, named `<thing>Provider`.
- Repositories take the `ApiClient`; screens never call Dio directly.
- Auth is `Authorization: Bearer <jwt>` against `/api/v1/*`; the website's
  cookie auth is a different client and irrelevant here.
- Licensed translations may be read but not harvested: `features/bible/domain/copy_policy.dart`
  holds the id list (mirror of the website's `lib/bibleCopyPolicy.ts`). Reader verses stay plain
  `Text.rich` — never `SelectableText`/`SelectionArea` for scripture. Whole-chapter share and the
  bulk offline download are refused for a restricted translation, and its chapters are
  held in memory only (never written to the sqflite content cache - see `BibleRepository._fetchRestricted`); the verse sheet's Kopiëren row
  (one verse + citation) stays on for every translation. `ApiClient` sends
  `X-Bs-Capabilities: copy-guard`; drop that header and the licensed translations vanish from the
  picker, by server design.
- Release/signing work is documented in `docs/ios-release-setup.md` and
  `docs/handoff-manual-steps.md` — read those before touching iOS signing,
  and don't re-derive it from the Xcode project.

## Commands

Run from `bijbelstudie_mobile/`, through the **Bash tool** (a PreToolUse hook
trims Flutter output there; the PowerShell tool gets the untrimmed version):

```bash
flutter test                 # full suite
flutter test test/x_test.dart   # one file — prefer this
flutter analyze
flutter pub get
```

## Keep context small

This repo has cheap ways to waste a lot of tokens. Avoid them:

- **Never read whole large files.** `test/screenshot_fixtures.dart` (66 KB),
  `dashboard_screen.dart`, `app_theme.dart` and `app_widgets.dart` are 20–30 KB
  each. Grep for the symbol, then read the surrounding lines with an offset.
- **Never read `screenshots/`.** Those are 0.5–1.2 MB PNG/JPGs; each one costs
  more than a whole source file. Denied in `.claude/settings.json`.
- **Never traverse `build/` (2.8 GB) or `.dart_tool/` (113 MB)** with `find`,
  `ls -R` or `du`. Scope every search to `lib/` or `test/`.
- **Run one test file, not the suite,** while iterating. The suite includes
  widget-render and screenshot tests.
- `bijbelstudie-ios-build-prompt.md` (26 KB) is a historical one-shot prompt.
  It is not current documentation — don't read it unless asked.
- Prefer `gh` over fetching GitHub pages, and `git log -n 5 --oneline` over
  unbounded log output.

# Compact instructions

When compacting, keep: the current file paths and symbols under edit, test
failures verbatim, and any App Store / signing constraint already established.
Drop: file listings, passing test output, and superseded approaches.

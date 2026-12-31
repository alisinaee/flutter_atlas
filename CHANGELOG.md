# Changelog

## 0.1.4

- Finds pages opened through a route object (`DetailPage.route.go(context)`), by the page itself (`DetailPage().open()`), and with other spellings of `push` in routing packages.
- Finds Refena state classes (`ReduxNotifier`, `PureNotifier`) and classes that extend `Rx`.
- A link written in a shared function lists the places that call it (`by` in `atlas.json`, `calledFrom` in the MCP tools).
- Dialogs and sheets shown by a project's own navigator are listed as dialogs, not as unresolved navigation.
- Fewer false pages: a wrapper, a scroll view or a sheet's header is no longer taken for the page, and a menu that calls a page router no longer claims every page.
- Each request lists what can start it: the widget, state class or provider that calls the code sending it, also when no state class is in between (`by` in `atlas.json`). In the Lichess app, MCP `trace_links` now leads from 149 of 154 requests back to the interface code, up from 16.
- MCP `trace_links` accepts part of a request's address, such as `/api/users`.
- MCP `trace_links` connects a Riverpod class with the screens that use its provider.
- MCP `impact_of_file` lists the 15 nearest screens and state classes and counts the rest; it returns 30 files by default instead of 100.
- MCP `overview` names the languages and details only the 5 with the most missing texts.

## 0.1.3

- The report page is available in 11 languages: English, Chinese (Simplified), Spanish, Portuguese (Brazil), French, German, Russian, Japanese, Korean, Arabic and Persian, with right-to-left layout for the last two. It follows the browser; change it in the sidebar or with `?lang=`. Health findings stay in English.
- `README.md` is translated into the same languages in `doc/i18n/`.

## 0.1.2

- `scan --open` opens the report when the scan is done.
- `scan` names the command that connects your AI tool, until the project has that setup.
- The README and package page start with what the map gives an AI agent. How the tool is built moved to `doc/architecture.md`.
- Requires Dart 3.11, which `analyzer` 14.5 already needed: 0.1.0 and 0.1.1 could not be installed on 3.9 or 3.10.
- MCP `get_evidence` redacts secrets behind prefixed names (`_apiKey`, `kStripeSecretKey`, `userPassword`), in maps and getters, on the line after their name, and inside key blocks.
- MCP answers are marked `stale` when files were added after the scan.
- `serve` no longer stops reloading a page after two quick changes.
- Change counts work for a project in a subfolder of its repository, and for file names with non-ASCII letters.
- Files with syntax errors or invalid text are named in `inspect gaps`, `list_gaps` and the Coverage page.
- Files such as `lib/l10n_helper.dart` are scanned; only the folder `lib/l10n/` is left out.

## 0.1.1

- Fix Windows path handling in project and workspace finders.
- Redesign `README.md` with dedicated per-feature screenshots (`app-map`, `user-flow`, `actions`, `state`, `storage`, `coverage`) and dark-theme architecture, package-structure, config/CI, MCP workflow, and trust/privacy SVG diagrams.
- Sync GitHub Pages demo portal and documentation assets.

## 0.1.0

First release.

- `scan` maps screens, navigation, state, API calls, storage, models, texts, permissions, packages and files, each with a file and line.
- Offline HTML report, `open`, and `serve` with reload on change.
- `check` with health rules, baselines and GitHub annotations; `diff` between two maps.
- `check --format sarif` for code scanning.
- `export --format openapi` for the HTTP calls the app makes.
- A reusable GitHub Action for pull requests.
- MCP server with 15 tools, `init-ai`, and a plugin with a skill for AI tools.
- `flutter_atlas.yaml`: names, exclusions, areas, layers and rule switches.
- Project adapters for your own navigation, request, state and storage helpers.
- `explain` shows why a call was or was not recognised; `inspect` prints the saved map.
- Limits on imports, import loops and translation coverage.
- Overrides and suppressions with evidence, and `render` without a new scan.
- Custom report pages and panel settings.
- `validate` checks the configuration, overrides and pages.
- JSON field names in model examples.
- `--languages` to keep reports small.
- A typed Dart view of the map for architecture tests.
- `scan --workspace` for repositories with several packages, and denied imports between packages.
- Data and backend: Cloud Firestore, Supabase.
- Texts: Slang, `easy_localization` YAML and CSV, GetX `Translations`.
- Storage: Isar, ObjectBox, HydratedBloc.
- State: signals, Flutter Hooks, Redux.
- Routing: Beamer, Routemaster, Qlevar.
- Health rules for stream subscriptions, Bloc events, deep links, Riverpod `ref` after disposal and hard-coded secrets.

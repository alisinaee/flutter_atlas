# Changelog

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

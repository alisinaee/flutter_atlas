# Roadmap

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

What `flutter_atlas` does and what is left. Formats, rules and tasks are in
`doc/enhancement-plan.md`.

The tool stays static and offline: it never runs a scanned project, needs no API
key and has no built-in chat. Every fact has a file and a line, and coverage is
reported per category.

## Done

- Offline HTML report, usable on narrow screens; CI on Linux, macOS and Windows.
- Project adapters in `flutter_atlas.yaml` for navigation, requests, state base
  classes and storage, with `explain`, `inspect` and `validate`.
- Architecture limits: denied imports, import loops, translation coverage.
- Corrections with evidence in `flutter_atlas/overrides.json`, and `render`.
- Custom report pages in `flutter_atlas/views/`, and panel settings.
- MCP server with 15 tools. It never writes project files.
- A skill that teaches an AI agent to close gaps, correct facts and add pages.
- SARIF and OpenAPI output, and a GitHub Action.
- JSON field names in models, `--languages`, and a typed Dart view of the map.
- Workspaces, first part: see `doc/workspaces.md`.
- Each file is parsed once per scan.
- Packages: Cloud Firestore, Supabase, Isar, ObjectBox, HydratedBloc, signals,
  hooks, Redux, Slang, `easy_localization` YAML/CSV, GetX `Translations`, Beamer,
  Routemaster, Qlevar. Tested on small fixtures, except HydratedBloc.
- Health rules for stream subscriptions, unhandled Bloc events, deep links,
  Riverpod `ref` after an `await`, and hard-coded secret keys.

## Remaining

- An answer key for a real app with unusual routing, to measure the adapters.
- Real apps with answer keys for the packages tested on fixtures only.
- Workspaces: the "Later" part of `doc/workspaces.md`.
- A disk cache or parallel parsing, only if a real app needs it.
- Packages, on request: gRPC, Ferry, Artemis, Floor, MMKV, `dart_mappable`,
  `built_value`, web, Windows and Linux runners, flavors.
- Release `0.1.0`: publish to pub.dev and turn on the demo site.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Static architecture map &amp; Swagger API explorer for Flutter.</b><br>
  Screens, navigation, state, APIs, storage, texts, diagrams and health findings &mdash; every fact with a <code>file:line</code> source link.
</p>

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub version"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub points"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/likes/flutter_atlas" alt="pub likes"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/dm/flutter_atlas?color=8B5CF6" alt="pub monthly downloads"></a>
  <a href="https://github.com/alisinaee/flutter_atlas"><img src="https://img.shields.io/github/stars/alisinaee/flutter_atlas?style=flat&color=8B5CF6" alt="GitHub stars"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/dart-3.11%2B-38BDF8" alt="Dart 3.11+">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
  <a href="https://alisinaee.github.io/packages/"><img src="https://img.shields.io/badge/more%20packages-Ali%20Sinaee-0F172A?logo=dart&logoColor=38BDF8" alt="More Flutter & Dart packages by Ali Sinaee"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="The flutter_atlas offline HTML studio cycling through Dashboard, categorized Start-to-End App Map, Swagger API Explorer, RTL/LTR Texts Studio, inline Engineering Diagrams, and Health findings on Lichess Mobile" width="760">
</p>

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Try the live demo</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tour=1&amp;mode=general">Guided feature tour</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Documentation</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/packages/">More Flutter packages</a></b>
</p>

Join a large Flutter codebase and wonder which screens exist, how navigation flows, which endpoints and models are called, or where state and storage live? **flutter_atlas** scans your project statically—without running, building, or modifying it—and generates a single-file offline HTML studio, CI checks, OpenAPI 3.1, SARIF 2.1.0, and a 15-tool MCP server for AI coding agents. Zero network requests, zero telemetry, zero API keys.

## Try it in 60 seconds

Needs Dart SDK **3.11** or newer.

```bash
dart pub global activate flutter_atlas
flutter_atlas scan path/to/app
flutter_atlas serve path/to/app   # live reload on http://127.0.0.1:4040
```

Or run from a checkout of this repository:

```bash
dart pub get
dart run bin/flutter_atlas.dart scan path/to/app
```

Add `.flutter_atlas/` to your `.gitignore`. The tool never edits your source files.

## Features at a glance

Click any screenshot to open that exact view in the interactive live demo.

### Dashboard, App Map &amp; User Flows

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Dashboard overview with KPI metrics, searchable feature breakdown, and health summary on Lichess Mobile" width="100%"></a><br><b>Dashboard overview</b><br>KPIs, searchable feature cards, health summary, and quick jumps backed by <code>file:line</code> evidence.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Categorized Start-to-End App Map in Columns mode showing features, route badges, edges, and summary panel" width="100%"></a><br><b>Categorized App Map (Start &rarr; End)</b><br>Switch between Graph, Columns, and List modes. Inspect entry points, unlinked features, and code dependencies.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="User Flow wireframe view on E-Commerce Shop with User Profile selected, showing conditions and code-built wireframe" width="100%"></a><br><b>User Flow &amp; Screen Wireframes</b><br>Code-synthesized wireframes with conditional guards (<code>if state is UserLogged</code>), incoming edges, and trace controls.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Actions sequence diagram tracing a tap from widget to Riverpod controller, repository, and POST API call" width="100%"></a><br><b>Actions &amp; Call Sequences</b><br>Follow button taps from widget &rarr; state holder &rarr; repository &rarr; HTTP/storage call as inline sequence diagrams.</td>
  </tr>
</table>

### Swagger API Explorer, State, Storage &amp; Texts

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Swagger-style API Explorer showing endpoints, headers, query params, DTO schemas, and example JSON" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>REST, WS, Firestore &amp; Supabase calls, <code>@JsonKey</code> wire names, DTO models, example JSON &amp; OpenAPI export.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="State management view showing PuzzleController Riverpod Notifier methods mapped to state.copyWith mutations" width="100%"></a><br><b>State Management Inspector</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; more &mdash; mapping methods to state mutations and highlighting error states.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Storage and Models table listing SharedPreferences and database keys with exact read and write call sites" width="100%"></a><br><b>Storage &amp; Data Keys</b><br>Audit read/write/delete sites across SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="RTL and LTR Texts Studio comparing localized keys and hardcoded strings" width="100%"></a><br><b>Texts Studio (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; GetX keys next to hardcoded UI copy, with key copy &amp; filters.</td>
  </tr>
</table>

### Inline Engineering Diagrams &amp; Precision Health Rules

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Inline Engineering Diagrams showing Navigation graph with inline detail strip" width="100%"></a><br><b>8 Inline Engineering Diagrams</b><br>Context, layers, matrix, classes, hotspots, navigation, sequence &amp; state &mdash; inspect without losing flow.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Health findings view listing 35 static rules with severity filters and evidence links" width="100%"></a><br><b>35 Health Rules &amp; SARIF 2.1.0</b><br>Routes, lifecycles, deep links, secrets, <code>deny_imports</code>, cycles, baselines &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Also included: **Routing** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **Custom declarative report pages**, **Dark/Light/System themes**, and **`⌘K` quick search**.

## Architecture &amp; package structure

`flutter_atlas` parses each project once using the Dart `analyzer` AST, passes the extracted IR through a 5-stage pure-Dart static pipeline, and emits local-only artifacts with zero builds, zero `pub get`, and zero network calls.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/architecture.svg" alt="flutter_atlas end-to-end static analysis pipeline: read-only inputs feed a 5-stage pure-Dart pipeline producing offline HTML studio, CI/SARIF/OpenAPI outputs, 15-tool MCP server, and Dart library API" width="840">
</p>

The repository separates AST extraction, semantic mapping, health checks, project overlays, web UI bundling, and MCP serving into small, focused Dart modules:

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/package-structure.svg" alt="flutter_atlas package structure showing bin/flutter_atlas.dart, lib/flutter_atlas.dart, ai plugin, action.yml, core lib/src modules, and verification/delivery modules" width="840">
</p>

| Module / Path | Role |
| --- | --- |
| `bin/flutter_atlas.dart` &rarr; `lib/src/cli/` | 12 CLI commands (`scan`, `open`, `check`, `explain`, `inspect`, `validate`, `render`, `export`, `diff`, `serve`, `mcp`, `init-ai`). |
| `lib/flutter_atlas.dart` | Public Dart API exporting `scanProject`, `Atlas`, `AtlasView`, `diffAtlases`, `renderHtml`, and `AtlasConfig`. |
| `lib/src/scan/` &amp; `lib/src/ir/` | Project/workspace discovery, `ParsedSources` AST cache, git metadata, config loader, and per-file IR extraction. |
| `lib/src/types/` &amp; `lib/src/map/` | Static type/call resolver, screens, routes, hubs, triggers, HTTP/WS/Firestore/Supabase APIs, DTOs, storage, coverage &amp; adapters. |
| `lib/src/code/` &amp; `lib/src/texts/` | Feature areas, 5 layers, Tarjan SCC import cycles, workspace cross-member edges, and ARB/Slang/`easy_localization`/GetX catalog. |
| `lib/src/health/` &amp; `lib/src/project/` | 35 precision health rules, architecture limits (`deny_imports`), non-destructive overrides, custom views &amp; evidence drift checks. |
| `lib/src/diff/` &amp; `lib/src/export/` | Map diffing, line-independent CI baselines, finding IDs, OpenAPI 3.1 JSON, and SARIF 2.1.0 exporters. |
| `lib/src/report/` &amp; `web/` | Offline CSS/JS report studio bundled into `assets.g.dart` and rendered as a single self-contained `atlas.html`. |
| `lib/src/mcp/` &amp; `lib/src/serve/` | 15-tool stdio MCP server, SHA-256 staleness detection, local `notes.json`, and localhost-only live-reload server (`127.0.0.1:4040`). |
| `ai/` &amp; `action.yml` | Bundled AI plugin manifest, `SKILL.md` guide, and GitHub Action for PR annotations, SARIF, and diff comments. |

## How flutter_atlas compares

| Capability | flutter_atlas | `dart analyze` | Flutter DevTools | Manual docs / Mermaid | AI grepping files |
| --- | :---: | :---: | :---: | :---: | :---: |
| Whole-app screens, nav &amp; flow map | ✓ | – | Runtime only | Stale quickly | Partial / guesses |
| Swagger API Explorer &amp; OpenAPI 3.1 export | ✓ | – | Network only | Manual | Partial |
| Every fact backed by `file:line` evidence | ✓ | Diagnostics | – | Manual | Hallucination risk |
| Works offline with zero build / no running app | ✓ | ✓ | Requires running | ✓ | ✓ |
| Per-category coverage &amp; unresolved gaps | ✓ | – | – | – | – |
| 15-tool read-only MCP server for AI agents | ✓ | – | – | – | – |

## Commands

| Command | What it does |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Writes `.flutter_atlas/atlas.json` and `atlas.html`, prints a summary. `--languages en,fa` limits languages. `--workspace` scans every Flutter package of a workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Opens the report, optionally jumping straight to a file. |
| `check [path] [--fail-on bug\|risk\|note]` | Exit 0 clean, 1 findings, 2 error. Also `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Shows what the scanner makes of the calls on one line, and what adapter to configure if missed. |
| `inspect <kind> [id] [--json]` | Prints saved map items: `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Checks `flutter_atlas.yaml`, overrides, and custom pages. Exit 1 on problems. |
| `render [--out dir]` | Re-renders `atlas.html` from the saved map without rescanning. Also `--languages`. |
| `export [--out file]` | Exports the app's HTTP calls as OpenAPI 3.1 JSON (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Shows what changed between two scans. Without `new.json`, scans the current folder. |
| `serve [path] [--port n]` | Local preview on `127.0.0.1` (default port `4040`) that reloads when code or config changes. |
| `mcp [path]` | Read-only stdio MCP server with 15 tools for AI coding agents. |
| `init-ai [path] [--tool name] [--write]` | Generates MCP config and skill setup for AI coding tools. Prints unless `--write`. |

`explain` and `inspect` work on the current folder; pass `--project path` for another. Add `--verbose` to any command for full error details.

## Configuration, overrides &amp; CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="flutter_atlas configuration, non-destructive project layer, evidence drift checker, baseline CI gate, SARIF 2.1.0, OpenAPI 3.1, and GitHub Action" width="840">
</p>

Optional `flutter_atlas.yaml` in the project root lets you adapt the scanner to custom helpers, enforce architecture limits, and customize the report layout:

```yaml
name: My app
exclude: ['lib/generated/**']
areas: {'lib/legacy/**': legacy}
layers: {'lib/**_gateway.dart': data}   # interface, logic, domain, data, shared
rules: {empty-handler: off}             # ids: doc/rules.md

# Your own helpers, when the scanner cannot follow them
nav_helpers: [{call: AppNav.open, target_arg: 0, route_kind: push}]
api_clients: [{call: GatewayClient.send, path_arg: 0, method_arg: method}]
state_bases: [{base: BaseController, kind: Controller}]
storage_clients: [{call: AppKv.write, op: write, key_arg: 0}]

# Limits; breaking one is a bug
deny_imports: [{from: domain, to: data, reason: Keep domain clean.}]
max_import_cycles: 0
min_translation_coverage: 95

# Report layout
panel: {landing: overview, hidden_tabs: [packages], order: [big, network]}
```

`route_kind` is `push`, `replace`, `reset` or `modal`. `method_arg` can be a fixed `method: POST` instead; `body_arg` and `query_arg` are optional. `op` is `read`, `write` or `delete`. `from` and `to` take a layer, `area:<name>`, `package:<name>` or a path pattern.

Both project-layer files are optional and git-committable. `atlas.json` never changes because of them:

- `flutter_atlas/overrides.json` corrects or adds facts (each with a reason and verified `file:line`), and suppresses findings that are wrong. The report transparently labels every override.
- `flutter_atlas/views/<id>.json` adds custom declarative report pages (KPIs, markdown, tables, endpoint lists, file lists, flow graphs, cards) rendered under the strict offline CSP.

Formats and examples are in the [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). Run `flutter_atlas validate` after editing.

### Use in CI

`check --format sarif` writes SARIF 2.1.0 for code scanning (every finding not in the baseline; exit code follows `--fail-on`). `export --format openapi [--out file]` writes the HTTP calls the app makes as OpenAPI 3.1.

#### Baseline

`check --write-baseline` records today's findings in `flutter_atlas_baseline.json`. `check --baseline flutter_atlas_baseline.json` then fails only on new ones. Entries match rule, file, and subject (never line numbers), so moving code does not trigger false failures.

#### GitHub Actions

```yaml
on: pull_request
permissions:
  contents: read
  pull-requests: write   # only for comment: true
jobs:
  atlas:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: alisinaee/flutter_atlas@main
        with:
          path: .              # folder of the Flutter project
          fail-on: bug         # bug, risk or note
          baseline: ''         # such as flutter_atlas_baseline.json
          comment: 'true'      # default 'false'
          version: ''          # empty: the code of the action itself
```

Findings appear as annotations. With `comment: 'true'`, the action also scans the base commit and maintains one PR diff comment (logging only a warning when a fork token lacks write permission).

## AI agents &amp; MCP

`flutter_atlas mcp` serves **15 stdio tools** (plus separate local notes) so Claude Code, Antigravity, Codex, Cursor, VS Code/Copilot, Gemini CLI, and OpenCode can orient, trace flows, explain missed calls (`explain_line`), validate setup (`validate_project_layer`), and keep notes without hallucinating paths.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas 15-tool stdio MCP server workflow supporting 7 AI coding editors with 10 query tools, 2 diagnose/validate tools, and 3 local maintenance tools" width="840">
</p>

```bash
flutter_atlas scan .
flutter_atlas init-ai --tool claude --write
```

Setup instructions for all 7 editors are in [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). Plugin folder: `ai/`.

## Dart API

`scanProject` returns the map and `AtlasView` exposes typed, read-only lists for architecture unit tests. See [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

```dart
import 'package:flutter_atlas/flutter_atlas.dart';

Future<void> main() async {
  final atlas = await scanProject('.');
  final view = AtlasView(atlas);
  for (final imp in view.imports) {
    if (imp.from.layer == 'domain' && imp.to.layer == 'data') {
      throw StateError('${imp.from.path} imports ${imp.to.path}');
    }
  }
}
```

## Coverage is not accuracy

Coverage is reported per category as **resolved of total**: how many items the tool saw that it could also resolve. There is no blended overall percentage. Unresolved navigation is listed explicitly, never silently dropped.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Coverage view showing per-category resolved-of-total bars and explicit unresolved links with file:line references" width="760">
</p>

### What is covered

- Dart files under `lib/` (excluding `*.g.dart`, `*.freezed.dart`, and `lib/l10n`).
- `pubspec.yaml`, translation files, Android, iOS, and macOS platform settings.
- Git commit, remote address, and yearly change counts when inside a repository.

Not covered: runtime-computed routes/URLs, native code, generated code, and packages outside the scanned folder. In a workspace each package gets its own map ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Measured accuracy

Measured against hand-written answer keys from the source ("found" = recall, "correct" = precision):

| Category | 3 apps w/ unusual routing (found) | (correct) | 9 dev apps (found) | (correct) |
| --- | :---: | :---: | :---: | :---: |
| Screens | 90% | 88% | 99% | 98% |
| Page links | 50% | 90% | 98% | 97% |
| API calls | 90% | 95% | 97% | 93% |
| State | 70% | 90% | 100% | 100% |
| Saved data | 81% | 94% | 98% | 89% |
| Dialogs and messages | 83% | 73% | 89% | 99% |

The 3 apps were unseen when first measured (screens 67%, page links 27% found); fixes were made after that, so they are no longer a blind test. Saved data was 93% correct before HydratedBloc support (12 newly found HydratedBloc sites in one app are absent from its older answer key).

## Privacy &amp; evidence model

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas evidence-first trust model: mandatory file:line evidence, explicit unres gaps, per-category coverage, untrusted input safeguards, strict offline CSP, and local-only privacy boundaries" width="840">
</p>

Scans and reports stay on your machine. The tool makes no network requests and sends no telemetry. `serve` listens on `127.0.0.1` only.

Before sharing `atlas.json` or `atlas.html`, note that they include identifiers, text, and addresses from your code, and `atlas.html` also includes the project path when rendered with `projectRoot`. An AI tool connected through `mcp` sends what it reads to that tool's provider.

## Learn more

| Document | What it covers |
| --- | --- |
| [Health rules](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | All 35 static rules, severities, and when each stays silent. |
| [AI &amp; MCP setup](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Config snippets for Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Map schema](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Complete `atlas.json` format (schema 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Multi-package `pub workspace:` and Melos support. |
| [Goals &amp; design](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Questions the report answers and UI design rules. |
| [Roadmap](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | What is shipped and what is planned next. |
| [Changelog](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | Release history. |

## Questions and ideas

Open an [issue](https://github.com/alisinaee/flutter_atlas/issues) on GitHub. If `flutter_atlas` helped you understand or clean up a Flutter codebase, a like on [pub.dev](https://pub.dev/packages/flutter_atlas) or a star on [GitHub](https://github.com/alisinaee/flutter_atlas) helps others find it.

## Author

Created and maintained by **Ali Sinaee** — Senior Flutter Developer &amp; AI-agent engineering (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## License

MIT © 2026-present [Ali Sinaee](https://alisinaee.github.io). See [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).

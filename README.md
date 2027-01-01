<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Give your AI coding agent a map of your Flutter app.</b><br>
  Screens, navigation, state, API calls and storage, each with the file and line that proves it.
</p>

<p align="center">
  <b>English</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub version"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub points"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="An agent asks how a user gets from Home to Puzzle history in the Lichess app. The navigation_graph tool answers with two steps: HomeTabScreen to UserOrProfileScreen at following_carousel.dart line 84, then to PuzzleHistoryScreen at user_activity.dart line 159, only when entry.puzzles is not null." width="760">
</p>

<p align="center">The path, files and lines are the tool's real answer for the open-source <a href="https://github.com/lichess-org/mobile">Lichess app</a> (543 files, 100 screens).</p>

In your Flutter project:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Needs Dart 3.11 or newer. It reads your code without running, building or changing it, and it makes no network requests.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Try the live demo</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Documentation</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Tell us what it missed</a></b>
</p>

## What your agent can ask

| Question | Tool |
| --- | --- |
| How does a user get from this screen to that one? | `navigation_graph` |
| Which screen, state and request does this button reach? | `trace_links` |
| Which files and screens use this file? | `impact_of_file` |
| What is in this file? | `find_by_file` |
| Where is this endpoint, storage key or screen? | `search_map` |
| What could the scanner not resolve? | `list_gaps` |
| Show me the lines behind that answer. | `get_evidence` |

There are 15 tools. They read the project and never edit your code. The server scans on first use, marks answers `stale` when files changed after the scan, and lists what it could not resolve instead of guessing.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas 15-tool stdio MCP server workflow supporting 7 AI coding editors with 10 query tools, 2 diagnose/validate tools, and 3 local maintenance tools" width="840">
</p>

It works with Claude Code, Codex, Cursor, VS Code with Copilot, Gemini CLI, Antigravity and OpenCode. Settings for each are in [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). The plugin folder is `ai/`.

[![flutter_atlas MCP server on Glama](https://glama.ai/mcp/servers/alisinaee/flutter_atlas/badges/score.svg)](https://glama.ai/mcp/servers/alisinaee/flutter_atlas)

The [Glama listing](https://glama.ai/mcp/servers/alisinaee/flutter_atlas) shows the tools and a quality score.

## The same map for you

`flutter_atlas scan --open` writes one offline HTML file. `flutter_atlas serve` shows it on `http://127.0.0.1:4040` and reloads when your code changes. Add `.flutter_atlas/` to your `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="The offline HTML report on Lichess Mobile, moving through the dashboard, app map, API explorer, texts, diagrams and health findings" width="760">
</p>

Click any screenshot to open that view in the live demo.

### Dashboard, App Map and User Flows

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

### Swagger API Explorer, State, Storage and Texts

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

### Inline Engineering Diagrams and Precision Health Rules

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Inline Engineering Diagrams showing Navigation graph with inline detail strip" width="100%"></a><br><b>8 Inline Engineering Diagrams</b><br>Context, layers, matrix, classes, hotspots, navigation, sequence &amp; state &mdash; inspect without losing flow.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Health findings view listing 35 static rules with severity filters and evidence links" width="100%"></a><br><b>35 Health Rules &amp; SARIF 2.1.0</b><br>Routes, lifecycles, deep links, secrets, <code>deny_imports</code>, cycles, baselines &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Also included: **Routing** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **Custom declarative report pages**, **Dark/Light/System themes**, **`⌘K` quick search**, and a **report in 11 languages**, right-to-left for Arabic and Persian.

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

## Configuration, overrides and CI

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

### Report language

The report opens in the language of your browser when it is English, Chinese (Simplified), Spanish, Portuguese (Brazil), French, German, Russian, Japanese, Korean, Arabic or Persian. Change it at the bottom of the sidebar, or link to one with `atlas.html?lang=fa`. Names, paths, app texts and health findings stay as the scan wrote them. `--languages` is a different setting: it limits which translations of your app the report includes.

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

Then a second blind test, on 5 more apps with their own ways of opening pages (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). The key was written before the first scan, from a random sample of places in each app, so it measures what is found:

| Category | First scan (found) | After fixes (found) |
| --- | :---: | :---: |
| Page links | 44% (26 of 59) | 88% (52 of 59) |
| State | 76% (45 of 59) | 100% (59 of 59) |

After the fixes, 60 random page links were read by hand: 58 were right, and 2 name the loading page that is shown before the real one. 4 more wrong ones are known in one app. The misses are listed in [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). If your app opens pages in a way the map does not see, [tell us](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

The first 3 apps were unseen when first measured too (screens 67%, page links 27% found). Fixes were made after both tests, so none of these is a blind test any more. Saved data was 93% correct before HydratedBloc support (12 newly found HydratedBloc sites in one app are absent from its older answer key).

## Privacy and evidence model

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas evidence-first trust model: mandatory file:line evidence, explicit unres gaps, per-category coverage, untrusted input safeguards, strict offline CSP, and local-only privacy boundaries" width="840">
</p>

Scans and reports stay on your machine. The tool makes no network requests and sends no telemetry. `serve` listens on `127.0.0.1` only.

Before sharing `atlas.json` or `atlas.html`, note that they include identifiers, text, and addresses from your code, and `atlas.html` also includes the project path when rendered with `projectRoot`. An AI tool connected through `mcp` sends what it reads to that tool's provider.

## Works well with LOGSPY

flutter_atlas reads your code. [LOGSPY](https://pub.dev/packages/logspy) shows the running app: console, errors, network calls and navigation. Both have an MCP server, so an agent can see a failed request in LOGSPY and look up the code that sends it here.

## Learn more

| Document | What it covers |
| --- | --- |
| [Health rules](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | All 35 static rules, severities, and when each stays silent. |
| [AI &amp; MCP setup](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Config snippets for Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Architecture](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | The scan pipeline and what each module does. |
| [Map schema](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Complete `atlas.json` format (schema 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Multi-package `pub workspace:` and Melos support. |
| [Goals &amp; design](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Questions the report answers and UI design rules. |
| [Translations](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | How to fix a translation or add a language to the report and README. |
| [Roadmap](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | What is shipped and what is planned next. |
| [Article: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | What happened when an agent used the map, and what the scanner misses on apps it had never seen. |
| [LinkedIn post about flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | A short introduction with pictures, in Persian and English. |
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

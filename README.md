# flutter_atlas

Reads a Flutter project and makes a map of it: screens, navigation, state, API
calls, device storage, data models, permissions, packages and files, plus
warnings. Every fact has a file and a line. The project is never run, built or
changed.

## Install

Needs the Dart SDK 3.9 or newer. From a checkout of this repository:

```bash
dart pub get
dart run bin/flutter_atlas.dart scan path/to/app
```

The package is not on pub.dev yet. When it is:
`dart pub global activate flutter_atlas`. The examples below assume
`flutter_atlas` is on your `PATH`.

## Commands

| Command | What it does |
|---|---|
| `scan [path] [--out dir] [--json]` | Writes `.flutter_atlas/atlas.json` and `atlas.html`, prints a summary. |
| `open [path] [--file lib/x.dart] [--out dir]` | Opens the report, at a file if given. |
| `check [path] [--fail-on bug\|risk\|note]` | Exit 0 nothing found, 1 findings, 2 error. Also `--json`, `--format github`, `--baseline file`, `--write-baseline`. |
| `diff <old.json> [new.json] [--markdown]` | What changed. Without `new.json` it scans the current folder. |
| `serve [path] [--port n]` | Local page on 127.0.0.1 (port 4040) that reloads when the code changes. |
| `mcp [path]` | MCP server on standard input and output. |
| `init-ai [path] [--tool name] [--write]` | Setup for AI coding tools. Prints unless `--write`. |

Add `--verbose` to any command to see error details.

Add `.flutter_atlas/` to your `.gitignore`. The tool does not edit it.

### Settings

Optional `flutter_atlas.yaml` in the project root:

```yaml
name: My app
exclude: ['lib/generated/**']
areas: {'lib/legacy/**': legacy}
layers: {'lib/**_gateway.dart': data}   # interface, logic, domain, data, shared
rules: {empty-handler: off}             # ids: docs/rules.md
```

### Baseline

`check --write-baseline` records today's findings in
`flutter_atlas_baseline.json`. `check --baseline flutter_atlas_baseline.json`
then fails only on new ones. An entry is the rule, the file and a short subject,
never a line number, so moving code does not matter. Renaming a file makes its
findings new.

## What is covered

- Dart files under `lib/` (not `*.g.dart`, `*.freezed.dart` or `lib/l10n`).
- `pubspec.yaml`, translation files, Android, iOS and macOS platform settings.
- Git commit, remote address and yearly change counts, when there is a repository.

Not covered: anything decided while the app runs (computed routes, addresses
from a server or a build flag), native code, generated code, and packages
outside the scanned folder. A monorepo is scanned one Flutter package at a time.

## Coverage is not accuracy

Coverage is reported per category as "resolved of total": how many of the things
the tool saw it could also resolve. It says nothing about things it did not see,
or about whether a resolved fact is right. There is no overall percentage.
Unresolved navigation is listed, not dropped.

## Accuracy

Measured against answer keys written by hand from the source. "Found" is how
much of the key the scan has. "Correct" is how much of the scan is in the key.

| | Three apps with unusual routing: found | correct | Nine apps used during development: found | correct |
|---|---|---|---|---|
| Screens | 90% | 88% | 99% | 98% |
| Page links | 50% | 90% | 98% | 97% |
| API calls | 90% | 95% | 97% | 93% |
| State | 70% | 90% | 100% | 100% |
| Saved data | 81% | 94% | 98% | 93% |
| Dialogs and messages | 83% | 73% | 89% | 99% |

The three apps were unseen when first measured (screens 67%, page links 27%
found); fixes were made after that, so they are no longer a blind test.

Expect results near the right side for apps that use common routing (Navigator,
go_router, GetX, auto_route), and near the left side for apps with their own
router or Redux navigation. Check the Coverage page for your own project.

## Privacy

The scan and the report stay on your machine. The tool makes no network
requests and sends no telemetry. `serve` listens on 127.0.0.1 only.

Before you share `atlas.json` or `atlas.html`, know that they contain names,
text and addresses from your code, and the HTML also contains the path of the
project folder on your machine. An AI tool connected through `mcp` sends what it
reads to that tool's provider.

## AI tools

See [docs/ai-setup.md](docs/ai-setup.md). The plugin folder is `ai/`.

## Limits

- Findings come from static reading. Check the cited line before changing code.
- A rule stays silent when it cannot be sure, so no findings does not mean no problems.
- `serve` looks for changes once a second.

## License

MIT

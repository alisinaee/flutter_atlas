# `flutter_atlas`: what to do

A developer with an unusual Flutter project asks their own AI agent to find what the scanner missed, teach it the project's patterns, correct facts, and add report pages. The tool stays offline and needs no API key.

## 1. The work, in order

| Milestone | What we do |
|---|---|
| 0. Ship | Fix the narrow-screen layout, add CI tests, release `0.1.0` |
| 1. Teach | Project patterns in `flutter_atlas.yaml`, plus `explain`, `inspect` and `validate` |
| 2. Correct | Overrides with evidence, notes in the report, and `render` |
| 3. Pages | Custom report pages from JSON files |
| 4. Outputs | SARIF, OpenAPI and a GitHub Action |
| 5. Quality | Real JSON names, smaller reports, faster scans, a typed Dart API |
| 6. Workspaces | Several packages in one repository |
| 7. Ecosystem | More packages and more health rules |

Do one task at a time. A task is finished when its "Done when" is true and the checks in section 5 pass. Each milestone can be released alone.

---

## 2. Rules that always apply

`AGENTS.md` wins over this file. In addition:

1. **Evidence.** Every fact has a project-relative `file` and a 1-based `line`. What cannot be resolved goes to `unres`.
2. **Coverage per category**, as `resolved of total`. Never one overall number.
3. **Read-only and offline.** Never run, build or `pub get` a scanned project. No network, no telemetry.
4. **No app-specific code** in `lib/` or `web/`, and no private project anywhere in the repository.
5. **The CSP in `web/index.html` does not change.** No `<link>`, no external URL, no script from project files. Project text reaches the page through DOM text nodes, never `innerHTML`.
6. **Never weaken a test or edit a golden file** to get a pass. Report the difference.
7. **`atlas.json` holds static facts only.** Overrides, notes and views are never written into it. New keys are optional, so schema 1 stays readable.
8. **With no config, output does not change.** Every adapter and setting defaults to today's behaviour.
9. **No commits, pushes, publishing or global installs** unless the owner asks. Leave changes uncommitted for review.
10. **A task may edit only the files it names**, plus its tests and `CHANGELOG.md`. If it needs another file, stop and say so.

Read before the first edit: `AGENTS.md`, `doc/goals.md`, `doc/schema.md`, `doc/rules.md`, `ai/skills/flutter-atlas/SKILL.md`.

---

## 3. Formats and commands

### 3.1 Files

| Path | Written by | In git |
|---|---|---|
| `flutter_atlas.yaml` | person or agent | yes |
| `flutter_atlas/overrides.json` | person or agent | yes |
| `flutter_atlas/views/<id>.json` | person or agent | yes |
| `.flutter_atlas/atlas.json`, `atlas.html`, `notes.json` | the tool | no |

The loader must refuse symbolic links, as `outputFolder` in `cli_context.dart` does, and files over 256 KB.

### 3.2 `flutter_atlas.yaml`

Existing keys (`name`, `exclude`, `areas`, `layers`, `rules`) do not change. New keys:

```yaml
nav_helpers:
  - call: AppNav.open        # Type.member, or a top-level function name
    target_arg: 0            # position, or name of a named argument
    route_kind: push         # push | replace | reset | modal
api_clients:
  - call: GatewayClient.send
    path_arg: 0
    method_arg: method       # or a fixed verb: `method: POST`
    body_arg: body           # optional, like query_arg
state_bases:
  - base: BaseController
    kind: Controller         # label shown in the report
storage_clients:
  - call: AppKv.write
    op: write                # read | write | delete
    key_arg: 0

deny_imports:
  - from: domain             # a layer name, `area:<name>`, or a path pattern
    to: data
    reason: Domain must not depend on data.
max_import_cycles: 0         # limit for the existing import-loop rule
min_translation_coverage: 95 # replaces the 90% in translations-incomplete

panel:
  landing: overview
  hidden_tabs: [packages]
  order: [big, 'custom:payments', network]   # keep the quotes
```

**Adapters**
- Match on the **resolved receiver type**, including subtypes, not on the text before the dot.
- An adapter is only needed when the helper's body is outside `lib/` or in a form the scanner cannot follow. Project helpers and wrappers are already followed (`_helperCalls` in `nav_calls.dart`, `api_wrapper_test.dart`).
- For navigation, check adapters **before** the early return in `_destination()` for calls that resolve to project code. Drop the sites inside the adapted helper, or each navigation is counted twice.
- The evidence is the call site. A target that cannot be read goes to `unres`.
- Record how many calls each adapter matched as `map.adp[{k, call, n}]`. `n = 0` is a warning: it is nearly always a typo.

**Limits**
- `deny_imports` becomes the rule `denied-import`: one finding per entry and importing file, at the import line.
- A broken limit has severity `bug`. The default `check --fail-on bug` would otherwise let it through. An entry may set a lower `severity`.
- In `from`/`to`, a value with `/` or `*` is a pattern. Any other value must be a known layer or `area:` name, or it is a warning.

**Panel**
- `order` sorts tabs inside their existing sidebar group. A custom view goes in its own `group`.
- Hidden tabs still open from search and links. `coverage` cannot be hidden: `goals.md` rule 5 says to show what is missing.

### 3.3 `flutter_atlas/overrides.json`

```json
{
  "schema": 1,
  "screens": [
    {
      "id": "CheckoutScreen",
      "action": "enrich",
      "description": "Confirms the payment in three steps.",
      "evidence": { "file": "lib/checkout/checkout_screen.dart", "line": 18, "text": "class CheckoutScreen extends StatelessWidget {" },
      "reason": "Purpose is not visible in the code"
    }
  ],
  "edges": [
    {
      "action": "resolve",
      "from": "CartScreen",
      "to": "CheckoutScreen",
      "evidence": { "file": "lib/cart/cart_screen.dart", "line": 72, "text": "router.open(config.next);" },
      "reason": "The backend manifest always sends checkout here"
    }
  ],
  "api": [
    {
      "action": "enrich",
      "match": { "method": "POST", "path": "/v1/orders" },
      "responseModel": "OrderResponse",
      "evidence": { "file": "lib/checkout/order_repo.dart", "line": 44, "text": "return client.send('/v1/orders', body);" },
      "reason": "A generic wrapper hides the type"
    }
  ],
  "suppressions": [
    {
      "id": "route-not-registered|lib/checkout/router.dart|<subject>",
      "reason": "Registered from remote config"
    }
  ]
}
```

| Action | Allowed for | Meaning | Counts in override-assisted coverage |
|---|---|---|---|
| `enrich` | screens, api | Adds a description, area or model to an existing item | no |
| `resolve` | edges, api | Answers an item that is already unresolved at that file and line | yes |
| `add` | edges | A link the scan never saw | no; there is no total to count it in |

- **Every entry needs a `reason`. Every entry except a suppression needs `evidence`.** An `id`, `from`, `to`, `match` or model that is not in the map is an error.
- **Moved lines.** If `text` is not at `line` but occurs exactly once in the file, report the new line as a warning and use it. If it is missing or occurs several times, the entry is **stale**: it is not applied, and Coverage lists it.
- **Suppressions** use the ids `check --json` prints (`finding_id.dart`). `check` leaves them out and prints how many. The report keeps them in a closed "Suppressed" group with the reason. One that matches nothing is a warning.
- A **baseline** means "known, fix later". A **suppression** means "wrong, and here is why". `doc/rules.md` must say so.

**One merge, in Dart.** `applyProjectLayer(atlas, layer)` returns a new view and does not touch the `Atlas`. The report, `serve` and the MCP index all use it, so they never disagree. Each changed item carries `src: {kind: "override", file, line, reason}`. Labels: `Static`, `Project override · file:line`, and `Inferred · unverified` for notes.

### 3.4 `flutter_atlas/views/<id>.json`

```json
{
  "schema": 1,
  "id": "payments",
  "title": "Payment flows",
  "group": "Project views",
  "blocks": [
    { "type": "kpi_row", "items": [
      { "label": "Endpoints", "count": { "kind": "api", "pathPrefix": "/v1/pay" }, "tab": "network" }
    ] },
    { "type": "markdown", "content": "Every payment needs an **idempotency key**." },
    { "type": "flow_graph",
      "nodes": [
        { "id": "cart", "screen": "CartScreen" },
        { "id": "checkout", "screen": "CheckoutScreen" }
      ],
      "edges": [{ "from": "cart", "to": "checkout", "label": "Pay" }] },
    { "type": "data_table",
      "columns": ["Role", "Action", "Source"],
      "rows": [["admin", "Refund", { "file": "lib/orders/refund.dart", "line": 28, "text": "void refund() {" }]] },
    { "type": "endpoint_list", "filter": { "pathPrefix": "/v1/pay" } }
  ]
}
```

- **`id`** matches `^[a-z][a-z0-9_]{0,39}$` and equals the file name. No hyphens: `applyHash()` in `10-router.js` splits the address at the first `-`.
- **Blocks:** `kpi_row`, `markdown`, `data_table`, `endpoint_list`, `file_links` first; then `flow_graph` and `card_grid`.
- **Prefer references to copies.** A KPI has either `count`, taken from the map, or `value` with `evidence`. A graph node names a `screen`, or has a `label` with `evidence`. An edge to an undeclared node is an error.
- **Markdown** supports paragraphs, headings, lists, bold, code and `https` links. HTML in it is shown as text.
- **Limits:** 20 views, 30 blocks per view, 500 rows per table.
- A broken view does not break the report. Its tab shows the validation error.

### 3.5 CLI

| Command | Does | Exit code |
|---|---|---|
| `inspect <kind> [id] [--json]` | Reads the saved map through `AtlasIndex`, which already answers the MCP tools. Same kinds as `list_items`, plus `gaps`. Warns when the map is out of date | 0, 2 |
| `explain <file:line> [--json]` | For each call on that line: resolved receiver type, project code it resolves to, category that claimed it, or the reason nothing did | 0, 2 |
| `validate [--json]` | Checks the config, overrides and views. Config warnings count as problems here | 0 clean, 1 problems, 2 error |
| `render [--out dir]` | Writes `atlas.html` from the saved map and the project layer, without a scan | 0, 2 |
| `check --format sarif` | SARIF 2.1.0 | as today |
| `export --format openapi [--out file]` | OpenAPI 3.1 as JSON | 0, 2 |

`scan`, `serve` and `render` must produce the same page for the same input.

### 3.6 MCP (13 tools today, 15 after)

- **New:** `explain_line {file, line}` and `validate_project_layer {}`. Both read-only. The agent edits the project files itself; MCP never writes them.
- **Extended:** `trace_links` for an API also returns the fields of its request and response models. `list_items` for findings accepts `newSinceBaseline`. `overview` reports the project layer: entries applied, stale and invalid.
- `denied-import` results are ordinary findings, so they need no tool.
- The server must reload the project layer when its files change. Today it caches one index.

---

## 4. Tasks

"Run with" follows the routing rule: easy = haiku/low, standard = sonnet/medium, hard = opus/high.

### Milestone 0: ship what exists

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 0.1 | Fix the App map between 820 and 1050 px. The inspector (344 px) and minimap float over the canvas, and the only breakpoint is 820 px | `web/css/canvas.css`, regenerated `assets.g.dart` | At 950 px nothing covers the zoom and spacing controls, light and dark. 1280 px looks the same as before | sonnet/medium |
| 0.2 | Add a CI workflow: assets check, analyze, test, publish dry run | `.github/workflows/ci.yml` | It runs on pull requests, on Linux, macOS and Windows | sonnet/medium |
| 0.3 | Keep planning files out of the package. The dry run lists `doc/enhancement-plan.md`, `doc/roadmap.md` and `benchmark/` | `.pubignore` | The dry run no longer lists them, with no new warnings | haiku/low |
| 0.4 | Bring the roadmap in line with this plan. The demo site publishes it | `doc/roadmap.md` | No contradiction with this plan | sonnet/medium |
| 0.5 | Prepare `0.1.0`: version, changelog, README | `pubspec.yaml`, `lib/src/scan/version.dart`, `CHANGELOG.md`, `README.md` | The checks in section 5 pass. **The owner** commits, pushes, enables Pages and publishes. A first pub.dev release must be done by hand | sonnet/medium |

### Milestone 1: teach the scanner a project

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 1.1 | Build the test that can fail: a small fixture app with its own router, API client and storage from outside `lib/`, plus an answer key for one real open-source app with unusual routing. The nine current apps already find 336 of 343 links, so they cannot show an improvement. Let the benchmark take a config per app | `test/fixtures/custom_patterns/`, `benchmark/truth/`, `benchmark/config/`, `benchmark/run.sh`, `tool/dump_map.dart` | The scan without config misses the custom calls, and the numbers are written down | opus/high |
| 1.2 | `explain` command and the logic behind it | `lib/src/map/explain.dart`, `lib/src/cli/explain_command.dart`, `cli_runner.dart` | For a missed call in the fixture it prints the exact `Type.member` to put in the config | opus/high |
| 1.3 | Parse the new config keys into typed classes | `lib/src/scan/atlas_config.dart`, `lib/src/map/project_adapters.dart` | Bad values give a clear warning and are ignored. Old configs load as before | sonnet/medium |
| 1.4 | Navigation adapters. Pass `ProjectAdapters` as an optional argument, so `lib/src/map/` does not import `lib/src/scan/` | `scan_service.dart`, `map_builder.dart`, `screens_nav.dart`, `nav_calls.dart`, `map_data.dart`, `map_serializer.dart` | The fixture's links are found, none twice. No config = identical output for the nine apps | opus/high |
| 1.5 | API, state and storage adapters. `holderKind` has two callers and both need the adapters | `api_calls.dart`, `state_holders.dart`, `storage.dart`, `map_builder.dart` | Same as 1.4 for these categories | opus/high |
| 1.6 | `denied-import`, and the two limits on existing rules. `RuleContext` needs the limits; `finding_id.dart` needs a stable id for the new rule | `lib/src/health/code_rules.dart`, `resource_rules.dart`, `context.dart`, `health.dart`, `scan_service.dart`, `finding_id.dart`, `doc/rules.md` | `check` exits 1 on a denied import with default flags. No config = same findings | sonnet/medium |
| 1.7 | `inspect` and `validate` (config part) | `lib/src/cli/inspect_command.dart`, `validate_command.dart`, `cli_runner.dart`, `lib/src/project/project_validator.dart` | An adapter that matches nothing is reported | sonnet/medium |

### Milestone 2: overrides, notes and `render`

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 2.1 | Typed overrides, loader and validator, including moved and stale lines | `lib/src/project/overrides.dart`, `evidence_check.dart`, `project_validator.dart` | Tests cover a bad path, `..`, a symbolic link, a missing reason, an unknown id, a moved line and a stale line | opus/high |
| 2.2 | `applyProjectLayer` | `lib/src/project/project_layer.dart` | `atlas.json` is byte-identical with and without overrides. Resolved never exceeds total | opus/high |
| 2.3 | Use it in every place that renders. `serve` must watch the new folder and only re-render when no Dart file changed | `html_report.dart`, `scan_command.dart`, `serve_command.dart`, `source_watcher.dart`, `lib/src/cli/render_command.dart`, `cli_runner.dart` | `scan`, `serve` and `render` give the same page. Saving an override refreshes `serve` | sonnet/medium |
| 2.4 | Show it: source labels, notes, stale entries, suppressed findings, two counts on Coverage | `web/js/01-core.js`, `02-ui-kit.js`, `06-map-views.js`, `08-data-views.js`, `09-code-quality-views.js`, `web/css/components.css` | Coverage reads like "static 41 of 50, plus 6 by override". Checked in a browser | sonnet/medium |
| 2.5 | Suppressions in `check` | `check_command.dart`, `doc/rules.md` | A suppressed finding does not fail CI, and the count is printed | sonnet/medium |
| 2.6 | MCP: both new tools, the three extensions, reload on change | `mcp_server.dart`, `atlas_index.dart`, `doc/ai-setup.md` | Tests cover path traversal and an override added while the server runs | opus/high |
| 2.7 | Skill playbooks: find gaps and write adapters; correct a fact. Compare **counts and `unres`**, not the coverage ratio | `ai/skills/flutter-atlas/SKILL.md` and its exact copy in `lib/src/cli/skill_text.dart` | An agent that has only the skill gets the fixture from 1.1 fully mapped | sonnet/medium |

### Milestone 3: custom report pages

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 3.1 | Typed views, loader and validator | `lib/src/project/custom_views.dart`, `project_validator.dart` | Every rule in section 3.4 has a test, including hostile text in each field | sonnet/medium |
| 3.2 | Five simple blocks, and tabs built from data. `TABS`, `NAV_GROUPS` and `VIEWS` are fixed lists today | `web/js/09-custom-views.js`, `01-core.js`, `03-shell.js`, `10-router.js`, `web/css/views.css`, `tool/embed_assets.dart` | A view opens from the sidebar, quick search and its own link. `_jsFiles` is an explicit list, so the new file must be added before `10-router.js` | opus/high |
| 3.3 | `panel` settings | `html_report.dart`, `03-shell.js`, `10-router.js` | `coverage` cannot be hidden. Unknown tab names are a warning | sonnet/medium |
| 3.4 | `flow_graph` and `card_grid`. First check what input `05-graph-engine.js` expects; if reuse needs a large change, stop and report | `web/js/05-graph-engine.js`, `09-custom-views.js` | The example in section 3.4 renders and existing graphs look the same | opus/high |
| 3.5 | Third playbook: build a page | `ai/skills/flutter-atlas/SKILL.md` and its exact copy in `lib/src/cli/skill_text.dart` | An agent builds the example in section 3.4 from a one-line request, and `validate` passes | sonnet/medium |

### Milestone 4: CI and API output

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 4.1 | SARIF. `bug`/`risk`/`note` become `error`/`warning`/`note`; `partialFingerprints` come from `findingIds`; paths use `_pathInRepository` | `lib/src/export/sarif_exporter.dart`, `check_command.dart` | Validates against the 2.1.0 schema. Moving code does not reopen an alert | sonnet/medium |
| 4.2 | OpenAPI 3.1. Say "calls the app makes", not "the API contract". Unknown URLs go in an `x-unresolved` list and unknown types get an empty schema. Add `x-evidence`, and pass text through `redactSecrets` | `lib/src/export/openapi_exporter.dart`, `lib/src/cli/export_command.dart`, `cli_runner.dart` | Passes an OpenAPI validator for three benchmark apps, with nothing invented | sonnet/medium |
| 4.3 | Reusable GitHub Action: `check` on the pull request, `diff --markdown` as a comment | `action.yml`, `README.md` | Works in a test repository with read-only default permissions | sonnet/medium |

### Milestone 5: accuracy, size and speed

| # | Task | Files | Done when | Run with |
|---|---|---|---|---|
| 5.1 | JSON names in models: `@JsonKey(name:)`, `@JsonSerializable(fieldRename:)`, the `field_rename` option in `build.yaml`, and freezed parameters. Read them from the `Analysis`, so the IR does not change. `@RestApi` and `@riverpod` are already handled | `lib/src/map/models.dart`, `map_builder.dart`, `map_serializer.dart`, `web/js/08-data-views.js`, `doc/schema.md` | Example JSON shows `user_id`, not `userId`. The Dart name is still shown | sonnet/medium |
| 5.2 | `--languages en,fa` for `scan` and `render`; default all. Always say in the report which languages were left out | `lib/src/texts/text_catalog.dart`, `scan_command.dart`, `render_command.dart`, `web/js/07-texts-view.js` | The largest report falls from 7.1 MB to under 2.5 MB with two languages | sonnet/medium |
| 5.3 | Speed: find out why `readGitInfo` takes 0.76 s, and parse each file once. It is parsed separately for the IR, the `Project` and some health rules | `git_info.dart`, `ir_extractor.dart`, `project.dart`, `context.dart`, `scan_service.dart` | Before and after times for three apps, with identical output | opus/high |
| 5.4 | Typed read-only view of `Atlas` for architecture tests | `lib/flutter_atlas.dart`, `lib/src/atlas_view.dart`, `example/example.dart` | The example asserts "domain does not import data" in under ten lines | sonnet/medium |

Add an IR disk cache or isolates only if a real project still takes over 5 seconds after 5.3.

### Milestone 6: workspaces

Several packages in one repository touch the scan root, import resolution, ids and the report. Start with a one-page design for the owner to approve, then write code. It must answer:

- one map per package, or one merged map?
- how do ids stay unique when two packages both have a `HomeScreen`?
- where do the config and overrides live?

First slice: find members (`workspace:` in `pubspec.yaml`, then `melos.yaml`), resolve imports between them, and let `deny_imports` name a package. Run with opus/high.

### Milestone 7: more of the ecosystem

One integration is one task. Each needs a fixture, a real app with an answer key, no lost correctness in other categories, and a README line. Suggested order:

1. **Data and backend:** Cloud Firestore, `supabase_flutter`
2. **Texts:** Slang, `easy_localization` YAML/CSV, GetX `Translations`
3. **Storage:** Isar, ObjectBox, HydratedBloc
4. **State:** `signals_flutter`, `flutter_hooks`, Redux
5. **Routing:** Beamer, Routemaster, Qlevar. Try adapters first; they may be enough
6. **On request:** gRPC, Ferry, Artemis, Floor, MMKV, `dart_mappable`, `built_value`, web/Windows/Linux runners, flavors

New health rules. Each must be silent when unsure and show no false positive on the nine apps:

| Rule | Note |
|---|---|
| `stream-subscription-not-cancelled` | Same shape as `controller-not-disposed`; reuse its analysis |
| `bloc-event-unhandled` | An event class with no `on<Event>`, including parent handlers |
| `deeplink-route-mismatch` | `platforms.dart` reads only the scheme today. Read host and path first |
| `riverpod-ref-after-dispose` | Check the overlap with `context-after-await` |
| `hardcoded-secret-key` | Firebase `AIza…` keys are public by design; do not report them |

---

## 5. Checks

**Before a task** that touches `lib/src/ir`, `types`, `map`, `code` or `texts`, save today's output:

```bash
mkdir -p .out && benchmark/run.sh > .out/plan_before.txt && rm -rf .out/plan_before && cp -R .out/bench .out/plan_before
```

**After every task:**

```bash
dart run tool/embed_assets.dart          # only if web/ changed
dart run tool/embed_assets.dart --check
dart analyze
dart test -r compact
dart pub publish --dry-run               # the uncommitted-files warning is expected
```

**After a scanner task**, run `benchmark/run.sh > .out/plan_after.txt`, then:

1. `diff .out/plan_before.txt .out/plan_after.txt`: no category loses found or correct facts.
2. The golden map files are out of date, so compare with the saved output: `python3 tool/golden_diff.py .out/plan_before/<app>.map.json .out/bench/<app>.map.json`: explain every difference. A task that promises "no config = same output" must print `IDENTICAL`.

`dump_map.dart` calls `buildMap` directly. Until task 1.1 adds config support, the benchmark does not exercise adapters at all.

**After a report task**, open it in a browser at 1280×800, 950 and 390 px wide, in light and dark, with the keyboard only, and with no console errors. There are no JavaScript tests, so this check is not optional. Then rebuild the demo:

```bash
dart run tool/build_demo.dart
! grep -rnE "/Users/|/home/|[A-Z]:\\\\Users" demo/
```

**Report back** with: files changed, test count, before and after numbers, anything skipped, and anything that differs from this plan.

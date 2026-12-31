# Benchmark

`benchmark/run.sh [--details] [--no-config] [app ...]` scans each app and grades
it against its answer key (`grade.py`). An app with a
`benchmark/config/<app>.yaml` is scanned with that configuration; `--no-config`
leaves it out. Without app names, every key in `benchmark/truth/` runs.

## `custom_patterns`

The nine apps already find almost every link, so they cannot show what adapters
change. `test/fixtures/custom_patterns/` is a small app whose router, API
client, state base and storage come from a package outside `lib/`. It runs only
when named, so the `== all` totals of the nine apps stay comparable:

    benchmark/run.sh --no-config custom_patterns
    benchmark/run.sh custom_patterns

Found (of the answer key) and correct (of the scan):

| Category | No config: found | correct | With config: found | correct |
|---|---|---|---|---|
| screens | 2/8 | 2/2 | 8/8 | 8/8 |
| nav | 2/8 | 2/2 | 8/8 | 8/8 |
| api | 2/9 | 1/1 | 9/9 | 9/9 |
| state | 0/2 | 0/0 | 2/2 | 2/2 |
| storage | 0/7 | 0/0 | 7/7 | 7/7 |

`grade.py` matches by nearby lines, so the unconfigured `api` row counts one
request twice; exactly one is found. `test/map/adapters_test.dart` compares the
exact file and line of every fact.

## `unseen`: five apps scanned blind

`benchmark/unseen/` holds answer keys for five open-source apps the scanner had
never been run on. They are not part of `run.sh`, because each needs a download.

| App | Commit | Opens pages with |
|---|---|---|
| `localsend`: [localsend/localsend](https://github.com/localsend/localsend), folder `app` | `0ec50e5829` | Routerino: `context.push(() => Page())` |
| `namida`: [namidaco/namida](https://github.com/namidaco/namida) | `1f3dd5eda6` | its own navigator: `Page().navigate()` |
| `serverbox`: [lollipopkit/ServerBox](https://github.com/lollipopkit/ServerBox) | `8508da70f2` | route objects: `Page.route.go(context)` |
| `smooth`: [openfoodfacts/smooth-app](https://github.com/openfoodfacts/smooth-app), folder `packages/smooth_app` | `7f6f2c3768` | go_router and Navigator |
| `thunder`: [thunder-app/thunder](https://github.com/thunder-app/thunder) | `66ab6ffa20` | shared functions: `navigateToPage(context)` |

**Method (31 December 2026).** A search for navigation calls listed every
candidate place in an app, a fixed random seed picked 14 of them, and the page
each one opens was read from the source. The state classes were picked the same
way, except in LocalSend, where all of them are in the key. Places that open no
page (dialogs, painting calls, a helper's own declaration) were dropped. The
keys were finished before the first scan. A key is a sample, so only "found" means something; ignore "correct".

| App | Page links: first scan | now | State: first scan | now |
|---|---|---|---|---|
| localsend | 8/11 | 10/11 | 6/19 | 19/19 |
| namida | 0/12 | 11/12 | 9/10 | 10/10 |
| serverbox | 0/10 | 10/10 | 10/10 | 10/10 |
| smooth | 14/14 | 14/14 | 10/10 | 10/10 |
| thunder | 4/12 | 7/12 | 10/10 | 10/10 |

- Two Namida entries were moved 6 and 7 lines up after the first scan, to the
  first line of the same expression, which is where the map puts a link. It does
  not change the first result: nothing was found in those files.
- Three of Thunder's first four were luck. Its settings menu was read as "every
  row opens every settings page". The map now lists those rows as unresolved.

Still missed:

- **LocalSend**: `RefenaTracingPage` comes from a package, so there is no source
  to show. It is listed as unresolved.
- **Namida**: `ArtistSearchResultsPage` only wraps `ArtistsPage` and is shown
  under that name. Four links in its party sheets name a layout helper
  (`LayoutWidthHeightProvider`) as the page, which is wrong.
- **Thunder**: `navigateToSettingPage(context, setting)` picks one of 18 pages
  through a map of categories. It is listed as a page router with all 18, but
  the page behind each single row is not worked out.

Precision was checked by hand after the fixes: 12 random links per app (60),
each read in the source. 58 were right. The other 2, in Thunder, name the
`LoadingPage` shown while a post loads, next to the real `PostPage`.

To repeat it, clone an app at its commit and run:

    dart run bin/flutter_atlas.dart scan <app folder> --out /tmp/app
    python3 benchmark/grade.py benchmark/unseen/<app>.json /tmp/app/atlas.json --details

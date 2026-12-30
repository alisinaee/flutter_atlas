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

An answer key for a real open-source app with unusual routing is not included:
it needs a download, which was not done.

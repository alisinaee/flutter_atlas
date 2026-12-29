#!/bin/sh
# Scan every app that has an answer key and grade it. Run from the package root.
# usage: benchmark/run.sh [--details] [app ...]
details=""; [ "$1" = "--details" ] && { details="--details"; shift; }
mkdir -p .out/bench
folder() { case $1 in shop) echo Flutter-TDD-Clean-Architecture-E-Commerce-App;; lichess) echo mobile;; wonderous) echo flutter-wonderous-app;; *) echo "$1";; esac; }
[ $# -eq 0 ] && set -- $(ls benchmark/truth | sed 's/\.json$//')
dart compile exe tool/dump_ir.dart -o .out/bench/ir.exe >/dev/null && dart compile exe tool/dump_map.dart -o .out/bench/map.exe >/dev/null || exit 1
for app in "$@"; do (
  root=.reference/apps/$(folder "$app")
  .out/bench/ir.exe "$root" ".out/bench/$app.ir.json" >/dev/null &&
  .out/bench/map.exe ".out/bench/$app.ir.json" "$root" "$app" "x/$app" "" ".out/bench/$app.map.json" >/dev/null &&
  python3 benchmark/grade.py "benchmark/truth/$app.json" ".out/bench/$app.map.json" ".out/bench/$app.score.json" $details > ".out/bench/$app.txt" || echo "FAILED $app" > ".out/bench/$app.txt"
) & done; wait
for app in "$@"; do echo "== $app"; if [ -n "$details" ]; then cat ".out/bench/$app.txt"; else grep -vE '^ {4}' ".out/bench/$app.txt"; fi; done
python3 - "$@" <<'P'
import json, sys
t = {}
for a in sys.argv[1:]:
    try: s = json.load(open(f'.out/bench/{a}.score.json'))
    except OSError: continue
    for k, v in s.items():
        if len(v) == 4: t[k] = [x + y for x, y in zip(t.get(k, [0] * 4), v)]
print('== all'); [print(f'{k:8} found {v[0]}/{v[1]} ({v[0]/max(v[1],1):.0%})  correct {v[2]}/{v[3]} ({v[2]/max(v[3],1):.0%})') for k, v in t.items()]
P

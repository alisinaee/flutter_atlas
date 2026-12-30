#!/bin/sh
# Scan every app that has an answer key and grade it. Run from the package root.
# usage: benchmark/run.sh [--details] [--no-config] [app ...]
# An app with a benchmark/config/<app>.yaml is scanned with it. The fixture
# app custom_patterns runs only when named, so the totals stay comparable.
details=""; configs=yes
while true; do case $1 in
  --details) details="--details"; shift;;
  --no-config) configs=""; shift;;
  *) break;;
esac; done
mkdir -p .out/bench
folder() { case $1 in shop) echo Flutter-TDD-Clean-Architecture-E-Commerce-App;; lichess) echo mobile;; wonderous) echo flutter-wonderous-app;; *) echo "$1";; esac; }
fixture=test/fixtures/custom_patterns
[ $# -eq 0 ] && set -- $(ls benchmark/truth | sed 's/\.json$//')
dart compile exe tool/dump_ir.dart -o .out/bench/ir.exe >/dev/null & ir=$!
dart compile exe tool/dump_map.dart -o .out/bench/map.exe >/dev/null & map=$!
wait $ir && wait $map || exit 1
for app in "$@"; do (
  root=.reference/apps/$(folder "$app"); truth="benchmark/truth/$app.json"; config="benchmark/config/$app.yaml"
  [ "$app" = custom_patterns ] && { root=$fixture; truth=$fixture/truth.json; config=$fixture/flutter_atlas.yaml; }
  { [ -n "$configs" ] && [ -f "$config" ]; } || config=""
  .out/bench/ir.exe "$root" ".out/bench/$app.ir.json" >/dev/null &&
  .out/bench/map.exe ".out/bench/$app.ir.json" "$root" "$app" "x/$app" "" ".out/bench/$app.map.json" ${config:+"$config"} >/dev/null &&
  python3 benchmark/grade.py "$truth" ".out/bench/$app.map.json" ".out/bench/$app.score.json" $details > ".out/bench/$app.txt" || echo "FAILED $app" > ".out/bench/$app.txt"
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

#!/usr/bin/env python3
"""Compare stage output with a golden file, ignoring key and list order.
usage: golden_diff.py <golden.json> <actual.json> [key ...]   (exit 1 on any difference)"""
import collections, json, sys

def canon(v):
    if isinstance(v, dict): return {k: canon(x) for k, x in sorted(v.items()) if x not in (None, '', [], {})}
    if isinstance(v, list): return sorted((canon(x) for x in v), key=lambda x: json.dumps(x, sort_keys=True))
    return v
def text(v): return json.dumps(canon(v), sort_keys=True, ensure_ascii=False)
def items(v):
    if isinstance(v, list): return [text(x) for x in v]
    if isinstance(v, dict): return [f'{k}: {text(x)}' for k, x in v.items()]
    return [text(v)]

golden, actual = (json.load(open(p)) for p in sys.argv[1:3])
if isinstance(golden, list): golden, actual = ({x['f']: x for x in d} for d in (golden, actual))
bad = 0
for key in sys.argv[3:] or sorted(set(golden) | set(actual)):
    g, a = (collections.Counter(items(d.get(key, []))) for d in (golden, actual))
    missing, extra = list((g - a).elements()), list((a - g).elements())
    if not missing and not extra: continue
    bad += 1
    print(f'{key}: {sum((g & a).values())} same, {len(missing)} missing, {len(extra)} extra')
    for label, rows in (('  - ', missing), ('  + ', extra)):
        for row in rows[:4]: print(label + row[:400])
print('IDENTICAL' if not bad else f'{bad} keys differ'); sys.exit(bool(bad))

#!/usr/bin/env python3
"""Grade a scan against a hand-written answer key.
usage: grade.py <key.json> <atlas.json> [--details] [--out result.json]
found = key entries the scan has; correct = scan entries the key has."""
import json, sys

args = [a for a in sys.argv[1:] if not a.startswith('--')]
key, scan = json.load(open(args[0])), json.load(open(args[1]))
scan = scan.get('map', scan)
scope = set(key['files']) if key.get('files') else None
inside = lambda x: scope is None or x['f'] in scope
near = lambda a, b, d: a['f'] == b['f'] and abs(a['l'] - b['l']) <= d
nav = list({(e['b'], e['f'], e['l']): e for k in ('edges', 'ext', 'selfl') for e in scan.get(k, [])}.values())
nav += [o for h in scan.get('hubs', []) for o in h['opens']]  # pages picked by a value
unresolved = scan.get('unres', [])

CHECKS = {
    'screens': (scan.get('screens', []), lambda t, f: t['id'] == f['id'].split('__')[0]),
    'nav': (nav, lambda t, f: near(t, f, 4) and t['to'] == f['b'].split('__')[0]),
    'api': (scan.get('api', []), lambda t, f: near(t, f, 8) and t['verb'].upper()[:2] == f['v'].upper()[:2]),
    'state': (scan.get('logic', []), lambda t, f: t['id'] == f['n']),
    'storage': (scan.get('store', []), lambda t, f: near(t, f, 2)),
    # A shared helper is one entry that lists its callers; a key may name either place.
    'dialogs': (scan.get('ovl', []), lambda t, f: any(near(t, x, 3) for x in [f, *f.get('by', [])])),
}
result = {}
for name, (found, same) in CHECKS.items():
    truth, found = key.get(name, []), [x for x in found if inside(x)]
    missed = [t for t in truth if not any(same(t, f) for f in found)]
    extra = [f for f in found if not any(same(t, f) for t in truth)]
    result[name] = [len(truth) - len(missed), len(truth), len(found) - len(extra), len(found)]
    note = ''
    if name == 'nav':
        listed = sum(any(near(t, u, 4) for u in unresolved) for t in missed)
        result['nav_listed'] = [listed, len(missed)]
        note = f'  ({listed} of {len(missed)} misses are listed as unresolved)'
    print(f'{name:8} found {result[name][0]:3}/{len(truth):<3}  correct {result[name][2]:3}/{len(found):<3}{note}')
    if '--details' in sys.argv:
        for label, rows in (('MISSED', missed), ('EXTRA', extra)):
            for x in rows: print('   ', label, json.dumps({k: v for k, v in x.items() if isinstance(v, (str, int))}, ensure_ascii=False)[:190])
if len(args) > 2: json.dump(result, open(args[2], 'w'))

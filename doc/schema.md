# Map format (schema 1)

Empty keys are left out. `f` = file relative to the project root, `l` = line.

## `map`
- `screens[{id, route, kind, arg, f, l, wire, np, logic, api, keys, hard, ov}]` screens. `kind: 'pushed'` means opened in place without a named route. `wire` = widget outline, `logic` = state holders used, `api`/`keys` = API calls and storage keys it reaches. Optional `steps[{n, i, f, l}]`: the pages inside one screen (`PageView`, `IndexedStack`, `Stepper`, `switch (currentStep)`), widget `n` at index `i`; `stepEdges[{from, to, m, f, l, if}]`: method `m` moves from page `from` to `to` (`from` is absent when not known). A move to an unknown page is listed in `unres`.
- `edges[{a, b, w, l, f, arg, txt, on, if}]` screen `a` opens `b` from widget `w`; `txt` button text, `on` callback, `if` condition, `via` `Controller.method` when the navigation is inside a state holder (then `on`/`txt` are the tap that leads there, when known).
- `hubs[{n, f, l, on, opens[{b, case, f, l}], from, fromAt[{a, f, l}]}]` page routers: function `n` picks among 3 or more pages by the value of `on` (a `switch`, an `if` chain or a map); `opens` is in source order, `f`/`l` being the place in the router that opens page `b`; `from` lists the screens that can reach the function and `fromAt` where. Navigations a hub stands for are not repeated in `ext`, nor in `edges` when they would only be attributed through a state holder.
- `ext[{b, f, l, if}]` screens opened from outside a screen; `if` is the test of a `home:` that chooses between screens. `selfl[{a, b, f, l}]` a screen reopening itself.
- `unres[{w, l, f, x}]` navigation it could not resolve; `x` is the source text.
- `logic[{n, k, x, f, l, m, ev, deps, states, prov}]` state holders: name, kind, superclass, methods, events, dependencies, states, provider.
- `trig[{w, on, l, f, T, e, m, txt, scr, tr}]` user action → state holder `T` method `m` / event `e`; `tr` = traced steps to the server or storage; `txt` = the control's text or localisation key. Every trigger is listed.
- `rx` widgets that react to states. `kinds`, `prov`, `ntrig` counts.
- `api[{v, u, c, m, f, l, ret, req, res, qp, hdr, mp, bk, b, auth, st, thr}]` verb, URL, class, method, return type, inferred request/response model names (`req`/`res`), query params map (`qp`), headers map (`hdr`), method params `[type, name]` (`mp`), body keys, body snippet, auth flag, status checks, thrown errors.
- `store[{op, on, k, c, m, f, l, by}]` device storage. `by[{f, l, c, m}]`: when a small method wraps one access of a fixed key, the places that call it. `models` data classes. `ovl[{k, n, txt, w, f, l, by}]` messages, menus, sheets, pickers, dialogs. A project helper that is listed once, where it is written, names its callers in `by[{f, l, c, txt}]` (`txt`: the text the caller passes, a string's content or else its source). Screens carry `msg[{t, f, l}]`, the messages their own code shows. `hard[{s, f, l}]` fixed text.
- `i18n {langs[{c, n}], total}` translations. `has`, `plat` platforms, `pb`/`pbc`/`npb`/`pk` packages.
- `find[{sev, t, d, f, l, rule}]` older findings (replaced by top-level `findings`).
- `cov {callbacks, files, routes, api, trig}` each `[total, resolved]`.

## `code`
- `files[{f, a, y, n, x, ch, cl, s, g, p, st, t, in, out}]` area, layer (interface|logic|domain|data|shared), lines, decision points, changes in a year, classes, screen id, state holders, API calls, storage calls, imported by a test, imports in/out.
- `imp[[from, to]]` indexes into `files`. `ae`/`le` `[from, to, count]` between areas/layers.
- `fc` sizes of import loops, `fcx` sample files, `ac` area loops, `viol[{a, b, w}]`/`nviol` imports against the layer direction.
- `commits` changes in the last year. `cls[{n, x, i, q, fl, m, l}]` classes with fields and methods; `q` = file index. `sys[[area, system, n]]` outside systems.
- `texts {langs[], keys[{k, v{lang: text}, u[[q, line]]}], fixed[{s, q, l}]}` texts people see: translated ones with every place that uses them, and ones written directly in the code. `q` = file index.

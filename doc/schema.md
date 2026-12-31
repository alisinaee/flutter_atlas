# Map format (schema 1)

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

`meta.unreadFiles[{file, line, reason}]` lists the files that could not be read in full (optional). Empty keys are left out. `f` = file relative to the project root, `l` = line.

## `map`
- `screens[{id, route, kind, arg, f, l, wire, np, logic, api, keys, hard, ov}]` screens. `kind: 'pushed'` means opened in place without a named route. `wire` = widget outline, `logic` = state holders used, `api`/`keys` = API calls and storage keys it reaches. Optional `steps[{n, i, f, l}]`: the pages inside one screen (`PageView`, `IndexedStack`, `Stepper`, `switch (currentStep)`), widget `n` at index `i`; `stepEdges[{from, to, m, f, l, if}]`: method `m` moves from page `from` to `to` (`from` is absent when not known). A move to an unknown page is listed in `unres`.
- `edges[{a, b, w, l, f, arg, txt, on, if}]` screen `a` opens `b` from widget `w`; `txt` button text, `on` callback, `if` condition, `via` `Controller.method` when the navigation is inside a state holder (then `on`/`txt` are the tap that leads there, when known).
- `hubs[{n, f, l, on, opens[{b, case, f, l}], from, fromAt[{a, f, l}]}]` page routers: function `n` picks among 3 or more pages by the value of `on` (a `switch`, an `if` chain or a map); `opens` is in source order, `f`/`l` being the place in the router that opens page `b`; `from` lists the screens that can reach the function and `fromAt` where. Navigations a hub stands for are not repeated in `ext`, nor in `edges` when they would only be attributed through a state holder.
- `ext[{b, f, l, if}]` screens opened from outside a screen; `if` is the test of a `home:` that chooses between screens. `selfl[{a, b, f, l}]` a screen reopening itself. An entry of `edges`, `ext` or `selfl` whose call is written in a shared function has `by[{f, l, c}]`: the places that call that function (`c` the class).
- `unres[{w, l, f, x}]` navigation it could not resolve; `x` is the source text.
- `logic[{n, k, x, f, l, m, ev, deps, states, prov}]` state holders: name, kind, superclass, methods, events, dependencies, states, provider.
  - `signals`: each top-level `signal`, `computed` or `effect` is a holder (`Signal`, `Computed signal`, `Signal effect`); a class with signal fields is one (`Class with signals`, `x` the field names). A `.value` write in a widget callback is a `trig` with `m` `value=` or `field.value=`.
  - `flutter_hooks`: every `useState` or `useReducer` in a `HookWidget` is a holder `Widget.variable` (`k` the hook, `x` the widget); `.value` writes are `m` `value=`, `dispatch` carries the action class in `e`.
  - Redux: each `Store<T>` is a holder `Store<T>` (`Redux store`); `m` lists its reducers, `ev` the actions they handle (`TypedReducer`, `action is X`). `store.dispatch(X())` is a `trig` with `m` `dispatch` and `e` `X`; one in a `StoreConnector` converter has no `on`. Thunks and middleware are not traced.
- `trig[{w, on, l, f, T, e, m, txt, scr, tr}]` user action → state holder `T` method `m` / event `e`; `tr` = traced steps to the server or storage; `txt` = the control's text or localisation key. Every trigger is listed.
- `rx` widgets that react to states. `kinds`, `prov`, `ntrig` counts.
- `api[{v, u, c, m, f, l, ret, req, res, qp, hdr, mp, bk, b, auth, st, thr, by}]` verb, URL, class, method, return type, inferred request/response model names (`req`/`res`), query params map (`qp`), headers map (`hdr`), method params `[type, name]` (`mp`), body keys, body snippet, auth flag, status checks, thrown errors. `by[{f, l, c, on, txt, if}]`: the places that can start the request, through any repositories and services in between: a widget (`on` the callback, `txt` its label, `if` the test around it), a state holder or a provider `c`; at most 60.
  SDK requests to hosted backends are `api` entries too (the report and OpenAPI treat them as non-HTTP: `x-non-http`). A part known only at run time is `{…}`; a request whose collection, table, bucket or function name is one is counted as unresolved in `cov.api`, never guessed.
  - Cloud Firestore: `v` `GET` (`get`), `LISTEN` (`snapshots`), `ADD`, `SET`, `UPDATE`, `DELETE`; `u` `firestore:/users/{id}/posts`; `**/posts` is a collection group. Batch and transaction writes are listed with the path of the document they are given.
  - Supabase: `from(table)` `select` → `GET`, `insert` → `ADD`, `upsert` → `SET`, `update`, `delete`, `stream` → `LISTEN`, at `supabase:/table`; `rpc` → `CALL supabase:/rpc/name`; storage → `GET`/`ADD`/`UPDATE`/`DELETE supabase:/storage/bucket`; auth → `CALL supabase:/auth/method`; functions → `CALL supabase:/functions/name`.
- `store[{op, on, k, c, m, f, l, by}]` device storage. `by[{f, l, c, m}]`: when a small method wraps one access of a fixed key, the places that call it. Isar collections have `k` `isar:<collection>` (the accessor `isar.users`, or the type argument of `IsarCollection<T>`); ObjectBox boxes `objectbox:<Entity>` from `Box<Entity>`. A `hydrated_bloc` class has a `toJson` (write) and a `fromJson` (read) entry, `on` `HydratedStorage`, `k` its storage token (the class name unless `storagePrefix`, `id` or `storageToken` say otherwise). `models[{n, x, f, l, fl[[name, type]], jn?[[name, json]]}]` data classes. `jn` (only when needed) lists the fields that generated JSON code (`json_serializable`, `freezed`) calls something else, from `@JsonKey`, `fieldRename` or `build.yaml`: `json` is the JSON name, `false` when the field is not in the JSON, `null` when the name cannot be read. `ovl[{k, n, txt, w, f, l, by}]` messages, menus, sheets, pickers, dialogs. A project helper that is listed once, where it is written, names its callers in `by[{f, l, c, txt}]` (`txt`: the text the caller passes, a string's content or else its source). Screens carry `msg[{t, f, l}]`, the messages their own code shows. `hard[{s, f, l}]` fixed text.
- `i18n {langs[{c, n}], total}` translations. `has`, `plat` platforms, `pb`/`pbc`/`npb`/`pk` packages.
- `find[{sev, t, d, f, l, rule}]` older findings (replaced by top-level `findings`).
- `cov {callbacks, files, routes, api, trig}` each `[total, resolved]`.
- `adp[{k, call, n}]` present only when `flutter_atlas.yaml` configures adapters: category `k` (`nav`, `api`, `state`, `storage`), the configured `call` (the base class for `state`) and how many calls (classes for `state`) it matched. `n` = 0 is nearly always a typo. A call matches by the receiver's static type, subtypes included; `Type.instance` and `Type.I` count as `Type`. Facts written inside an adapted helper's own body are left to its callers. In `edges`, `how` of an adapted navigation is its `route_kind`.

## `code`
- `files[{f, a, y, n, x, ch, cl, s, g, p, st, t, in, out}]` area, layer (interface|logic|domain|data|shared), lines, decision points, changes in a year, classes, screen id, state holders, API calls, storage calls, imported by a test, imports in/out.
- `imp[[from, to]]` indexes into `files`. `ae`/`le` `[from, to, count]` between areas/layers.
- `fc` sizes of import loops, `fcx` sample files, `ac` area loops, `viol[{a, b, w}]`/`nviol` imports against the layer direction.
- `commits` changes in the last year. `cls[{n, x, i, q, fl, m, l}]` classes with fields and methods; `q` = file index. `sys[[area, system, n]]` outside systems.
- `texts {langs[], keys[{k, v{lang: text}, u[[q, line]]}], fixed[{s, q, l}]}` texts people see: translated ones with every place that uses them, and ones written directly in the code. `q` = file index. Optional `unres[{f, l, why}]`: translation files and entries that could not be read. The HTML report (not `atlas.json`) may carry `omitted[codes]`: the languages `--languages` left out of the page.
- `ws {kind, members[{n, p}], imp[[q, line, member, target?]]}` only for a package in a workspace (see `workspaces.md`). `kind` is `pub` or `melos`. `members` are all packages of the workspace, this one included: `n` the package name, `p` the path from the workspace root (`.` for the root). `imp` holds each `import` or `export` of another member: `q` = file index, the line of the directive, the member's name, and `target`, the imported file inside that member (`lib/api.dart`), left out when it does not exist.

## Project layer

`flutter_atlas/overrides.json` and `flutter_atlas/views/<id>.json` hold what people add to a map. They are read by `ProjectLayer.load` and merged by `applyProjectLayer` (`lib/src/project/`); `atlas.json` is never changed. Every file has `schema: 1`, is at most 256 KB and must not be, or be below, a symbolic link.

Evidence is `{file, line, text}`: a project-relative path with forward slashes and a 1-based line; `text` is compared without surrounding space. If it is on exactly one other line, that line is used (**moved**); otherwise the entry is **stale** and not applied. Without `text`, an existing line is accepted with a warning.

### Overrides
- `screens[{id, action: enrich, description?, area?, evidence, reason}]`. `area` must be an area of `code.files[].a`, when there are any.
- `edges[{action: resolve|add, from, to, evidence, reason}]` `from`/`to` are screen ids. `resolve` needs an entry of `map.unres` at the file and line; it moves to `edges`. Further `resolve` entries for the same line add more destinations, counted once.
- `api[{action: enrich|resolve, match: {method, path}, description?, requestModel?, responseModel?, evidence, reason}]` A request is unresolved when its `u` spells no path beyond a host and `{…}`; `resolve` finds it by the evidence line and verb and sets `u`. `enrich` changes every request with that verb and path (with or without the `{base}` in front). Models are names of `map.models` or `code.cls`, or `List<Name>`.
- `suppressions[{id, reason}]` ids as `check --json` prints them. A finding with several ids is hidden only when all are listed.

Changed map items carry `src: {kind: "override", file, line, reason}`; added edges are `{a, b, f, l, src}`; enriched items get `description`, `area`, `req`, `res`.

### Views
`{schema, id, title, group?, blocks}`; `id` matches `^[a-z][a-z0-9_]{0,39}$` and the file name. At most 20 views, 30 blocks each, 500 table rows. Every block may have a `title`.
- `kpi_row {items[{label, count | value + evidence, tab?}]}`; `count` is `{kind, …filters}`: `screens` (pathPrefix of the route, area), `edges` (area), `api` (pathPrefix, method, area), `models`, `storage`, `logic` (area), `findings` (severity, rule, area).
- `markdown {content}`; `data_table {columns[], rows[[text | number | bool | evidence + label?]]}`; `endpoint_list {filter?: {pathPrefix?, method?, area?}}`
- `file_links {items[evidence + label?]}`
- `flow_graph {nodes[{id, screen?, label?, evidence?}], edges[{from, to, label?}]}` a node needs `screen`, or `label` and `evidence`.
- `card_grid {items[{title, text?, screen?, tab?, evidence?}]}`

### What the page gets: `project`
`ProjectView.toPayload()`; `ProjectView.map` and `.findings` take the place of the atlas ones.
- `views[{id, title, group, blocks[{type, title?, …}]}]`, or `{id, title?, error[]}`. In blocks, `count` becomes `value` with `computed`; `endpoint_list` gets `items`, indexes into `map.api`; evidence becomes `{file, line, state: valid|moved|stale, label?}`.
- `coverage {files|routes|api|trig: {total, resolved, byOverride?}}`, `suppressed[finding + reason]`, `problems[{severity, file, entry, message, line?}]`, `stale[{file, entry, reason, message}]`, `status {applied, stale, invalid, suppressed}`.

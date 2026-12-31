  /* ---------- data & action views: Actions, State, API calls, Storage & Models */
  /* ---------- JSON names of model fields: model.jn = [[dartName, jsonName | false | null]] */
  function jsonNames(model) { return new Map(asArray(model.jn)); }

  function jsonNameNote(names, field) {
    if (!names.has(field)) return null;
    const name = names.get(field);
    if (name === false) return el('span', { class: 'sm mut' }, ' ' + msg('not in JSON'));
    if (name === null) return el('span', { class: 'sm mut' }, ' ' + msg('JSON name not readable'));
    return el('span', { class: 'sm mut' }, ' ', msgNodes('JSON: {name}', { name: el('code', {}, name) }));
  }

  function buildFlowSteps(trigger) {
    const lanes = [];
    const ensureLane = function (id, kind) {
      let idx = lanes.findIndex(function (l) { return l.id === id; });
      if (idx < 0) { lanes.push({ id: id, k: kind }); idx = lanes.length - 1; }
      return id;
    };
    const uiLane = ensureLane(trigger.w, 'ui');
    const stepList = [];
    const pushStep = function (step) { if (stepList.length < 70) stepList.push(step); };
    const walk = function (node, from) {
      const me = ensureLane(String(node.c || '').replace(/^var:/, ''), node.logic ? 'logic' : 'data');
      if (node.if && !/state is/.test(node.if)) pushStep({ k: 'note', a: from, t: msg('if {condition}', { condition: cut(node.if, 46) }), f: node.f, l: node.l });
      pushStep({ k: 'call', a: from, b: me, t: node.m === 'call' ? 'call()' : node.m + '()', f: node.f, l: node.l });
      asArray(node.ch).forEach(function (child) {
        if (child.emit) {
          pushStep({ k: 'state', a: me, b: uiLane, t: cut(child.emit, 38), f: node.f, l: child.l });
          const rx = asArray(D.rx && D.rx[child.emit]);
          const mine = rx.filter(function (item) { return item.w === trigger.w; });
          (mine.length ? mine : rx).slice(0, 5).forEach(function (item) {
            pushStep({
              k: 'react',
              a: uiLane,
              t: (mine.length ? '' : item.w + ': ') + cut(String(item.x || '').replace(/^add\((?:const )?(.*)\)$/, function (_, event) { return msg('sends {event}', { event: event }); }), 44),
              f: item.f,
              l: item.l,
            });
          });
        } else if (child.api) {
          const api = child.api;
          ensureLane('Server', 'ext');
          pushStep({ k: 'api', a: me, b: 'Server', t: api.v + ' ' + formatApiPath(api.u), f: api.f, l: api.l });
          const codes = asArray(api.st).map(function (st) { return String(st).replace(/.*statusCode\s*/, '').replace('== ', ''); }).join(', ');
          const result = cut(String(api.ret || '').replace(/^Future<(.*)>$/, '$1') || msg('response'), 30);
          pushStep({ k: 'back', a: 'Server', b: me, t: codes ? msg('checks {codes} · {result}', { codes: codes, result: result }) : result, f: api.f, l: api.l });
        } else if (child.store) {
          ensureLane('Device storage', 'ext');
          pushStep({ k: 'store', a: me, b: 'Device storage', t: child.store.op + ' ' + cut(child.store.k, 20), f: child.store.f, l: child.store.l });
        } else if (child.throw) {
          pushStep({ k: 'throw', a: me, t: msg('can throw {error}', { error: cut(String(child.throw).replace(/\(.*/, ''), 30) }), f: node.f, l: child.l });
        } else if (child.catch) {
          pushStep({ k: 'note', a: me, t: msg('on error ({type})', { type: child.catch }), f: node.f, l: child.l });
        } else if (child.ch || child.c) {
          walk(child, me);
        }
      });
    };
    if (trigger.tr) walk(trigger.tr, uiLane);
    const rank = { ui: 0, logic: 1, data: 2, ext: 3 };
    lanes.sort(function (a, b) { return rank[a.k] - rank[b.k]; });
    return { lanes: lanes, steps: stepList };
  }

  function renderSequenceSvg(trigger) {
    const built = buildFlowSteps(trigger);
    const lanes = built.lanes, stepList = built.steps;
    const laneWidth = 190, rowHeight = 34, top = 64;
    const width = Math.max(laneWidth, lanes.length * laneWidth + 80);
    const height = top + stepList.length * rowHeight + 24;
    const xOf = function (id) { return lanes.findIndex(function (l) { return l.id === id; }) * laneWidth + laneWidth / 2; };
    const colors = { call: 'currentColor', state: 'var(--accent)', api: 'var(--start)', back: 'var(--start)', store: 'var(--hub)', throw: 'var(--red)', react: 'var(--accent)', note: 'var(--mut)' };
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, width: width, height: height, role: 'img', 'aria-label': plural('Sequence of {n} steps starting at {name}', 'Sequence of {n} steps starting at {name}', stepList.length, { name: trigger.w }) });
    appendAll(svg, svgEl('defs', {}, ['call', 'state', 'api', 'back', 'store'].map(function (kind) {
      return svgEl('marker', { id: 'm-' + kind, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
        svgEl('path', { d: 'M0 0L10 5L0 10z', fill: colors[kind] }));
    })));
    const borderColor = { ui: 'var(--accent)', logic: 'var(--L-logic)', data: 'var(--line-strong)', ext: 'var(--hub)' };
    lanes.forEach(function (lane, idx) {
      const cx = idx * laneWidth + laneWidth / 2;
      const roleLabel = lane.k === 'ui' ? msg('screen') : lane.k === 'logic' ? msg('logic') : lane.k === 'ext' ? msg('outside the app')
        : /UseCase$/.test(lane.id) ? msg('use case') : /Repo/.test(lane.id) ? msg('repository') : /Source/.test(lane.id) ? msg('data source') : msg('service');
      const title = (lane.k === 'ext' && SYSTEM_WORDS[lane.id]) || lane.id;
      appendAll(svg,
        svgEl('line', { x1: cx, x2: cx, y1: 48, y2: height, stroke: 'var(--line)', 'stroke-width': 1.5 }),
        svgEl('rect', { x: cx - laneWidth / 2 + 8, y: 4, width: laneWidth - 16, height: 44, rx: 8, fill: 'var(--soft)', stroke: borderColor[lane.k], 'stroke-width': 1.6 }),
        svgEl('text', { x: cx, y: 22, 'text-anchor': 'middle', 'font-size': 12, 'font-weight': 600 }, cut(title, 24)),
        svgEl('text', { x: cx, y: 38, 'text-anchor': 'middle', 'font-size': 11, style: 'fill:var(--mut)' }, roleLabel)
      );
    });
    stepList.forEach(function (step, idx) {
      const y = top + idx * rowHeight + 18, a = xOf(step.a), col = colors[step.k] || 'currentColor';
      const href = buildSourceHref(step.f, step.l);
      const attrs = href ? { href: href } : {};
      if (href && state.editor === 'github') { attrs.target = '_blank'; attrs.rel = 'noopener noreferrer'; }
      const node = href ? svgEl('a', attrs) : svgEl('g');
      node.append(svgEl('title', {}, step.t + ' — ' + step.f + ':' + step.l));
      if (step.b && step.b !== step.a) {
        const b = xOf(step.b), dir = b > a ? 1 : -1;
        node.append(
          svgEl('line', { x1: a + 3 * dir, x2: b - 3 * dir, y1: y, y2: y, stroke: col, 'stroke-width': 1.7, 'stroke-dasharray': step.k === 'back' || step.k === 'state' ? '5 4' : null, 'marker-end': 'url(#m-' + step.k + ')' }),
          svgEl('text', { x: a + (dir > 0 ? 10 : -10), y: y - 5, 'text-anchor': dir > 0 ? 'start' : 'end', 'font-size': 12, style: 'fill:' + col + ';paint-order:stroke;stroke:var(--card);stroke-width:4px' }, step.t)
        );
      } else {
        const text = step.k === 'call' ? msg('calls own {method}', { method: step.t }) : step.k === 'react' ? '↳ ' + step.t : step.t;
        node.append(
          svgEl('circle', { cx: a, cy: y - 4, r: 4, fill: col }),
          svgEl('text', { x: a + 10, y: y, 'font-size': 12, style: 'fill:' + col + ';paint-order:stroke;stroke:var(--card);stroke-width:4px' }, text)
        );
      }
      appendAll(svg, node);
    });
    return svg;
  }

  function methodWords(name) {
    const words = String(name || '').replace(/^_+/, '').replace(/([a-z0-9])([A-Z])/g, '$1 $2').replace(/_/g, ' ').toLowerCase();
    return words.charAt(0).toUpperCase() + words.slice(1);
  }
  function isBack(trigger) { return /PopScope|onWillPop|onPop/.test(trigger.on || ''); }
  function byPerson(trigger) {
    return isBack(trigger) || /tap|press|click|submit|onChanged|refresh|confirm|select|dismiss|swipe|drag/i.test((trigger.on || '').split('.').pop());
  }
  function triggerLabel(trigger) {
    if (trigger.scr === 'App start') return msg('App launches');
    if (isBack(trigger)) return msg('Go back');
    return edgeLabel(trigger) || methodWords(trigger.e || trigger.m);
  }
  function triggerHow(trigger) {
    const parts = String(trigger.on || '').split('.'), event = parts.pop();
    const widget = parts.length ? ' · ' + parts.join('.') : '';
    if (!event) return msg('From the page');
    if (isBack(trigger)) return msg('Back button');
    if (/listener|builder/i.test(event)) return msg('When data changes');
    if (/submit/i.test(event)) return msg('Submit') + widget;
    if (/onChanged/.test(event)) return msg('Change') + widget;
    if (/refresh/i.test(event)) return msg('Pull to refresh');
    if (/tap|press|click/i.test(event)) return msg('Tap') + widget;
    return event + widget;
  }

  function viewFlows(main, areaName, opts) {
    const embedded = Boolean(opts && opts.embedded);
    const seen = new Set();
    const allTriggers = asArray(D.trig).filter(function (t) {
      if (areaName && areaOf(t.f) !== areaName && areaOf(screenFile(t.scr)) !== areaName) return false;
      const id = [t.scr, t.T, t.e || t.m, triggerLabel(t), byPerson(t)].join('|');
      return seen.has(id) ? false : seen.add(id);
    });
    if (!areaName && !embedded) {
      const total = D.ntrig != null ? D.ntrig : allTriggers.length;
      appendAll(main, makeSectionHead(msg('Actions'), msg('What happens after each tap, from UI control to state, server, storage, and back. {count} trigger sites found.', { count: total })));
    }
    if (!allTriggers.length) {
      appendAll(main, el('div', { class: 'empty-state' }, areaName
        ? msg('No taps could be followed to logic in this feature. This is a gap in the scan, not proof that nothing happens.')
        : msg('No taps could be followed to logic in this project. This is a gap in the scan, not proof that nothing happens.')));
      return;
    }

    let query = '', kindFilter = 'all', areaFilter = 'all', selectedIdx = 0;
    const listHost = el('div', { class: 'card list' });
    const right = el('div', { class: 'card' });
    const toolbar = makeSectionToolbar({
      id: areaName ? 'feat-flows-search' : 'flows-search',
      placeholder: msg('Search actions, screens, controllers, methods…'),
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    const hasApi = function (t) { return JSON.stringify(t.tr || '').includes('"api"'); };

    const syncToolbar = function () {
      toolbar.setFilters(
        segmented(msg('Action kind'), [
          ['all', msg('All')],
          ['user', msg('User taps')],
          ['api', msg('Calls API')],
          ['auto', msg('Automatic')],
        ], kindFilter, function (v) { kindFilter = v; syncToolbar(); draw(); }),
        !areaName ? makeAreaSelect(areaFilter, function (v) { areaFilter = v; draw(); }, msg('Filter actions by feature')) : null
      );
    };

    const showTrigger = function (triggers, idx) {
      selectedIdx = idx;
      listHost.querySelectorAll('button[data-idx]').forEach(function (btn) {
        btn.setAttribute('aria-pressed', Number(btn.dataset.idx) === idx ? 'true' : 'false');
      });
      const trigger = triggers[idx];
      if (!trigger) { replaceAll(right, el('div', { class: 'empty-state' }, msg('Select an action to inspect its sequence.'))); return; }
      replaceAll(right,
        el('div', { class: 'card-head' },
          el('div', {},
            el('h3', { style: 'font-size:17px' }, el('bdi', {}, triggerLabel(trigger))),
            el('p', { class: 'sm mut', style: 'margin:4px 0 0' },
              msgNodes('{how} in {widget} → {method}', {
                how: triggerHow(trigger),
                widget: el('code', {}, trigger.w),
                method: el('code', {}, trigger.T + '.' + (trigger.e || trigger.m)),
              }), ' ',
              makeSourceLink(trigger.f, trigger.l)
            )
          ),
          el('div', { style: 'display:flex;gap:6px;flex-wrap:wrap' },
            trigger.scr && trigger.scr !== 'App start' ? makeScreenChip(trigger.scr) : null,
            hasApi(trigger) ? el('span', { class: 'badge ok' }, 'API') : null
          )
        ),
        el('p', { class: 'sm mut' }, msg('All branches found in code are shown. Click any step with a link to open its source line.')),
        el('div', { class: 'scroll' }, renderSequenceSvg(trigger))
      );
    };

    const draw = function () {
      const matched = allTriggers.filter(function (t) {
        if (kindFilter === 'user' && !byPerson(t)) return false;
        if (kindFilter === 'auto' && byPerson(t)) return false;
        if (kindFilter === 'api' && !hasApi(t)) return false;
        if (!areaName && areaFilter !== 'all' && areaOf(t.f) !== areaFilter && areaOf(screenFile(t.scr)) !== areaFilter) return false;
        if (!query) return true;
        return (triggerLabel(t) + ' ' + (t.scr || '') + ' ' + (t.T || '') + ' ' + (t.e || t.m || '') + ' ' + (t.f || '')).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, allTriggers.length, msg('actions'));
      if (!matched.length) {
        replaceAll(listHost, el('p', { class: 'mut sm', style: 'padding:12px' }, msg('No actions match.')));
        replaceAll(right, el('div', { class: 'empty-state' }, msg('Try clearing your search or filters.')));
        return;
      }
      const grouped = {};
      matched.forEach(function (t, idx) { (grouped[t.scr] = grouped[t.scr] || []).push([t, idx]); });
      const entryButton = function (pair) {
        const trigger = pair[0], idx = pair[1];
        const btn = el('button', { type: 'button', 'data-idx': String(idx), 'aria-pressed': 'false', onclick: function () { showTrigger(matched, idx); } },
          el('span', { dir: 'auto' }, triggerLabel(trigger)),
          el('div', { class: 'sm mut' }, triggerHow(trigger), hasApi(trigger) ? ' · API' : '')
        );
        return withMenu(btn, function () { return fileMenu(trigger.f, trigger.l); });
      };
      replaceAll(listHost, Object.entries(grouped).sort(function (a, b) {
        return (b[0] === 'App start') - (a[0] === 'App start');
      }).map(function (entry) {
        const own = entry[1].filter(function (p) { return byPerson(p[0]); });
        const auto = entry[1].filter(function (p) { return !byPerson(p[0]); });
        return [
          el('h3', {}, entry[0] === 'App start' ? msg('App start') : niceName(entry[0])),
          own.sort(function (a, b) { return isBack(a[0]) - isBack(b[0]); }).map(entryButton),
          auto.length ? el('details', { class: 'auto', open: !own.length }, el('summary', {}, msg('Automatic ({count})', { count: auto.length })), auto.map(entryButton)) : null,
        ];
      }));
      const firstApi = matched.findIndex(function (t) { return byPerson(t) && hasApi(t); });
      showTrigger(matched, selectedIdx < matched.length ? selectedIdx : (firstApi >= 0 ? firstApi : 0));
    };

    appendAll(main, toolbar.node, el('div', { class: 'two' }, listHost, right));
    syncToolbar();
    draw();
  }

  /* ---------- state holders */
  function renderStateMachine(holder) {
    const events = asArray(holder.ev).length
      ? holder.ev.map(function (ev) { return { n: ev.e, m: asArray(holder.m).find(function (m) { return m.n === ev.h; }) }; })
      : asArray(holder.m).filter(function (m) { return asArray(m.emit).length > 0; }).map(function (m) { return { n: m.n + '()', m: m }; });
    const states = Array.from(new Set(events.flatMap(function (ev) { return asArray(ev.m && ev.m.emit); })));
    if (!events.length || !states.length) return null;
    const eSlice = events.slice(0, 9), sSlice = states.slice(0, 9), rowH = 30;
    const height = Math.max(eSlice.length, sSlice.length) * rowH + 8, width = 560;
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, style: 'width:100%;min-width:420px;height:auto', role: 'img', 'aria-label': msg('Events lead to states') });
    eSlice.forEach(function (ev, i) {
      asArray(ev.m && ev.m.emit).forEach(function (targetState) {
        const j = sSlice.indexOf(targetState);
        if (j >= 0) {
          appendAll(svg, svgEl('path', {
            d: 'M212 ' + (i * rowH + 18) + 'C270 ' + (i * rowH + 18) + ' 280 ' + (j * rowH + 18) + ' 338 ' + (j * rowH + 18),
            fill: 'none',
            stroke: /fail|error/i.test(targetState) ? 'var(--red)' : 'var(--accent)',
            'stroke-width': 1.5,
            opacity: 0.78,
          }));
        }
      });
    });
    eSlice.forEach(function (ev, i) {
      appendAll(svg, svgEl('rect', { x: 2, y: i * rowH + 5, width: 210, height: 24, rx: 6, fill: 'var(--soft)', stroke: 'var(--line)' }),
        svgEl('text', { x: 12, y: i * rowH + 21, 'font-size': 12 }, cut(ev.n, 29)));
    });
    sSlice.forEach(function (targetState, i) {
      appendAll(svg, svgEl('rect', { x: 338, y: i * rowH + 5, width: 220, height: 24, rx: 12, fill: 'none', stroke: /fail|error/i.test(targetState) ? 'var(--red)' : 'var(--accent)' }),
        svgEl('text', { x: 350, y: i * rowH + 21, 'font-size': 12 }, cut(targetState, 30)));
    });
    return el('div', { class: 'scroll' }, svg);
  }

  function viewState(main, opts) {
    const embedded = Boolean(opts && opts.embedded);
    const usedBy = {};
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.logic).forEach(function (name) { (usedBy[name] = usedBy[name] || []).push(scr.id); });
    });
    const list = asArray(D.logic).slice().sort(function (a, b) { return asArray(b.states).length - asArray(a.states).length; });
    if (!embedded) {
      appendAll(main, makeSectionHead(msg('State'), msg('Where state lives and how events or methods change it. Red highlights failure/error states.')));
    }
    if (!list.length) {
      appendAll(main, el('div', { class: 'empty-state' }, msg('No state holders were found in this project.')));
      return;
    }

    const kinds = Object.keys(D.kinds || {});
    let query = '', kindFilter = 'all', areaFilter = 'all', shown = 40;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'state-search',
      placeholder: msg('Search state holders, methods, dependencies, screens…'),
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 40; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        kinds.length > 1 ? segmented(msg('State kind'), [['all', msg('All')]].concat(kinds.map(function (k) { return [k, (STATE_KIND_WORDS[k] || k) + ' ' + formatNumber(D.kinds[k])]; })), kindFilter, function (v) { kindFilter = v; shown = 40; syncToolbar(); draw(); }) : null,
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 40; draw(); }, msg('Filter state by feature'))
      );
    };
    const draw = function () {
      const matched = list.filter(function (item) {
        if (kindFilter !== 'all' && item.k !== kindFilter) return false;
        if (areaFilter !== 'all' && areaOf(item.f) !== areaFilter) return false;
        if (!query) return true;
        const users = (usedBy[item.n] || []).concat(usedBy[item.prov] || []).join(' ');
        return (String(item.n || '') + ' ' + String(item.k || '') + ' ' + asArray(item.deps).join(' ') + ' ' + users + ' ' + asArray(item.m).map(function (m) { return m.n; }).join(' ')).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, list.length, msg('holders'));
      if (!matched.length) {
        replaceAll(host, el('div', { class: 'empty-state' }, msg('No state holders match your search or filters.')));
        return;
      }
      const slice = matched.slice(0, shown);
      replaceAll(host,
        el('div', { class: 'grid wide' }, slice.map(function (holder) {
          const users = Array.from(new Set([].concat(usedBy[holder.n] || [], usedBy[holder.prov] || [])));
          const area = areaOf(holder.f);
          return el('article', { class: 'card' },
            el('div', { class: 'card-head' },
              el('div', { style: 'min-width:0' },
                el('h3', {}, holder.n),
                el('div', { class: 'sm mut', style: 'margin-top:2px' }, makeSourceLink(holder.f, holder.l))
              ),
              el('div', { style: 'display:flex;gap:4px;flex-wrap:wrap;justify-content:flex-end' },
                el('span', { class: 'chip info' }, STATE_KIND_WORDS[holder.k] || holder.k),
                area ? makeAreaChip(area, 'data') : null
              )
            ),
            renderStateMachine(holder) || el('p', { class: 'sm mut' },
              String(holder.k || '').includes('ValueNotifier')
                ? msg('Watched values: {values}', { values: holder.x })
                : msg('Methods: {methods}', { methods: cut(asArray(holder.m).map(function (m) { return m.n; }).join(', '), 140) || msg('none found') })),
            asArray(holder.deps).length > 0
              ? el('p', { class: 'sm', style: 'margin:8px 0 4px' }, msgNodes('Depends on: {names}', { names: holder.deps.slice(0, 6).map(function (dep) { return el('span', { class: 'chip' }, dep); }) }))
              : null,
            users.length > 0
              ? el('p', { class: 'sm', style: 'margin:4px 0 0' }, msgNodes('Used by: {screens}', { screens: users.slice(0, 8).map(makeScreenChip) }))
              : null
          );
        })),
        makePagination(slice.length, matched.length, 40, function () { shown += 40; draw(); }, function () { shown = matched.length; draw(); })
      );
    };
    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

  /* ---------- API Explorer (Swagger / OpenAPI-style inspector) */
  function viewNetwork(main) {
    const apiList = asArray(D.api);
    const localBaseFinding = FINDINGS.find(function (f) { return f.rule === 'local-base-url'; });
    appendAll(main, makeSectionHead(
      msg('API Explorer · {endpoints}', { endpoints: plural('{n} endpoint', '{n} endpoints', apiList.length) }),
      localBaseFinding
        ? factText(localBaseFinding.detail)
        : msg('Interactive request, response, model schema, static JSON example, cURL, and connected code view inferred from source.')
    ));
    if (!apiList.length) {
      appendAll(main, el('div', { class: 'empty-state' }, msg('No API calls were found in this project.')));
      return;
    }

    /* Index models + classes so nested fields resolve seamlessly. */
    const modelIndex = Object.create(null);
    asArray(D.models).forEach(function (m) {
      modelIndex[m.n] = { n: m.n, f: m.f, l: m.l, x: m.x, fl: asArray(m.fl), jn: asArray(m.jn) };
    });
    asArray(X.cls).forEach(function (c) {
      if (!modelIndex[c.n] && asArray(c.fl).length) {
        const file = files()[c.q];
        modelIndex[c.n] = { n: c.n, f: file ? file.f : '', l: c.l || 1, x: c.x, fl: asArray(c.fl) };
      }
    });

    const baseType = function (raw) {
      let t = String(raw || '').trim();
      while (t.endsWith('?')) t = t.slice(0, -1).trim();
      const lt = t.indexOf('<');
      if (lt > 0) t = t.slice(0, lt).trim();
      return t;
    };

    const unwrapType = function (raw) {
      let t = String(raw || '').trim();
      while (t.endsWith('?')) t = t.slice(0, -1).trim();
      const m = t.match(/^(?:Future|FutureOr|Stream|ServiceResult|Result|ApiResponse|Response|Option)<(.+)>$/);
      if (m) return unwrapType(m[1]);
      return t;
    };

    const exampleForType = function (rawType, depth) {
      const d = depth || 0;
      const t = unwrapType(rawType).trim();
      if (!t || t === 'void' || t === 'Null') return null;
      const listMatch = t.match(/^(?:List|IList|Iterable|Set|ISet)<(.+)>$/);
      if (listMatch) return [exampleForType(listMatch[1], d + 1)];
      const mapMatch = t.match(/^(?:Map|IMap)<[^,]+,\s*(.+)>$/);
      if (mapMatch) {
        const out = {};
        out.key = exampleForType(mapMatch[1], d + 1);
        return out;
      }
      if (/^String\??$/.test(t)) return 'string';
      if (/^int\??$/.test(t)) return 0;
      if (/^(?:double|num)\??$/.test(t)) return 0.0;
      if (/^bool\??$/.test(t)) return false;
      if (/^DateTime\??$/.test(t)) return '2026-01-01T00:00:00Z';
      if (/^Duration\??$/.test(t)) return 0;
      if (/^Uri\??$/.test(t)) return 'https://example.com';
      const base = baseType(t);
      const model = modelIndex[base];
      if (model && model.fl.length && d < 2) {
        const obj = {};
        const names = jsonNames(model);
        model.fl.filter(function (pair) { return names.get(pair[0]) !== false; }).slice(0, 14).forEach(function (pair) {
          obj[names.get(pair[0]) || pair[0]] = exampleForType(pair[1], d + 1);
        });
        return obj;
      }
      if (model) return { '...': base };
      return base || 'value';
    };

    const extractExampleFromCall = function (api) {
      if (api.req) {
        const ex = exampleForType(api.req, 0);
        if (ex && typeof ex === 'object') return ex;
      }
      if (asArray(api.bk).length) {
        const obj = {};
        asArray(api.bk).forEach(function (k) { obj[k] = 'value'; });
        return obj;
      }
      return null;
    };

    /* Map screens, triggers (actions), and state holders connected to each API. */
    const fromScreens = Object.create(null);
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.api).forEach(function (entry) {
        (fromScreens[entry] = fromScreens[entry] || []).push(scr.id);
      });
    });

    const trigByApi = Object.create(null);
    const collectTraceApiNodes = function (node, trig) {
      if (!node) return;
      if (node.api) {
        const a = node.api;
        const k = a.v + '|' + (a.u || '') + '|' + (a.f || '') + '|' + (a.l || 0);
        (trigByApi[k] = trigByApi[k] || []).push(trig);
      }
      asArray(node.ch).forEach(function (child) { collectTraceApiNodes(child, trig); });
    };
    asArray(D.trig).forEach(function (trig) { collectTraceApiNodes(trig.tr, trig); });

    const logicByClassOrFile = function (api) {
      return asArray(D.logic).filter(function (l) {
        return l.f === api.f || asArray(l.deps).includes(api.c);
      });
    };

    const pathParamsOf = function (url) {
      const clean = formatApiPath(url).split('?')[0];
      const out = [];
      const re = /\{([^{}]+)\}/g;
      let m;
      while ((m = re.exec(clean)) !== null) {
        if (m[1] !== 'base' && !m[1].startsWith('env:')) out.push(m[1]);
      }
      return Array.from(new Set(out));
    };

    const renderPathFormatted = function (url) {
      const text = formatApiPath(url).split('?')[0];
      const nodes = [];
      const re = /(\{[^{}]+\})/g;
      let last = 0, m;
      while ((m = re.exec(text)) !== null) {
        if (m.index > last) nodes.push(text.slice(last, m.index));
        nodes.push(el('span', { class: 'path-param' }, m[1]));
        last = re.lastIndex;
      }
      if (last < text.length) nodes.push(text.slice(last));
      return el('span', { class: 'swagger-path' }, nodes);
    };

    const buildCurl = function (api, reqObj) {
      const fullUrl = formatApiPath(api.u).replace(/^\{base\}/, 'https://api.example.com');
      const lines = ['curl -X ' + api.v + ' "' + fullUrl + '"'];
      if (api.auth) lines.push('  -H "Authorization: Bearer <TOKEN>"');
      const hdrs = api.hdr && typeof api.hdr === 'object' ? api.hdr : {};
      Object.entries(hdrs).forEach(function (pair) {
        if (!/authorization/i.test(pair[0])) lines.push('  -H "' + pair[0] + ': ' + pair[1] + '"');
      });
      if (reqObj && (api.v === 'POST' || api.v === 'PUT' || api.v === 'PATCH')) {
        lines.push('  -H "Content-Type: application/json"');
        lines.push("  -d '" + JSON.stringify(reqObj, null, 2) + "'");
      }
      return lines.join(' \\\n');
    };

    const renderModelSchema = function (typeName, fallbackKeys, seen) {
      const base = baseType(typeName);
      const model = modelIndex[base];
      if (!model || !model.fl.length) {
        if (asArray(fallbackKeys).length) {
          return el('div', { class: 'swagger-sub' },
            el('div', { class: 'swagger-sub-label' }, el('span', {}, msg('Body keys')), el('span', { class: 'chip' }, fallbackKeys.length)),
            el('table', { class: 'schema-table' },
              el('thead', {}, el('tr', {}, el('th', {}, msg('Key')), el('th', {}, msg('Type')))),
              el('tbody', {}, fallbackKeys.map(function (k) {
                return el('tr', {}, el('td', {}, el('code', {}, k)), el('td', { class: 'mut' }, msg('inferred from code')));
              }))
            )
          );
        }
        return null;
      }

      const visited = seen || new Set();
      const nestedHost = el('div', { class: 'api-model-drawer' });
      const nestedNames = [];
      const rows = model.fl.map(function (pair) {
        const fName = pair[0], fType = pair[1];
        const cleanNested = baseType(unwrapType(fType).replace(/^(?:List|IList|Iterable|Set|ISet)<(.+)>$/, '$1'));
        const hasNested = modelIndex[cleanNested] && cleanNested !== base && !visited.has(cleanNested);
        if (hasNested && !nestedNames.includes(cleanNested)) nestedNames.push(cleanNested);
        return el('tr', {},
          el('td', {}, el('code', {}, fName), jsonNameNote(jsonNames(model), fName)),
          el('td', {}, hasNested
            ? el('button', {
                type: 'button',
                class: 'lnk mono sm',
                onclick: function () {
                  const nextSeen = new Set(visited); nextSeen.add(base);
                  replaceAll(nestedHost, el('div', { class: 'swagger-panel', style: 'margin-top:8px' },
                    el('div', { class: 'swagger-sub-label' },
                      el('span', {}, msgNodes('Nested model: {name}', { name: el('code', {}, cleanNested) })),
                      el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { nestedHost.replaceChildren(); } }, msg('Close'))
                    ),
                    renderModelSchema(cleanNested, [], nextSeen)
                  ));
                },
              }, fType)
            : el('code', { class: 'mut' }, fType)
          ),
          el('td', { class: 'sm mut' }, String(fType).endsWith('?') ? msg('optional') : msg('required'))
        );
      });

      return el('div', { class: 'swagger-sub' },
        el('div', { class: 'swagger-sub-label' },
          el('span', {}, el('code', {}, model.n), ' ', model.f ? makeSourceLink(model.f, model.l) : null),
          el('span', { class: 'chip' }, plural('{n} fields', '{n} fields', model.fl.length))
        ),
        el('table', { class: 'schema-table' },
          el('thead', {}, el('tr', {}, el('th', {}, msg('Field')), el('th', {}, msg('Type')), el('th', {}, msg('Nullability')))),
          el('tbody', {}, rows)
        ),
        nestedNames.length ? el('div', { class: 'nested-models' },
          el('span', { class: 'sm mut', style: 'margin-right:4px' }, msg('Nested:')),
          nestedNames.slice(0, 6).map(function (n) {
            return el('button', {
              type: 'button',
              class: 'chip info',
              onclick: function () {
                const nextSeen = new Set(visited); nextSeen.add(base);
                replaceAll(nestedHost, el('div', { class: 'swagger-panel', style: 'margin-top:8px' },
                  el('div', { class: 'swagger-sub-label' },
                    el('span', {}, msgNodes('Nested model: {name}', { name: el('code', {}, n) })),
                    el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { nestedHost.replaceChildren(); } }, msg('Close'))
                  ),
                  renderModelSchema(n, [], nextSeen)
                ));
              },
            }, n);
          })
        ) : null,
        nestedHost
      );
    };

    const renderJsonBox = function (label, obj) {
      if (obj == null) return null;
      const text = JSON.stringify(obj, null, 2);
      return el('div', { class: 'json-preview swagger-sub' },
        el('div', { class: 'json-preview-head' },
          el('span', {}, msg('{label} · static shape from code', { label: label })),
          makeCopyButton(text, 'JSON', msg('Copy JSON'))
        ),
        el('pre', {}, text)
      );
    };

    /* Summary stats strip */
    const verbCounts = {};
    let authTotal = 0, reqModelTotal = 0, resModelTotal = 0;
    apiList.forEach(function (a) {
      verbCounts[a.v] = (verbCounts[a.v] || 0) + 1;
      if (a.auth) authTotal++;
      if (a.req || asArray(a.bk).length) reqModelTotal++;
      if (a.res) resModelTotal++;
    });
    appendAll(main, el('div', { class: 'api-stats-bar' },
      el('span', {}, msgNodes('{count} endpoints', { count: el('strong', {}, formatNumber(apiList.length)) })),
      el('span', { class: 'chip ok' }, msg('{count} with request body/model', { count: reqModelTotal })),
      el('span', { class: 'chip info' }, msg('{count} with response model', { count: resModelTotal })),
      el('span', { class: 'chip warn' }, msg('{count} auth-protected', { count: authTotal })),
      el('span', { class: 'chip' }, msg('{count} models/types indexed', { count: Object.keys(modelIndex).length })),
      Object.entries(verbCounts).sort(function (a, b) { return b[1] - a[1]; }).map(function (e) {
        return el('span', { class: 'verb ' + e[0] }, e[0] + ' ' + e[1]);
      })
    ));

    const verbs = Object.keys(verbCounts).sort();
    let query = '', verbFilter = 'all', authOnly = false, areaFilter = 'all', viewMode = 'swagger', sortBy = 'path', sortDir = 'asc', shown = 80, expandAll = false;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'api-search',
      placeholder: msg('Search URL, model, param…'),
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 80; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented(msg('HTTP verb'), [['all', msg('All')]].concat(verbs.map(function (v) { return [v, v]; })), verbFilter, function (v) { verbFilter = v; shown = 80; syncToolbar(); draw(); }),
        el('button', { type: 'button', class: 'btn btn-sm' + (authOnly ? ' pill on' : ''), onclick: function () { authOnly = !authOnly; shown = 80; syncToolbar(); draw(); } }, msg('Auth only')),
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 80; draw(); }, msg('Filter API calls by feature'))
      );
      toolbar.setRight(
        viewMode === 'swagger' ? el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { expandAll = !expandAll; syncToolbar(); draw(); } }, expandAll ? msg('Collapse all') : msg('Expand all')) : null,
        segmented(msg('Layout'), [['swagger', 'Swagger'], ['table', msg('Flat table')]], viewMode, function (m) { viewMode = m; syncToolbar(); draw(); })
      );
    };

    const groupKeyOf = function (api) {
      if (api.v === 'WS') return 'WebSocket';
      if (api.v === 'CALL') return 'Cloud Functions';
      if (!api.u) return 'Dynamic URL';
      const segs = formatApiPath(api.u).replace(/^https?:\/\/[^/]+/, '').replace(/^\{[^}]+\}/, '').split(/[/?]/).filter(function (p) { return Boolean(p) && p !== 'api'; });
      return '/' + (segs[0] || '');
    };

    const renderSwaggerCard = function (api) {
      const lookupKey = api.v + ' ' + (api.u || 'None');
      const trigKey = api.v + '|' + (api.u || '') + '|' + (api.f || '') + '|' + (api.l || 0);
      const screens = Array.from(new Set(asArray(fromScreens[lookupKey])));
      const triggers = asArray(trigByApi[trigKey]);
      const logic = logicByClassOrFile(api);
      const fIdx = fileIndex(api.f);
      const importers = fIdx >= 0 ? asArray(X.imp).filter(function (p) { return p[1] === fIdx && files()[p[0]]; }).map(function (p) { return p[0]; }) : [];

      const pathParams = pathParamsOf(api.u);
      const qp = api.qp && typeof api.qp === 'object' ? Object.entries(api.qp) : [];
      const hdrs = api.hdr && typeof api.hdr === 'object' ? Object.entries(api.hdr) : [];
      const mp = asArray(api.mp);
      const reqExample = extractExampleFromCall(api);
      const resExample = api.res ? exampleForType(api.res, 0) : (api.ret ? exampleForType(api.ret, 0) : null);
      const curl = buildCurl(api, reqExample);

      const details = el('details', { class: 'swagger-item v-' + api.v, open: expandAll },
        el('summary', {},
          el('span', { class: 'verb ' + api.v }, api.v),
          renderPathFormatted(api.u),
          el('div', { class: 'swagger-meta' },
            api.auth ? el('span', { class: 'badge warn' }, msg('Auth')) : null,
            isOverride(api) ? el('span', { class: 'src-tag override' }, msg('Project override')) : null,
            api.req ? el('span', { class: 'chip ok' }, msg('In: {type}', { type: baseType(api.req) })) : null,
            api.res ? el('span', { class: 'chip info' }, msg('Out: {type}', { type: api.res })) : null,
            screens.length ? el('span', { class: 'chip' }, plural('{n} screen', '{n} screens', screens.length)) : null,
            el('span', { class: 'swagger-owner' }, (api.c ? api.c + '.' : '') + (api.m || '')),
            makeCopyButton(curl, 'cURL', 'cURL')
          )
        ),
        el('div', { class: 'swagger-body' },
          isOverride(api) ? overrideNote(api.src) : null,
          api.description ? el('p', { dir: 'auto' }, api.description) : null,
          inferredNotes(apiNotes(api)),
          el('div', { class: 'swagger-cols' },
            /* REQUEST PANEL */
            el('section', { class: 'swagger-panel' },
              el('h4', {}, msg('Request'), api.req ? el('code', {}, api.req) : el('span', { class: 'mut' }, api.b ? msg('body expr') : msg('no body'))),
              pathParams.length ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Path parameters')),
                el('table', { class: 'schema-table' },
                  el('thead', {}, el('tr', {}, el('th', {}, msg('Param')), el('th', {}, msg('In')))),
                  el('tbody', {}, pathParams.map(function (p) {
                    return el('tr', {}, el('td', {}, el('code', {}, p)), el('td', { class: 'mut' }, msg('path')));
                  }))
                )
              ) : null,
              qp.length ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Query parameters')),
                el('table', { class: 'schema-table' },
                  el('thead', {}, el('tr', {}, el('th', {}, msg('Param')), el('th', {}, msg('Value / Expr')))),
                  el('tbody', {}, qp.map(function (pair) {
                    return el('tr', {}, el('td', {}, el('code', {}, pair[0])), el('td', { class: 'mut mono' }, cut(pair[1], 48)));
                  }))
                )
              ) : null,
              (hdrs.length || api.auth) ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Headers & Auth')),
                el('table', { class: 'schema-table' },
                  el('thead', {}, el('tr', {}, el('th', {}, msg('Header')), el('th', {}, msg('Value')))),
                  el('tbody', {},
                    api.auth && !hdrs.some(function (h) { return /authorization/i.test(h[0]); })
                      ? el('tr', {}, el('td', {}, el('code', {}, 'Authorization')), el('td', { class: 'mut' }, msg('required (from code)')))
                      : null,
                    hdrs.map(function (h) {
                      return el('tr', {}, el('td', {}, el('code', {}, h[0])), el('td', { class: 'mut mono' }, cut(h[1], 56)));
                    })
                  )
                )
              ) : null,
              mp.length ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Dart method parameters')),
                el('table', { class: 'schema-table' },
                  el('thead', {}, el('tr', {}, el('th', {}, msg('Name')), el('th', {}, msg('Type')))),
                  el('tbody', {}, mp.map(function (p) {
                    return el('tr', {}, el('td', {}, el('code', {}, p[1])), el('td', { class: 'mut mono' }, p[0]));
                  }))
                )
              ) : null,
              renderModelSchema(api.req, api.bk),
              renderJsonBox(msg('Request example'), reqExample),
              (!reqExample && api.b) ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Body expression in code')),
                el('code', { class: 'sm mut' }, api.b)
              ) : null,
              (!pathParams.length && !qp.length && !hdrs.length && !api.auth && !mp.length && !api.req && !api.b)
                ? el('p', { class: 'sm mut', style: 'margin:0' }, msg('No request parameters or body detected.'))
                : null
            ),

            /* RESPONSE PANEL */
            el('section', { class: 'swagger-panel' },
              el('h4', {}, msg('Response'), el('code', {}, cut(api.ret || msg('unknown'), 42))),
              renderModelSchema(api.res, []),
              renderJsonBox(msg('Response example'), resExample),
              asArray(api.st).length ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Status code checks')),
                el('div', {}, asArray(api.st).map(function (s) {
                  return el('span', { class: 'chip ' + (/4\d\d|5\d\d/.test(s) ? 'err' : 'ok') }, s);
                }))
              ) : null,
              asArray(api.thr).length ? el('div', { class: 'swagger-sub' },
                el('div', { class: 'swagger-sub-label' }, msg('Errors / exceptions thrown')),
                el('ul', { class: 'conn-list' }, asArray(api.thr).map(function (t) {
                  return el('li', {}, el('code', { class: 'sm', style: 'color:var(--red)' }, cut(t, 80)));
                }))
              ) : null,
              (!api.res && !asArray(api.st).length && !asArray(api.thr).length && resExample == null)
                ? el('p', { class: 'sm mut', style: 'margin:0' }, msgNodes('Return type is {type}. No explicit status checks found here.', { type: el('code', {}, api.ret || msg('unknown')) }))
                : null
            )
          ),

          /* CONNECTED CODE FOOTER */
          el('section', { class: 'swagger-panel' },
            el('h4', {}, msg('Connected code'), el('div', { style: 'display:flex;gap:8px;align-items:center' }, makeSourceLink(api.f, api.l), makeCopyButton(formatApiPath(api.u), msg('URL'), msg('Copy URL')))),
            el('div', { class: 'conn-grid' },
              el('div', { class: 'conn-block' },
                el('div', { class: 'conn-block-title' }, msg('Screens ({count})', { count: screens.length })),
                screens.length
                  ? el('div', {}, screens.slice(0, 10).map(makeScreenChip))
                  : el('span', { class: 'sm mut' }, msg('No screen directly linked.'))
              ),
              el('div', { class: 'conn-block' },
                el('div', { class: 'conn-block-title' }, msg('User actions ({count})', { count: triggers.length })),
                triggers.length
                  ? el('ul', { class: 'conn-list' }, triggers.slice(0, 6).map(function (t) {
                      return el('li', {},
                        el('b', { dir: 'auto' }, triggerLabel(t)), ' ',
                        t.scr && t.scr !== 'App start' ? makeScreenChip(t.scr) : null, ' ',
                        makeSourceLink(t.f, t.l)
                      );
                    }))
                  : el('span', { class: 'sm mut' }, msg('No traced tap action reaches this line.'))
              ),
              el('div', { class: 'conn-block' },
                el('div', { class: 'conn-block-title' }, msg('State holders ({count})', { count: logic.length })),
                logic.length
                  ? el('ul', { class: 'conn-list' }, logic.slice(0, 6).map(function (l) {
                      return el('li', {}, el('code', {}, l.n), ' ', el('span', { class: 'chip info' }, STATE_KIND_WORDS[l.k] || l.k), ' ', makeSourceLink(l.f, l.l));
                    }))
                  : el('span', { class: 'sm mut' }, msg('None in same file or direct dep.'))
              ),
              el('div', { class: 'conn-block' },
                el('div', { class: 'conn-block-title' }, msg('Files importing source ({count})', { count: importers.length })),
                importers.length
                  ? el('ul', { class: 'conn-list' }, importers.slice(0, 5).map(function (idx) {
                      return el('li', {}, makeFileButton(idx));
                    }))
                  : el('span', { class: 'sm mut' }, msg('No direct importers recorded.'))
              )
            ),
            el('details', { class: 'curl-box' },
              el('summary', {}, msg('Show cURL snippet')),
              renderJsonBox('cURL', null) || el('div', { class: 'json-preview', style: 'margin-top:6px' },
                el('div', { class: 'json-preview-head' }, el('span', {}, msg('Template cURL command (replace host/token)')), makeCopyButton(curl, 'cURL', msg('Copy'))),
                el('pre', {}, curl)
              )
            )
          )
        )
      );
      return details;
    };

    const draw = function () {
      const matched = apiList.filter(function (api) {
        if (verbFilter !== 'all' && api.v !== verbFilter) return false;
        if (authOnly && !api.auth) return false;
        if (areaFilter !== 'all' && areaOf(api.f) !== areaFilter) return false;
        if (!query) return true;
        const scr = (fromScreens[api.v + ' ' + (api.u || 'None')] || []).join(' ');
        const qp = api.qp ? Object.keys(api.qp).join(' ') : '';
        const hdr = api.hdr ? Object.keys(api.hdr).join(' ') : '';
        return (api.v + ' ' + (api.u || '') + ' ' + (api.c || '') + ' ' + (api.m || '') + ' ' + (api.req || '') + ' ' + (api.res || '') + ' ' + (api.ret || '') + ' ' + asArray(api.bk).join(' ') + ' ' + qp + ' ' + hdr + ' ' + scr).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, apiList.length, msg('endpoints'));
      if (!matched.length) {
        replaceAll(host, el('div', { class: 'empty-state' }, msg('No endpoints match your search or filters.')));
        return;
      }

      if (viewMode === 'table') {
        const sorted = matched.slice().sort(function (a, b) {
          const av = sortBy === 'verb' ? a.v : sortBy === 'file' ? a.f : sortBy === 'res' ? (a.res || '') : formatApiPath(a.u);
          const bv = sortBy === 'verb' ? b.v : sortBy === 'file' ? b.f : sortBy === 'res' ? (b.res || '') : formatApiPath(b.u);
          return String(av).localeCompare(String(bv)) * (sortDir === 'asc' ? 1 : -1);
        });
        replaceAll(host, makeDataTable({
          rows: sorted,
          shown: shown,
          pageSize: 80,
          sortBy: sortBy,
          sortDir: sortDir,
          onSort: function (k, d) { sortBy = k; sortDir = d; draw(); },
          onShowMore: function () { shown += 80; draw(); },
          onShowAll: function () { shown = sorted.length; draw(); },
          columns: [
            { label: msg('Verb'), sortKey: 'verb', defaultDir: 'asc', render: function (a) { return el('span', { class: 'verb ' + a.v }, a.v); } },
            { label: msg('Endpoint'), sortKey: 'path', defaultDir: 'asc', render: function (a) { return el('div', { style: 'display:flex;gap:6px;align-items:center;flex-wrap:wrap;min-width:180px' }, el('span', { class: 'swagger-path', style: 'word-break:normal;overflow-wrap:anywhere' }, formatApiPath(a.u).split('?')[0]), a.auth ? el('span', { class: 'badge warn' }, msg('Auth')) : null); } },
            { label: msg('Request'), render: function (a) { return a.req ? el('span', { class: 'chip ok' }, baseType(a.req)) : asArray(a.bk).length ? el('code', { class: 'sm' }, a.bk.join(', ')) : el('span', { class: 'mut' }, '–'); } },
            { label: msg('Response'), sortKey: 'res', defaultDir: 'asc', render: function (a) { return a.res ? el('span', { class: 'chip info' }, a.res) : el('code', { class: 'sm mut' }, cut(a.ret || '–', 30)); } },
            { label: msg('Query'), render: function (a) { return a.qp ? el('code', { class: 'sm', style: 'white-space:nowrap' }, cut(Object.keys(a.qp).join(', '), 24)) : el('span', { class: 'mut' }, '–'); } },
            { label: msg('Code'), sortKey: 'file', defaultDir: 'asc', render: function (a) { return el('div', { style: 'white-space:nowrap' }, makeSourceLink(a.f, a.l)); } },
          ].concat(apiList.some(function (a) { return isOverride(a) || apiNotes(a).length; }) ? [
            { label: msg('Source'), render: function (a) { return el('div', {}, sourceMark(a, apiList.some(isOverride)), inferredNotes(apiNotes(a))); } },
          ] : []),
        }));
      } else {
        const groups = {};
        matched.forEach(function (api) { const k = groupKeyOf(api); (groups[k] = groups[k] || []).push(api); });
        const ordered = Object.entries(groups).sort(function (a, b) {
          return (/^\//.test(b[0]) - /^\//.test(a[0])) || (b[1].length - a[1].length);
        });
        replaceAll(host, ordered.map(function (entry) {
          const items = entry[1];
          const groupVerbs = Array.from(new Set(items.map(function (a) { return a.v; }))).sort();
          return el('details', { class: 'swagger-group', open: true },
            el('summary', {},
              el('code', {}, entry[0] === 'Dynamic URL' ? msg('Dynamic URL') : entry[0]),
              el('span', { class: 'chip' }, items.length),
              el('div', { style: 'display:flex;gap:4px;margin-left:auto' }, groupVerbs.map(function (v) { return el('span', { class: 'verb ' + v }, v); }))
            ),
            el('div', { class: 'swagger-group-body' }, items.map(renderSwaggerCard))
          );
        }));
      }
    };

    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

  /* ---------- storage & JSON models */
  function viewData(main) {
    const groups = {};
    asArray(D.store).forEach(function (item) { (groups[item.k] = groups[item.k] || []).push(item); });
    const storeRows = Object.entries(groups).map(function (entry) {
      const items = entry[1];
      const reads = items.filter(function (x) { return /^(get|read|query)/.test(x.op || ''); });
      const writes = items.filter(function (x) { return !/^(get|read|query)/.test(x.op || ''); });
      const backends = Array.from(new Set(items.map(function (x) { return x.on; }).filter(Boolean)));
      return { key: entry[0], items: items, reads: reads, writes: writes, backends: backends };
    });
    const models = asArray(D.models);
    const backendsAll = Array.from(new Set(storeRows.flatMap(function (r) { return r.backends; }))).sort();

    appendAll(main, makeSectionHead(msg('Storage & Models'), msg('Device storage keys (reads, writes, clears) and JSON data models extracted from code.')));
    let query = '', opFilter = 'all', backendFilter = 'all', shownStore = 50, shownModels = 40;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'data-search',
      placeholder: msg('Search storage keys or models…'),
      onSearch: function (val) { query = val.trim().toLowerCase(); shownStore = 50; shownModels = 40; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented(msg('Access'), [['all', msg('All')], ['rw', msg('Read & Write')], ['r', msg('Read only')], ['w', msg('Write only')]], opFilter, function (v) { opFilter = v; shownStore = 50; syncToolbar(); draw(); }),
        backendsAll.length > 1 ? el('select', { 'aria-label': msg('Storage backend'), onchange: function (ev) { backendFilter = ev.target.value; shownStore = 50; draw(); } },
          el('option', { value: 'all', selected: backendFilter === 'all' }, msg('All backends')),
          backendsAll.map(function (b) { return el('option', { value: b, selected: b === backendFilter }, b); })) : null
      );
    };
    const renderOps = function (ops) {
      const unique = Array.from(new Map(ops.map(function (x) { return [x.c + x.m + x.f + x.l, x]; })).values());
      return unique.length
        ? unique.map(function (x) { return el('div', {}, el('code', {}, (x.m || 'op') + '()'), ' ', makeSourceLink(x.f, x.l)); })
        : el('span', { class: 'mut' }, '–');
    };
    const draw = function () {
      const matchedStore = storeRows.filter(function (r) {
        if (opFilter === 'rw' && !(r.reads.length && r.writes.length)) return false;
        if (opFilter === 'r' && !(r.reads.length && !r.writes.length)) return false;
        if (opFilter === 'w' && !(!r.reads.length && r.writes.length)) return false;
        if (backendFilter !== 'all' && !r.backends.includes(backendFilter)) return false;
        if (!query) return true;
        return (r.key + ' ' + r.backends.join(' ') + ' ' + r.items.map(function (x) { return (x.m || '') + ' ' + (x.f || ''); }).join(' ')).toLowerCase().includes(query);
      });
      const matchedModels = models.filter(function (m) {
        if (!query) return true;
        return (String(m.n || '') + ' ' + String(m.x || '') + ' ' + asArray(m.fl).concat(asArray(m.jn)).map(function (f) { return f.join(' '); }).join(' ')).toLowerCase().includes(query);
      });
      toolbar.setCount(matchedStore.length + matchedModels.length, storeRows.length + models.length, msg('items'));
      replaceAll(host,
        el('h3', { style: 'margin:0 0 10px;font-size:16px' }, msg('Device storage'), ' ', el('span', { class: 'chip' }, matchedStore.length)),
        makeDataTable({
          rows: matchedStore,
          shown: shownStore,
          pageSize: 50,
          emptyText: storeRows.length ? msg('No storage keys match.') : msg('No device storage operations were found.'),
          onShowMore: function () { shownStore += 50; draw(); },
          onShowAll: function () { shownStore = matchedStore.length; draw(); },
          columns: [
            { label: msg('Key'), render: function (r) { return el('div', { style: 'display:flex;gap:6px;align-items:center;flex-wrap:wrap' }, el('code', {}, cut(r.key, 56)), makeCopyButton(r.key, msg('Key'))); } },
            { label: msg('Backend'), render: function (r) { return r.backends.map(function (b) { return el('span', { class: 'chip' }, b); }); } },
            { label: msg('Read by'), render: function (r) { return renderOps(r.reads); } },
            { label: msg('Written / cleared by'), render: function (r) { return renderOps(r.writes); } },
          ],
        }),
        el('h3', { class: 'mt', style: 'margin-bottom:10px;font-size:16px' }, msg('JSON data models'), ' ', el('span', { class: 'chip' }, matchedModels.length)),
        matchedModels.length
          ? [
              el('div', { class: 'grid' }, matchedModels.slice(0, shownModels).map(function (model) {
                return el('article', { class: 'card' },
                  el('div', { class: 'card-head' },
                    el('div', { style: 'min-width:0' }, el('h3', {}, model.n), el('div', { class: 'sm mut' }, makeSourceLink(model.f, model.l), model.x ? ' ' + msg('extends {name}', { name: model.x }) : null)),
                    el('div', { style: 'display:flex;gap:4px;align-items:center' }, el('span', { class: 'chip' }, plural('{n} fields', '{n} fields', asArray(model.fl).length)), makeCopyButton(model.n, msg('Name')))
                  ),
                  el('ul', { class: 'plain' }, asArray(model.fl).slice(0, 14).map(function (field) {
                    return el('li', { class: 'sm' }, el('code', {}, field[0]), jsonNameNote(jsonNames(model), field[0]), ' ', el('span', { class: 'mut' }, field[1]));
                  }))
                );
              })),
              makePagination(Math.min(shownModels, matchedModels.length), matchedModels.length, 40, function () { shownModels += 40; draw(); }, function () { shownModels = matchedModels.length; draw(); }),
            ]
          : el('p', { class: 'mut' }, models.length ? msg('No models match.') : msg('No model classes with a fromJson factory were found.'))
      );
    };
    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

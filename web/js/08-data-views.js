  /* ---------- data & action views: Actions, State, API calls, Storage & Models */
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
      if (node.if && !/state is/.test(node.if)) pushStep({ k: 'note', a: from, t: 'if ' + cut(node.if, 46), f: node.f, l: node.l });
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
              t: (mine.length ? '' : item.w + ': ') + cut(String(item.x || '').replace(/^add\((?:const )?(.*)\)$/, 'sends $1'), 44),
              f: item.f,
              l: item.l,
            });
          });
        } else if (child.api) {
          const api = child.api;
          ensureLane('Server', 'ext');
          pushStep({ k: 'api', a: me, b: 'Server', t: api.v + ' ' + formatApiPath(api.u), f: api.f, l: api.l });
          const codes = asArray(api.st).map(function (st) { return String(st).replace(/.*statusCode\s*/, '').replace('== ', ''); }).join(', ');
          pushStep({ k: 'back', a: 'Server', b: me, t: (codes ? 'checks ' + codes + ' · ' : '') + cut(String(api.ret || '').replace(/^Future<(.*)>$/, '$1') || 'response', 30), f: api.f, l: api.l });
        } else if (child.store) {
          ensureLane('Device storage', 'ext');
          pushStep({ k: 'store', a: me, b: 'Device storage', t: child.store.op + ' ' + cut(child.store.k, 20), f: child.store.f, l: child.store.l });
        } else if (child.throw) {
          pushStep({ k: 'throw', a: me, t: 'can throw ' + cut(String(child.throw).replace(/\(.*/, ''), 30), f: node.f, l: child.l });
        } else if (child.catch) {
          pushStep({ k: 'note', a: me, t: 'on error (' + child.catch + ')', f: node.f, l: child.l });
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
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, width: width, height: height, role: 'img', 'aria-label': 'Sequence of ' + stepList.length + ' steps starting at ' + trigger.w });
    appendAll(svg, svgEl('defs', {}, ['call', 'state', 'api', 'back', 'store'].map(function (kind) {
      return svgEl('marker', { id: 'm-' + kind, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
        svgEl('path', { d: 'M0 0L10 5L0 10z', fill: colors[kind] }));
    })));
    const borderColor = { ui: 'var(--accent)', logic: 'var(--L-logic)', data: 'var(--line-strong)', ext: 'var(--hub)' };
    lanes.forEach(function (lane, idx) {
      const cx = idx * laneWidth + laneWidth / 2;
      const roleLabel = lane.k === 'ui' ? 'screen' : lane.k === 'logic' ? 'logic' : lane.k === 'ext' ? 'outside the app'
        : /UseCase$/.test(lane.id) ? 'use case' : /Repo/.test(lane.id) ? 'repository' : /Source/.test(lane.id) ? 'data source' : 'service';
      appendAll(svg,
        svgEl('line', { x1: cx, x2: cx, y1: 48, y2: height, stroke: 'var(--line)', 'stroke-width': 1.5 }),
        svgEl('rect', { x: cx - laneWidth / 2 + 8, y: 4, width: laneWidth - 16, height: 44, rx: 8, fill: 'var(--soft)', stroke: borderColor[lane.k], 'stroke-width': 1.6 }),
        svgEl('text', { x: cx, y: 22, 'text-anchor': 'middle', 'font-size': 12, 'font-weight': 600 }, cut(lane.id, 24)),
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
        const prefix = step.k === 'call' ? 'calls own ' : step.k === 'react' ? '↳ ' : '';
        node.append(
          svgEl('circle', { cx: a, cy: y - 4, r: 4, fill: col }),
          svgEl('text', { x: a + 10, y: y, 'font-size': 12, style: 'fill:' + col + ';paint-order:stroke;stroke:var(--card);stroke-width:4px' }, prefix + step.t)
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
    if (trigger.scr === 'App start') return 'App launches';
    if (isBack(trigger)) return 'Go back';
    return edgeLabel(trigger) || methodWords(trigger.e || trigger.m);
  }
  function triggerHow(trigger) {
    const parts = String(trigger.on || '').split('.'), event = parts.pop();
    const widget = parts.length ? ' · ' + parts.join('.') : '';
    if (!event) return 'From the page';
    if (isBack(trigger)) return 'Back button';
    if (/listener|builder/i.test(event)) return 'When data changes';
    if (/submit/i.test(event)) return 'Submit' + widget;
    if (/onChanged/.test(event)) return 'Change' + widget;
    if (/refresh/i.test(event)) return 'Pull to refresh';
    if (/tap|press|click/i.test(event)) return 'Tap' + widget;
    return event + widget;
  }

  function viewFlows(main, areaName) {
    const seen = new Set();
    const allTriggers = asArray(D.trig).filter(function (t) {
      if (areaName && areaOf(t.f) !== areaName && areaOf(screenFile(t.scr)) !== areaName) return false;
      const id = [t.scr, t.T, t.e || t.m, triggerLabel(t), byPerson(t)].join('|');
      return seen.has(id) ? false : seen.add(id);
    });
    if (!areaName) {
      const total = D.ntrig != null ? D.ntrig : allTriggers.length;
      appendAll(main, makeSectionHead('Actions', 'What happens after each tap, from UI control to state, server, storage, and back. ' + total.toLocaleString() + ' trigger sites found.'));
    }
    if (!allTriggers.length) {
      appendAll(main, el('div', { class: 'empty-state' }, 'No taps could be followed to logic ' + (areaName ? 'in this feature.' : 'in this project.') + ' This is a gap in the scan, not proof that nothing happens.'));
      return;
    }

    let query = '', kindFilter = 'all', areaFilter = 'all', selectedIdx = 0;
    const listHost = el('div', { class: 'card list' });
    const right = el('div', { class: 'card' });
    const toolbar = makeSectionToolbar({
      id: areaName ? 'feat-flows-search' : 'flows-search',
      placeholder: 'Search actions, screens, controllers, methods…',
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    const hasApi = function (t) { return JSON.stringify(t.tr || '').includes('"api"'); };

    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('Action kind', [
          ['all', 'All'],
          ['user', 'User taps'],
          ['api', 'Calls API'],
          ['auto', 'Automatic'],
        ], kindFilter, function (v) { kindFilter = v; syncToolbar(); draw(); }),
        !areaName ? makeAreaSelect(areaFilter, function (v) { areaFilter = v; draw(); }, 'Filter actions by feature') : null
      );
    };

    const showTrigger = function (triggers, idx) {
      selectedIdx = idx;
      listHost.querySelectorAll('button[data-idx]').forEach(function (btn) {
        btn.setAttribute('aria-pressed', Number(btn.dataset.idx) === idx ? 'true' : 'false');
      });
      const trigger = triggers[idx];
      if (!trigger) { replaceAll(right, el('div', { class: 'empty-state' }, 'Select an action to inspect its sequence.')); return; }
      replaceAll(right,
        el('div', { class: 'card-head' },
          el('div', {},
            el('h3', { style: 'font-size:17px' }, el('bdi', {}, triggerLabel(trigger))),
            el('p', { class: 'sm mut', style: 'margin:4px 0 0' },
              triggerHow(trigger), ' in ', el('code', {}, trigger.w), ' → ', el('code', {}, trigger.T + '.' + (trigger.e || trigger.m)), ' ',
              makeSourceLink(trigger.f, trigger.l)
            )
          ),
          el('div', { style: 'display:flex;gap:6px;flex-wrap:wrap' },
            trigger.scr && trigger.scr !== 'App start' ? makeScreenChip(trigger.scr) : null,
            hasApi(trigger) ? el('span', { class: 'badge ok' }, 'API') : null
          )
        ),
        el('p', { class: 'sm mut' }, 'All branches found in code are shown. Click any step with a link to open its source line.'),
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
      toolbar.setCount(matched.length, allTriggers.length, 'actions');
      if (!matched.length) {
        replaceAll(listHost, el('p', { class: 'mut sm', style: 'padding:12px' }, 'No actions match.'));
        replaceAll(right, el('div', { class: 'empty-state' }, 'Try clearing your search or filters.'));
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
          el('h3', {}, niceName(entry[0])),
          own.sort(function (a, b) { return isBack(a[0]) - isBack(b[0]); }).map(entryButton),
          auto.length ? el('details', { class: 'auto', open: !own.length }, el('summary', {}, 'Automatic (' + auto.length + ')'), auto.map(entryButton)) : null,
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
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, style: 'width:100%;min-width:420px;height:auto', role: 'img', 'aria-label': 'Events lead to states' });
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

  function viewState(main) {
    const usedBy = {};
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.logic).forEach(function (name) { (usedBy[name] = usedBy[name] || []).push(scr.id); });
    });
    const list = asArray(D.logic).slice().sort(function (a, b) { return asArray(b.states).length - asArray(a.states).length; });
    appendAll(main, makeSectionHead('State', 'Where state lives and how events or methods change it. Red highlights failure/error states.'));
    if (!list.length) {
      appendAll(main, el('div', { class: 'empty-state' }, 'No state holders were found in this project.'));
      return;
    }

    const kinds = Object.keys(D.kinds || {});
    let query = '', kindFilter = 'all', areaFilter = 'all', shown = 40;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'state-search',
      placeholder: 'Search state holders, methods, dependencies, screens…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 40; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        kinds.length > 1 ? segmented('State kind', [['all', 'All']].concat(kinds.map(function (k) { return [k, k + ' ' + D.kinds[k]]; })), kindFilter, function (v) { kindFilter = v; shown = 40; syncToolbar(); draw(); }) : null,
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 40; draw(); }, 'Filter state by feature')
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
      toolbar.setCount(matched.length, list.length, 'holders');
      if (!matched.length) {
        replaceAll(host, el('div', { class: 'empty-state' }, 'No state holders match your search or filters.'));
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
                el('span', { class: 'chip info' }, holder.k),
                area ? makeAreaChip(area, 'data') : null
              )
            ),
            renderStateMachine(holder) || el('p', { class: 'sm mut' },
              String(holder.k || '').includes('ValueNotifier')
                ? 'Watched values: ' + holder.x
                : 'Methods: ' + (cut(asArray(holder.m).map(function (m) { return m.n; }).join(', '), 140) || 'none found')),
            asArray(holder.deps).length > 0
              ? el('p', { class: 'sm', style: 'margin:8px 0 4px' }, 'Depends on: ', holder.deps.slice(0, 6).map(function (dep) { return el('span', { class: 'chip' }, dep); }))
              : null,
            users.length > 0
              ? el('p', { class: 'sm', style: 'margin:4px 0 0' }, 'Used by: ', users.slice(0, 8).map(makeScreenChip))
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

  /* ---------- API calls (grouped or flat sortable table) */
  function viewNetwork(main) {
    const apiList = asArray(D.api);
    const fromScreens = {};
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.api).forEach(function (entry) { (fromScreens[entry] = fromScreens[entry] || []).push(scr.id); });
    });
    const localBaseFinding = FINDINGS.find(function (f) { return f.rule === 'local-base-url'; });
    appendAll(main, makeSectionHead(countLabel(apiList.length, 'API call'), localBaseFinding ? localBaseFinding.detail : 'HTTP & WebSocket calls extracted from source code with request/response details and clickable screen links.'));
    if (!apiList.length) {
      appendAll(main, el('div', { class: 'empty-state' }, 'No API calls were found in this project.'));
      return;
    }

    const verbs = Array.from(new Set(apiList.map(function (a) { return a.v; }))).sort();
    let query = '', verbFilter = 'all', authOnly = false, areaFilter = 'all', viewMode = 'grouped', sortBy = 'path', sortDir = 'asc', shown = 80;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'api-search',
      placeholder: 'Search URL, method, class, body keys, return type, screen…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 80; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('HTTP verb', [['all', 'All']].concat(verbs.map(function (v) { return [v, v]; })), verbFilter, function (v) { verbFilter = v; shown = 80; syncToolbar(); draw(); }),
        el('button', { type: 'button', class: 'btn btn-sm' + (authOnly ? ' pill on' : ''), onclick: function () { authOnly = !authOnly; shown = 80; syncToolbar(); draw(); } }, 'Auth only'),
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 80; draw(); }, 'Filter API calls by feature')
      );
      toolbar.setRight(segmented('Layout', [['grouped', 'Grouped'], ['table', 'Flat table']], viewMode, function (m) { viewMode = m; syncToolbar(); draw(); }));
    };

    const groupKeyOf = function (api) {
      if (api.v === 'WS') return 'WebSocket messages';
      if (!api.u) return 'Address built at runtime';
      const segs = formatApiPath(api.u).replace(/^https?:\/\/[^/]+/, '').split(/[/?]/).filter(function (p) { return Boolean(p) && p !== 'api'; });
      return '/' + (segs[0] || '');
    };

    const makeApiRow = function (api) {
      const lookupKey = api.v + ' ' + (api.u || 'None');
      const pathText = formatApiPath(api.u);
      return [
        el('div', { style: 'display:flex;align-items:flex-start;gap:6px;flex-wrap:wrap' },
          el('span', { class: 'verb ' + api.v }, api.v),
          el('code', {}, cut(pathText, 85)),
          makeCopyButton(pathText, 'URL'),
          api.auth ? el('span', { class: 'badge ok' }, 'auth') : null
        ),
        asArray(api.bk).length ? el('code', {}, api.bk.join(', ')) : (api.b ? el('code', {}, cut(api.b, 44)) : el('span', { class: 'mut' }, '–')),
        el('code', {}, cut(String(api.ret || '–').replace(/^Future<(.*)>$/, '$1'), 42)),
        asArray(api.st).length ? el('code', {}, api.st.map(function (s) { return String(s).replace(/.*statusCode\s*/, '').replace('== ', ''); }).join(', ')) : el('span', { class: 'mut' }, 'shared / none'),
        asArray(fromScreens[lookupKey]).slice(0, 4).map(makeScreenChip),
        makeSourceLink(api.f, api.l),
      ];
    };

    const draw = function () {
      const matched = apiList.filter(function (api) {
        if (verbFilter !== 'all' && api.v !== verbFilter) return false;
        if (authOnly && !api.auth) return false;
        if (areaFilter !== 'all' && areaOf(api.f) !== areaFilter) return false;
        if (!query) return true;
        const scr = (fromScreens[api.v + ' ' + (api.u || 'None')] || []).join(' ');
        return (api.v + ' ' + (api.u || '') + ' ' + (api.c || '') + ' ' + (api.m || '') + ' ' + (api.ret || '') + ' ' + asArray(api.bk).join(' ') + ' ' + scr).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, apiList.length, 'calls');
      if (!matched.length) {
        replaceAll(host, el('div', { class: 'empty-state' }, 'No API calls match your search or filters.'));
        return;
      }

      if (viewMode === 'table') {
        const sorted = matched.slice().sort(function (a, b) {
          const av = sortBy === 'verb' ? a.v : sortBy === 'file' ? a.f : formatApiPath(a.u);
          const bv = sortBy === 'verb' ? b.v : sortBy === 'file' ? b.f : formatApiPath(b.u);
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
            { label: 'Call', sortKey: 'path', defaultDir: 'asc', render: function (a) { return makeApiRow(a)[0]; } },
            { label: 'Verb', sortKey: 'verb', defaultDir: 'asc', render: function (a) { return el('span', { class: 'verb ' + a.v }, a.v); } },
            { label: 'Sends', render: function (a) { return makeApiRow(a)[1]; } },
            { label: 'Returns', render: function (a) { return makeApiRow(a)[2]; } },
            { label: 'Screens', render: function (a) { return makeApiRow(a)[4]; } },
            { label: 'Code', sortKey: 'file', defaultDir: 'asc', render: function (a) { return makeSourceLink(a.f, a.l); } },
          ],
        }));
      } else {
        const groups = {};
        matched.forEach(function (api) { const k = groupKeyOf(api); (groups[k] = groups[k] || []).push(api); });
        const ordered = Object.entries(groups).sort(function (a, b) {
          return (/^\//.test(b[0]) - /^\//.test(a[0])) || (b[1].length - a[1].length);
        });
        replaceAll(host, ordered.map(function (entry) {
          return el('section', { class: 'card mb' },
            el('div', { class: 'api-group-head' }, el('code', {}, entry[0]), el('span', { class: 'chip' }, entry[1].length)),
            buildTable(['Call', 'Sends', 'Returns', 'Checks', 'Reached from', 'Code'], entry[1].map(makeApiRow))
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

    appendAll(main, makeSectionHead('Storage & Models', 'Device storage keys (reads, writes, clears) and JSON data models extracted from code.'));
    let query = '', opFilter = 'all', backendFilter = 'all', shownStore = 50, shownModels = 40;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'data-search',
      placeholder: 'Search storage keys or models…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shownStore = 50; shownModels = 40; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('Access', [['all', 'All'], ['rw', 'Read & Write'], ['r', 'Read only'], ['w', 'Write only']], opFilter, function (v) { opFilter = v; shownStore = 50; syncToolbar(); draw(); }),
        backendsAll.length > 1 ? el('select', { 'aria-label': 'Storage backend', onchange: function (ev) { backendFilter = ev.target.value; shownStore = 50; draw(); } },
          el('option', { value: 'all', selected: backendFilter === 'all' }, 'All backends'),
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
        return (String(m.n || '') + ' ' + String(m.x || '') + ' ' + asArray(m.fl).map(function (f) { return f.join(' '); }).join(' ')).toLowerCase().includes(query);
      });
      toolbar.setCount(matchedStore.length + matchedModels.length, storeRows.length + models.length, 'items');
      replaceAll(host,
        el('h3', { style: 'margin:0 0 10px;font-size:16px' }, 'Device storage ', el('span', { class: 'chip' }, matchedStore.length)),
        makeDataTable({
          rows: matchedStore,
          shown: shownStore,
          pageSize: 50,
          emptyText: storeRows.length ? 'No storage keys match.' : 'No device storage operations were found.',
          onShowMore: function () { shownStore += 50; draw(); },
          onShowAll: function () { shownStore = matchedStore.length; draw(); },
          columns: [
            { label: 'Key', render: function (r) { return el('div', { style: 'display:flex;gap:6px;align-items:center;flex-wrap:wrap' }, el('code', {}, cut(r.key, 56)), makeCopyButton(r.key, 'Key')); } },
            { label: 'Backend', render: function (r) { return r.backends.map(function (b) { return el('span', { class: 'chip' }, b); }); } },
            { label: 'Read by', render: function (r) { return renderOps(r.reads); } },
            { label: 'Written / cleared by', render: function (r) { return renderOps(r.writes); } },
          ],
        }),
        el('h3', { class: 'mt', style: 'margin-bottom:10px;font-size:16px' }, 'JSON data models ', el('span', { class: 'chip' }, matchedModels.length)),
        matchedModels.length
          ? [
              el('div', { class: 'grid' }, matchedModels.slice(0, shownModels).map(function (model) {
                return el('article', { class: 'card' },
                  el('div', { class: 'card-head' },
                    el('div', { style: 'min-width:0' }, el('h3', {}, model.n), el('div', { class: 'sm mut' }, makeSourceLink(model.f, model.l), model.x ? ' extends ' + model.x : null)),
                    el('div', { style: 'display:flex;gap:4px;align-items:center' }, el('span', { class: 'chip' }, asArray(model.fl).length + ' fields'), makeCopyButton(model.n, 'Name'))
                  ),
                  el('ul', { class: 'plain' }, asArray(model.fl).slice(0, 14).map(function (field) {
                    return el('li', { class: 'sm' }, el('code', {}, field[0]), ' ', el('span', { class: 'mut' }, field[1]));
                  }))
                );
              })),
              makePagination(Math.min(shownModels, matchedModels.length), matchedModels.length, 40, function () { shownModels += 40; draw(); }, function () { shownModels = matchedModels.length; draw(); }),
            ]
          : el('p', { class: 'mut' }, models.length ? 'No models match.' : 'No model classes with a fromJson factory were found.')
      );
    };
    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

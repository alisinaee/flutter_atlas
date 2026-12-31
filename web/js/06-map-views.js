  /* ---------- map views: App map, Feature Flow, Screens, Code Map, File details */
  /* Words the scanner writes into the data: compared raw, translated when shown. */
  const SYSTEM_WORDS = {
    'Server': msg('Server'),
    'Device storage': msg('Device storage'),
    'Phone features': msg('Phone features'),
    'Maps, web and video': msg('Maps, web and video'),
    'Sign-in service': msg('Sign-in service'),
  };
  const SCREEN_ROUTE_WORDS = { 'inside a page': msg('inside a page'), 'tab': msg('tab') };
  const STATE_KIND_WORDS = {
    'Redux store': msg('Redux store'),
    'Class with ValueNotifier': msg('Class with ValueNotifier'),
  };

  function viewBigPicture(main) {
    if (state.zoom && state.zoom.startsWith('~')) {
      viewFile(main, Number(state.zoom.slice(1)));
      return;
    }
    const areas = getAreas();
    if (state.zoom && areas[state.zoom]) {
      viewFeature(main, state.zoom);
      return;
    }
    const sorted = Object.values(areas).sort(function (a, b) { return b.scr - a.scr || b.lines - a.lines; });
    const features = sorted.filter(function (a) { return a.scr > 0; });
    const shared = sorted.filter(function (a) { return a.scr === 0; }).sort(function (a, b) { return b.lines - a.lines; });
    const limit = function (list, n) { return state.showAll || list.length <= n + 1 ? list : list.slice(0, n); };
    const areaItem = function (area) {
      return {
        key: area.n,
        title: titleCase(area.n),
        sub: area.scr
          ? plural('{n} page', '{n} pages', area.scr) + (area.api ? ' · ' + plural('{n} API', '{n} APIs', area.api) : '')
          : plural('{n} file', '{n} files', area.files.length),
        color: area.scr ? 'L-interface' : 'L-shared',
        warn: area.warn,
        open: function () { zoomTo(area.n, 'flow'); },
      };
    };
    const systems = {};
    asArray(X.sys).forEach(function (entry) { systems[entry[1]] = (systems[entry[1]] || 0) + entry[2]; });
    const systemTab = function (name) { return name === 'Server' ? 'network' : name === 'Device storage' ? 'data' : 'packages'; };
    if (!state.linkKind) state.linkKind = navAreas().length > 2 ? 'opens' : 'uses';
    const uses = state.linkKind !== 'opens';
    const shownFeatures = limit(features, uses ? 28 : 60);
    const shownShared = uses ? limit(shared, 14) : [];
    const outside = uses ? Object.keys(systems).map(function (name) {
      return {
        key: 'sys:' + name,
        title: SYSTEM_WORDS[name] || name,
        sub: name === 'Server' ? plural('{n} call', '{n} calls', systems[name])
          : name === 'Device storage' ? plural('{n} use', '{n} uses', systems[name])
          : plural('{n} file', '{n} files', systems[name]),
        color: 'L-outside',
        role: 'end',
        dashed: true,
        open: function () { navigateTab(systemTab(name)); },
      };
    }) : [];
    const edges = (uses ? asArray(X.ae).concat(asArray(X.sys).map(function (s) { return [s[0], 'sys:' + s[1], s[2]]; })) : navAreas())
      .map(function (p) { return { a: p[0], b: p[1], n: p[2] }; });
    const nameOf = function (key) {
      const name = String(key).replace('sys:', '');
      return (String(key).startsWith('sys:') && SYSTEM_WORDS[name]) || titleCase(name);
    };
    const columns = [
      { title: msg('Features'), color: 'L-interface', items: shownFeatures.map(areaItem) },
      { title: msg('Shared code'), color: 'L-shared', items: shownShared.map(areaItem) },
      { title: msg('Outside the app'), color: 'L-outside', role: 'end', items: outside },
    ];
    const missing = (features.length - shownFeatures.length) + (uses ? shared.length - shownShared.length : 0);

    drawCanvas(main, {
      id: 'app-' + state.linkKind,
      mode: uses ? 'columns' : 'graph',
      label: msg('Map of the whole app'),
      columns: columns,
      edges: edges,
      maxEdges: uses ? 80 : 200,
      menu: function (key) {
        const area = areas[key];
        if (!area) return [];
        const openLabels = {
          flow: msg('Open user flow'),
          actions: msg('Open actions'),
          data: msg('Open data'),
          texts: msg('Open texts'),
          code: msg('Open code'),
        };
        return FEATURE_TABS.map(function (tab) { return [openLabels[tab[0]], function () { zoomTo(key, tab[0]); }]; })
          .concat([null, [msg('Copy feature summary'), function () { copyText(featureSummary(key), msg('Summary')); }]]);
      },
      tools: [
        segmented(msg('What the lines mean'), [['opens', msg('Who opens whom')], ['uses', msg('Who uses whose code')]], state.linkKind, function (kind) {
          state.linkKind = kind;
          state.focus = null;
          render();
        }),
        missing > 0 ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = true; render(); } }, msg('Show {n} smaller parts', { n: missing })) : null,
        state.showAll ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = false; render(); } }, msg('Main parts only')) : null,
      ],
      overview: function (select) {
        return [
          state.fileNotFound ? el('p', { class: 'alert', role: 'status' }, msgNodes('This file is not in the map: {file}', { file: el('code', {}, state.fileNotFound) })) : null,
          el('h2', {}, META.name || D.name || msg('Whole app')),
          el('p', { class: 'mut sm' }, uses
            ? msg('Grouped by features, shared code, and outside systems. An arrow points to the part it uses.')
            : msg('Left to right from entry features to destinations. Select any feature to trace its flow.')),
          statList([
            [msg('Features'), features.length], [msg('Pages'), asArray(D.screens).length], [msg('Actions'), D.ntrig],
            [msg('API calls'), asArray(D.api).length], [msg('Texts'), TEXTS.length], [msg('Code files'), files().length],
          ]),
          panelSection(msg('Largest features'), features.map(function (a) {
            return rowButton(titleCase(a.n), plural('{n} page', '{n} pages', a.scr), function () { if (!select(a.n)) zoomTo(a.n, 'flow'); });
          }), 8),
          panelSection(msg('Look at first'), FINDINGS.slice().sort(function (a, b) {
            return (SEVERITY_ORDER[a.severity] ?? 9) - (SEVERITY_ORDER[b.severity] ?? 9);
          }).map(findingRow), 4),
        ];
      },
      details: function (key, select) {
        const links = function (from, to) {
          return edges.filter(function (e) { return e[from] === key; }).sort(function (a, b) { return b.n - a.n; }).map(function (e) {
            return rowButton(nameOf(e[to]), e.n, function () { if (!select(e[to])) zoomTo(e[to]); });
          });
        };
        const area = areas[key];
        if (!area) {
          const name = String(key).replace('sys:', '');
          return [el('h2', {}, SYSTEM_WORDS[name] || name), openButton(msg('See details'), function () { navigateTab(systemTab(name)); }), panelSection(msg('Used by'), links('b', 'a'), 14)];
        }
        const facts = featureFacts(key);
        return [
          el('h2', {}, nameOf(key)),
          openButton(msg('Open feature'), function () { zoomTo(key, facts.screens.length ? 'flow' : 'code'); }),
          el('section', {}, el('h3', {}, msg('Inside')), el('ul', {}, FEATURE_TABS.map(function (tab) {
            const count = facts.counts[tab[0]];
            return count ? el('li', {}, rowButton(tab[1], count, function () { zoomTo(key, tab[0]); })) : null;
          }))),
          panelSection(uses ? msg('Uses code from') : msg('People go from here to'), links('a', 'b'), 8),
          panelSection(uses ? msg('Its code is used by') : msg('People come here from'), links('b', 'a'), 8),
          panelSection(msg('To check'), findingsForArea(key).map(findingRow), 4),
        ];
      },
    });
  }

  function featureTools(areaName, facts, isJourney) {
    const names = Object.values(getAreas()).filter(function (a) { return a.scr > 0 || a.n === areaName; })
      .map(function (a) { return a.n; }).sort();
    const picker = el('select', { 'aria-label': msg('Feature'), onchange: function () { zoomTo(picker.value, state.featureTab); } },
      names.map(function (n) { return el('option', { value: n, selected: n === areaName }, titleCase(n)); }));
    return [
      el('div', { class: 'crumb' }, isJourney ? el('span', { class: 'mut sm' }, msg('Feature'))
        : [el('button', { type: 'button', class: 'lnk', onclick: function () { zoomTo(null); } }, msg('App')), el('span', { class: 'mut', 'aria-hidden': 'true' }, '›')], picker),
      segmented(msg('Part of the feature'), FEATURE_TABS.map(function (tab) {
        return [tab[0], tab[1] + (facts.counts[tab[0]] ? ' ' + formatNumber(facts.counts[tab[0]]) : '')];
      }), state.featureTab, function (tab) { zoomTo(areaName, tab); }),
    ];
  }

  function viewFeature(main, areaName) {
    const facts = featureFacts(areaName);
    if (state.featureTab === 'flow') { viewFeatureFlow(main, areaName, facts); return; }
    if (state.featureTab === 'code') { viewArea(main, areaName, facts); return; }
    appendAll(main, el('div', { class: 'page-top' }, featureTools(areaName, facts)));
    if (state.featureTab === 'actions') viewFlows(main, areaName);
    else if (state.featureTab === 'texts') textTable(main, facts.texts, msg('No texts were found in this feature.'), areaName);
    else viewFeatureData(main, facts);
  }

  function viewJourney(main) {
    const best = Object.values(getAreas()).filter(function (a) { return a.scr > 0; }).map(function (a) {
      const inside = pageLinks().links.filter(function (e) { return areaOf(screenFile(e.a)) === a.n && areaOf(screenFile(e.b)) === a.n; }).length;
      return [a.n, inside * 2 + a.scr];
    }).sort(function (a, b) { return b[1] - a[1]; })[0];
    if (!best) {
      appendAll(main, makeSectionHead(msg('User flow'), msg('No pages were found in this project.')));
      return;
    }
    state.featureTab = 'flow';
    viewFeatureFlow(main, best[0], featureFacts(best[0]), true);
  }

  function viewFeatureFlow(main, areaName, facts, isJourney) {
    const own = new Set(facts.screens.map(function (s) { return s.id; }));
    const byId = Object.fromEntries(asArray(D.screens).map(function (s) { return [s.id, s]; }));
    const all = pageLinks();
    const edges = [];
    const entries = {};
    const exits = {};
    const outsideNode = function (side, area, page) {
      const list = side === 'in' ? entries : exits;
      const key = side + ':' + area;
      if (!list[key]) {
        list[key] = {
          key: key,
          title: titleCase(area),
          pages: new Set(),
          outside: side,
          role: side === 'in' ? 'start' : 'end',
          dashed: true,
          h: 82,
          open: function () { zoomTo(area, 'flow'); },
        };
      }
      if (page) list[key].pages.add(page);
      return key;
    };

    all.links.forEach(function (e) {
      const from = own.has(e.a), to = own.has(e.b), label = edgeLabel(e);
      if (from && to) edges.push({ a: e.a, b: e.b, n: 1, label: label, link: e });
      else if (to) edges.push({ a: outsideNode('in', areaOf(screenFile(e.a)) || 'other', e.a), b: e.b, n: 1, label: label, link: e });
      else if (from && byId[e.b]) edges.push({ a: e.a, b: outsideNode('out', areaOf(screenFile(e.b)) || 'other', e.b), n: 1, label: label, link: e });
    });

    const routers = {};
    const picked = new Set();
    asArray(D.hubs).slice().sort(function (a, b) { return asArray(a.opens).length - asArray(b.opens).length; }).forEach(function (hub) {
      const opens = asArray(hub.opens).filter(function (o) { return own.has(o.b) && !picked.has(o.b); });
      if (!opens.length) return;
      const caseName = function (o) { return String(o.case || '').replace(/^\w+\./, ''); };
      if (opens.length === 1) {
        const from = asArray(hub.from).filter(function (id) { return byId[id] && !own.has(id); });
        (from.length ? from : [null]).forEach(function (id) {
          const area = (id && areaOf(screenFile(id))) || areaOf(hub.f) || 'other';
          edges.push({ a: outsideNode('in', area, id), b: opens[0].b, n: 1, label: caseName(opens[0]), link: Object.assign({ a: id }, opens[0]) });
        });
        picked.add(opens[0].b);
        return;
      }
      const key = 'hub:' + hub.n;
      const targets = new Set(asArray(hub.opens).map(function (o) { return o.b; }));
      routers[key] = { key: key, title: msg('Next page chosen here'), sub: hub.n, hub: hub, role: 'hub', dashed: true, h: 102 };
      opens.forEach(function (o) { picked.add(o.b); edges.push({ a: key, b: o.b, n: 1, label: caseName(o), link: o }); });
      asArray(hub.from).forEach(function (id) {
        const link = { a: id, b: hub.n, f: hub.f, l: hub.l };
        if (own.has(id)) edges.push({ a: id, b: key, n: 1, back: targets.has(id), link: link });
        else if (byId[id] && !asArray(hub.from).some(function (x) { return own.has(x); })) edges.push({ a: outsideNode('in', areaOf(screenFile(id)) || 'other', id), b: key, n: 1, link: link });
      });
    });

    all.outside.forEach(function (e) {
      if (!own.has(e.b)) return;
      const key = 'in:' + e.f;
      if (!entries[key]) entries[key] = { key: key, title: humanizeFileStem(e.f), pages: new Set(), outside: 'in', role: 'start', dashed: true, h: 82, code: true, open: function () { openFileOnMap(e.f); } };
      edges.push({ a: key, b: e.b, n: 1, link: e });
    });

    const isStep = function (key) { return own.has(key) || Boolean(routers[key]); };
    const inner = edges.filter(function (e) { return isStep(e.a) && isStep(e.b) && !e.back; });
    const touched = new Set();
    edges.forEach(function (e) { touched.add(e.a); touched.add(e.b); });
    const level = {};
    const reached = new Set(inner.map(function (e) { return e.b; }));
    const linked = facts.screens.filter(function (s) { return touched.has(s.id); });
    let queue = linked.map(function (s) { return s.id; }).concat(Object.keys(routers)).filter(function (id) { return !reached.has(id); });
    const walk = function () {
      while (queue.length) {
        const id = queue.shift();
        inner.forEach(function (e) {
          if (e.a === id && level[e.b] == null) { level[e.b] = level[id] + 1; queue.push(e.b); }
        });
      }
    };
    queue.forEach(function (id) { level[id] = 0; });
    walk();
    linked.forEach(function (s) { if (level[s.id] == null) { level[s.id] = 0; queue = [s.id]; walk(); } });

    const sharedWords = String(areaName).replace(/_/g, ' ').toLowerCase().split(' ');
    const shortName = function (id) {
      const words = niceName(id).replace(/ (Main )?Page$/, '').split(' ');
      const same = sharedWords.every(function (word, i) { return (words[i] || '').toLowerCase() === word; });
      return same && words.length > sharedWords.length ? words.slice(sharedWords.length).join(' ') : words.join(' ');
    };
    const pageItem = function (scr, role) {
      return { key: scr.id, title: shortName(scr.id), sub: plural('{n} text', '{n} texts', textsOfScreen(scr).length), color: 'L-interface', scr: scr, role: role };
    };
    const listed = Object.fromEntries(Object.values(routers).reduce(function (list, n) {
      return list.concat(asArray(n.hub.opens).map(function (o, i) { return [o.b, i]; }));
    }, []));
    linked.sort(function (a, b) { return (listed[a.id] ?? 999) - (listed[b.id] ?? 999); });

    const steps = [];
    linked.forEach(function (s) { (steps[level[s.id]] = steps[level[s.id]] || []).push(pageItem(s)); });
    Object.values(routers).forEach(function (n) { const at = level[n.key] || 0; (steps[at] = steps[at] || []).unshift(n); });
    const alone = facts.screens.filter(function (s) { return !touched.has(s.id); });
    const others = function (map) {
      return Object.values(map).map(function (n) {
        return Object.assign(n, { sub: n.pages.size ? plural('{n} page', '{n} pages', n.pages.size) : n.code ? msg('opened by code') : '', color: 'L-outside' });
      });
    };

    let stepCount = 0;
    drawCanvas(main, {
      id: 'flow',
      mode: 'graph',
      label: msg('User flow of {feature}', { feature: titleCase(areaName) }),
      card: { w: 204, h: 288 },
      untangle: !Object.keys(routers).length,
      showLabels: true,
      maxEdges: 200,
      columns: [{ title: msg('Start · Comes from'), role: 'start', items: others(entries) }]
        .concat(steps.filter(Boolean).map(function (items) {
          if (items.every(function (item) { return item.hub; })) return { title: msg('Decision routers'), role: 'hub', items: items };
          return { title: msg('Step {n}', { n: stepCount += 1 }), items: items };
        }),
          [{ title: msg('End · Goes on to'), role: 'end', items: others(exits) }, { title: msg('No link found in code'), role: 'unlinked', items: alone.map(function (s) { return pageItem(s, 'unlinked'); }) }]),
      edges: edges,
      menu: function (key) {
        return byId[key] ? screenMenu(byId[key]) : routers[key] ? fileMenu(routers[key].hub.f, routers[key].hub.l) : entries[key] && entries[key].code ? fileMenu(key.slice(3), 1) : [[msg('Open this feature'), function () { zoomTo(key.replace(/^(in|out):/, ''), 'flow'); }]];
      },
      render: function (item, role) {
        if (item.outside) return el('span', { class: 'gate' }, makeRoleBadge(role, item.outside === 'in' ? msg('Entry') : msg('Exit')), el('b', {}, item.title), el('span', {}, item.sub));
        if (item.hub) return el('span', { class: 'gate' }, makeRoleBadge('hub', msg('Router')), el('b', {}, item.title), el('span', {}, softBreak(item.sub)));
        const inside = asArray(item.scr.steps).length;
        return el('span', { class: 'page-card' },
          el('b', {}, el('span', {}, item.title), makeRoleBadge(role)),
          el('span', { class: 'page-body' }, pagePreview(item.scr, 8)),
          el('span', { class: 'page-foot' }, [
            inside > 1 ? plural('{n} step', '{n} steps', inside) : '',
            asArray(item.scr.api).length ? plural('{n} API', '{n} APIs', item.scr.api.length) : '',
            asArray(item.scr.ov).length ? plural('{n} dialog', '{n} dialogs', item.scr.ov.length) : '',
          ].filter(Boolean).map(function (txt) { return el('span', { class: 'chip' }, txt); })));
      },
      tools: featureTools(areaName, facts, isJourney),
      overview: function (select) {
        return [
          el('h2', {}, titleCase(areaName)),
          el('p', { class: 'mut sm' }, facts.screens.length
            ? msg('Flow runs left to right: Start → Steps / Routers → End. Select any card to trace its path or inspect its actions and texts.')
            : msg('This part has no pages of its own. See its Code or Data.')),
          statList([[msg('Pages'), facts.screens.length], [msg('Internal links'), inner.filter(function (e) { return !routers[e.b]; }).length], [msg('Texts'), facts.texts.length], [msg('API calls'), facts.api.length], [msg('State holders'), facts.state.length], [msg('Actions'), facts.actions.length]]),
          alone.length ? el('p', { class: 'alert' }, plural('{n} page has no known way in. The next page may be decided by the server or dynamic routing.', '{n} pages have no known way in. The next page may be decided by the server or dynamic routing.', alone.length)) : null,
          panelSection(msg('Pages'), facts.screens.map(function (s) { return rowButton(shortName(s.id), null, function () { select(s.id); }); }), 14),
        ];
      },
      details: function (key, select) {
        if (byId[key]) return screenDetails(byId[key], select);
        const node = entries[key] || exits[key] || routers[key];
        if (node && node.hub) {
          return [
            el('h2', {}, msg('Next page chosen here')),
            el('p', { class: 'mut sm' }, node.hub.on
              ? msgNodes('Picks the page by a value ({value}), often from the server.', { value: el('code', {}, cut(node.hub.on, 50)) })
              : msg('Picks the page by a value, often from the server.')),
            el('p', { class: 'path' }, el('code', {}, node.hub.n), ' ', makeSourceLink(node.hub.f, node.hub.l)),
            panelSection(msg('Value → page'), asArray(node.hub.opens).map(function (o) { return sourceRow([el('code', {}, o.case || msg('otherwise')), ' → ', niceName(o.b)], o.f || node.hub.f, o.l); }), 20),
            panelSection(msg('Reached from'), asArray(node.hub.from).map(function (id) { return rowButton(niceName(id), null, function () { if (!select(id)) openScreen(id); }); }), 12),
          ];
        }
        const mine = edges.filter(function (e) { return e.a === key || e.b === key; });
        return [
          el('h2', {}, node.title),
          el('p', { class: 'mut sm' }, node.outside === 'in' ? msg('Entry point into this feature.') : msg('Destination reached from this feature.')),
          openButton(node.code ? msg('Show file details') : msg('Open feature'), node.open),
          panelSection(msg('Where in code'), mine.map(function (e) {
            const link = e.link;
            return sourceRow(niceName(link.a || humanizeFileStem(link.f)) + ' → ' + niceName(link.b), link.f, link.l);
          }), 10),
        ];
      },
    });
  }

  function viewFeatureData(main, facts) {
    let query = '';
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'feat-data-search',
      placeholder: msg('Search feature APIs, state holders, storage keys…'),
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    const draw = function () {
      const api = facts.api.filter(function (a) { return !query || (a.v + ' ' + (a.u || '') + ' ' + (a.m || '') + ' ' + (a.c || '')).toLowerCase().includes(query); });
      const st = facts.state.filter(function (l) { return !query || (l.n + ' ' + (l.k || '') + ' ' + JSON.stringify(l.m || '')).toLowerCase().includes(query); });
      const stor = facts.store.filter(function (s) { return !query || (String(s.k || '') + ' ' + String(s.op || '')).toLowerCase().includes(query); });
      toolbar.setCount(api.length + st.length + stor.length, facts.api.length + facts.state.length + facts.store.length, msg('items'));
      const section = function (title, headers, rows) {
        return el('section', { class: 'mt' },
          el('h3', { style: 'margin-bottom:8px;font-size:15px' }, title, ' ', el('span', { class: 'chip' }, rows.length)),
          rows.length ? buildTable(headers, rows) : el('p', { class: 'mut' }, msg('None match.')));
      };
      replaceAll(host,
        section(msg('API calls'), [msg('Call'), msg('Sends'), msg('Returns'), msg('Method'), msg('Code')], api.map(function (a) {
          return [[el('span', { class: 'verb ' + a.v }, a.v), ' ', el('code', {}, formatApiPath(a.u))],
            el('code', { class: 'wide' }, asArray(a.bk).join(', ') || a.b || '–'),
            el('code', {}, cut(String(a.ret || '–').replace(/^Future<(.*)>$/, '$1'), 50)), el('code', {}, a.m || '–'), makeSourceLink(a.f, a.l)];
        })),
        section(msg('State holders'), [msg('Name'), msg('Kind'), msg('Methods'), msg('Code')], st.map(function (l) {
          return [el('b', {}, l.n), el('span', { class: 'chip info' }, STATE_KIND_WORDS[l.k] || l.k), el('code', {}, cut(asArray(l.m).map(function (m) { return typeof m === 'string' ? m : m.n || ''; }).join(', '), 160)), makeSourceLink(l.f, l.l)];
        })),
        section(msg('Device storage'), [msg('Key'), msg('Operation'), msg('Code')], stor.map(function (s) {
          return [el('code', {}, cut(s.k, 60)), s.op, makeSourceLink(s.f, s.l)];
        }))
      );
    };
    appendAll(main, toolbar.node, host);
    draw();
  }

  /* ---------- screens map (categorized by feature or Start → End flow) */
  function screenColumns(levels, mode) {
    const item = function (scr, role) {
      return {
        key: scr.id,
        title: niceName(scr.id),
        sub: (mode === 'steps' && titleCase(areaOf(scr.f))) || SCREEN_ROUTE_WORDS[realRoute(scr)] || realRoute(scr) || baseName(scr.f),
        color: 'L-interface',
        role: role || (levels.startIds.has(scr.id) ? 'start' : null),
      };
    };
    if (mode === 'steps') {
      const hasTabs = asArray(D.screens).some(function (s) { return s.kind === 'tab'; });
      const cols = levels.cols.map(function (col, i) {
        return { title: i ? plural('{n} step away', '{n} steps away', i) : (hasTabs ? msg('Start · Main tabs') : msg('Start')), role: i === 0 ? 'start' : null, items: col.map(function (s) { return item(s, i === 0 ? 'start' : null); }) };
      });
      if (levels.lost.length) cols.push({ title: msg('No link found from start'), role: 'unlinked', items: levels.lost.map(function (s) { return item(s, 'unlinked'); }) });
      return cols;
    }
    const groups = {};
    asArray(D.screens).forEach(function (scr) {
      const area = scr.area || areaOf(scr.f) || 'other';
      (groups[area] = groups[area] || []).push(item(scr));
    });
    return Object.entries(groups).sort(function (a, b) { return b[1].length - a[1].length; }).map(function (g) {
      return { title: titleCase(g[0]), color: 'L-interface', items: g[1] };
    });
  }

  function viewScreens(main) {
    const screens = asArray(D.screens);
    if (!screens.length) {
      appendAll(main, makeSectionHead(msg('Screens'), msg('No screens were found in this project.')));
      return;
    }
    const levels = computeScreenLevels();
    const reached = levels.cols.slice(1).reduce(function (n, col) { return n + col.length; }, 0);
    if (!state.screenMode) state.screenMode = reached < screens.length / 3 ? 'features' : 'steps';
    const edges = allPageLinks();

    drawCanvas(main, {
      id: 'screens',
      mode: state.screenMode === 'steps' ? 'graph' : 'columns',
      label: msg('Map of the screens'),
      menu: function (id) { return screenMenu(levels.byId[id]); },
      untangle: state.screenMode === 'steps',
      columns: screenColumns(levels, state.screenMode),
      edges: edges.map(function (e) { return { a: e.a, b: e.b, n: 1, label: edgeLabel(e) }; }),
      maxEdges: 180,
      selected: state.selectedScreen,
      onSelect: function (key) { state.selectedScreen = key; },
      tools: segmented(msg('Arrange by'), [['steps', msg('Start → End')], ['features', msg('By feature')]], state.screenMode, function (mode) {
        state.screenMode = mode;
        saveView('screens', { mode: mode === 'steps' ? 'graph' : 'columns' });
        render();
      }),
      overview: function () {
        const busy = {};
        edges.forEach(function (e) { busy[e.b] = (busy[e.b] || 0) + 1; });
        const linked = new Set();
        edges.forEach(function (e) { linked.add(e.a); linked.add(e.b); });
        return [
          el('h2', {}, msg('Screens')),
          el('p', { class: 'mut sm' }, msg('Select any screen to inspect its actions, texts, API calls, and trace paths from Start to End.')),
          statList([[msg('Screens'), screens.length], [msg('Links'), edges.length], [msg('No link found'), screens.length - linked.size]]),
          panelSection(msg('Most opened destinations'), Object.entries(busy).sort(function (a, b) { return b[1] - a[1]; }).map(function (e) {
            return rowButton(niceName(e[0]), e[1], function () { openScreen(e[0]); });
          }), 8),
        ];
      },
      details: function (id, select) { return screenDetails(levels.byId[id], select); },
    });
  }

  function screenDetails(scr, select) {
    const id = scr.id;
    const seen = new Set();
    const edges = allPageLinks().filter(function (e) {
      const pair = e.a + '|' + e.b + '|' + edgeLabel(e);
      return seen.has(pair) ? false : seen.add(pair);
    });
    const edgeRow = function (edge, other, mixed) {
      return [
        el('button', { type: 'button', class: 'row', onclick: function () { if (!select(edge[other])) showPage(edge[other]); } }, el('span', {}, niceName(edge[other]))),
        edgeLabel(edge) ? el('small', { dir: 'auto' }, cut(edgeLabel(edge), 40)) : null,
        edge.hub ? el('small', {}, msgNodes('via router {router}', { router: el('code', {}, edge.hub) })) : null,
        edge.if ? el('small', {}, msgNodes('if {condition}', { condition: el('code', {}, cut(edge.if, 50)) })) : null,
        makeSourceLink(edge.f, edge.l),
        sourceMark(edge, mixed),
      ];
    };
    const edgeSection = function (title, end, other) {
      const list = edges.filter(function (e) { return e[end] === id; });
      const mixed = list.some(isOverride);
      return panelSection(title, list.map(function (e) { return edgeRow(e, other, mixed); }), 7);
    };
    const area = scr.area || areaOf(scr.f);
    return [
      el('h2', {}, softBreak(niceName(scr.id))),
      el('p', { class: 'mut path' }, realRoute(scr) ? [el('code', {}, SCREEN_ROUTE_WORDS[scr.route] || scr.route), ' '] : null, makeSourceLink(scr.f, scr.l)),
      scr.arg ? el('p', { class: 'mut sm' }, msgNodes('Needs {argument} to open.', { argument: el('code', {}, scr.arg) })) : null,
      isOverride(scr) ? overrideNote(scr.src) : null,
      scr.description ? el('p', { dir: 'auto' }, scr.description) : null,
      scr.area ? el('p', { class: 'mut sm' }, msg('Feature set by override: {feature}', { feature: titleCase(scr.area) })) : null,
      inferredNotes(screenNotes(scr)),
      el('figure', { class: 'phone' }, el('div', {}, pagePreview(scr, 12)), el('figcaption', {}, msg('Built from code, not a screenshot'))),
      asArray(scr.steps).length > 1 ? panelSection(msg('Steps inside this page'), asArray(scr.steps).map(function (step, i) {
        const next = asArray(scr.stepEdges).filter(function (e) { return e.from === step.i; });
        return sourceRow((i + 1) + '. ' + niceName(step.n), step.f, step.l, next.map(function (e) {
          const target = asArray(scr.steps).findIndex(function (other) { return other.i === e.to; });
          return msg('{method} → step {n}', { method: methodWords(String(e.m).split('.').pop()), n: target + 1 });
        }).join(', '));
      }), 8) : null,
      panelSection(msg('User actions'), actionsOfScreen(scr).map(function (t) { return sourceRow(triggerLabel(t), t.f, t.l, triggerHow(t)); }), 6),
      edgeSection(msg('Opens'), 'a', 'b'),
      edgeSection(msg('Opened from'), 'b', 'a'),
      panelSection(msg('Texts on this page'), textsOfScreen(scr).map(textRow), 6),
      panelSection(msg('Opened outside a screen'), pageLinks().outside.filter(function (e) { return e.b === id; }).map(function (e) {
        return sourceRow(humanizeFileStem(e.f), e.f, e.l, titleCase(areaOf(e.f)));
      }), 5),
      panelSection(msg('Dialogs & sheets'), asArray(scr.ov).map(function (o) {
        return sourceRow(cut(o.t || String(o.k || '').replace(/^show/, ''), 40), o.f, o.l);
      }), 5),
      panelSection(msg('Messages shown'), messagesOfScreen(scr), 6),
      panelSection(msg('State used'), asArray(scr.logic).map(function (name) { return el('code', {}, name); }), 6),
      panelSection(msg('API calls'), asArray(scr.api).map(function (entry) {
        const at = String(entry).indexOf(' ');
        const verb = at >= 0 ? entry.slice(0, at) : entry;
        const rest = at >= 0 ? entry.slice(at + 1) : '';
        return [el('span', { class: 'verb ' + verb }, verb), ' ', el('code', {}, formatApiPath(rest === 'None' ? '' : rest))];
      }), 6),
      area ? el('button', { type: 'button', class: 'more', onclick: function () { zoomTo(area, 'flow'); } }, msg('Open feature: {feature} →', { feature: titleCase(area) })) : null,
    ];
  }

  function messagesOfScreen(scr) {
    const seen = new Set();
    return asArray(scr.msg).map(function (m) {
      const near = asArray(textsByFile()[fileIndex(m.f)]).filter(function (t) { return t.line >= m.l && t.line <= m.l + 4; });
      const words = realText(m.t) || Array.from(new Set(near.map(function (t) { return mainText(t.item); }))).slice(0, 2).join(' · ') || m.t;
      return [words || msg('Text decided while running'), m];
    }).filter(function (pair) { return seen.has(pair[0]) ? false : seen.add(pair[0]); })
      .map(function (pair) { return sourceRow(el('bdi', {}, cut(pair[0], 90)), pair[1].f, pair[1].l); });
  }

  function actionsOfScreen(scr) {
    const seen = new Set();
    return asArray(D.trig).filter(function (t) {
      return t.scr === scr.id && byPerson(t) && !isBack(t) && !seen.has(triggerLabel(t)) && seen.add(triggerLabel(t));
    });
  }

  function showPage(id) {
    const area = areaOf(screenFile(id));
    if (!area) return;
    state.keepSelected = id;
    zoomTo(area, 'flow');
  }

  /* ---------- feature code map */
  function viewArea(main, areaName, facts) {
    const area = getAreas()[areaName];
    const all = area.files.slice().sort(function (a, b) { return (files()[b].n || 0) - (files()[a].n || 0); });
    const shown = state.showAll || all.length <= 70 ? all : all.slice(0, 60);
    const keyOf = function (idx) { return 'f' + idx; };
    const edges = asArray(X.imp)
      .filter(function (p) { return files()[p[0]] && files()[p[1]] && files()[p[0]].a === areaName && files()[p[1]].a === areaName; })
      .map(function (p) { return { a: keyOf(p[0]), b: keyOf(p[1]), n: 1 }; });
    const inArea = function (item) { return areaOf(item.f) === areaName; };

    drawCanvas(main, {
      id: 'code',
      mode: 'columns',
      menu: function (key) { return fileMenu(files()[Number(key.slice(1))].f, 1); },
      label: msg('Files in {feature}', { feature: titleCase(areaName) }),
      untangle: true,
      columns: LAYERS.map(function (layer) {
        return {
          title: LAYER_NAMES[layer],
          color: 'L-' + layer,
          items: shown.filter(function (idx) { return files()[idx].y === layer; }).map(function (idx) {
            const file = files()[idx];
            return {
              key: keyOf(idx),
              title: baseName(file.f).replace(/\.dart$/, ''),
              sub: [file.s ? msg('Screen') : '', file.p ? plural('{n} API', '{n} APIs', file.p) : '', msg('{n} ln', { n: file.n || 0 })].filter(Boolean).join(' · '),
              color: 'L-' + layer,
              warn: findingsForFile(file.f).length,
              open: function () { openFileOnMap(file.f); },
            };
          }),
        };
      }),
      edges: edges,
      tools: [
        featureTools(areaName, facts),
        shown.length < all.length
          ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = true; render(); } }, msg('Show {n} smaller files', { n: all.length - shown.length }))
          : null,
      ],
      overview: function () {
        const near = function (list, side, other) {
          return list.filter(function (p) { return p[side] === areaName; }).map(function (p) {
            return rowButton(titleCase(p[other]), p[2], function () { zoomTo(p[other]); });
          });
        };
        return [
          el('h2', {}, titleCase(areaName)),
          statList([[msg('Files'), area.files.length], [msg('Lines'), area.lines], [msg('Screens'), area.scr], [msg('State holders'), area.st], [msg('API calls'), area.api]]),
          panelSection(msg('To check'), findingsForArea(areaName).map(findingRow), 4),
          panelSection(msg('Screens'), asArray(D.screens).filter(inArea).map(function (s) { return rowButton(niceName(s.id), null, function () { openScreen(s.id); }); }), 6),
          panelSection(msg('API calls'), asArray(D.api).filter(inArea).map(function (a) { return sourceRow([el('span', { class: 'verb ' + a.v }, a.v), ' ', cut(formatApiPath(a.u), 40)], a.f, a.l); }), 5),
          panelSection(msg('Uses code from'), near(asArray(X.ae), 0, 1), 6),
          panelSection(msg('Used by'), near(asArray(X.ae), 1, 0), 6),
        ];
      },
      details: function (key, select) {
        const idx = Number(key.slice(1));
        const file = files()[idx];
        const link = function (from, to) {
          return asArray(X.imp).filter(function (p) { return p[from] === idx && files()[p[to]]; }).map(function (p) {
            const other = files()[p[to]];
            return rowButton(baseName(other.f), other.a === areaName ? null : titleCase(other.a), function () {
              if (!select(keyOf(p[to]))) openFileOnMap(other.f);
            });
          });
        };
        return [
          el('h2', {}, softBreak(baseName(file.f))),
          el('p', { class: 'mut path' }, makeSourceLink(file.f, null, file.f)),
          openButton(msg('Open file details'), function () { openFileOnMap(file.f); }),
          statList([[msg('Lines'), file.n], [msg('Decisions'), file.x], [msg('Changes/yr'), file.ch]]),
          panelSection(msg('To check'), findingsForFile(file.f).map(findingRow), 4),
          panelSection(msg('Classes'), asArray(file.cl).map(function (name) { return el('code', {}, name); }), 6),
          panelSection(msg('Uses'), link(0, 1), 7),
          panelSection(msg('Used by'), link(1, 0), 7),
        ];
      },
    });
  }

  /* ---------- single file detail page */
  function viewFile(main, index) {
    const file = files()[index];
    if (!file) { zoomTo(null); return; }
    const incoming = asArray(X.imp).filter(function (p) { return p[1] === index; }).map(function (p) { return p[0]; });
    const outgoing = asArray(X.imp).filter(function (p) { return p[0] === index; }).map(function (p) { return p[1]; });
    const makeColumn = function (heading, indices) {
      return el('div', { class: 'card' },
        el('h3', { style: 'margin-bottom:8px' }, heading, ' ', el('span', { class: 'chip' }, indices.length)),
        indices.length
          ? el('ul', { class: 'plain' },
              indices.slice(0, 30).map(function (k) { return el('li', {}, makeFileButton(k), el('span', { class: 'mut sm' }, ' ' + titleCase(files()[k].a))); }),
              indices.length > 30 ? el('li', { class: 'mut sm' }, msg('{n} more', { n: indices.length - 30 })) : null)
          : el('p', { class: 'mut sm', style: 'margin:0' }, msg('None.'))
      );
    };
    const facts = [].concat(
      asArray(D.screens).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('Screen'), x.id, x.l, x]; }),
      asArray(D.logic).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('State holder'), x.n, x.l]; }),
      asArray(D.api).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('API call'), x.v + ' ' + formatApiPath(x.u), x.l, x]; }),
      asArray(D.store).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('Storage'), x.op + ' ' + x.k, x.l]; }),
      asArray(D.edges).filter(function (x, j, arr) {
        return x.f === file.f && arr.findIndex(function (y) { return y.f === x.f && y.l === x.l && y.b === x.b; }) === j;
      }).map(function (x) { return [msg('Opens'), x.b, x.l, x]; }),
      asArray(D.ovl).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('Shows {kind}', { kind: String(x.k) }), x.txt || x.n, x.l]; }),
      asArray(D.hard).filter(function (x) { return x.f === file.f; }).map(function (x) { return [msg('Fixed text'), x.s, x.l]; })
    ).sort(function (a, b) { return (a[2] || 0) - (b[2] || 0); });
    const mixed = facts.some(function (fact) { return isOverride(fact[3]); });
    const classes = asArray(X.cls).filter(function (c) { return c.q === index; });
    const fileFindings = findingsForFile(file.f);

    appendAll(main,
      makeBreadcrumbs([[msg('App map'), null], [titleCase(file.a), file.a], [baseName(file.f)]]),
      makeSectionHead(baseName(file.f), makeSourceLink(file.f, null, file.f), [
        makeCopyButton(file.f, msg('Path'), msg('Copy path')),
        makeAreaChip(file.a, 'code'),
      ]),
      el('div', { class: 'mb' },
        el('span', { class: 'chip info' }, LAYER_NAMES[file.y] || file.y),
        el('span', { class: 'chip' }, msg('{n} lines', { n: file.n || 0 })),
        el('span', { class: 'chip' }, msg('{n} decisions', { n: file.x || 0 })),
        el('span', { class: 'chip' }, plural('{n} change in a year', '{n} changes in a year', file.ch || 0)),
        D.ntest > 0 ? el('span', { class: 'chip ' + (file.t ? 'ok' : 'err') }, file.t ? msg('Imported by a test') : msg('No direct test import')) : null
      ),
      fileFindings.length
        ? el('div', { class: 'card notice mb' },
            el('h3', { style: 'margin-bottom:8px' }, plural('{n} finding referencing this file', '{n} findings referencing this file', fileFindings.length)),
            el('ul', { class: 'plain' }, fileFindings.map(function (f) {
              return el('li', {}, el('span', { class: 'badge ' + f.severity }, SEVERITY_LABELS[f.severity] || f.severity), ' ', factText(f.title), ' ', el('code', { class: 'sm mut' }, f.rule));
            })))
        : null,
      inferredNotes(NOTES.filter(function (note) { return note.file === file.f; })),
      el('div', { class: 'tri' },
        makeColumn(msg('Used by'), incoming),
        el('div', { class: 'card' },
          el('h3', { style: 'margin-bottom:8px' }, msg('Found in this file')),
          facts.length
            ? el('ul', { class: 'plain' }, facts.map(function (fact) {
                return el('li', {}, el('span', { class: 'chip' }, fact[0]), ' ', el('code', {}, cut(fact[1], 64)), ' ', makeSourceLink(file.f, fact[2], msg('line {line}', { line: String(fact[2]) })), fact[3] ? sourceMark(fact[3], mixed) : null);
              }))
            : el('p', { class: 'mut' }, msg('No screens, state, API calls or storage here.')),
          classes.map(function (cls) {
            return el('div', { class: 'cls' },
              el('b', {}, cls.n),
              cls.x ? el('span', { class: 'mut sm' }, 'extends ' + cls.x) : null,
              asArray(cls.fl).map(function (field) { return el('div', { class: 'sm' }, el('code', {}, field[0]), el('span', { class: 'mut' }, ' ' + field[1])); }),
              asArray(cls.m).map(function (method) { return el('div', { class: 'sm' }, el('code', {}, method + '()')); })
            );
          })
        ),
        makeColumn(msg('Uses'), outgoing)
      )
    );
  }

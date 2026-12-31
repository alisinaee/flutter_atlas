  /* ---------- code, packages, platforms, health, coverage, diagrams */
  function squarify(items, x, y, w, h) {
    const out = [];
    const total = items.reduce(function (sum, it) { return sum + it.v; }, 0);
    if (!total || w <= 0 || h <= 0) return out;
    const scale = (w * h) / total;
    let row = [];
    const rest = items.map(function (it) { return Object.assign({}, it, { z: it.v * scale }); });
    const worst = function (list, side) {
      const t = list.reduce(function (sum, it) { return sum + it.z; }, 0);
      return Math.max.apply(null, list.map(function (it) { return Math.max((side * side * it.z) / (t * t), (t * t) / (side * side * it.z)); }));
    };
    const commitRow = function () {
      const t = row.reduce(function (sum, it) { return sum + it.z; }, 0);
      if (w >= h) {
        const colW = t / h;
        let yy = y;
        row.forEach(function (it) { const rh = it.z / colW; out.push(Object.assign({}, it, { x: x, y: yy, w: colW, h: rh })); yy += rh; });
        x += colW; w -= colW;
      } else {
        const rowH = t / w;
        let xx = x;
        row.forEach(function (it) { const cw = it.z / rowH; out.push(Object.assign({}, it, { x: xx, y: y, w: cw, h: rowH })); xx += cw; });
        y += rowH; h -= rowH;
      }
      row = [];
    };
    while (rest.length) {
      const side = Math.min(w, h);
      if (!row.length || worst(row.concat([rest[0]]), side) <= worst(row, side)) row.push(rest.shift());
      else commitRow();
    }
    if (row.length) commitRow();
    return out;
  }

  function viewCodeFiles(main) {
    const allFiles = files();
    appendAll(main, makeSectionHead('Files', 'Every scanned Dart file in lib/ (generated files excluded). Click any block in the treemap or row below to inspect its dependencies.'));
    if (!allFiles.length) { appendAll(main, el('div', { class: 'empty-state' }, 'No code files were recorded.')); return; }

    const width = 1180, height = 460;
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, style: 'width:100%;min-width:680px;height:auto', role: 'img', 'aria-label': 'Files sized by lines of code' });
    const maxCh = Math.max.apply(null, allFiles.map(function (f) { return f.ch || 0; }).concat([1]));
    const maxCx = Math.max.apply(null, allFiles.map(function (f) { return f.x || 0; }).concat([1]));
    const fillFor = function (file) {
      if (state.sizeBy === 'layer') return ['var(--L-' + file.y + ')', 0.85];
      if (state.sizeBy === 'changes') return ['var(--accent)', 0.1 + 0.9 * Math.sqrt((file.ch || 0) / maxCh)];
      if (state.sizeBy === 'complexity') return ['var(--hub)', 0.1 + 0.9 * Math.sqrt((file.x || 0) / maxCx)];
      return [file.t ? 'var(--start)' : 'var(--red)', file.t ? 0.65 : 0.55];
    };
    const areaItems = Object.values(getAreas()).map(function (a) { return { v: a.lines, a: a }; }).filter(function (it) { return it.v > 0; }).sort(function (a, b) { return b.v - a.v; });
    squarify(areaItems, 0, 0, width, height).forEach(function (rect) {
      const showLabel = rect.h > 34 && rect.w > 60;
      const innerItems = rect.a.files.map(function (idx) { return { v: allFiles[idx].n || 0, i: idx }; }).filter(function (it) { return it.v > 0; }).sort(function (a, b) { return b.v - a.v; });
      squarify(innerItems, rect.x + 1.5, rect.y + (showLabel ? 18 : 1.5), rect.w - 3, rect.h - (showLabel ? 19.5 : 3)).forEach(function (cell) {
        const file = allFiles[cell.i], colorPair = fillFor(file);
        const node = svgEl('rect', { x: cell.x, y: cell.y, width: Math.max(0, cell.w - 1), height: Math.max(0, cell.h - 1), fill: colorPair[0], 'fill-opacity': colorPair[1], rx: 1.5 });
        node.style.cursor = 'pointer';
        node.append(svgEl('title', {}, file.f + ': ' + (file.n || 0) + ' lines, ' + (file.x || 0) + ' decisions, ' + (file.ch || 0) + ' changes/yr'));
        node.onclick = function () { openFileOnMap(file.f); };
        appendAll(svg, node);
      });
      if (showLabel) appendAll(svg, svgEl('text', { x: rect.x + 4, y: rect.y + 13, 'font-size': 12, 'font-weight': 600 }, cut(titleCase(rect.a.n), Math.floor(rect.w / 7.5))));
    });

    const modes = [['layer', 'Role'], ['complexity', 'Complexity'], ['changes', 'Changes']];
    if (D.ntest) modes.push(['tests', 'Tests']);
    appendAll(main,
      el('div', { class: 'card mb' },
        el('div', { class: 'card-head' }, el('h3', {}, 'Codebase treemap'), segmented('Colour by', modes, state.sizeBy, function (m) { state.sizeBy = m; main.replaceChildren(); viewCodeFiles(main); })),
        state.sizeBy === 'layer' ? layerLegend() : el('p', { class: 'sm mut', style: 'margin-bottom:8px' }, state.sizeBy === 'complexity' ? 'Darker = more decision points.' : state.sizeBy === 'changes' ? 'Darker = more git changes in the last year.' : 'Green = imported by a test; red = not directly imported by a test.'),
        el('div', { class: 'scroll' }, svg)
      )
    );

    let query = '', layerFilter = 'all', areaFilter = 'all', sortBy = 'n', sortDir = 'desc', shown = 60;
    const tableHost = el('div');
    const toolbar = makeSectionToolbar({
      id: 'files-search',
      placeholder: 'Search files by path or name…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 60; drawTable(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('Layer', [['all', 'All']].concat(LAYERS.map(function (l) { return [l, titleCase(l)]; })), layerFilter, function (v) { layerFilter = v; shown = 60; syncToolbar(); drawTable(); }),
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 60; drawTable(); }, 'Filter files by feature')
      );
    };
    const drawTable = function () {
      const matched = allFiles.map(function (f, i) { return { f: f, i: i }; }).filter(function (pair) {
        if (layerFilter !== 'all' && pair.f.y !== layerFilter) return false;
        if (areaFilter !== 'all' && pair.f.a !== areaFilter) return false;
        if (!query) return true;
        return String(pair.f.f || '').toLowerCase().includes(query);
      }).sort(function (a, b) {
        if (sortBy === 'name') return String(a.f.f).localeCompare(String(b.f.f)) * (sortDir === 'asc' ? 1 : -1);
        return ((a.f[sortBy] || 0) - (b.f[sortBy] || 0)) * (sortDir === 'asc' ? 1 : -1);
      });
      toolbar.setCount(matched.length, allFiles.length, 'files');
      replaceAll(tableHost, makeDataTable({
        rows: matched,
        shown: shown,
        pageSize: 60,
        sortBy: sortBy,
        sortDir: sortDir,
        onSort: function (k, d) { sortBy = k; sortDir = d; drawTable(); },
        onShowMore: function () { shown += 60; drawTable(); },
        onShowAll: function () { shown = matched.length; drawTable(); },
        columns: [
          { label: 'File', sortKey: 'name', defaultDir: 'asc', render: function (p) { return el('div', {}, makeFileButton(p.i), el('div', { class: 'sm mut mono' }, p.f.f)); } },
          { label: 'Feature', render: function (p) { return makeAreaChip(p.f.a, 'code'); } },
          { label: 'Layer', render: function (p) { return el('span', { class: 'chip' }, el('i', { class: 'dot L-' + p.f.y }), LAYER_NAMES[p.f.y] || p.f.y); } },
          { label: 'Lines', sortKey: 'n', render: function (p) { return (p.f.n || 0).toLocaleString(); } },
          { label: 'Decisions', sortKey: 'x', render: function (p) { return p.f.x || 0; } },
          { label: 'Changes/yr', sortKey: 'ch', render: function (p) { return p.f.ch || 0; } },
          { label: 'In', sortKey: 'in', render: function (p) { return p.f.in || 0; } },
          { label: 'Out', sortKey: 'out', render: function (p) { return p.f.out || 0; } },
        ],
      }));
    };
    appendAll(main, el('h3', { style: 'margin:0 0 10px;font-size:16px' }, 'File list'), toolbar.node, tableHost);
    syncToolbar();
    drawTable();
  }

  /* ---------- packages */
  /* The packages of this workspace that are imported here; nothing outside a workspace. */
  function workspaceImports() {
    const ws = X.ws;
    if (!ws || !asArray(ws.imp).length) return null;
    const files = asArray(X.files);
    const cards = asArray(ws.members).map(function (member) {
      const uses = asArray(ws.imp).filter(function (use) { return use[2] === member.n; });
      if (!uses.length) return null;
      const count = new Set(uses.map(function (use) { return use[0]; })).size;
      return el('article', { class: 'card' },
        el('div', { class: 'card-head' }, el('h3', {}, member.n), el('span', { class: 'chip' }, countLabel(count, 'file'))),
        el('div', { class: 'sm mut' }, member.p),
        el('details', {}, el('summary', {}, countLabel(uses.length, 'import')),
          uses.map(function (use) {
            const file = (files[use[0]] || {}).f || '';
            return el('div', { class: 'sm' }, makeSourceLink(file, use[1]), use[3] ? ' → ' + use[3] : ' → file not found');
          })));
    }).filter(Boolean);
    return el('section', { style: 'margin-bottom:20px' },
      el('h3', { style: 'margin:0 0 10px;font-size:16px' }, 'Workspace packages this app imports'),
      el('div', { class: 'grid' }, cards));
  }

  function viewPackages(main) {
    const packages = asArray(D.pk);
    appendAll(main, makeSectionHead(countLabel(packages.length, 'package'), 'Grouped by job. Bar length shows how many files import the package directly.'));
    appendAll(main, workspaceImports());
    if (!packages.length) { appendAll(main, el('div', { class: 'empty-state' }, 'No packages were listed.')); return; }

    const cats = Array.from(new Set(packages.map(function (p) { return p.cat || 'Other'; }))).sort();
    const maxImp = Math.max.apply(null, packages.map(function (p) { return p.imp || 0; }).concat([1]));
    let query = '', kindFilter = 'all', catFilter = 'all', sortBy = 'imp';
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'pkg-search',
      placeholder: 'Search packages by name or category…',
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('Kind', [['all', 'All'], ['prod', 'App'], ['dev', 'Dev'], ['zero', '0 imports']], kindFilter, function (v) { kindFilter = v; syncToolbar(); draw(); }),
        el('select', { 'aria-label': 'Category', onchange: function (ev) { catFilter = ev.target.value; draw(); } },
          el('option', { value: 'all', selected: catFilter === 'all' }, 'All categories'),
          cats.map(function (c) { return el('option', { value: c, selected: c === catFilter }, c); }))
      );
      toolbar.setRight(segmented('Sort', [['imp', 'Most used'], ['name', 'Name']], sortBy, function (v) { sortBy = v; syncToolbar(); draw(); }));
    };
    const draw = function () {
      const matched = packages.filter(function (p) {
        if (kindFilter === 'prod' && p.dev) return false;
        if (kindFilter === 'dev' && !p.dev) return false;
        if (kindFilter === 'zero' && (p.dev || (p.imp || 0) > 0)) return false;
        if (catFilter !== 'all' && (p.cat || 'Other') !== catFilter) return false;
        if (!query) return true;
        return (String(p.n || '') + ' ' + String(p.cat || '')).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, packages.length, 'packages');
      if (!matched.length) { replaceAll(host, el('div', { class: 'empty-state' }, 'No packages match.')); return; }
      const groups = {};
      matched.forEach(function (pkg) { const c = pkg.cat || 'Other'; (groups[c] = groups[c] || []).push(pkg); });
      replaceAll(host, el('div', { class: 'grid' }, Object.entries(groups).sort(function (a, b) { return a[0].localeCompare(b[0]); }).map(function (entry) {
        const items = entry[1].slice().sort(function (a, b) { return sortBy === 'name' ? String(a.n).localeCompare(String(b.n)) : (b.imp || 0) - (a.imp || 0); });
        return el('article', { class: 'card' },
          el('div', { class: 'card-head' }, el('h3', {}, entry[0]), el('span', { class: 'chip' }, items.length)),
          items.map(function (pkg) {
            return el('div', { style: 'margin-top:10px' },
              el('div', { style: 'display:flex;justify-content:space-between;gap:8px;align-items:baseline' },
                el('a', { href: 'https://pub.dev/packages/' + encodeURIComponent(pkg.n), target: '_blank', rel: 'noopener noreferrer', style: 'font-weight:500' }, pkg.n),
                el('span', { class: 'sm mut' }, (pkg.v || '') + (pkg.dev ? ' · dev' : ' · ' + (pkg.imp || 0) + ' files'))
              ),
              !pkg.dev ? el('div', { class: 'bar' }, el('i', { style: 'width:' + (((pkg.imp || 0) / maxImp) * 100) + '%' })) : null
            );
          })
        );
      })));
    };
    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

  /* ---------- platforms */
  function viewPlatforms(main) {
    const plat = D.plat || {}, has = D.has || {};
    const listOf = function (arr) {
      const items = asArray(arr);
      return items.length ? items.map(function (val) { return el('div', {}, el('code', {}, val)); }) : el('span', { class: 'no' }, 'none');
    };
    const forPlatforms = function (fn) {
      return PLATFORM_NAMES.map(function (entry) {
        const key = entry[0];
        if (!has[key]) return el('span', { class: 'no' }, '–');
        if (!plat[key]) return el('span', { class: 'mut' }, 'default');
        return fn(plat[key], key);
      });
    };
    appendAll(main, makeSectionHead('Platforms', 'Native configuration, permissions, deep links, and platform-specific Dart branches.'));
    appendAll(main, buildTable([''].concat(PLATFORM_NAMES.map(function (e) { return e[1]; })), [
      ['In project'].concat(PLATFORM_NAMES.map(function (e) { return has[e[0]] ? el('span', { class: 'yes' }, 'yes') : el('span', { class: 'no' }, 'no'); })),
      ['App name'].concat(forPlatforms(function (p) { return p.name || '–'; })),
      ['App ID'].concat(forPlatforms(function (p) { return p.id ? el('code', {}, p.id) : '–'; })),
      ['Min version'].concat(forPlatforms(function (p) { return p.min ? (/flutter/.test(p.min) ? 'Flutter default' : p.min) : '–'; })),
      ['Permissions'].concat(forPlatforms(function (p, key) {
        if (key === 'ios') {
          const perms = asArray(p.perm);
          return perms.length ? perms.map(function (it) {
            return el('details', {}, el('summary', {}, String(it.k || '').replace(/^NS|UsageDescription$/g, '').replace(/([a-z])([A-Z])/g, '$1 $2')), el('span', { class: 'sm' }, it.v));
          }) : el('span', { class: 'no' }, 'none');
        }
        if (key === 'android') {
          const perms = asArray(p.perm);
          const dbg = asArray(p.dbg).filter(function (x) { return !perms.includes(x); });
          return [listOf(perms), dbg.map(function (x) { return el('div', { class: 'sm mut' }, 'debug: ', el('code', {}, x)); })];
        }
        return '–';
      })),
      ['Deep links'].concat(forPlatforms(function (p) { return listOf(p.links); })),
      ['Background'].concat(forPlatforms(function (p, key) { return key === 'ios' ? listOf(p.bg) : '–'; })),
      ['Capabilities'].concat(forPlatforms(function (p, key) { return key === 'android' ? '–' : listOf(p.ent); })),
    ]));

    const checks = asArray(D.pb);
    const npb = D.npb || checks.length;
    appendAll(main, el('h3', { class: 'mt', style: 'margin-bottom:10px;font-size:16px' }, npb ? countLabel(npb, 'platform check') + ' in Dart code' : 'Dart code is identical across platforms'));
    if (!npb) { appendAll(main, el('p', { class: 'mut' }, 'No Platform, TargetPlatform, or kIsWeb checks were found in lib/.')); return; }

    let query = '', kindFilter = 'all', shown = 50;
    const kinds = Object.keys(D.pbc || {}).sort();
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'plat-search',
      placeholder: 'Search platform checks, files, or lines…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 50; draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(kinds.length > 1 ? el('select', { 'aria-label': 'Check kind', onchange: function (ev) { kindFilter = ev.target.value; shown = 50; draw(); } },
        el('option', { value: 'all', selected: kindFilter === 'all' }, 'All checks'),
        kinds.map(function (k) { return el('option', { value: k, selected: k === kindFilter }, k + ' (' + D.pbc[k] + ')'); })) : null);
    };
    const draw = function () {
      const matched = checks.filter(function (c) {
        if (kindFilter !== 'all' && c.r !== kindFilter) return false;
        if (!query) return true;
        return (String(c.r || '') + ' ' + String(c.c || '') + ' ' + String(c.f || '') + ' ' + String(c.s || '')).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, checks.length, 'shown');
      replaceAll(host, makeDataTable({
        rows: matched,
        shown: shown,
        pageSize: 50,
        emptyText: 'No platform checks match.',
        onShowMore: function () { shown += 50; draw(); },
        onShowAll: function () { shown = matched.length; draw(); },
        columns: [
          { label: 'Check', render: function (it) { return el('code', {}, it.r); } },
          { label: 'Where', render: function (it) { return [el('div', {}, it.c), makeSourceLink(it.f, it.l)]; } },
          { label: 'Line', render: function (it) { return el('code', {}, it.s); } },
        ],
      }));
    };
    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

  /* ---------- health findings */
  function viewHealth(main) {
    const bySeverity = function (a, b) { return (SEVERITY_ORDER[a.severity] ?? 9) - (SEVERITY_ORDER[b.severity] ?? 9); };
    const count = function (sev) { return FINDINGS.filter(function (f) { return f.severity === sev; }).length; };
    appendAll(main, makeSectionHead('Health', 'Findings from static rules, each backed by exact file:line evidence. Treat them as leads to verify, not verdicts.'));
    if (!FINDINGS.length) {
      appendAll(main, el('div', { class: 'empty-state' }, 'No problems found by the current rules.'), suppressedGroup());
      return;
    }

    let query = '', areaFilter = 'all', expandAll = null;
    const host = el('div', { class: 'findings' });
    const toolbar = makeSectionToolbar({
      id: 'health-search',
      placeholder: 'Search findings by rule, title, detail, or file…',
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    const syncToolbar = function () {
      toolbar.setFilters(
        segmented('Severity', [
          ['all', 'All ' + FINDINGS.length],
          ['bug', 'Bugs ' + count('bug')],
          ['risk', 'Risks ' + count('risk')],
          ['note', 'Notes ' + count('note')],
        ], state.healthSeverity, function (v) { state.healthSeverity = v; syncToolbar(); draw(); }),
        makeAreaSelect(areaFilter, function (v) { areaFilter = v; draw(); }, 'Filter findings by feature')
      );
      toolbar.setRight(
        el('button', { type: 'button', class: 'btn btn-sm', onclick: function () { expandAll = true; draw(); } }, 'Expand all'),
        el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { expandAll = false; draw(); } }, 'Collapse all')
      );
    };
    const draw = function () {
      const filtered = FINDINGS.slice().sort(bySeverity).filter(function (f) {
        if (state.healthSeverity !== 'all' && f.severity !== state.healthSeverity) return false;
        if (areaFilter !== 'all' && !asArray(f.evidence).some(function (ev) { return areaOf(ev.file) === areaFilter; })) return false;
        if (!query) return true;
        return (String(f.rule || '') + ' ' + String(f.title || '') + ' ' + String(f.detail || '') + ' ' + asArray(f.evidence).map(function (ev) { return ev.file; }).join(' ')).toLowerCase().includes(query);
      });
      toolbar.setCount(filtered.length, FINDINGS.length, 'findings');
      if (!filtered.length) { replaceAll(host, el('div', { class: 'empty-state' }, 'No findings match your search or filters.')); return; }
      const groups = {};
      filtered.forEach(function (f) { (groups[f.rule] = groups[f.rule] || []).push(f); });
      replaceAll(host, Object.entries(groups).map(function (entry, i) {
        const items = entry[1];
        const sev = items[0].severity;
        const fixes = new Set(items.map(function (f) { return f.fix; }));
        const isOpen = expandAll != null ? expandAll : i < 3;
        return el('details', { class: 'sev-border-' + sev, open: isOpen },
          el('summary', {},
            el('i', { class: 'dot sev-' + sev }),
            el('b', {}, titleCase(entry[0].replace(/-/g, ' '))),
            el('span', { class: 'badge ' + sev }, SEVERITY_LABELS[sev] || sev),
            el('small', {}, items.length)
          ),
          fixes.size === 1 && items[0].fix ? el('p', { class: 'fix' }, items[0].fix) : null,
          items.map(function (finding) {
            const evidence = asArray(finding.evidence);
            return el('article', {},
              el('h3', {}, finding.title),
              finding.detail && finding.detail !== finding.title ? el('p', { class: 'mut' }, finding.detail) : null,
              fixes.size > 1 && finding.fix ? el('p', { class: 'fix' }, finding.fix) : null,
              el('p', { class: 'links' },
                evidence.slice(0, 12).map(function (ev) { return makeSourceLink(ev.file, ev.line); }),
                evidence.length && fileIndex(evidence[0].file) >= 0
                  ? el('button', { type: 'button', class: 'lnk sm', onclick: function () { openFileOnMap(evidence[0].file); } }, 'Show file →')
                  : null
              )
            );
          })
        );
      }));
    };
    appendAll(main, toolbar.node, host, suppressedGroup());
    syncToolbar();
    draw();
  }

  /** Findings the project says are wrong: closed by default, with the reason. */
  function suppressedGroup() {
    const list = asArray(PROJECT && PROJECT.suppressed);
    if (!list.length) return null;
    return el('div', { class: 'findings mt' }, el('details', {},
      el('summary', {}, el('b', {}, 'Suppressed (' + list.length + ')')),
      list.map(function (finding) {
        return el('article', {},
          el('h3', {}, finding.title),
          el('p', { class: 'mut', dir: 'auto' }, 'Reason: ' + finding.reason),
          el('p', { class: 'links' },
            el('span', { class: 'badge ' + finding.severity }, SEVERITY_LABELS[finding.severity] || finding.severity),
            asArray(finding.evidence).slice(0, 12).map(function (ev) { return makeSourceLink(ev.file, ev.line); })));
      })));
  }

  /** "static 41 of 50, plus 6 by override", or null when nothing was added. */
  function overrideCoverage(key) {
    const entry = PROJECT && PROJECT.coverage && PROJECT.coverage[key];
    if (!entry || !entry.byOverride) return null;
    return 'static ' + entry.resolved + ' of ' + entry.total + ', plus ' + entry.byOverride + ' by override';
  }

  /** What the flutter_atlas files of the project did, and what they could not. */
  function projectFilesReport() {
    if (!PROJECT) return null;
    const status = PROJECT.status || {};
    const stale = asArray(PROJECT.stale);
    const problems = asArray(PROJECT.problems).filter(function (p) { return !String(p.message).startsWith('stale, not applied'); });
    /* A problem's line is in the file its evidence names, not in this one, so it is not shown. */
    const place = function (file, entry) {
      return [makeSourceLink(file, null, file), entry ? el('code', { class: 'sm mut' }, ' ' + entry) : null];
    };
    const list = function (title, rows) {
      return rows.length ? [el('h3', { class: 'mt' }, title + ' (' + rows.length + ')'), el('ul', { class: 'plain sm' }, rows)] : null;
    };
    return el('div', { class: 'card mb' },
      el('h3', {}, 'Project layer'),
      el('p', { class: 'sm' }, ['applied', 'stale', 'invalid', 'suppressed'].map(function (key) {
        return [el('span', { class: 'chip' }, (status[key] || 0) + ' ' + key), ' '];
      })),
      list('Stale entries, not applied', stale.map(function (entry) {
        return el('li', {},
          place(entry.file, entry.entry),
          el('div', { dir: 'auto' }, entry.message),
          el('div', { class: 'mut', dir: 'auto' }, 'Reason given: ' + entry.reason));
      })),
      list('Problems', problems.map(function (problem) {
        return el('li', {},
          el('span', { class: 'badge ' + (problem.severity === 'error' ? 'err' : 'warn') }, problem.severity === 'error' ? 'Invalid' : 'Warning'), ' ',
          place(problem.file, problem.entry),
          el('div', { dir: 'auto' }, problem.message));
      })));
  }

  /* ---------- coverage (always per category, never combined!) */
  function viewCoverage(main) {
    const cov = D.cov || {};
    const makeRow = function (label, pair, note, added) {
      if (!Array.isArray(pair) || pair.length < 2) return null;
      const total = pair[0], resolved = pair[1];
      const w = total ? (resolved / total) * 100 : 0;
      return el('div', { class: 'cov-mini-row' },
        el('div', { class: 'cov-mini-top' }, el('span', {}, label), el('b', {}, added || pct(resolved, total) + ' (' + resolved + ' of ' + total + ')')),
        el('div', { class: 'bar ' + (total && w >= 90 ? 'ok' : w < 90 && total ? 'warn' : '') }, el('i', { style: 'width:' + w + '%' })),
        note ? el('div', { class: 'sm mut' }, note) : null
      );
    };
    const routeNote = [
      asArray(D.ext).length ? D.ext.length + ' start outside a screen (deep links, notifications, controllers).' : '',
      D.selfnav ? D.selfnav + ' reopen the same screen.' : '',
    ].filter(Boolean).join(' ');
    const trigNote = cov.callbacks != null ? Number(cov.callbacks).toLocaleString() + ' total UI callbacks seen (many are local setState).' : '';
    const unresolved = asArray(D.unres);
    const unread = asArray(META.unreadFiles);

    appendAll(main,
      makeSectionHead('Coverage', 'Reported per category as resolved of total. There is no single combined percentage because averages hide weak spots.'),
      el('div', { class: 'grid', style: 'grid-template-columns:repeat(auto-fit,minmax(min(100%,380px),1fr));align-items:start;margin-bottom:20px' },
        el('div', { class: 'card' },
          el('h3', { style: 'margin-bottom:12px' }, 'Resolved per category'),
          makeRow('Files parsed without errors', cov.files),
          makeRow('Navigation calls matched to a screen', cov.routes, routeNote, overrideCoverage('routes')),
          makeRow('API calls with a known address', cov.api, null, overrideCoverage('api')),
          makeRow('Recognised logic calls traced', cov.trig, trigNote)
        ),
        el('div', { class: 'card' },
          el('h3', { style: 'margin-bottom:10px' }, 'What static reading alone cannot show'),
          el('ul', { class: 'plain sm' }, [
            'Real server responses and runtime error payloads.',
            'Why a business rule exists (requires team notes).',
            'Permissions merged by third-party packages during build.',
            'Exact visual styling (wireframes show structure & real texts).',
          ].map(function (txt) { return el('li', {}, txt); }))
        )
      ),
      unread.length ? el('div', { class: 'card mb' },
        el('h3', {}, 'Files not read in full (' + unread.length + ')'),
        el('p', { class: 'sm mut' }, 'Screens, calls and links in these files may be missing.'),
        el('ul', { class: 'plain sm' }, unread.map(function (file) {
          return el('li', {}, makeSourceLink(file.file, file.line), el('div', { dir: 'auto' }, file.reason));
        }))) : null
    );

    appendAll(main,
      projectFilesReport(),
      NOTES.length ? el('div', { class: 'card mb' }, el('h3', {}, 'Notes (' + NOTES.length + ')'), inferredNotes(NOTES)) : null);

    appendAll(main, el('h3', { style: 'margin:0 0 10px;font-size:16px' }, 'Unresolved links ', el('span', { class: 'chip' }, unresolved.length)));
    if (!unresolved.length) { appendAll(main, el('div', { class: 'empty-state' }, 'No unresolved navigation links recorded.')); return; }

    let query = '', areaFilter = 'all', shown = 50;
    const host = el('div');
    const toolbar = makeSectionToolbar({
      id: 'cov-search',
      placeholder: 'Search unresolved expressions or files…',
      onSearch: function (val) { query = val.trim().toLowerCase(); shown = 50; draw(); },
    });
    toolbar.setFilters(makeAreaSelect(areaFilter, function (v) { areaFilter = v; shown = 50; draw(); }, 'Filter unresolved links by feature'));
    const draw = function () {
      const matched = unresolved.filter(function (it) {
        if (areaFilter !== 'all' && areaOf(it.f) !== areaFilter) return false;
        if (!query) return true;
        return (String(it.x || '') + ' ' + String(it.f || '')).toLowerCase().includes(query);
      });
      toolbar.setCount(matched.length, unresolved.length, 'links');
      replaceAll(host, makeDataTable({
        rows: matched,
        shown: shown,
        pageSize: 50,
        emptyText: 'No unresolved links match.',
        onShowMore: function () { shown += 50; draw(); },
        onShowAll: function () { shown = matched.length; draw(); },
        columns: [
          { label: 'Expression', render: function (it) { return el('code', {}, cut(it.x, 90)); } },
          { label: 'Feature', render: function (it) { return makeAreaChip(areaOf(it.f), 'flow'); } },
          { label: 'Code', render: function (it) { return makeSourceLink(it.f, it.l); } },
        ],
      }));
    };
    appendAll(main, toolbar.node, host);
    draw();
  }

  /* ---------- engineering diagrams */
  function viewDiagrams(main) {
    const box = el('div', { class: 'card mt' });
    const renderers = {
      context: drawContextDiagram,
      layers: drawLayersDiagram,
      matrix: drawMatrixDiagram,
      classes: drawClassesDiagram,
      hot: drawHotspotsDiagram,
      nav: drawNavigationDiagram,
      sequence: drawSequenceDiagram,
      state: drawStateDiagram,
    };
    const active = Object.prototype.hasOwnProperty.call(renderers, state.diagram) ? state.diagram : 'context';
    state.diagram = active;
    const cards = el('div', { class: 'cards' },
      DIAGRAM_LIST.map(function (entry) {
        return el('button', {
          type: 'button', class: 'abox',
          'aria-pressed': entry[0] === active ? 'true' : 'false',
          onclick: function () { state.diagram = entry[0]; main.replaceChildren(); viewDiagrams(main); },
        }, el('b', {}, entry[1]), el('span', { class: 'sm mut' }, entry[2]));
      })
    );
    appendAll(main, makeSectionHead('Engineering diagrams', 'All diagrams stay inside this section so you never lose your flow.'), cards, box);
    state.redraw = null;
    renderers[active](box);
  }

  function makeDiagramBar(description, fullLabel, fullTab) {
    return el('div', { class: 'card-head', style: 'align-items:center;margin-bottom:10px;gap:12px;flex-wrap:wrap' },
      el('p', { class: 'sm mut', style: 'margin:0' }, description),
      el('button', { type: 'button', class: 'btn sm', onclick: function () { navigateTab(fullTab); } }, fullLabel + ' ↗')
    );
  }

  function drawContextDiagram(container) {
    const systems = {};
    asArray(X.sys).forEach(function (e) { (systems[e[1]] = systems[e[1]] || { n: 0, a: 0 }); systems[e[1]].n += e[2]; systems[e[1]].a++; });
    const list = Object.entries(systems);
    const platforms = Object.entries(D.has || {}).filter(function (p) { return p[1]; }).map(function (p) { return ({ ios: 'iOS', macos: 'macOS' })[p[0]] || titleCase(p[0]); });
    const appName = META.name || D.name || 'App';
    const height = Math.max(260, list.length * 76 + 20), width = 900, cy = height / 2;
    const makeBox = function (x, y, w, heading, desc, color) {
      return [
        svgEl('rect', { x: x, y: y, width: w, height: 54, rx: 8, fill: 'var(--soft)', stroke: color, 'stroke-width': 1.8 }),
        svgEl('text', { x: x + w / 2, y: y + 23, 'text-anchor': 'middle', 'font-weight': 600, 'font-size': 13.5 }, cut(heading, 24)),
        svgEl('text', { x: x + w / 2, y: y + 41, 'text-anchor': 'middle', 'font-size': 11.5, style: 'fill:var(--mut)' }, cut(desc, 30)),
      ];
    };
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, style: 'width:100%;min-width:700px;height:auto', role: 'img', 'aria-label': appName + ' system context' });
    appendAll(svg, svgEl('path', { d: 'M172 ' + cy + 'H336', stroke: 'var(--mut)', 'stroke-width': 1.6 }),
      svgEl('text', { x: 254, y: cy - 8, 'text-anchor': 'middle', 'font-size': 12 }, countLabel(asArray(D.screens).length, 'screen')));
    list.forEach(function (entry, i) {
      const y = ((i + 0.5) * height) / list.length;
      const desc = entry[0] === 'Server' ? entry[1].n + ' API calls, ' + entry[1].a + ' parts' : entry[0] === 'Device storage' ? entry[1].n + ' ops, ' + entry[1].a + ' parts' : entry[1].n + ' files, ' + entry[1].a + ' parts';
      appendAll(svg, svgEl('path', { d: 'M566 ' + cy + 'C630 ' + cy + ' 640 ' + y + ' 690 ' + y, fill: 'none', stroke: 'var(--accent)', 'stroke-width': 1.8 }),
        makeBox(690, y - 27, 200, entry[0], desc, 'var(--hub)'));
    });
    appendAll(svg, makeBox(10, cy - 27, 162, 'Person using it', platforms.length + ' platforms', 'var(--mut)'),
      makeBox(336, cy - 27, 230, appName, platforms.join(', '), 'var(--accent)'));
    appendAll(container, el('div', { class: 'scroll' }, svg));
  }

  function drawLayersDiagram(container) {
    const counts = {};
    files().forEach(function (f) { counts[f.y] = (counts[f.y] || 0) + 1; });
    const rows = LAYERS.filter(function (l) { return counts[l]; });
    const height = Math.max(120, rows.length * 104);
    const yOf = function (l) { return rows.indexOf(l) * 104 + 40; };
    const isViolation = function (from, to) {
      const bad = { domain: ['data', 'interface'], data: ['interface'], logic: ['interface'] };
      return Boolean(bad[from] && bad[from].includes(to));
    };
    const svg = svgEl('svg', { viewBox: '0 0 880 ' + height, style: 'width:100%;min-width:640px;height:auto', role: 'img', 'aria-label': 'Imports between layers' });
    asArray(X.le).filter(function (e) { return e[0] !== 'shared' && counts[e[0]] && counts[e[1]]; }).forEach(function (e) {
      const a = yOf(e[0]), z = yOf(e[1]), down = z > a, dist = Math.abs(rows.indexOf(e[1]) - rows.indexOf(e[0]));
      const x = down ? 560 : 320, bend = (down ? 1 : -1) * (30 + dist * 42);
      const color = isViolation(e[0], e[1]) ? 'var(--red)' : 'var(--accent)';
      appendAll(svg,
        svgEl('path', { d: 'M' + x + ' ' + (a + 8) + 'C' + (x + bend) + ' ' + (a + 8) + ' ' + (x + bend) + ' ' + (z - 8) + ' ' + x + ' ' + (z - 8), fill: 'none', stroke: color, 'stroke-width': 1 + Math.min(6, e[2] / 60) }),
        svgEl('circle', { cx: x, cy: z - 8, r: 4, fill: color }),
        svgEl('text', { x: x + bend * 0.75, y: (a + z) / 2 + 4, 'font-size': 12, 'text-anchor': 'middle', style: 'fill:' + color + ';paint-order:stroke;stroke:var(--card);stroke-width:5px' }, e[2])
      );
    });
    rows.forEach(function (layer) {
      appendAll(svg, svgEl('rect', { x: 320, y: yOf(layer) - 26, width: 240, height: 52, rx: 8, fill: 'var(--soft)', stroke: 'var(--L-' + layer + ')', 'stroke-width': 2 }),
        svgEl('text', { x: 440, y: yOf(layer) - 3, 'text-anchor': 'middle', 'font-weight': 600, 'font-size': 13.5 }, LAYER_NAMES[layer]),
        svgEl('text', { x: 440, y: yOf(layer) + 15, 'text-anchor': 'middle', 'font-size': 11.5, style: 'fill:var(--mut)' }, counts[layer] + ' files'));
    });
    const violations = asArray(X.viol);
    appendAll(container,
      el('p', {}, X.nviol ? countLabel(X.nviol, 'import') + ' point upwards (red). ' : 'No upward layer violations found. ', el('span', { class: 'mut' }, 'Layers are inferred from folder/file names.')),
      el('div', { class: 'scroll' }, svg),
      violations.length ? el('ul', { class: 'plain mt' }, violations.slice(0, 16).map(function (v) { return el('li', {}, el('span', { class: 'badge bug' }, v.w), ' ', makeFileButton(fileIndex(v.a)), ' uses ', makeFileButton(fileIndex(v.b))); })) : null
    );
  }

  function drawMatrixDiagram(container) {
    const names = Object.values(getAreas()).sort(function (a, b) { return b.lines - a.lines; }).slice(0, 24).map(function (a) { return a.n; });
    if (!names.length) { appendAll(container, el('p', { class: 'mut' }, 'No areas to compare.')); return; }
    const areaEdges = asArray(X.ae), values = {};
    areaEdges.forEach(function (e) { values[e[0] + '|' + e[1]] = e[2]; });
    const maxVal = Math.max.apply(null, areaEdges.map(function (e) { return e[2]; }).concat([1]));
    const cell = 24, offset = 150, width = offset + names.length * cell + 60, height = 120 + names.length * cell;
    const out = el('p', { class: 'sm', 'aria-live': 'polite' }, 'Click any square to see which files create that dependency.');
    let twoWay = 0;
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, width: width, height: height, role: 'img', 'aria-label': 'Dependency matrix' });
    names.forEach(function (rowName, i) {
      appendAll(svg,
        svgEl('text', { x: offset - 8, y: 120 + i * cell + 16, 'text-anchor': 'end', 'font-size': 12 }, cut(titleCase(rowName), 20)),
        svgEl('text', { transform: 'translate(' + (offset + i * cell + 15) + ' 112) rotate(-50)', 'font-size': 12 }, cut(titleCase(rowName), 18)));
      names.forEach(function (colName, j) {
        const count = values[rowName + '|' + colName] || 0, back = values[colName + '|' + rowName] || 0;
        if (count && back && i < j) twoWay++;
        const rect = svgEl('rect', { x: offset + j * cell, y: 120 + i * cell, width: cell - 2, height: cell - 2, rx: 3, fill: i === j ? 'var(--line)' : count ? (back ? 'var(--red)' : 'var(--accent)') : 'var(--soft)', 'fill-opacity': count ? 0.22 + 0.78 * Math.sqrt(count / maxVal) : 1 });
        if (count) {
          const desc = titleCase(rowName) + ' → ' + titleCase(colName) + ': ' + count + ' imports';
          const showDetail = function () {
            const examples = asArray(X.imp).filter(function (p) { return files()[p[0]] && files()[p[1]] && files()[p[0]].a === rowName && files()[p[1]].a === colName; });
            const nodes = [titleCase(rowName) + ' uses ' + titleCase(colName) + ' (' + countLabel(count, 'import') + '): '];
            examples.slice(0, 6).forEach(function (p) { nodes.push(makeFileButton(p[0]), ' → ', makeFileButton(p[1]), '  '); });
            out.replaceChildren.apply(out, nodes);
          };
          rect.setAttribute('tabindex', '0'); rect.setAttribute('role', 'button'); rect.setAttribute('aria-label', desc); rect.style.cursor = 'pointer';
          appendAll(rect, svgEl('title', {}, desc));
          rect.onclick = showDetail;
          rect.onkeydown = function (ev) { if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); showDetail(); } };
        }
        appendAll(svg, rect);
      });
    });
    appendAll(container, el('p', {}, 'Each row imports the filled columns. Red means mutual coupling (' + countLabel(twoWay, 'pair') + ').'), out, el('div', { class: 'scroll' }, svg));
  }

  function drawClassesDiagram(container) {
    const byArea = {};
    asArray(X.cls).forEach(function (cls) { const f = files()[cls.q]; if (f) (byArea[f.a] = byArea[f.a] || []).push(cls); });
    const names = Object.keys(byArea).sort(function (a, b) { return byArea[b].length - byArea[a].length; });
    if (!names.length) { appendAll(container, el('p', { class: 'mut' }, 'No classes were recorded.')); return; }
    if (!state.diagramArea || !byArea[state.diagramArea]) state.diagramArea = names[0];

    let clsQuery = '';
    const select = el('select', { 'aria-label': 'Feature', onchange: function (ev) { state.diagramArea = ev.target.value; container.replaceChildren(); drawClassesDiagram(container); } },
      names.map(function (name) { return el('option', { value: name, selected: name === state.diagramArea }, titleCase(name) + ' (' + byArea[name].length + ')'); }));
    const canvasHost = el('div', { class: 'scroll' });
    const detailHost = el('div', { class: 'alert mt', style: 'display:none', 'aria-live': 'polite' });
    const showClassDetail = function (cls) {
      detailHost.style.display = 'block';
      const fileEntry = files()[cls.q];
      const rel = fileEntry ? fileEntry.f : null;
      replaceAll(detailHost,
        el('div', { style: 'display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap' },
          el('div', {},
            el('b', {}, cls.n),
            cls.x ? el('span', { class: 'sm mut' }, ' extends ', cls.x) : null,
            asArray(cls.i).length ? el('span', { class: 'sm mut' }, ' implements ', asArray(cls.i).join(', ')) : null,
            rel ? el('div', { class: 'sm mt', style: 'margin-top:4px' }, makeSourceLink(rel, cls.l || null)) : null
          ),
          el('button', { type: 'button', class: 'btn sm', onclick: function () { zoomTo('~' + cls.q); } }, 'Open file in App map →')
        )
      );
    };
    const toolbar = makeSectionToolbar({
      id: 'classes-search',
      placeholder: 'Filter classes in this feature…',
      onSearch: function (val) { clsQuery = val.trim().toLowerCase(); renderDiagram(); },
    });
    toolbar.setFilters(select);

    const renderDiagram = function () {
      const all = byArea[state.diagramArea].filter(function (c) { return !clsQuery || String(c.n || '').toLowerCase().includes(clsQuery); });
      toolbar.setCount(all.length, byArea[state.diagramArea].length, 'classes');
      const byName = Object.fromEntries(all.map(function (c) { return [c.n, c]; }));
      const edges = [];
      all.forEach(function (cls) {
        [cls.x].concat(asArray(cls.i)).forEach(function (t) { const clean = String(t || '').replace(/<.*/, ''); if (byName[clean] && clean !== cls.n) edges.push([cls.n, clean, 'is']); });
        asArray(cls.fl).forEach(function (fl) { (String(fl[1] || '').match(/\w+/g) || []).forEach(function (tok) { if (byName[tok] && tok !== cls.n) edges.push([cls.n, tok, 'has']); }); });
      });
      const deg = {};
      edges.forEach(function (e) { deg[e[0]] = (deg[e[0]] || 0) + 1; deg[e[1]] = (deg[e[1]] || 0) + 1; });
      const picked = all.slice().sort(function (a, b) { return (deg[b.n] || 0) - (deg[a.n] || 0); }).slice(0, 18);
      const active = new Set(picked.map(function (c) { return c.n; }));
      const levels = {};
      const calcDepth = function (name, seen) {
        if (levels[name] != null) return levels[name];
        if (seen.includes(name)) return 0;
        const next = edges.filter(function (e) { return e[0] === name && active.has(e[1]); }).map(function (e) { return calcDepth(e[1], seen.concat([name])); });
        return (levels[name] = 1 + (next.length ? Math.max.apply(null, next) : -1));
      };
      picked.forEach(function (c) { calcDepth(c.n, []); });
      const maxDepth = Math.max.apply(null, picked.map(function (c) { return levels[c.n] || 0; }).concat([0]));
      const elements = {};
      const svg = svgEl('svg', { 'aria-hidden': 'true' });
      const root = el('div', { class: 'map cmap' }, svg);
      for (let d = maxDepth; d >= 0; d--) {
        const colItems = picked.filter(function (c) { return levels[c.n] === d; });
        if (!colItems.length) continue;
        appendAll(root, el('div', { class: 'col' }, colItems.map(function (cls) {
          const btn = el('button', { type: 'button', class: 'cls', onclick: function () { showClassDetail(cls); } },
            el('b', {}, cls.n),
            cls.x ? el('span', { class: 'mut sm' }, 'extends ' + cut(cls.x, 30)) : null,
            asArray(cls.fl).slice(0, 7).map(function (f) { return el('span', { class: 'sm' }, el('code', {}, f[0]), el('span', { class: 'mut' }, ' ' + cut(f[1], 24))); }),
            asArray(cls.m).slice(0, 4).map(function (m) { return el('span', { class: 'sm' }, el('code', {}, m + '()')); }));
          elements[cls.n] = btn;
          return btn;
        })));
      }
      replaceAll(canvasHost, picked.length ? root : el('div', { class: 'empty-state' }, 'No classes match.'));
      state.redraw = function () {
        drawWires(root, svg, edges.filter(function (e) { return active.has(e[0]) && active.has(e[1]); }).map(function (e) {
          return { a: e[0], b: e[1], c: e[2] === 'is' ? 'var(--accent)' : 'var(--hub)', dash: e[2] === 'has' ? '5 4' : null, w: 1.6 };
        }), function (k) { return elements[k]; });
      };
      if (picked.length) window.requestAnimationFrame(state.redraw);
    };
    appendAll(container, toolbar.node, el('p', { class: 'sm mut' }, 'Solid blue = extends/implements. Dashed amber = holds field of that type. Click a class to inspect it inline.'), detailHost, canvasHost);
    renderDiagram();
  }

  function drawHotspotsDiagram(container) {
    const entries = files().map(function (file, idx) { return [file, idx]; }).filter(function (p) { return p[0].ch && p[0].x; });
    if (!entries.length) { appendAll(container, el('p', { class: 'mut' }, 'Not enough git history or complexity data to plot hotspots.')); return; }
    const width = 900, height = 430;
    const maxCh = Math.max.apply(null, entries.map(function (p) { return p[0].ch; }).concat([2]));
    const maxCx = Math.max.apply(null, entries.map(function (p) { return p[0].x; }).concat([2]));
    const xOf = function (v) { return 60 + Math.sqrt(v / maxCh) * (width - 220); };
    const yOf = function (v) { return height - 40 - Math.sqrt(v / maxCx) * (height - 70); };
    const top = entries.slice().sort(function (a, b) { return b[0].ch * b[0].x - a[0].ch * a[0].x; }).slice(0, 7);
    const topSet = new Set(top.map(function (p) { return p[1]; }));
    const svg = svgEl('svg', { viewBox: '0 0 ' + width + ' ' + height, style: 'width:100%;min-width:680px;height:auto', role: 'img', 'aria-label': 'Change hotspots' });
    appendAll(svg, svgEl('path', { d: 'M60 20V' + (height - 40) + 'H' + (width - 20), fill: 'none', stroke: 'var(--mut)' }),
      svgEl('text', { x: width - 20, y: height - 14, 'text-anchor': 'end', 'font-size': 12.5 }, 'More changes/yr → (max ' + maxCh + ')'),
      svgEl('text', { x: 66, y: 16, 'font-size': 12.5 }, '↑ More decision points (max ' + maxCx + ')'));
    const detailHost = el('div', { class: 'alert mt', style: 'display:none', 'aria-live': 'polite' });
    const showHotspot = function (file) {
      detailHost.style.display = 'block';
      replaceAll(detailHost,
        el('div', { style: 'display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap' },
          el('div', {},
            makeSourceLink(file.f, null),
            el('div', { class: 'sm mut', style: 'margin-top:4px' }, file.x + ' decision points · ' + countLabel(file.ch, 'change') + '/yr' + (file.n ? ' · ' + file.n + ' lines' : ''))
          ),
          el('button', { type: 'button', class: 'btn sm', onclick: function () { openFileOnMap(file.f); } }, 'Open file in App map →')
        )
      );
    };
    entries.slice().sort(function (a, b) { return Number(topSet.has(a[1])) - Number(topSet.has(b[1])); }).forEach(function (pair) {
      const file = pair[0], idx = pair[1], isTop = topSet.has(idx);
      const circle = svgEl('circle', { cx: xOf(file.ch), cy: yOf(file.x), r: Math.max(isTop ? 11 : 0, 3 + Math.sqrt(file.n || 0) / 7), fill: isTop ? 'var(--red)' : 'var(--accent)', 'fill-opacity': isTop ? 1 : 0.32, tabindex: '0', role: 'button', 'aria-label': file.f });
      circle.style.cursor = 'pointer';
      circle.append(svgEl('title', {}, file.f + ': ' + file.ch + ' changes, ' + file.x + ' decisions'));
      circle.onclick = function () { showHotspot(file); };
      circle.onkeydown = function (ev) { if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); showHotspot(file); } };
      appendAll(svg, circle);
    });
    top.forEach(function (pair, i) {
      appendAll(svg, svgEl('text', { x: xOf(pair[0].ch), y: yOf(pair[0].x) + 4.5, 'text-anchor': 'middle', 'font-size': 12.5, 'font-weight': 700, style: 'fill:var(--card);pointer-events:none' }, i + 1));
    });
    appendAll(container, el('p', {}, 'Top-right files are both complex and frequently modified — highest risk for regressions. Click a dot to inspect it inline.'), detailHost, el('div', { class: 'scroll' }, svg),
      el('ol', { class: 'hotl mt' }, top.map(function (p) { return el('li', {}, makeFileButton(p[1]), el('span', { class: 'mut sm' }, ' ' + p[0].x + ' decisions, ' + countLabel(p[0].ch, 'change'))); })));
  }

  function drawNavigationDiagram(container) {
    const screens = asArray(D.screens);
    if (!screens.length) {
      appendAll(container, makeDiagramBar('No screens were found in this project.', 'Open full Screens view', 'map'));
      return;
    }
    const levels = computeScreenLevels();
    const edges = allPageLinks();
    const areaNames = Array.from(new Set(screens.map(function (s) { return areaOf(s.f); }).filter(Boolean))).sort();
    let areaFilter = 'all', query = '', selectedId = null;

    const canvasHost = el('div', { class: 'scroll' });
    const detailHost = el('div', { class: 'alert mt', style: 'display:none', 'aria-live': 'polite' });
    const toolbar = makeSectionToolbar({
      id: 'diag-nav-search',
      placeholder: 'Filter screens or routes…',
      onSearch: function (val) { query = val.trim().toLowerCase(); draw(); },
    });
    if (areaNames.length > 1) {
      toolbar.setFilters(makeAreaSelect(areaFilter, function (v) { areaFilter = v; draw(); }, 'Filter screens by feature'));
    }

    const showScreenDetail = function (scr) {
      selectedId = scr.id;
      const incoming = Array.from(new Set(edges.filter(function (e) { return e.b === scr.id && levels.byId[e.a]; }).map(function (e) { return e.a; })));
      const outgoing = Array.from(new Set(edges.filter(function (e) { return e.a === scr.id && levels.byId[e.b]; }).map(function (e) { return e.b; })));
      const chipRow = function (label, ids) {
        if (!ids.length) return null;
        return el('p', { class: 'sm', style: 'margin:6px 0 0' },
          el('b', {}, label + ': '),
          ids.slice(0, 10).map(function (id) {
            return el('button', { type: 'button', class: 'chip', style: 'margin:2px 4px 2px 0;cursor:pointer', onclick: function () { showScreenDetail(levels.byId[id]); } }, niceName(id));
          })
        );
      };
      detailHost.style.display = 'block';
      replaceAll(detailHost,
        el('div', { style: 'display:flex;align-items:flex-start;justify-content:space-between;gap:12px;flex-wrap:wrap' },
          el('div', { style: 'min-width:0' },
            el('b', {}, niceName(scr.id)),
            scr.route ? el('code', { class: 'sm', style: 'margin-left:8px' }, scr.route) : null,
            scr.f ? el('div', { class: 'sm', style: 'margin-top:4px' }, makeSourceLink(scr.f, scr.l || null)) : null,
            chipRow('From', incoming),
            chipRow('Opens', outgoing)
          ),
          el('button', { type: 'button', class: 'btn sm', onclick: function () { openScreen(scr.id); } }, 'Open in Screens view →')
        )
      );
    };

    const draw = function () {
      const keep = function (scr) {
        if (areaFilter !== 'all' && areaOf(scr.f) !== areaFilter) return false;
        if (!query) return true;
        return (scr.id + ' ' + niceName(scr.id) + ' ' + (scr.route || '') + ' ' + (scr.f || '')).toLowerCase().includes(query);
      };
      const cols = levels.cols.map(function (col) { return col.filter(keep); }).filter(function (col) { return col.length; });
      const lost = levels.lost.filter(keep);
      if (lost.length) cols.push(lost);
      const visible = new Set();
      cols.forEach(function (col) { col.forEach(function (scr) { visible.add(scr.id); }); });
      toolbar.setCount(visible.size, screens.length, 'screens');
      if (!visible.size) {
        replaceAll(canvasHost, el('div', { class: 'empty-state' }, 'No screens match this filter.'));
        state.redraw = null;
        return;
      }
      const elements = {};
      const svg = svgEl('svg', { 'aria-hidden': 'true' });
      const root = el('div', { class: 'map cmap' }, svg);
      cols.forEach(function (colItems) {
        appendAll(root, el('div', { class: 'col' }, colItems.slice(0, 24).map(function (scr) {
          const btn = el('button', {
            type: 'button',
            class: 'cls',
            'aria-pressed': scr.id === selectedId ? 'true' : 'false',
            onclick: function () { showScreenDetail(scr); },
          },
            el('b', {}, niceName(scr.id)),
            scr.route ? el('span', { class: 'sm mut' }, cut(scr.route, 28)) : null,
            scr.f ? el('span', { class: 'sm mut' }, baseName(scr.f)) : null
          );
          elements[scr.id] = btn;
          return btn;
        })));
      });
      replaceAll(canvasHost, root);
      const drawnEdges = edges.filter(function (e) { return elements[e.a] && elements[e.b] && e.a !== e.b; });
      state.redraw = function () {
        drawWires(root, svg, drawnEdges.slice(0, 180).map(function (e) {
          return { a: e.a, b: e.b, c: 'var(--accent)', w: 1.4 };
        }), function (k) { return elements[k]; });
      };
      window.requestAnimationFrame(state.redraw);
    };

    appendAll(
      container,
      makeDiagramBar(countLabel(screens.length, 'screen') + ' · ' + countLabel(edges.length, 'navigation link') + ' — click any screen to inspect it inline.', 'Open full Screens view', 'map'),
      toolbar.node,
      detailHost,
      canvasHost
    );
    draw();
  }

  function drawSequenceDiagram(container) {
    const host = el('div');
    appendAll(
      container,
      makeDiagramBar('Trace UI taps through controllers, API calls, and storage without leaving Diagrams.', 'Open full Actions view', 'flows'),
      host
    );
    viewFlows(host, null, { embedded: true });
  }

  function drawStateDiagram(container) {
    const host = el('div');
    appendAll(
      container,
      makeDiagramBar('Inspect state holders and state machines inline without leaving Diagrams.', 'Open full State view', 'state'),
      host
    );
    viewState(host, { embedded: true });
  }

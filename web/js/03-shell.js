  /* ---------- shell: sidebar, workspace header, theme, command palette */
  const THEME_KEY = 'flutter_atlas_theme';
  const ICONS = {
    overview: 'M3 3h6v6H3zM11 3h6v4h-6zM11 9h6v8h-6zM3 11h6v6H3z',
    big: 'M3 4h5v5H3zM12 3h5v4h-5zM12 12h5v5h-5zM5.5 9v5.5H12M8 5.5h4',
    map: 'M6 2.5h8a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-13a1 1 0 0 1 1-1zM9 15h2',
    flows: 'M3 5h9M3 5l2-2M3 5l2 2M17 10H8M17 10l-2-2M17 10l-2 2M3 15h9',
    state: 'M10 3a7 7 0 1 0 7 7M10 7a3 3 0 1 0 3 3M14 6l3-3',
    network: 'M10 3a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM3 10h14M10 3c-5 4.5-5 9.5 0 14M10 3c5 4.5 5 9.5 0 14',
    data: 'M4 5c0-3 12-3 12 0v10c0 3-12 3-12 0zM4 5c0 3 12 3 12 0M4 10c0 3 12 3 12 0',
    journey: 'M3 4h4v5H3zM13 11h4v5h-4zM7 6.5h4a2 2 0 0 1 2 2V11M13 11l-1.5-1.5M13 11l1.5-1.5',
    go: 'M8 5l5 5-5 5',
    texts: 'M3 5h8M7 3v2M9.5 5c0 4-3 6.5-6 7.5M5 7.5c1 2.5 3 4 5 5M11 17l3-8 3 8M12 14.5h4',
    platforms: 'M3 4h11v8H3zM6 15h4M13 8h4v9h-4z',
    packages: 'M10 2.5l6.5 3.5v8L10 17.5 3.5 14V6zM3.5 6L10 9.5 16.5 6M10 9.5v8',
    diagrams: 'M8 3h4v4H8zM3 13h4v4H3zM13 13h4v4h-4zM10 7v3M5 13v-3h10v3',
    code: 'M7 6l-4 4 4 4M13 6l4 4-4 4',
    health: 'M2.5 10H6l2-5 4 10 2-5h3.5',
    coverage: 'M10 3a7 7 0 1 0 7 7h-7zM13 3.5A7 7 0 0 1 16.5 7H13z',
    search: 'M9 3.5a5.5 5.5 0 1 0 0 11 5.5 5.5 0 0 0 0-11zM13 13l4 4',
    menu: 'M3 6h14M3 10h14M3 14h14',
    close: 'M5 5l10 10M15 5L5 15',
    plus: 'M10 4v12M4 10h12',
    minus: 'M4 10h12',
    fit: 'M3 7V3h4M13 3h4v4M17 13v4h-4M7 17H3v-4',
    copy: 'M7 7h8v10H7zM5 13H4V3h8v2',
    minimap: 'M3 4h14v12H3zM10 9h5v5h-5z',
    light: 'M10 7a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM10 2v2M10 16v2M2 10h2M16 10h2M4.5 4.5l1.3 1.3M14.2 14.2l1.3 1.3M4.5 15.5l1.3-1.3M14.2 5.8l1.3-1.3',
    dark: 'M16.5 11.5A7 7 0 0 1 8.5 3.5a7 7 0 1 0 8 8z',
    system: 'M3 4h14v9H3zM7 16.5h6',
    custom: 'M5 2.5h7l4 4v11H5zM12 2.5v4h4M8 10.5h5M8 14h5',
  };

  const NAV_GROUPS = [
    ['', ['overview']],
    ['App & Flows', ['big', 'journey', 'map', 'flows', 'texts']],
    ['Data & API', ['network', 'state', 'data']],
    ['Code & Platform', ['code', 'diagrams', 'packages', 'platforms']],
    ['Quality', ['health', 'coverage']],
  ];

  /* NAV_GROUPS keeps the English names: project views join a group by name. */
  const NAV_GROUP_LABELS = new Map([
    ['App & Flows', msg('App & Flows')],
    ['Data & API', msg('Data & API')],
    ['Code & Platform', msg('Code & Platform')],
    ['Quality', msg('Quality')],
    ['Project views', msg('Project views')],
  ]);

  function icon(name, extraClass) {
    return svgEl('svg', { class: 'ico' + (extraClass ? ' ' + extraClass : ''), viewBox: '0 0 20 20', 'aria-hidden': 'true' },
      svgEl('path', { d: ICONS[name] || '' }));
  }

  function tabLabel(key) {
    const entry = TABS.find(function (tab) { return tab[0] === key; });
    return entry ? entry[1] : key;
  }

  function tabCount(key) {
    const counts = {
      map: asArray(D.screens).length,
      flows: asArray(D.trig).length,
      state: asArray(D.logic).length,
      network: asArray(D.api).length,
      data: asArray(D.store).length,
      texts: TEXTS.length,
      code: files().length,
      packages: asArray(D.pk).length,
      health: FINDINGS.length,
    };
    return counts[key];
  }

  function savedTheme() { return document.documentElement.dataset.theme || 'system'; }

  function setTheme(theme) {
    const root = document.documentElement;
    root.classList.add('no-motion');
    if (theme === 'system') delete root.dataset.theme;
    else root.dataset.theme = theme;
    try {
      if (theme === 'system') window.localStorage.removeItem(THEME_KEY);
      else window.localStorage.setItem(THEME_KEY, theme);
    } catch (_) { /* Storage may be blocked. */ }
    renderThemes();
    window.requestAnimationFrame(function () {
      window.requestAnimationFrame(function () { root.classList.remove('no-motion'); });
    });
  }

  function renderThemes() {
    replaceAll($('themes'), [['light', msg('Light')], ['dark', msg('Dark')], ['system', msg('Match system')]].map(function (entry) {
      return el('button', {
        type: 'button',
        title: entry[1],
        'aria-label': entry[1],
        'aria-pressed': savedTheme() === entry[0] ? 'true' : 'false',
        onclick: function () { setTheme(entry[0]); },
      }, icon(entry[0]));
    }));
  }

  function setMenu(open) {
    document.body.classList.toggle('menu-open', open);
    $('scrim').hidden = !open;
    $('menu-btn').setAttribute('aria-expanded', open ? 'true' : 'false');
  }

  function setupShell() {
    translateTemplate();
    renderUiLanguages();
    const isMac = /Mac|iPhone|iPad/.test(window.navigator.platform || '');
    appendAll($('menu-btn'), icon('menu'));
    appendAll($('top-search'), icon('search'));
    appendAll($('palette-ico'), icon('search'));
    appendAll($('find-btn'), icon('search'), el('span', {}, msg('Quick search…')), el('kbd', {}, isMac ? '⌘K' : 'Ctrl K'));
    $('menu-btn').onclick = function () { setMenu(!document.body.classList.contains('menu-open')); };
    $('scrim').onclick = function () { setMenu(false); };
    renderThemes();
  }

  function workspaceTitleText() {
    if (state.tab === 'big' && state.zoom) {
      if (state.zoom.startsWith('~')) {
        const file = files()[Number(state.zoom.slice(1))];
        return file ? [titleCase(file.a), baseName(file.f)] : [msg('File details'), ''];
      }
      const ft = FEATURE_TABS.find(function (t) { return t[0] === state.featureTab; });
      return [titleCase(state.zoom), ft ? ft[1] : ''];
    }
    return [tabLabel(state.tab), ''];
  }

  function renderWorkspaceBar() {
    const bar = $('workspace-bar');
    if (!bar) return;
    const isMac = /Mac|iPhone|iPad/.test(window.navigator.platform || '');
    const titlePair = workspaceTitleText();
    const bugCount = FINDINGS.filter(function (f) { return f.severity === 'bug'; }).length;
    const shortCommit = META.commit ? String(META.commit).slice(0, 7) : null;
    replaceAll(bar,
      el('div', { class: 'wb-left' },
        state.tab === 'big' && state.zoom
          ? el('button', { type: 'button', class: 'lnk sm', onclick: function () { zoomTo(null); } }, msg('App map'))
          : null,
        state.tab === 'big' && state.zoom ? el('span', { class: 'mut', 'aria-hidden': 'true' }, '›') : null,
        el('span', { class: 'wb-title' }, titlePair[0]),
        titlePair[1] ? el('span', { class: 'wb-sub' }, '· ' + titlePair[1]) : null
      ),
      el('div', { class: 'wb-right' },
        bugCount > 0 ? el('button', {
          type: 'button',
          class: 'wb-pill',
          onclick: function () { state.healthSeverity = 'bug'; navigateTab('health'); },
        }, el('i', { class: 'dot sev-bug' }), plural('{n} bug', '{n} bugs', bugCount)) : null,
        shortCommit ? el('span', { class: 'wb-pill mono' }, shortCommit + (META.dirty ? '*' : '')) : null,
        el('button', {
          type: 'button',
          class: 'wb-search-btn',
          onclick: function () { if ($('find-btn')) $('find-btn').click(); },
        }, icon('search', 'ico-sm'), el('span', {}, msg('Search')), el('kbd', {}, isMac ? '⌘K' : 'Ctrl K'))
      )
    );
  }

  function renderHeader() {
    const titleText = META.name || D.name || msg('Flutter project map');
    $('project-title').textContent = titleText;
    $('project-title').title = titleText;
    $('top-title').textContent = titleText;
    document.title = msg('{name} — Flutter project map', { name: titleText });

    const meta = [];
    if (META.commit) {
      const shortCommit = String(META.commit).slice(0, 7);
      const treeHref = buildRepoTreeHref();
      meta.push(treeHref
        ? el('a', { href: treeHref, target: '_blank', rel: 'noopener noreferrer', class: 'mono' }, shortCommit)
        : el('span', { class: 'mono' }, shortCommit));
      if (META.dirty) meta.push(' · ' + msg('uncommitted'));
    }
    if (META.generatedAt) {
      meta.push(meta.length ? el('br') : null, el('time', { datetime: META.generatedAt }, formatScanTime(META.generatedAt)));
    }
    replaceAll($('project-meta'), meta);

    const sel = $('editor-sel');
    replaceAll(sel, availableEditors().map(function (opt) {
      return el('option', { value: opt[0], selected: opt[0] === state.editor }, opt[1]);
    }));
    sel.onchange = function () {
      state.editor = sel.value;
      saveEditor(state.editor);
      render();
    };

    const bugCount = FINDINGS.filter(function (f) { return f.severity === 'bug'; }).length;
    replaceAll($('nav'), navGroups().map(function (group) {
      return el('div', { class: 'nav-group' },
        group[0] ? el('p', {}, NAV_GROUP_LABELS.get(group[0]) || group[0]) : null,
        group[1].map(function (key) {
          const count = tabCount(key);
          const isBuggyHealth = key === 'health' && bugCount > 0;
          return el('button', {
            type: 'button',
            'aria-current': key === state.tab ? 'page' : null,
            onclick: function () { setMenu(false); navigateTab(key); },
          },
          icon(ICONS[key] ? key : 'custom'),
          el('span', {}, tabLabel(key)),
          count ? el('small', { class: isBuggyHealth ? 'bug-count' : null }, formatNumber(count)) : null);
        })
      );
    }));
    renderWorkspaceBar();
  }

  /* ---------- global command palette search (⌘K / Ctrl+K) */
  const PACKAGE_CATEGORY_LABELS = new Map([
    ['State & DI', msg('State & DI')],
    ['Network', msg('Network')],
    ['Storage', msg('Storage')],
    ['Navigation', msg('Navigation')],
    ['Languages', msg('Languages')],
    ['Firebase & telemetry', msg('Firebase & telemetry')],
    ['Device & platform', msg('Device & platform')],
    ['Tools', msg('Tools')],
    ['UI & other', msg('UI & other')],
  ]);

  function searchProject(query) {
    const term = String(query || '').toLowerCase();
    const results = [];
    const add = function (kind, title, detail, action) {
      if (results.length < 70) results.push([kind, title, detail, action]);
    };
    Object.keys(getAreas()).forEach(function (areaName) {
      if (areaName.replace(/_/g, ' ').toLowerCase().includes(term)) {
        add(msg('Feature'), titleCase(areaName), plural('{n} page', '{n} pages', getAreas()[areaName].scr), function () { zoomTo(areaName); });
      }
    });
    asArray(D.screens).forEach(function (scr) {
      if ((String(scr.id || '') + ' ' + String(scr.route || '')).toLowerCase().includes(term)) {
        add(msg('Screen'), niceName(scr.id), titleCase(areaOf(scr.f)) || realRoute(scr), function () { openScreen(scr.id); });
      }
    });
    asArray(D.api).forEach(function (api) {
      if ((String(api.u || '') + ' ' + String(api.v || '') + ' ' + String(api.m || '')).toLowerCase().includes(term)) {
        add(msg('API'), api.v + ' ' + cut(formatApiPath(api.u), 52), baseName(api.f), function () { openFileOnMap(api.f); });
      }
    });
    asArray(D.logic).forEach(function (holder) {
      if ((String(holder.n || '') + ' ' + String(holder.k || '')).toLowerCase().includes(term)) {
        add(msg('State'), holder.n, holder.k || '', function () { openFileOnMap(holder.f); });
      }
    });
    asArray(D.store).forEach(function (item) {
      if (String(item.k || '').toLowerCase().includes(term)) {
        add(msg('Storage'), cut(item.k, 48), item.on || item.op || '', function () { openFileOnMap(item.f); });
      }
    });
    asArray(D.trig).forEach(function (trig) {
      const label = triggerLabel(trig);
      if ((label + ' ' + String(trig.T || '') + ' ' + String(trig.m || '')).toLowerCase().includes(term)) {
        add(msg('Action'), cut(label, 48), niceName(trig.scr), function () { navigateTab('flows'); });
      }
    });
    FINDINGS.forEach(function (finding) {
      if ((String(finding.title || '') + ' ' + String(finding.rule || '')).toLowerCase().includes(term)) {
        add(msg('Health'), cut(finding.title, 54), SEVERITY_LABELS[finding.severity] || finding.severity, function () {
          state.healthSeverity = 'all';
          navigateTab('health');
        });
      }
    });
    asArray(D.pk).forEach(function (pkg) {
      if (String(pkg.n || '').toLowerCase().includes(term)) {
        add(msg('Package'), pkg.n, PACKAGE_CATEGORY_LABELS.get(pkg.cat) || pkg.cat || '', function () { navigateTab('packages'); });
      }
    });
    asArray(X.cls).forEach(function (cls) {
      if (String(cls.n || '').toLowerCase().includes(term) && files()[cls.q]) {
        add(msg('Class'), cls.n, baseName(files()[cls.q].f), function () { openFileOnMap(files()[cls.q].f); });
      }
    });
    files().forEach(function (file) {
      if (String(file.f || '').toLowerCase().includes(term)) {
        add(msg('File'), baseName(file.f), titleCase(file.a || ''), function () { openFileOnMap(file.f); });
      }
    });
    TEXTS.forEach(function (item) {
      if (item.search.includes(term)) {
        const place = item.places[0];
        const area = place && files()[place[0]] ? titleCase(files()[place[0]].a) : msg('not used');
        add(msg('Text'), cut(mainText(item), 60), area, function () {
          if (place && files()[place[0]]) openFileOnMap(files()[place[0]].f);
          else navigateTab('texts');
        });
      }
    });
    return results;
  }

  function setupSearch() {
    const input = $('q');
    const box = $('res');
    const dialog = $('palette');
    const close = function () { dialog.close(); };
    const open = function () {
      setMenu(false);
      input.value = '';
      draw();
      if (!dialog.open) dialog.showModal();
      input.focus();
    };
    const options = function () { return box.querySelectorAll('button'); };
    const updateActive = function () {
      options().forEach(function (btn, idx) {
        btn.setAttribute('aria-selected', idx === state.searchIndex ? 'true' : 'false');
        if (idx === state.searchIndex) {
          input.setAttribute('aria-activedescendant', btn.id);
          btn.scrollIntoView({ block: 'nearest' });
        }
      });
    };
    const draw = function () {
      const term = input.value.trim();
      const pages = TABS
        .filter(function (tab) { return tab[1].toLowerCase().includes(term.toLowerCase()) || tab[0] === term.toLowerCase(); })
        .map(function (tab) { return [msg('Go to'), tab[1], '', function () { navigateTab(tab[0]); }]; });
      const matches = term.length < 2 ? pages : pages.concat(searchProject(term)).slice(0, 45);
      state.searchIndex = 0;
      if (!matches.length) {
        input.removeAttribute('aria-activedescendant');
        replaceAll(box, el('p', {}, msg('Nothing found for “{term}”.', { term: cut(term, 40) })));
        return;
      }
      replaceAll(box, matches.map(function (item, idx) {
        return el('button', {
          type: 'button',
          role: 'option',
          tabindex: '-1',
          id: 'res-' + idx,
          'aria-selected': 'false',
          onclick: function () { close(); item[3](); },
        }, el('small', {}, item[0]), el('span', { dir: 'auto' }, item[1]), item[2] ? el('em', {}, item[2]) : null);
      }));
      updateActive();
    };
    input.oninput = draw;
    input.onkeydown = function (event) {
      const list = options();
      if (!list.length) return;
      if (event.key === 'ArrowDown') state.searchIndex = (state.searchIndex + 1) % list.length;
      else if (event.key === 'ArrowUp') state.searchIndex = (state.searchIndex - 1 + list.length) % list.length;
      else if (event.key === 'Enter') { event.preventDefault(); list[state.searchIndex].click(); return; }
      else return;
      event.preventDefault();
      updateActive();
    };
    dialog.onclick = function (event) { if (event.target === dialog) close(); };
    $('find-btn').onclick = open;
    $('top-search').onclick = open;
    document.addEventListener('keydown', function (event) {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
        open();
      }
    });
  }

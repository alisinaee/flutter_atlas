(function () {
  'use strict';

  const STORAGE_EDITOR_KEY = 'flutter_atlas_editor';
  const LAYERS = ['interface', 'logic', 'domain', 'data', 'shared'];
  const LAYER_NAMES = {
    interface: 'Interface',
    logic: 'State and logic',
    domain: 'Domain and models',
    data: 'Data and network',
    shared: 'Shared',
  };
  const SEVERITY_ORDER = { bug: 0, risk: 1, note: 2 };
  const SEVERITY_LABELS = {
    bug: 'Likely bug',
    risk: 'Risk',
    note: 'Worth knowing',
  };
  const TABS = [
    ['big', 'App map'],
    ['journey', 'User flow'],
    ['map', 'Screens'],
    ['flows', 'Actions'],
    ['texts', 'Texts'],
    ['state', 'State'],
    ['network', 'API calls'],
    ['data', 'Storage'],
    ['platforms', 'Platforms'],
    ['packages', 'Packages'],
    ['diagrams', 'Diagrams'],
    ['code', 'Files'],
    ['health', 'Health'],
    ['coverage', 'Coverage'],
  ];
  const DIAGRAM_LIST = [
    ['context', 'System context', 'What does the app talk to?'],
    ['layers', 'Layers', 'Do dependencies point the right way?'],
    ['matrix', 'Dependency matrix', 'Which parts are tangled together?'],
    ['classes', 'Classes and data', 'What are the types, and how do they relate?'],
    ['hot', 'Change hotspots', 'Which complex code keeps changing?'],
  ];
  const PLATFORM_NAMES = [
    ['android', 'Android'],
    ['ios', 'iOS'],
    ['web', 'Web'],
    ['macos', 'macOS'],
    ['windows', 'Windows'],
    ['linux', 'Linux'],
  ];

  const payload = parsePayload();
  const META = payload.meta || {};
  const D = payload.map || {};
  const X = payload.code || {};
  const FINDINGS = Array.isArray(payload.findings) ? payload.findings : [];
  const PROJECT_ROOT = normalizeRoot(payload.projectRoot);
  const SAFE_REPO_URL = sanitizeRepositoryUrl(META.repositoryUrl);
  const HAS_GITHUB = Boolean(SAFE_REPO_URL && META.commit);

  const state = {
    tab: 'big',
    zoom: null,
    fileNotFound: null,
    selectedScreen: null,
    linkKind: null,
    showAll: false,
    diagram: 'context',
    diagramArea: null,
    sizeBy: 'layer',
    healthSeverity: 'all',
    editor: loadInitialEditor(),
    redraw: null,
    screenMode: null,
    featureTab: 'flow',
    views: loadViews(),
    hidden: new Set(),
    focus: null,
    textFilter: 'all',
    textLang: null,
    searchIndex: -1,
    areaCache: null,
  };

  function parsePayload() {
    const node = document.getElementById('atlas-data');
    if (!node) return {};
    try {
      return JSON.parse(node.textContent || '{}');
    } catch (_) {
      return {};
    }
  }

  function $(id) {
    return document.getElementById(id);
  }

  function asArray(value) {
    return Array.isArray(value) ? value : [];
  }

  function normalizeRoot(root) {
    if (typeof root !== 'string') return null;
    const trimmed = root.trim();
    if (!trimmed) return null;
    return trimmed.replace(/\\/g, '/').replace(/\/+$/, '');
  }

  function normalizeRelPath(relPath) {
    return String(relPath || '')
      .replace(/\\/g, '/')
      .replace(/^(\.\/|\/)+/, '');
  }

  function sanitizeRepositoryUrl(raw) {
    if (typeof raw !== 'string') return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    try {
      const parsed = new URL(trimmed);
      if (parsed.protocol !== 'https:') return null;
      if (!parsed.hostname) return null;
      if (parsed.username || parsed.password) return null;
      const cleanPath = parsed.pathname.replace(/\/+$/, '').replace(/\.git$/i, '');
      return 'https://' + parsed.host + cleanPath;
    } catch (_) {
      return null;
    }
  }

  function encodePathSegments(relPath) {
    return normalizeRelPath(relPath)
      .split('/')
      .filter(Boolean)
      .map(encodeURIComponent)
      .join('/');
  }

  function encodeAbsPathForScheme(absPath) {
    const normalized = String(absPath || '').replace(/\\/g, '/');
    const isWindowsDrive = /^[A-Za-z]:\//.test(normalized);
    const hasLeadingSlash = normalized.startsWith('/');
    const segments = normalized.split('/').filter(Boolean).map(function (seg, idx) {
      if (idx === 0 && isWindowsDrive && /^[A-Za-z]:$/.test(seg)) {
        return seg;
      }
      return encodeURIComponent(seg);
    });
    if (isWindowsDrive || hasLeadingSlash) {
      return '/' + segments.join('/');
    }
    return segments.join('/');
  }

  function joinAbsPath(root, relFile) {
    const rel = normalizeRelPath(relFile);
    if (!rel) return root;
    return root + '/' + rel;
  }

  function readSavedEditor() {
    try {
      return window.localStorage ? window.localStorage.getItem(STORAGE_EDITOR_KEY) : null;
    } catch (_) {
      return null;
    }
  }

  function saveEditor(value) {
    try {
      if (window.localStorage) {
        window.localStorage.setItem(STORAGE_EDITOR_KEY, value);
      }
    } catch (_) {
      // Storage may be blocked in private or sandboxed contexts.
    }
  }

  function availableEditors() {
    const options = [];
    if (PROJECT_ROOT) {
      options.push(['vscode', 'VS Code']);
      options.push(['cursor', 'Cursor']);
      options.push(['idea', 'Android Studio / IntelliJ']);
    }
    if (HAS_GITHUB) {
      options.push(['github', 'GitHub']);
    }
    options.push(['text', 'Plain text']);
    return options;
  }

  function loadInitialEditor() {
    const options = availableEditors();
    const valid = new Set(options.map(function (opt) { return opt[0]; }));
    const saved = readSavedEditor();
    if (saved && valid.has(saved)) return saved;
    if (PROJECT_ROOT) return 'vscode';
    if (HAS_GITHUB) return 'github';
    return 'text';
  }

  function buildSourceHref(file, line) {
    if (!file) return null;
    const cleanLine = Number.isInteger(line) && line > 0 ? line : null;
    if (state.editor === 'text') return null;

    if (state.editor === 'github') {
      if (!HAS_GITHUB) return null;
      const hash = cleanLine ? '#L' + cleanLine : '';
      return SAFE_REPO_URL + '/blob/' + encodeURIComponent(META.commit) + '/' + encodePathSegments(file) + hash;
    }

    if (!PROJECT_ROOT) return null;
    const absPath = joinAbsPath(PROJECT_ROOT, file);

    if (state.editor === 'vscode') {
      const suffix = cleanLine ? ':' + cleanLine : '';
      return 'vscode://file' + encodeAbsPathForScheme(absPath) + suffix;
    }
    if (state.editor === 'cursor') {
      const suffix = cleanLine ? ':' + cleanLine : '';
      return 'cursor://file' + encodeAbsPathForScheme(absPath) + suffix;
    }
    if (state.editor === 'idea') {
      const lineParam = cleanLine ? '&line=' + cleanLine : '';
      return 'idea://open?file=' + encodeURIComponent(absPath) + lineParam;
    }
    return null;
  }

  function buildRepoTreeHref() {
    if (!HAS_GITHUB) return null;
    return SAFE_REPO_URL + '/tree/' + encodeURIComponent(META.commit);
  }

  function el(tag, attrs) {
    const node = document.createElement(tag);
    const props = attrs || {};
    for (const key of Object.keys(props)) {
      const val = props[key];
      if (val == null || (val === false && !key.startsWith('aria'))) continue;
      if (key.startsWith('on') && typeof val === 'function') {
        node[key] = val;
      } else {
        node.setAttribute(key, val === true && !key.startsWith('aria') ? '' : String(val));
      }
    }
    for (let i = 2; i < arguments.length; i++) {
      appendChildValue(node, arguments[i]);
    }
    return node;
  }

  function svgEl(tag, attrs) {
    const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
    const props = attrs || {};
    for (const key of Object.keys(props)) {
      const val = props[key];
      if (val != null) {
        node.setAttribute(key, String(val));
      }
    }
    for (let i = 2; i < arguments.length; i++) {
      appendChildValue(node, arguments[i]);
    }
    return node;
  }

  function appendChildValue(parent, value) {
    if (value == null || value === false) return;
    if (Array.isArray(value)) {
      for (const item of value) {
        appendChildValue(parent, item);
      }
      return;
    }
    parent.append(value instanceof Node ? value : document.createTextNode(String(value)));
  }

  /** Appends children the way el() does: skips empty values and flattens lists. */
  function appendAll(parent, ...children) {
    children.forEach(function (child) {
      appendChildValue(parent, child);
    });
  }

  function replaceAll(parent, ...children) {
    parent.replaceChildren();
    appendAll(parent, ...children);
  }

  function makeSourceLink(file, line, customLabel) {
    const label = customLabel || (baseName(file) + (line ? ':' + line : ''));
    const href = buildSourceHref(file, line);
    if (!href) {
      return withMenu(el('span', { class: 'mono src-plain', title: file + (line ? ':' + line : '') }, label), function () { return fileMenu(file, line); });
    }
    const attrs = {
      href: href,
      class: 'mono',
      title: file + (line ? ':' + line : ''),
    };
    if (state.editor === 'github') {
      attrs.target = '_blank';
      attrs.rel = 'noopener noreferrer';
    }
    return withMenu(el('a', attrs, label), function () { return fileMenu(file, line); });
  }

  function cut(value, maxLen) {
    const text = String(value == null ? '' : value);
    return text.length > maxLen ? text.slice(0, maxLen - 1) + '…' : text;
  }

  function formatApiPath(url) {
    if (!url) return 'address built at runtime';
    return String(url)
      .replace(/^\{_?base\w*\}/i, '')
      .replace(/\{([^{}]*)\}/g, function (_, inner) {
        return '{' + inner.replace(/\(.*/, '').split('.').pop() + '}';
      })
      .replace(/=\{[^&]*/g, '=…');
  }

  function niceName(name) {
    return String(name || '')
      .replace(/(Screen|View)$/, '')
      .replace(/([a-z])([A-Z])/g, '$1 $2') || String(name || '');
  }

  function countLabel(n, singular) {
    return n + ' ' + singular + (n === 1 ? '' : 's');
  }

  function titleCase(text) {
    return String(text || '').replace(/_/g, ' ').replace(/^./, function (c) {
      return c.toUpperCase();
    });
  }

  function baseName(filePath) {
    return String(filePath || '').split('/').pop();
  }

  function softBreak(text) {
    const parts = String(text || '').split(/(?<=[_.])/);
    const out = [];
    for (let i = 0; i < parts.length; i++) {
      if (i > 0) out.push(el('wbr'));
      out.push(parts[i]);
    }
    return out;
  }

  function pct(part, total) {
    if (!total) return '–';
    if (part === total) return '100%';
    return Math.min(99, Math.round((part / total) * 100)) + '%';
  }

  function files() {
    return asArray(X.files);
  }

  function fileIndex(filePath) {
    const norm = normalizeRelPath(filePath);
    return files().findIndex(function (item) {
      return normalizeRelPath(item.f) === norm;
    });
  }

  function areaOf(filePath) {
    const idx = fileIndex(filePath);
    return idx >= 0 ? files()[idx].a : undefined;
  }

  function buildTable(headers, rows) {
    return el(
      'div',
      { class: 'scroll' },
      el(
        'table',
        {},
        el('thead', {}, el('tr', {}, headers.map(function (h) {
          return el('th', { scope: 'col' }, h);
        }))),
        el('tbody', {}, rows.map(function (row) {
          return el('tr', {}, row.map(function (cell) {
            return el('td', {}, cell);
          }));
        }))
      )
    );
  }

  function makeFilterInput(id, labelText, placeholder, onInput) {
    const input = el('input', {
      type: 'search',
      id: id,
      placeholder: placeholder,
      oninput: onInput,
    });
    const wrapper = el(
      'div',
      { class: 'field-row' },
      el('label', { for: id }, labelText),
      input
    );
    return { wrapper: wrapper, input: input };
  }

  function findingsForFile(filePath) {
    const norm = normalizeRelPath(filePath);
    return FINDINGS.filter(function (finding) {
      return asArray(finding.evidence).some(function (ev) {
        return normalizeRelPath(ev.file) === norm;
      });
    });
  }

  function findingsForArea(areaName) {
    return FINDINGS.filter(function (finding) {
      return asArray(finding.evidence).some(function (ev) {
        return areaOf(ev.file) === areaName;
      });
    });
  }

  function getAreas() {
    if (state.areaCache) return state.areaCache;
    const map = {};
    files().forEach(function (file, idx) {
      const key = file.a || 'other';
      if (!map[key]) {
        map[key] = { n: key, files: [], lines: 0, scr: 0, api: 0, st: 0, lay: {}, warn: 0 };
      }
      const entry = map[key];
      entry.files.push(idx);
      entry.lines += file.n || 0;
      entry.scr += file.s ? 1 : 0;
      entry.api += file.p || 0;
      entry.st += asArray(file.g).length;
      entry.lay[file.y] = (entry.lay[file.y] || 0) + (file.n || 0);
    });
    FINDINGS.forEach(function (finding) {
      const seenAreas = new Set();
      asArray(finding.evidence).forEach(function (ev) {
        const a = areaOf(ev.file);
        if (a && map[a] && !seenAreas.has(a)) {
          seenAreas.add(a);
          map[a].warn++;
        }
      });
    });
    state.areaCache = map;
    return map;
  }

  function layerBar(lay) {
    const total = Object.values(lay).reduce(function (a, b) { return a + b; }, 0);
    if (!total) return null;
    return el(
      'span',
      { class: 'lbar', 'aria-hidden': 'true' },
      LAYERS.map(function (layer) {
        return lay[layer]
          ? el('i', { class: 'L-' + layer, style: 'width:' + ((lay[layer] / total) * 100) + '%' })
          : null;
      })
    );
  }

  function layerLegend() {
    return el(
      'p',
      { class: 'sm legend' },
      LAYERS.map(function (layer) {
        return el('span', {}, el('i', { class: 'L-' + layer }), LAYER_NAMES[layer]);
      })
    );
  }

  function drawWires(root, svg, pairs, getEl) {
    svg.replaceChildren();
    const origin = root.getBoundingClientRect();
    pairs.forEach(function (pair) {
      const a = getEl(pair.a);
      const b = getEl(pair.b);
      if (!a || !b || a === b) return;
      const r = a.getBoundingClientRect();
      const q = b.getBoundingClientRect();
      const cx = r.left + r.width / 2 - origin.left;
      const dx = q.left + q.width / 2 - origin.left;
      let d;
      let ex;
      let ey;
      if (q.top > r.bottom - 4) {
        const y1 = r.bottom - origin.top;
        const y2 = q.top - origin.top;
        const mid = (y2 - y1) / 2;
        d = 'M' + cx + ' ' + y1 + 'C' + cx + ' ' + (y1 + mid) + ' ' + dx + ' ' + (y2 - mid) + ' ' + dx + ' ' + y2;
        ex = dx;
        ey = y2;
      } else if (q.bottom < r.top + 4) {
        const y1 = r.top - origin.top;
        const y2 = q.bottom - origin.top;
        const mid = (y1 - y2) / 2;
        d = 'M' + cx + ' ' + y1 + 'C' + cx + ' ' + (y1 - mid) + ' ' + dx + ' ' + (y2 + mid) + ' ' + dx + ' ' + y2;
        ex = dx;
        ey = y2;
      } else {
        const right = q.left > r.left;
        const x1 = (right ? r.right : r.left) - origin.left;
        const x2 = (right ? q.left : q.right) - origin.left;
        const y1 = r.top + r.height / 2 - origin.top;
        const y2 = q.top + q.height / 2 - origin.top;
        const bend = Math.max(12, Math.abs(x2 - x1) / 2) * (right ? 1 : -1);
        d = 'M' + x1 + ' ' + y1 + 'C' + (x1 + bend) + ' ' + y1 + ' ' + (x2 - bend) + ' ' + y2 + ' ' + x2 + ' ' + y2;
        ex = x2;
        ey = y2;
      }
      const stroke = pair.c || 'var(--line)';
      const width = pair.w || 1.4;
      const opacity = pair.o || 1;
      appendAll(svg, svgEl('path', {
          d: d,
          fill: 'none',
          stroke: stroke,
          'stroke-width': width,
          'stroke-dasharray': pair.dash || null,
          opacity: opacity,
        }),
        svgEl('circle', {
          cx: ex,
          cy: ey,
          r: width + 1.6,
          fill: stroke,
          opacity: opacity,
        })
      );
    });
  }

  function makeBreadcrumbs(items) {
    return el(
      'nav',
      { class: 'crumb', 'aria-label': 'Breadcrumb' },
      items.map(function (item, idx) {
        const label = item[0];
        const target = item[1];
        return [
          idx > 0 ? el('span', { 'aria-hidden': 'true' }, ' › ') : null,
          target === undefined
            ? el('b', {}, label)
            : el('button', { class: 'lnk', type: 'button', onclick: function () { zoomTo(target); } }, label),
        ];
      })
    );
  }

  function makeFileButton(index, extra) {
    const file = files()[index];
    if (!file) return el('span', { class: 'mut' }, 'unknown file');
    return el(
      'button',
      {
        class: 'lnk',
        type: 'button',
        title: 'Open ' + file.f + ' on the map',
        onclick: function () { openFileOnMap(file.f); },
      },
      baseName(file.f),
      extra
    );
  }

  function zoomTo(target, tab) {
    state.fileNotFound = null;
    state.focus = null;
    state.featureTab = tab || state.featureTab || 'flow';
    state.zoom = target;
    state.tab = 'big';
    if (target && target.startsWith('~')) {
      const idx = Number(target.slice(1));
      const file = files()[idx];
      if (file) {
        pushHash('#file=' + encodeURIComponent(file.f));
      } else {
        pushHash('#big');
      }
    } else {
      pushHash('#big' + (target ? '-' + encodeURIComponent(target) + '~' + state.featureTab : ''));
    }
    render();
    window.scrollTo(0, 0);
  }

  function openFileOnMap(relPath) {
    const norm = normalizeRelPath(relPath);
    const idx = fileIndex(norm);
    state.tab = 'big';
    if (idx >= 0) {
      state.fileNotFound = null;
      state.zoom = '~' + idx;
      pushHash('#file=' + encodeURIComponent(files()[idx].f));
    } else {
      state.fileNotFound = norm;
      state.zoom = null;
      pushHash('#file=' + encodeURIComponent(norm));
    }
    render();
    window.scrollTo(0, 0);
  }

  function navigateTab(tabName) {
    state.fileNotFound = null;
    state.zoom = null;
    state.focus = null;
    state.tab = tabName;
    pushHash('#' + tabName);
    render();
  }

  function pushHash(hash) {
    if (window.location.hash !== hash) {
      window.history.pushState(null, '', hash);
    }
  }

  /* ---------- header */
  function formatScanTime(raw) {
    if (!raw) return null;
    const date = new Date(raw);
    if (Number.isNaN(date.getTime())) return String(raw);
    try {
      return date.toLocaleString(undefined, {
        year: 'numeric',
        month: 'short',
        day: 'numeric',
        hour: '2-digit',
        minute: '2-digit',
      });
    } catch (_) {
      return date.toISOString();
    }
  }

  /* ---------- shell: sidebar, theme, menu */
  const THEME_KEY = 'flutter_atlas_theme';
  const ICONS = {
    big: 'M3 4h5v5H3zM12 3h5v4h-5zM12 12h5v5h-5zM5.5 9v5.5H12M8 5.5h4',
    map: 'M6 2.5h8a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-13a1 1 0 0 1 1-1zM9 15h2',
    flows: 'M3 5h9M3 5l2-2M3 5l2 2M17 10H8M17 10l-2-2M17 10l-2 2M3 15h9',
    state: 'M10 3a7 7 0 1 0 7 7M10 7a3 3 0 1 0 3 3M14 6l3-3',
    network: 'M10 3a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM3 10h14M10 3c-5 4.500-5 9.500 0 14M10 3c5 4.500 5 9.500 0 14',
    data: 'M4 5c0-3 12-3 12 0v10c0 3-12 3-12 0zM4 5c0 3 12 3 12 0M4 10c0 3 12 3 12 0',
    journey: 'M3 4h4v5H3zM13 11h4v5h-4zM7 6.500h4a2 2 0 0 1 2 2V11M13 11l-1.500-1.500M13 11l1.500-1.500',
    go: 'M8 5l5 5-5 5',
    texts: 'M3 5h8M7 3v2M9.500 5c0 4-3 6.500-6 7.500M5 7.500c1 2.500 3 4 5 5M11 17l3-8 3 8M12 14.500h4',
    platforms: 'M3 4h11v8H3zM6 15h4M13 8h4v9h-4z',
    packages: 'M10 2.500l6.500 3.500v8L10 17.500 3.500 14V6zM3.500 6L10 9.500 16.500 6M10 9.500v8',
    diagrams: 'M8 3h4v4H8zM3 13h4v4H3zM13 13h4v4h-4zM10 7v3M5 13v-3h10v3',
    code: 'M7 6l-4 4 4 4M13 6l4 4-4 4',
    health: 'M2.500 10H6l2-5 4 10 2-5h3.500',
    coverage: 'M10 3a7 7 0 1 0 7 7h-7zM13 3.500A7 7 0 0 1 16.500 7H13z',
    search: 'M9 3.500a5.500 5.500 0 1 0 0 11 5.500 5.500 0 0 0 0-11zM13 13l4 4',
    menu: 'M3 6h14M3 10h14M3 14h14',
    close: 'M5 5l10 10M15 5L5 15',
    plus: 'M10 4v12M4 10h12',
    minus: 'M4 10h12',
    fit: 'M3 7V3h4M13 3h4v4M17 13v4h-4M7 17H3v-4',
    light: 'M10 7a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM10 2v2M10 16v2M2 10h2M16 10h2M4.500 4.500l1.300 1.300M14.200 14.200l1.300 1.300M4.500 15.500l1.300-1.300M14.200 5.800l1.300-1.300',
    dark: 'M16.500 11.500A7 7 0 0 1 8.500 3.500a7 7 0 1 0 8 8z',
    system: 'M3 4h14v9H3zM7 16.500h6',
  };
  const NAV_GROUPS = [
    ['', ['big', 'journey', 'map', 'flows', 'texts']],
    ['Data', ['network', 'state', 'data']],
    ['Code', ['code', 'diagrams', 'packages', 'platforms']],
    ['Quality', ['health', 'coverage']],
  ];

  function icon(name) {
    return svgEl('svg', { class: 'ico', viewBox: '0 0 20 20', 'aria-hidden': 'true' },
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

  function savedTheme() {
    return document.documentElement.dataset.theme || 'system';
  }

  function setTheme(theme) {
    const root = document.documentElement;
    root.classList.add('no-motion');
    if (theme === 'system') delete root.dataset.theme;
    else root.dataset.theme = theme;
    try {
      if (theme === 'system') window.localStorage.removeItem(THEME_KEY);
      else window.localStorage.setItem(THEME_KEY, theme);
    } catch (_) {
      // Storage may be blocked in private or sandboxed contexts.
    }
    renderThemes();
    window.requestAnimationFrame(function () {
      window.requestAnimationFrame(function () { root.classList.remove('no-motion'); });
    });
  }

  function renderThemes() {
    replaceAll($('themes'), [['light', 'Light'], ['dark', 'Dark'], ['system', 'Match system']].map(function (entry) {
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
    const isMac = /Mac|iPhone|iPad/.test(window.navigator.platform || '');
    appendAll($('menu-btn'), icon('menu'));
    appendAll($('top-search'), icon('search'));
    appendAll($('find-btn'), icon('search'), el('span', {}, 'Search'), el('kbd', {}, isMac ? '⌘K' : 'Ctrl K'));
    $('menu-btn').onclick = function () { setMenu(!document.body.classList.contains('menu-open')); };
    $('scrim').onclick = function () { setMenu(false); };
    renderThemes();
  }

  function renderHeader() {
    const titleText = META.name || D.name || 'Flutter project map';
    $('project-title').textContent = titleText;
    $('project-title').title = titleText;
    $('top-title').textContent = titleText;
    document.title = titleText + ' — Flutter project map';

    const meta = [];
    if (META.commit) {
      const shortCommit = String(META.commit).slice(0, 7);
      const treeHref = buildRepoTreeHref();
      meta.push(treeHref
        ? el('a', { href: treeHref, target: '_blank', rel: 'noopener noreferrer', class: 'mono' }, shortCommit)
        : el('span', { class: 'mono' }, shortCommit));
      if (META.dirty) meta.push(' + uncommitted changes');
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

    replaceAll($('nav'), NAV_GROUPS.map(function (group) {
      return el('div', { class: 'nav-group' },
        group[0] ? el('p', {}, group[0]) : null,
        group[1].map(function (key) {
          const count = tabCount(key);
          return el('button', {
            type: 'button',
            'aria-current': key === state.tab ? 'page' : null,
            onclick: function () { setMenu(false); navigateTab(key); window.scrollTo(0, 0); },
          }, icon(key), el('span', {}, tabLabel(key)), count ? el('small', {}, count.toLocaleString()) : null);
        }));
    }));
  }

  /* ---------- canvas: one pan and zoom map used by every map view */
  const HEAD_H = 34;
  const VIEWS_KEY = 'flutter_atlas_views';
  const VIEW_MODES = [['columns', 'Columns'], ['graph', 'Graph'], ['list', 'List']];
  const SPACINGS = [['0.6', 'Tight'], ['1', 'Normal'], ['1.8', 'Wide']];

  function loadViews() {
    try {
      const saved = JSON.parse(window.localStorage.getItem(VIEWS_KEY) || '{}');
      return saved && typeof saved === 'object' ? saved : {};
    } catch (_) {
      return {};
    }
  }

  function saveView(id, change) {
    state.views[id] = Object.assign({}, state.views[id], change);
    try {
      window.localStorage.setItem(VIEWS_KEY, JSON.stringify(state.views));
    } catch (_) {
      // Storage may be blocked in private or sandboxed contexts.
    }
  }

  /** Places every column's cards, picking the row count that best fills the view. */
  function layoutColumns(columns, viewW, viewH, card, gap) {
    let best = null;
    const gapY = 14 * gap;
    const gapX = 22 * gap;
    const gapGroup = 96 * gap;
    const longest = Math.max.apply(null, columns.map(function (c) { return c.items.length; }));
    for (let rows = card.h > 100 ? 1 : 3; rows <= Math.max(3, longest); rows++) {
      const pos = {};
      const heads = [];
      let x = 0;
      let bottom = 0;
      columns.forEach(function (column) {
        const subCols = Math.ceil(column.items.length / rows);
        const width = subCols * card.w + (subCols - 1) * gapX;
        const head = { x: x, y: 0, w: width, title: column.title, note: column.items.length, color: column.color, frame: column.frame };
        heads.push(head);
        let y = HEAD_H;
        column.items.forEach(function (item, i) {
          if (i % rows === 0) y = HEAD_H;
          const h = item.h || card.h;
          pos[item.key] = { x: x + Math.floor(i / rows) * (card.w + gapX), y: y, h: h };
          y += h + gapY;
          head.bottom = Math.max(head.bottom || 0, y - gapY);
          bottom = Math.max(bottom, head.bottom);
        });
        x += width + gapGroup;
      });
      const layout = { pos: pos, heads: heads, w: x - gapGroup, h: bottom };
      layout.fit = Math.min(viewW / layout.w, viewH / layout.h);
      if (!best || layout.fit > best.fit) best = layout;
    }
    return best;
  }

  /**
   * Places connected cards near each other, and the rest in a labelled grid
   * below. The same input always gives the same picture.
   */
  function layoutGraph(columns, edges, card, gap) {
    const all = columns.reduce(function (list, c) { return list.concat(c.items); }, []);
    const degree = {};
    edges.forEach(function (e) {
      degree[e.a] = (degree[e.a] || 0) + 1;
      degree[e.b] = (degree[e.b] || 0) + 1;
    });
    const linked = all.filter(function (item) { return degree[item.key]; })
      .sort(function (a, b) { return degree[b.key] - degree[a.key]; });
    const alone = all.filter(function (item) { return !degree[item.key]; });
    const stepX = card.w + 40 * gap;
    const stepY = card.h + 52 * gap;
    const nodes = linked.map(function (item, i) {
      const angle = i * 2.39996;
      const radius = Math.sqrt(i) * 0.95;
      return { key: item.key, x: Math.cos(angle) * radius, y: Math.sin(angle) * radius };
    });
    const at = Object.fromEntries(nodes.map(function (n, i) { return [n.key, i]; }));
    const springs = [];
    const seen = new Set();
    edges.forEach(function (e) {
      const id = [e.a, e.b].sort().join('|');
      if (!seen.has(id)) springs.push([at[e.a], at[e.b]]);
      seen.add(id);
    });
    // Distances are in cards, so wide cards spread the same way as small ones.
    const rounds = nodes.length > 160 ? 140 : 260;
    for (let round = 0; round < rounds; round++) {
      const heat = 0.5 * (1 - round / rounds) + 0.02;
      const move = nodes.map(function (n) { return { x: -n.x * 0.05, y: -n.y * 0.075 }; });
      for (let i = 0; i < nodes.length; i++) {
        for (let j = i + 1; j < nodes.length; j++) {
          const dx = nodes[i].x - nodes[j].x || 0.01 * (i - j);
          const dy = nodes[i].y - nodes[j].y || 0.01;
          const dist2 = dx * dx + dy * dy;
          if (dist2 > 16) continue;
          const push = 0.22 / (dist2 + 0.05);
          move[i].x += dx * push; move[i].y += dy * push;
          move[j].x -= dx * push; move[j].y -= dy * push;
        }
      }
      springs.forEach(function (s) {
        const dx = nodes[s[1]].x - nodes[s[0]].x;
        const dy = nodes[s[1]].y - nodes[s[0]].y;
        const dist = Math.hypot(dx, dy) || 0.01;
        const pull = (dist - 1.1) * 0.12 / dist;
        move[s[0]].x += dx * pull; move[s[0]].y += dy * pull;
        move[s[1]].x -= dx * pull; move[s[1]].y -= dy * pull;
      });
      nodes.forEach(function (n, i) {
        const size = Math.hypot(move[i].x, move[i].y) || 1;
        const limit = Math.min(size, heat) / size;
        n.x += move[i].x * limit;
        n.y += move[i].y * limit;
      });
    }
    // Push overlapping cards apart along the shorter way out.
    for (let round = 0; round < 120; round++) {
      let clash = false;
      for (let i = 0; i < nodes.length; i++) {
        for (let j = i + 1; j < nodes.length; j++) {
          const dx = nodes[i].x - nodes[j].x;
          const dy = nodes[i].y - nodes[j].y;
          const ox = 1 - Math.abs(dx);
          const oy = 1 - Math.abs(dy);
          if (ox <= 0.001 || oy <= 0.001) continue;
          clash = true;
          if (ox * stepX < oy * stepY) {
            const half = (dx >= 0 ? ox : -ox) / 2;
            nodes[i].x += half; nodes[j].x -= half;
          } else {
            const half = (dy >= 0 ? oy : -oy) / 2;
            nodes[i].y += half; nodes[j].y -= half;
          }
        }
      }
      if (!clash) break;
    }
    const minX = Math.min.apply(null, nodes.map(function (n) { return n.x; }).concat([0]));
    const minY = Math.min.apply(null, nodes.map(function (n) { return n.y; }).concat([0]));
    const pos = {};
    let width = 0;
    let bottom = 0;
    nodes.forEach(function (n) {
      pos[n.key] = { x: (n.x - minX) * stepX, y: (n.y - minY) * stepY };
      width = Math.max(width, pos[n.key].x + card.w);
      bottom = Math.max(bottom, pos[n.key].y + card.h);
    });
    const heads = [];
    if (alone.length) {
      const top = bottom ? bottom + 70 : 0;
      const perRow = Math.max(4, Math.round((width || 1200) / (card.w + 16)));
      heads.push({ x: 0, y: top, w: 400, title: 'No connection found', note: alone.length });
      alone.forEach(function (item, i) {
        pos[item.key] = { x: (i % perRow) * (card.w + 16), y: top + HEAD_H + Math.floor(i / perRow) * (card.h + 14) };
        width = Math.max(width, pos[item.key].x + card.w);
        bottom = Math.max(bottom, pos[item.key].y + card.h);
      });
    }
    return { pos: pos, heads: heads, w: width, h: bottom };
  }

  /** Orders each column by the average place of its neighbours, so lines cross less. */
  function untangle(columns, edges) {
    const near = {};
    edges.forEach(function (e) {
      (near[e.a] = near[e.a] || []).push(e.b);
      (near[e.b] = near[e.b] || []).push(e.a);
    });
    for (let round = 0; round < 4; round++) {
      const place = {};
      columns.forEach(function (c) {
        c.items.forEach(function (item, i) { place[item.key] = i / c.items.length; });
      });
      columns.forEach(function (c) {
        const score = new Map(c.items.map(function (item, i) {
          const list = asArray(near[item.key]).filter(function (k) { return place[k] != null; });
          const sum = list.reduce(function (total, k) { return total + place[k]; }, 0);
          return [item, list.length ? sum / list.length : 0.5 + i / 1000];
        }));
        c.items.sort(function (p, q) { return score.get(p) - score.get(q); });
      });
    }
  }

  /** Line between two cards in columns: leaves one side, enters the facing side. */
  function columnPath(p, q, card) {
    const y1 = p.y + Math.min((p.h || card.h) / 2, 60);
    const y2 = q.y + Math.min((q.h || card.h) / 2, 60);
    const curve = function (x1, x2, bend1, bend2) {
      return { d: 'M' + x1 + ' ' + y1 + 'C' + bend1 + ' ' + y1 + ' ' + bend2 + ' ' + y2 + ' ' + x2 + ' ' + y2, x: (x1 + x2 + bend1 + bend2) / 4, y: (y1 + y2) / 2 };
    };
    if (q.x >= p.x + card.w) {
      const x1 = p.x + card.w;
      const bend = Math.max(24, (q.x - x1) / 2);
      return curve(x1, q.x - 2, x1 + bend, q.x - bend);
    }
    if (q.x + card.w <= p.x) {
      const x2 = q.x + card.w;
      const bend = Math.max(24, (p.x - x2) / 2);
      return curve(p.x, x2 + 2, p.x - bend, x2 + bend);
    }
    const x = p.x + card.w;
    return curve(x, x + 2, x + 34, x + 34);
  }

  /** Straight line between the edges of two cards. */
  function directPath(p, q, card) {
    const ax = p.x + card.w / 2;
    const ay = p.y + card.h / 2;
    const bx = q.x + card.w / 2;
    const by = q.y + card.h / 2;
    const dx = bx - ax;
    const dy = by - ay;
    const reach = Math.min((card.w / 2 + 3) / (Math.abs(dx) || 0.01), (card.h / 2 + 3) / (Math.abs(dy) || 0.01), 0.5);
    const x1 = ax + dx * reach;
    const y1 = ay + dy * reach;
    const x2 = bx - dx * reach;
    const y2 = by - dy * reach;
    return { d: 'M' + x1 + ' ' + y1 + 'L' + x2 + ' ' + y2, x: (x1 + x2) / 2, y: (y1 + y2) / 2 };
  }

  /**
   * Draws a map. `opts`: id (remembers mode and spacing), columns
   * [{title, items:[{key,title,sub,color,warn,dashed,open}]}], edges [{a,b,n,label}],
   * tools, overview() and details(key) for the side panel, menu(key) for
   * right-click, card {w,h} and render(item) for bigger cards.
   */
  function drawCanvas(main, opts) {
    const saved = Object.assign({ mode: opts.mode || 'columns', gap: '1' }, state.views[opts.id]);
    const gapSize = Number(saved.gap) || 1;
    const cardSize = opts.card || { w: 200, h: 54 };
    const allItems = {};
    opts.columns.forEach(function (c) { c.items.forEach(function (item) { allItems[item.key] = item; }); });
    const everyEdge = opts.edges.filter(function (e) { return allItems[e.a] && allItems[e.b] && e.a !== e.b; });
    if (state.focus && !allItems[state.focus]) state.focus = null;
    const kept = new Set(Object.keys(allItems).filter(function (k) { return !state.hidden.has(opts.id + ':' + k); }));
    const hiddenCount = Object.keys(allItems).length - kept.size;
    if (state.focus) {
      const near = new Set([state.focus]);
      everyEdge.forEach(function (e) {
        if (e.a === state.focus) near.add(e.b);
        if (e.b === state.focus) near.add(e.a);
      });
      kept.forEach(function (k) { if (!near.has(k)) kept.delete(k); });
    }
    const columns = opts.columns.map(function (c) {
      return Object.assign({}, c, { items: c.items.filter(function (item) { return kept.has(item.key); }) });
    }).filter(function (c) { return c.items.length; });
    const items = {};
    columns.forEach(function (c) { c.items.forEach(function (item) { items[item.key] = item; }); });
    const edges = everyEdge.filter(function (e) { return items[e.a] && items[e.b]; });
    if (opts.untangle && saved.mode === 'columns') untangle(columns, edges);

    const svg = svgEl('svg', { 'aria-hidden': 'true' });
    const world = el('div', { class: 'world' }, svg);
    const view = el('div', { class: 'cv', role: 'group', 'aria-label': opts.label }, world);
    const inspector = el('aside', { class: 'insp', 'aria-label': 'Details', 'aria-live': 'polite' });
    const cards = {};
    const cam = { x: 0, y: 0, k: 1 };
    let selected = null;
    let layout = null;
    let moved = false;

    const setView = function (change) { saveView(opts.id, change); state.keepSelected = selected; render(); };
    const isNarrow = function () { return window.innerWidth <= 820; };
    const applyCamera = function (smooth) {
      world.classList.toggle('smooth', Boolean(smooth));
      world.style.transform = 'translate(' + cam.x + 'px,' + cam.y + 'px) scale(' + cam.k + ')';
      view.style.backgroundPosition = cam.x + 'px ' + cam.y + 'px';
      view.classList.toggle('far', cam.k < 0.5);
    };
    const zoomAt = function (factor, cx, cy, smooth) {
      const k = Math.min(2.5, Math.max(0.12, cam.k * factor));
      cam.x = cx - (cx - cam.x) * (k / cam.k);
      cam.y = cy - (cy - cam.y) * (k / cam.k);
      cam.k = k;
      applyCamera(smooth);
    };
    const freeArea = function () {
      const side = isNarrow() ? 0 : 356;
      return { w: Math.max(200, view.clientWidth - side - 48), h: Math.max(200, view.clientHeight - 100) };
    };
    const fit = function (smooth, whole) {
      const free = freeArea();
      const floor = whole ? 0.12 : saved.mode === 'graph' ? 0.75 : 0.72; // Start readable; the fit button shows everything.
      cam.k = Math.min(1.1, Math.max(floor, Math.min(free.w / layout.w, free.h / layout.h)));
      cam.x = 24 + (saved.mode === 'graph' ? (free.w - layout.w * cam.k) / 2 : Math.max(0, (free.w - layout.w * cam.k) / 2));
      const top = stage.querySelector('.cv-top').offsetHeight + 30;
      cam.y = saved.mode === 'graph' ? Math.min(top, 60 + (free.h - layout.h * cam.k) / 2) : top;
      applyCamera(smooth);
    };
    const reveal = function (key) {
      const p = layout.pos[key];
      const free = freeArea();
      const sx = p.x * cam.k + cam.x;
      const sy = p.y * cam.k + cam.y;
      if (sx >= 8 && sy >= 60 && sx + cardSize.w * cam.k <= free.w + 32 && sy + cardSize.h * cam.k <= view.clientHeight - 16) return;
      cam.x = 24 + free.w / 2 - (p.x + cardSize.w / 2) * cam.k;
      cam.y = 60 + free.h / 2 - (p.y + cardSize.h / 2) * cam.k;
      applyCamera(true);
    };

    const quiet = edges.slice().sort(function (a, b) { return (b.n || 1) - (a.n || 1); }).slice(0, opts.maxEdges || 120);
    const heaviest = quiet.length ? quiet[0].n || 1 : 1;
    const drawEdges = function (key) {
      const seen = new Set();
      const labels = [];
      const pathOf = saved.mode === 'graph' ? directPath : columnPath;
      const line = function (e, kind) {
        const id = e.a + '|' + e.b;
        if (seen.has(id)) return;
        seen.add(id);
        const path = pathOf(layout.pos[e.a], layout.pos[e.b], cardSize);
        const width = kind === 'quiet' ? 1.1 + 1.6 * Math.sqrt((e.n || 1) / heaviest) * (heaviest > 1 ? 1 : 0) : 2;
        appendAll(svg, svgEl('path', { d: path.d, class: 'e ' + kind, 'stroke-width': width, 'marker-end': 'url(#arrow-' + kind + ')' }));
        if (e.label && (kind !== 'quiet' || opts.showLabels) && (saved.mode === 'graph' || !Object.values(layout.pos).some(function (p) {
          const half = 10 + 3.2 * Math.min(28, e.label.length);
          return path.x > p.x - half && path.x < p.x + cardSize.w + half && path.y > p.y - 10 && path.y < p.y + (p.h || cardSize.h) + 10;
        }))) labels.push([path, e.label]);
      };
      const marker = function (name) {
        return svgEl('marker', { id: 'arrow-' + name, class: name, viewBox: '0 0 8 8', refX: 7, refY: 4, markerWidth: 9, markerHeight: 9, orient: 'auto', markerUnits: 'userSpaceOnUse' },
          svgEl('path', { d: 'M0 0L8 4L0 8z' }));
      };
      replaceAll(svg, svgEl('defs', {}, marker('out'), marker('in'), marker('quiet')));
      if (key) {
        edges.forEach(function (e) {
          if (e.a === key) line(e, 'out');
          else if (e.b === key) line(e, 'in');
        });
      } else {
        // A card that opens most of a framed group gets one line to the frame.
        const bundled = new Set();
        if (saved.mode === 'columns') {
          columns.forEach(function (c, i) {
            if (!c.frame) return;
            const inside = new Set(c.items.map(function (item) { return item.key; }));
            const leaving = {};
            quiet.forEach(function (e) { if (inside.has(e.a) && !inside.has(e.b)) leaving[e.b] = (leaving[e.b] || 0) + 1; });
            Object.keys(leaving).filter(function (k) { return leaving[k] > 2; }).forEach(function (k) {
              quiet.forEach(function (e) { if (e.b === k && inside.has(e.a)) bundled.add(e); });
              const to = layout.pos[k];
              const middle = to.y + Math.min((to.h || cardSize.h) / 2, 60);
              const path = columnPath({ x: layout.heads[i].x + layout.heads[i].w + 14 - cardSize.w, y: middle - 60, h: 120 }, to, cardSize);
              appendAll(svg, svgEl('path', { d: path.d, class: 'e quiet', 'stroke-width': 2, 'marker-end': 'url(#arrow-quiet)' }));
            });
            const counts = {};
            quiet.forEach(function (e) { if (inside.has(e.b) && !inside.has(e.a)) counts[e.a] = (counts[e.a] || 0) + 1; });
            Object.keys(counts).filter(function (k) { return counts[k] > 3; }).forEach(function (k) {
              quiet.forEach(function (e) { if (e.a === k && inside.has(e.b)) bundled.add(e); });
              const from = layout.pos[k];
              const middle = from.y + (from.h || cardSize.h) / 2;
              const path = columnPath(from, { x: layout.heads[i].x - 14, y: middle - 60, h: 120 }, cardSize);
              appendAll(svg, svgEl('path', { d: path.d, class: 'e quiet', 'stroke-width': 2, 'marker-end': 'url(#arrow-quiet)' }));
            });
          });
        }
        quiet.forEach(function (e) { if (!bundled.has(e)) line(e, 'quiet'); });
      }
      if (labels.length > 12) labels.length = 0; // Too many words hide the map; the panel lists them.
      world.querySelectorAll('.e-label').forEach(function (n) { n.remove(); });
      appendAll(world, labels.map(function (l) {
        return el('span', { class: 'e-label', dir: 'auto', style: 'left:' + l[0].x + 'px;top:' + l[0].y + 'px' }, cut(l[1], 28));
      }));
    };

    const panel = function (key) {
      const close = key
        ? el('button', { type: 'button', class: 'icon-btn insp-x', 'aria-label': 'Close details', onclick: function () { select(null); } }, icon('close'))
        : null;
      inspector.classList.toggle('idle', !key);
      replaceAll(inspector, close, key ? opts.details(key, select) : opts.overview(select));
      inspector.scrollTop = 0;
    };
    const select = function (key) {
      if (key && !items[key]) return false;
      selected = key;
      const near = new Set([key]);
      edges.forEach(function (e) {
        if (e.a === key) near.add(e.b);
        if (e.b === key) near.add(e.a);
      });
      view.classList.toggle('picked', Boolean(key));
      Object.keys(cards).forEach(function (k) {
        cards[k].classList.toggle('near', Boolean(key) && near.has(k));
        cards[k].setAttribute('aria-pressed', k === key ? 'true' : 'false');
      });
      if (layout) drawEdges(key);
      panel(key);
      if (key && layout) reveal(key);
      if (opts.onSelect) opts.onSelect(key);
      return true;
    };
    const press = function (item, ev) {
      if (moved) return;
      const direct = item.instant || (item.open && (selected === item.key || (ev && ev.target.closest && ev.target.closest('.go'))));
      if (direct) item.open();
      else select(item.key);
    };
    const itemMenu = function (item) {
      if (item.instant) return [];
      return asArray(opts.menu ? opts.menu(item.key) : null).concat([
        null,
        ['Show only its connections', function () { state.focus = item.key; state.keepSelected = item.key; render(); }],
        ['Hide from this map', function () { state.hidden.add(opts.id + ':' + item.key); render(); }],
      ]);
    };

    const build = function () {
      const free = freeArea();
      layout = saved.mode === 'graph'
        ? layoutGraph(columns, edges, cardSize, gapSize)
        : layoutColumns(columns, free.w, free.h, cardSize, gapSize);
      svg.setAttribute('width', layout.w + 80);
      svg.setAttribute('height', layout.h + 40);
      replaceAll(world, svg,
        layout.heads.filter(function (h) { return h.frame; }).map(function (h) {
          return el('div', { class: 'frame', style: 'left:' + (h.x - 14) + 'px;top:' + (HEAD_H - 14) + 'px;width:' + (h.w + 28) + 'px;height:' + (h.bottom - HEAD_H + 28) + 'px' });
        }),
        layout.heads.map(function (h) {
          return el('div', { class: 'col-h', style: 'left:' + h.x + 'px;top:' + h.y + 'px;width:' + h.w + 'px' },
            h.color ? el('i', { class: 'dot ' + h.color }) : null, el('b', {}, h.title), el('span', {}, h.note));
        }),
        columns.map(function (c) {
          return c.items.map(function (item) {
            const p = layout.pos[item.key];
            const big = opts.render && opts.render(item);
            const card = el('button', {
              type: 'button',
              class: 'node' + (item.dashed ? ' dashed' : '') + (big ? ' big-card' : item.title.length > (item.warn || item.open ? 16 : 23) ? ' long' : ''),
              style: 'left:' + p.x + 'px;top:' + p.y + 'px;width:' + cardSize.w + 'px;height:' + (p.h || cardSize.h) + 'px',
              'aria-pressed': 'false',
              onclick: function (ev) { press(item, ev); },
              onmouseenter: function () { if (!selected) drawEdges(item.key); },
              onmouseleave: function () { if (!selected) drawEdges(null); },
              onfocus: function () { if (card.matches(':focus-visible')) reveal(item.key); },
            },
            big || [
              el('i', { class: 'dot ' + (item.color || '') }),
              el('span', { class: 'node-t' }, el('b', {}, softBreak(item.title)), el('span', {}, item.sub || '')),
              item.warn ? el('em', { title: item.warn + ' to check' }, item.warn) : null,
              item.open && !item.instant ? el('span', { class: 'go', title: 'Open' }, icon('go')) : null,
            ]);
            cards[item.key] = card;
            return withMenu(card, function () { return itemMenu(item); });
          });
        }));
    };

    const listView = function () {
      const incoming = {};
      const outgoing = {};
      edges.forEach(function (e) {
        outgoing[e.a] = (outgoing[e.a] || 0) + 1;
        incoming[e.b] = (incoming[e.b] || 0) + 1;
      });
      return el('div', { class: 'cv-list' }, columns.map(function (c) {
        return el('section', {}, el('h3', {}, c.title, el('small', { class: 'mut' }, ' ' + c.items.length)),
          el('table', {},
            el('thead', {}, el('tr', {}, ['Name', 'Contains', 'Goes to', 'Reached from'].map(function (h) { return el('th', { scope: 'col' }, h); }))),
            el('tbody', {}, c.items.map(function (item) {
              const row = el('tr', {},
                el('td', {}, el('button', { type: 'button', class: 'lnk', 'aria-pressed': 'false', onclick: function (ev) { press(item, ev); } }, item.title)),
                el('td', { class: 'mut' }, item.sub || ''),
                el('td', {}, outgoing[item.key] || el('span', { class: 'mut' }, '–')),
                el('td', {}, incoming[item.key] || el('span', { class: 'mut' }, '–')));
              cards[item.key] = row.querySelector('button');
              return withMenu(row, function () { return itemMenu(item); });
            }))));
      }));
    };

    const pointers = new Map();
    let pinch = 0;
    view.onpointerdown = function (ev) {
      if (ev.button > 0) return;
      moved = false;
      pointers.set(ev.pointerId, { x: ev.clientX, y: ev.clientY, sx: ev.clientX, sy: ev.clientY });
      pinch = 0;
    };
    view.onpointermove = function (ev) {
      const p = pointers.get(ev.pointerId);
      if (!p) return;
      const dx = ev.clientX - p.x;
      const dy = ev.clientY - p.y;
      if (!moved && Math.hypot(ev.clientX - p.sx, ev.clientY - p.sy) < 5) return;
      if (!moved) {
        moved = true;
        view.setPointerCapture(ev.pointerId);
        view.classList.add('drag');
      }
      p.x = ev.clientX;
      p.y = ev.clientY;
      if (pointers.size === 2) {
        const two = Array.from(pointers.values());
        const dist = Math.hypot(two[0].x - two[1].x, two[0].y - two[1].y);
        const box = view.getBoundingClientRect();
        if (pinch) zoomAt(dist / pinch, (two[0].x + two[1].x) / 2 - box.left, (two[0].y + two[1].y) / 2 - box.top);
        pinch = dist;
        return;
      }
      cam.x += dx;
      cam.y += dy;
      applyCamera();
    };
    const release = function (ev) {
      pointers.delete(ev.pointerId);
      pinch = 0;
      view.classList.remove('drag');
    };
    view.onpointerup = release;
    view.onpointercancel = release;
    view.onclick = function (ev) {
      if (!moved && selected && !ev.target.closest('.node')) select(null);
      moved = false;
    };
    view.addEventListener('wheel', function (ev) {
      ev.preventDefault();
      if (ev.ctrlKey || ev.metaKey) {
        const box = view.getBoundingClientRect();
        zoomAt(Math.exp(-ev.deltaY * 0.01), ev.clientX - box.left, ev.clientY - box.top);
      } else {
        cam.x -= ev.deltaX;
        cam.y -= ev.deltaY;
        applyCamera();
      }
    }, { passive: false });
    view.onscroll = function () { view.scrollTop = 0; view.scrollLeft = 0; };
    const middleZoom = function (factor) { zoomAt(factor, freeArea().w / 2, view.clientHeight / 2, true); };
    const isList = saved.mode === 'list';
    const showHidden = function () {
      Array.from(state.hidden).forEach(function (k) { if (k.startsWith(opts.id + ':')) state.hidden.delete(k); });
      render();
    };
    const canvasMenu = function () {
      return [
        isList ? undefined : ['Fit everything on screen', function () { fit(true, true); }],
        null,
      ].concat(VIEW_MODES.filter(function (m) { return m[0] !== saved.mode; }).map(function (m) {
        return ['Show as ' + m[1].toLowerCase(), function () { setView({ mode: m[0] }); }];
      }), [
        null,
        isList ? undefined : ['Spacing: ' + (saved.gap === '1.8' ? 'normal' : 'wide'), function () { setView({ gap: saved.gap === '1.8' ? '1' : '1.8' }); }],
        state.focus ? ['Show everything again', function () { state.focus = null; render(); }] : undefined,
        hiddenCount ? ['Show ' + hiddenCount + ' hidden', showHidden] : undefined,
      ]);
    };
    withMenu(view, canvasMenu);

    const body = isList ? listView() : view;
    const stage = el('div', {
      class: 'stage' + (isList ? ' as-list' : ''),
      onkeydown: function (ev) {
        if (ev.key === 'Escape' && selected) select(null);
        else if (isList || ev.target.closest('input,select')) return;
        else if (ev.key === '+' || ev.key === '=') middleZoom(1.25);
        else if (ev.key === '-') middleZoom(0.8);
        else if (ev.key === '0') fit(true, true);
      },
    },
    body,
    el('div', { class: 'cv-top' },
      opts.tools,
      state.focus ? el('button', { type: 'button', class: 'pill on', onclick: function () { state.focus = null; render(); } }, 'Only ' + allItems[state.focus].title, icon('close')) : null,
      hiddenCount ? el('button', { type: 'button', class: 'pill', onclick: showHidden }, 'Show ' + hiddenCount + ' hidden') : null),
    el('div', { class: 'cv-bottom' },
      segmented('View', VIEW_MODES, saved.mode, function (mode) { setView({ mode: mode }); }),
      isList ? null : segmented('Spacing', SPACINGS, saved.gap, function (gap) { setView({ gap: gap }); }),
      isList ? null : el('div', { class: 'cv-zoom', role: 'group', 'aria-label': 'Zoom' },
        el('button', { type: 'button', 'aria-label': 'Zoom out', onclick: function () { middleZoom(0.8); } }, icon('minus')),
        el('button', { type: 'button', 'aria-label': 'Zoom in', onclick: function () { middleZoom(1.25); } }, icon('plus')),
        el('button', { type: 'button', 'aria-label': 'Fit the whole map', title: 'Fit', onclick: function () { fit(true, true); } }, icon('fit')))),
    inspector);
    main.classList.add('bleed');
    appendAll(main, stage);
    if (!isList) {
      build();
      fit();
    }
    const wanted = state.keepSelected || opts.selected;
    state.keepSelected = null;
    if (!wanted || !select(wanted)) {
      if (layout) drawEdges(null);
      panel(null);
    }
    state.redraw = isList ? null : function () {
      build();
      fit();
      select(selected);
    };
  }

  /* ---------- right-click menus */
  const MENUS = new WeakMap();

  function withMenu(node, entries) {
    MENUS.set(node, entries);
    return node;
  }

  function setupMenus() {
    const menu = el('div', { class: 'ctx', role: 'menu', hidden: true });
    let opener = null;
    const close = function (refocus) {
      if (menu.hidden) return;
      menu.hidden = true;
      if (refocus && opener && opener.isConnected) opener.focus();
    };
    document.body.append(menu);
    document.addEventListener('contextmenu', function (ev) {
      if (ev.shiftKey || String(window.getSelection())) return; // Leave the browser's own menu.
      let node = ev.target;
      while (node && !MENUS.has(node)) node = node.parentElement;
      close();
      if (!node) return;
      const entries = tidyMenu(MENUS.get(node)());
      if (!entries.length) return;
      ev.preventDefault();
      opener = document.activeElement;
      replaceAll(menu, entries.map(function (entry) {
        return entry === null
          ? el('hr')
          : el('button', { type: 'button', role: 'menuitem', tabindex: '-1', onclick: function () { close(true); entry[1](); } }, entry[0]);
      }));
      menu.hidden = false;
      const at = ev.clientX || ev.clientY ? { x: ev.clientX, y: ev.clientY } : { x: node.getBoundingClientRect().left, y: node.getBoundingClientRect().bottom };
      menu.style.left = Math.max(8, Math.min(at.x, window.innerWidth - menu.offsetWidth - 8)) + 'px';
      menu.style.top = Math.max(8, Math.min(at.y, window.innerHeight - menu.offsetHeight - 8)) + 'px';
      menu.querySelector('button').focus();
    });
    menu.onkeydown = function (ev) {
      const list = Array.from(menu.querySelectorAll('button'));
      const at = list.indexOf(document.activeElement);
      if (ev.key === 'ArrowDown') list[(at + 1) % list.length].focus();
      else if (ev.key === 'ArrowUp') list[(at - 1 + list.length) % list.length].focus();
      else if (ev.key === 'Escape') close(true);
      else if (ev.key === 'Tab') { ev.preventDefault(); close(true); return; }
      else return;
      ev.preventDefault();
      ev.stopPropagation();
    };
    document.addEventListener('pointerdown', function (ev) { if (!menu.contains(ev.target)) close(); });
    document.addEventListener('wheel', function () { close(); }, { passive: true });
    window.addEventListener('blur', function () { close(); });
  }

  /** Drops missing entries and separators that separate nothing. */
  function tidyMenu(entries) {
    return entries.filter(function (e) { return e !== undefined; }).filter(function (e, i, list) {
      return e !== null || (i > 0 && i < list.length - 1 && list[i - 1] !== null);
    });
  }

  function copyText(text, what) {
    const done = function () { toast(what + ' copied'); };
    const byHand = function () {
      const area = el('textarea', { style: 'position:fixed;opacity:0' });
      area.value = text;
      document.body.append(area);
      area.select();
      const ok = document.execCommand('copy');
      area.remove();
      if (ok) done();
      else toast('Copying is blocked by this browser');
    };
    if (window.navigator.clipboard && window.isSecureContext) window.navigator.clipboard.writeText(text).then(done, byHand);
    else byHand();
  }

  function toast(message) {
    let node = $('toast');
    if (!node) {
      node = el('div', { id: 'toast', role: 'status' });
      document.body.append(node);
    }
    node.textContent = message;
    node.classList.add('on');
    window.clearTimeout(state.toastTimer);
    state.toastTimer = window.setTimeout(function () { node.classList.remove('on'); }, 1800);
  }

  function fileMenu(file, line) {
    const href = buildSourceHref(file, line);
    const place = file + (line ? ':' + line : '');
    return [
      href ? ['Open in the editor', function () { window.location.href = href; }] : undefined,
      fileIndex(file) >= 0 ? ['Show file details', function () { openFileOnMap(file); }] : undefined,
      areaOf(file) ? ['Go to the feature ' + titleCase(areaOf(file)), function () { zoomTo(areaOf(file)); }] : undefined,
      null,
      ['Copy path', function () { copyText(place, 'Path'); }],
      ['Copy as a question for AI', function () { copyText('In ' + (META.name || 'this Flutter project') + ', explain what ' + place + ' does and what depends on it.', 'Question'); }],
    ];
  }

  function screenMenu(scr) {
    const area = areaOf(scr.f);
    const lines = function () {
      const out = asArray(D.edges).filter(function (e) { return e.a === scr.id; }).map(function (e) { return e.b + ' (' + e.f + ':' + e.l + ')'; });
      return 'Page ' + scr.id + ' (' + scr.f + ':' + scr.l + ')\nOpens: ' + (out.join(', ') || 'nothing found') +
        '\nState: ' + (asArray(scr.logic).join(', ') || 'none found') + '\nAPI: ' + (asArray(scr.api).join(', ') || 'none found') +
        '\nTexts: ' + textsOfScreen(scr).slice(0, 12).map(function (t) { return mainText(t.item); }).join(' | ');
    };
    return [
      area && !(state.tab === 'big' && state.zoom === area) ? ['Go to the feature ' + titleCase(area), function () { zoomTo(area, 'flow'); }] : undefined,
      state.tab !== 'map' ? ['Show among all screens', function () { openScreen(scr.id); }] : undefined,
    ].concat(fileMenu(scr.f, scr.l).filter(function (e) { return !e || !e[0].startsWith('Go to'); }), [
      ['Copy page summary', function () { copyText(lines(), 'Summary'); }],
    ]);
  }

  /* ---------- side panel parts */
  function statList(pairs) {
    return el('dl', { class: 'stats' }, pairs.filter(function (p) { return p && p[1]; }).map(function (p) {
      return el('div', {}, el('dt', {}, p[0]), el('dd', {}, Number(p[1]).toLocaleString()));
    }));
  }

  function panelSection(title, rows, limit) {
    if (!rows.length) return null;
    const max = limit || 8;
    const list = el('ul', {}, rows.slice(0, max).map(function (row) { return el('li', {}, row); }));
    const more = rows.length > max
      ? el('button', { type: 'button', class: 'more', onclick: function () {
          appendAll(list, rows.slice(max).map(function (row) { return el('li', {}, row); }));
          more.remove();
        } }, 'Show ' + (rows.length - max) + ' more')
      : null;
    return el('section', {}, el('h3', {}, title, el('small', {}, rows.length)), list, more);
  }

  function rowButton(label, note, onclick) {
    return el('button', { type: 'button', class: 'row', onclick: onclick }, el('span', {}, label), note != null ? el('small', {}, note) : null);
  }

  function sourceRow(label, file, line, note) {
    return [el('span', { class: 'row-t' }, label, note ? el('small', {}, note) : null), makeSourceLink(file, line)];
  }

  function findingRow(finding) {
    const first = asArray(finding.evidence)[0];
    return [el('i', { class: 'dot sev-' + finding.severity }), el('span', { class: 'row-t' }, softBreak(finding.title)),
      first ? makeSourceLink(first.file, first.line) : null];
  }

  function mainLayer(lay) {
    const top = Object.entries(lay).sort(function (a, b) { return b[1] - a[1]; })[0];
    return top ? top[0] : 'shared';
  }

  function segmented(label, options, current, onpick) {
    return el('span', { class: 'seg', role: 'group', 'aria-label': label }, options.map(function (opt) {
      return el('button', {
        type: 'button',
        'aria-pressed': opt[0] === current ? 'true' : 'false',
        onclick: function () { onpick(opt[0]); },
      }, opt[1]);
    }));
  }

  /* ---------- texts people see */
  const LANGS = asArray((X.texts || {}).langs);
  const RTL = /^(ar|fa|he|ur|ps|ckb|sd|ug|yi|dv)\b/;
  const TEXTS = asArray((X.texts || {}).keys).map(function (t) {
    return { key: t.k, values: t.v || {}, places: asArray(t.u), search: (t.k + ' ' + Object.values(t.v || {}).join(' ')).toLowerCase() };
  }).concat(asArray((X.texts || {}).fixed).map(function (t) {
    return { fixed: true, values: { '': t.s }, places: [[t.q, t.l]], search: String(t.s).toLowerCase() };
  }));
  const TEXT_BY_KEY = Object.fromEntries(TEXTS.filter(function (t) { return t.key; }).map(function (t) { return [t.key, t]; }));

  function textLanguage() {
    if (LANGS.includes(state.textLang)) return state.textLang;
    return LANGS.includes('en') ? 'en' : LANGS[0];
  }

  function mainText(item) {
    return item.values[textLanguage()] || item.values[''] || Object.values(item.values)[0] || item.key;
  }

  /** The words behind an expression such as `{l10n.title}`, or null. */
  function realText(expression) {
    let found = false;
    const text = String(expression || '').replace(/\{[^{}]*?\.(\w+)(?:\([^{}]*\))?\}/g, function (all, key) {
      const item = Object.prototype.hasOwnProperty.call(TEXT_BY_KEY, key) ? TEXT_BY_KEY[key] : null;
      if (!item || !/l10n|locale?\b|localiz|\btr\b|S\.|translat|strings/i.test(all)) return all;
      found = true;
      return mainText(item);
    });
    return found ? text : null;
  }

  function textsByFile() {
    if (state.textIndex) return state.textIndex;
    state.textIndex = {};
    TEXTS.forEach(function (item) {
      item.places.forEach(function (place) {
        (state.textIndex[place[0]] = state.textIndex[place[0]] || []).push({ item: item, q: place[0], line: place[1] });
      });
    });
    return state.textIndex;
  }

  function screenFile(id) {
    const scr = asArray(D.screens).find(function (s) { return s.id === id; });
    return scr ? scr.f : '';
  }

  /** The page's own file and the interface files of the same feature it is built from. */
  function screenFiles(scr) {
    state.screenFileCache = state.screenFileCache || {};
    if (state.screenFileCache[scr.id]) return state.screenFileCache[scr.id];
    if (!state.importsOf) {
      state.importsOf = {};
      asArray(X.imp).forEach(function (p) { (state.importsOf[p[0]] = state.importsOf[p[0]] || []).push(p[1]); });
    }
    const start = fileIndex(scr.f);
    const seen = new Set(start >= 0 ? [start] : []);
    let level = Array.from(seen);
    for (let depth = 0; depth < 5 && level.length; depth++) {
      const next = [];
      level.forEach(function (from) {
        asArray(state.importsOf[from]).forEach(function (to) {
          const file = files()[to];
          if (!file || seen.has(to) || file.s || file.y !== 'interface' || file.a !== files()[start].a) return;
          seen.add(to);
          next.push(to);
        });
      });
      level = next;
    }
    state.screenFileCache[scr.id] = Array.from(seen);
    return state.screenFileCache[scr.id];
  }

  function textsOfScreen(scr) {
    const seen = new Set();
    return screenFiles(scr).reduce(function (list, q) {
      return list.concat(asArray(textsByFile()[q]).slice().sort(function (a, b) { return a.line - b.line; }));
    }, []).filter(function (t) {
      const text = mainText(t.item);
      return seen.has(text) ? false : seen.add(text);
    });
  }

  function textRow(t) {
    return [el('span', { class: 'row-t', dir: 'auto' }, cut(mainText(t.item), 90)), makeSourceLink(files()[t.q].f, t.line)];
  }

  /** What the page shows, in its own words. */
  function pagePreview(scr, limit) {
    const wire = asArray(scr.wire).filter(function (w) { return !/^(…|\{[^}]*\}?)?$/.test(w[1] || '') || realText(w[1]) || w[0] === 'image' || w[0] === 'input'; }).slice(0, limit);
    const shown = new Set(wire.map(function (w) { return realText(w[1]) || w[1]; }));
    const more = textsOfScreen(scr).map(function (t) { return mainText(t.item); })
      .filter(function (text) { return !shown.has(text); }).slice(0, Math.max(0, limit - wire.length));
    if (!wire.length && !more.length) return el('span', { class: 'w list' }, 'No fixed texts or standard widgets found');
    return wire.map(renderWire).concat(more.map(function (text) { return el('span', { class: 'w', dir: 'auto' }, text); }));
  }

  /* ---------- how pages lead to each other */
  function edgeLabel(edge) {
    if (Object.prototype.hasOwnProperty.call(TEXT_BY_KEY, edge.txt)) return mainText(TEXT_BY_KEY[edge.txt]);
    return realText(edge.txt) || (edge.txt && !/[{$]/.test(edge.txt) ? edge.txt : '');
  }

  /**
   * Page links. Where the code that opens a page sits in a class used by one
   * to three pages, such as a controller, those pages are the start.
   */
  function pageLinks() {
    if (state.pageLinks) return state.pageLinks;
    const links = asArray(D.edges).slice();
    const users = {};
    asArray(D.screens).forEach(function (scr) {
      screenFiles(scr).forEach(function (q) {
        asArray(state.importsOf[q]).forEach(function (to) {
          const file = files()[to];
          if (file && file.y === 'logic') (users[file.f] = users[file.f] || new Set()).add(scr.id);
        });
      });
    });
    const outside = [];
    asArray(D.ext).forEach(function (e) {
      const from = Array.from(users[e.f] || []);
      if (from.length && from.length <= 3) {
        from.forEach(function (id) { if (id !== e.b) links.push(Object.assign({}, e, { a: id, via: humanizeFileStem(e.f) })); });
      } else {
        outside.push(e);
      }
    });
    state.pageLinks = { links: links, outside: outside };
    return state.pageLinks;
  }

  /** Which feature opens pages of which other feature: [from, to, count]. */
  function navAreas() {
    const counts = {};
    const add = function (a, b) {
      if (a && b && a !== b) counts[a + '|' + b] = (counts[a + '|' + b] || 0) + 1;
    };
    asArray(D.edges).concat(asArray(D.ext)).forEach(function (e) { add(areaOf(e.f) || areaOf(screenFile(e.a)), areaOf(screenFile(e.b))); });
    asArray(D.hubs).forEach(function (hub) {
      const at = areaOf(hub.f);
      const shared = !getAreas()[at] || !getAreas()[at].scr;
      asArray(hub.opens).forEach(function (o) {
        if (!shared) add(at, areaOf(screenFile(o.b)));
        else asArray(hub.from).forEach(function (id) { add(areaOf(screenFile(id)), areaOf(screenFile(o.b))); });
      });
      if (!shared) asArray(hub.from).forEach(function (id) { add(areaOf(screenFile(id)), at); });
    });
    return Object.entries(counts).map(function (entry) {
      const pair = entry[0].split('|');
      return [pair[0], pair[1], entry[1]];
    }).sort(function (a, b) { return b[2] - a[2]; });
  }

  /* ---------- map of the whole app */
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
        sub: area.scr ? countLabel(area.scr, 'page') + (area.api ? ' · ' + countLabel(area.api, 'API call') : '') : countLabel(area.files.length, 'file'),
        color: area.scr ? 'L-interface' : 'L-shared',
        warn: area.warn,
        open: function () { zoomTo(area.n, 'flow'); },
      };
    };
    const systems = {};
    asArray(X.sys).forEach(function (entry) { systems[entry[1]] = (systems[entry[1]] || 0) + entry[2]; });
    const systemTab = function (name) { return name === 'Server' ? 'network' : name === 'Device storage' ? 'data' : 'packages'; };
    // An app with hardly any page links says more through its code.
    if (!state.linkKind) state.linkKind = navAreas().length > 2 ? 'opens' : 'uses';
    const uses = state.linkKind !== 'opens';
    const shownFeatures = limit(features, uses ? 24 : 60);
    const shownShared = uses ? limit(shared, 12) : [];
    const outside = uses ? Object.keys(systems).map(function (name) {
      return {
        key: 'sys:' + name,
        title: name,
        sub: countLabel(systems[name], name === 'Server' ? 'call' : name === 'Device storage' ? 'use' : 'file'),
        color: 'L-outside',
        dashed: true,
        open: function () { navigateTab(systemTab(name)); },
      };
    }) : [];
    const edges = (uses ? asArray(X.ae).concat(asArray(X.sys).map(function (s) { return [s[0], 'sys:' + s[1], s[2]]; })) : navAreas())
      .map(function (p) { return { a: p[0], b: p[1], n: p[2] }; });
    const nameOf = function (key) { return titleCase(String(key).replace('sys:', '')); };
    const columns = [
      { title: 'Features', items: shownFeatures.map(areaItem) },
      { title: 'Shared code', items: shownShared.map(areaItem) },
      { title: 'Outside the app', items: outside },
    ];
    const missing = (features.length - shownFeatures.length) + (uses ? shared.length - shownShared.length : 0);

    drawCanvas(main, {
      id: 'app-' + state.linkKind,
      mode: uses ? 'columns' : 'graph',
      label: 'Map of the whole app',
      columns: columns,
      edges: edges,
      maxEdges: uses ? 60 : 200,
      menu: function (key) {
        const area = areas[key];
        if (!area) return [];
        return FEATURE_TABS.map(function (tab) { return ['Open ' + tab[1].toLowerCase(), function () { zoomTo(key, tab[0]); }]; })
          .concat([null, ['Copy feature summary', function () { copyText(featureSummary(key), 'Summary'); }]]);
      },
      tools: [
        segmented('What the lines mean', [['opens', 'Who opens whom'], ['uses', 'Who uses whose code']], state.linkKind, function (kind) {
          state.linkKind = kind;
          state.focus = null;
          render();
        }),
        missing > 0 ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = true; render(); } }, 'Show ' + missing + ' smaller parts') : null,
        state.showAll ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = false; render(); } }, 'Main parts only') : null,
      ],
      overview: function (select) {
        return [
          state.fileNotFound ? el('p', { class: 'alert', role: 'status' }, 'This file is not in the map: ', el('code', {}, state.fileNotFound)) : null,
          el('h2', {}, META.name || D.name || 'Whole app'),
          el('p', { class: 'mut' }, uses
            ? 'Each box is a part of the code. An arrow points to the part it uses.'
            : 'Each box is a feature. An arrow means people can go from one to the other.'),
          statList([
            ['Features', features.length], ['Pages', asArray(D.screens).length], ['Actions', D.ntrig],
            ['API calls', asArray(D.api).length], ['Texts', TEXTS.length], ['Code files', files().length],
          ]),
          panelSection('Largest features', features.map(function (a) {
            return rowButton(titleCase(a.n), countLabel(a.scr, 'page'), function () { if (!select(a.n)) zoomTo(a.n, 'flow'); });
          }), 7),
          panelSection('Look at first', FINDINGS.slice().sort(function (a, b) {
            return (SEVERITY_ORDER[a.severity] ?? 9) - (SEVERITY_ORDER[b.severity] ?? 9);
          }).map(findingRow), 3),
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
          return [el('h2', {}, name), openButton('See details', function () { navigateTab(systemTab(name)); }), panelSection('Used by', links('b', 'a'), 14)];
        }
        const facts = featureFacts(key);
        return [
          el('h2', {}, nameOf(key)),
          openButton('Open feature', function () { zoomTo(key, facts.screens.length ? 'flow' : 'code'); }),
          el('section', {}, el('h3', {}, 'Inside'), el('ul', {}, FEATURE_TABS.map(function (tab) {
            const count = facts.counts[tab[0]];
            return count ? el('li', {}, rowButton(tab[1], count, function () { zoomTo(key, tab[0]); })) : null;
          }))),
          panelSection(uses ? 'Uses code from' : 'People go from here to', links('a', 'b'), 8),
          panelSection(uses ? 'Its code is used by' : 'People come here from', links('b', 'a'), 8),
          panelSection('To check', findingsForArea(key).map(findingRow), 4),
        ];
      },
    });
  }

  function openButton(label, onclick) {
    return el('button', { type: 'button', class: 'primary', onclick: onclick }, label);
  }

  function openScreen(id) {
    state.selectedScreen = id;
    navigateTab('map');
  }

  /* ---------- one feature */
  const FEATURE_TABS = [['flow', 'User flow'], ['actions', 'Actions'], ['data', 'Data'], ['texts', 'Texts'], ['code', 'Code']];

  function featureFacts(areaName) {
    const inArea = function (item) { return areaOf(item.f) === areaName; };
    const area = getAreas()[areaName];
    const own = new Set(area.files);
    const facts = {
      area: area,
      screens: asArray(D.screens).filter(inArea),
      api: asArray(D.api).filter(inArea),
      state: asArray(D.logic).filter(inArea),
      store: asArray(D.store).filter(inArea),
      actions: asArray(D.trig).filter(function (t) { return inArea(t) || areaOf(screenFile(t.scr)) === areaName; }),
      texts: TEXTS.filter(function (t) { return t.places.some(function (place) { return own.has(place[0]); }); }),
    };
    facts.counts = {
      flow: facts.screens.length, actions: facts.actions.length,
      data: facts.api.length + facts.state.length + facts.store.length, texts: facts.texts.length, code: area.files.length,
    };
    return facts;
  }

  function featureSummary(areaName) {
    const facts = featureFacts(areaName);
    const list = function (items, write) { return items.length ? items.slice(0, 40).map(write).join('\n') : '- none found'; };
    return '# ' + titleCase(areaName) + ' (' + (META.name || '') + ')\n\nPages:\n' + list(facts.screens, function (s) { return '- ' + s.id + ' ' + s.f + ':' + s.l; }) +
      '\n\nAPI calls:\n' + list(facts.api, function (a) { return '- ' + a.v + ' ' + formatApiPath(a.u) + ' ' + a.f + ':' + a.l; }) +
      '\n\nState:\n' + list(facts.state, function (l) { return '- ' + l.n + ' ' + l.f + ':' + l.l; });
  }

  function featureTools(areaName, facts, isJourney) {
    const names = Object.values(getAreas()).filter(function (a) { return a.scr > 0 || a.n === areaName; })
      .map(function (a) { return a.n; }).sort();
    const picker = el('select', { 'aria-label': 'Feature', onchange: function () { zoomTo(picker.value, state.featureTab); } },
      names.map(function (n) { return el('option', { value: n, selected: n === areaName }, titleCase(n)); }));
    return [
      el('div', { class: 'crumb' }, isJourney ? el('span', { class: 'mut' }, 'Feature')
        : [el('button', { type: 'button', class: 'lnk', onclick: function () { zoomTo(null); } }, 'App'), el('span', { 'aria-hidden': 'true' }, '›')], picker),
      segmented('Part of the feature', FEATURE_TABS.map(function (tab) {
        return [tab[0], tab[1] + (facts.counts[tab[0]] ? ' ' + facts.counts[tab[0]] : '')];
      }), state.featureTab, function (tab) { zoomTo(areaName, tab); }),
    ];
  }

  function viewFeature(main, areaName) {
    const facts = featureFacts(areaName);
    if (state.featureTab === 'flow') {
      viewFeatureFlow(main, areaName, facts);
      return;
    }
    if (state.featureTab === 'code') {
      viewArea(main, areaName, facts);
      return;
    }
    appendAll(main, el('div', { class: 'page-top' }, featureTools(areaName, facts)));
    if (state.featureTab === 'actions') viewFlows(main, areaName);
    else if (state.featureTab === 'texts') textTable(main, facts.texts, 'No texts were found in this feature.', areaName);
    else viewFeatureData(main, facts);
  }

  /** The user flow page: the same view, starting at the best connected feature. */
  function viewJourney(main) {
    const best = Object.values(getAreas()).filter(function (a) { return a.scr > 0; }).map(function (a) {
      const inside = pageLinks().links.filter(function (e) { return areaOf(screenFile(e.a)) === a.n && areaOf(screenFile(e.b)) === a.n; }).length;
      return [a.n, inside * 2 + a.scr];
    }).sort(function (a, b) { return b[1] - a[1]; })[0];
    if (!best) {
      appendAll(main, el('h2', {}, 'User flow'), el('p', { class: 'mut' }, 'No pages were found in this project.'));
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
      if (!list[key]) list[key] = { key: key, title: titleCase(area), pages: new Set(), outside: side, dashed: true, h: 72, open: function () { zoomTo(area, 'flow'); } };
      if (page) list[key].pages.add(page);
      return key;
    };
    all.links.forEach(function (e) {
      const from = own.has(e.a);
      const to = own.has(e.b);
      const label = edgeLabel(e);
      if (from && to) edges.push({ a: e.a, b: e.b, n: 1, label: label, link: e });
      else if (to) edges.push({ a: outsideNode('in', areaOf(screenFile(e.a)) || 'other', e.a), b: e.b, n: 1, label: label, link: e });
      else if (from && byId[e.b]) edges.push({ a: e.a, b: outsideNode('out', areaOf(screenFile(e.b)) || 'other', e.b), n: 1, label: label, link: e });
    });
    // Code that picks the page by a value. Where two pick the same page, the more specific one is shown.
    const routers = {};
    const picked = new Set();
    asArray(D.hubs).slice().sort(function (a, b) { return asArray(a.opens).length - asArray(b.opens).length; }).forEach(function (hub) {
      const opens = asArray(hub.opens).filter(function (o) { return own.has(o.b) && !picked.has(o.b); });
      if (!opens.length) return;
      const caseName = function (o) { return String(o.case || '').replace(/^\w+\./, ''); };
      if (opens.length === 1) { // A menu elsewhere with one item for this feature: just a way in.
        const from = asArray(hub.from).filter(function (id) { return byId[id] && !own.has(id); });
        const sources = from.length ? from : [null];
        sources.forEach(function (id) {
          const area = (id && areaOf(screenFile(id))) || areaOf(hub.f) || 'other';
          edges.push({ a: outsideNode('in', area, id), b: opens[0].b, n: 1, label: caseName(opens[0]), link: Object.assign({ a: id }, opens[0]) });
        });
        picked.add(opens[0].b);
        return;
      }
      const key = 'hub:' + hub.n;
      const targets = new Set(asArray(hub.opens).map(function (o) { return o.b; }));
      routers[key] = { key: key, title: 'Next page is chosen here', sub: hub.n, hub: hub, dashed: true, h: 96 };
      opens.forEach(function (o) {
        picked.add(o.b);
        edges.push({ a: key, b: o.b, n: 1, label: caseName(o), link: o });
      });
      asArray(hub.from).forEach(function (id) {
        const link = { a: id, b: hub.n, f: hub.f, l: hub.l };
        if (own.has(id)) edges.push({ a: id, b: key, n: 1, back: targets.has(id), link: link });
        else if (byId[id] && !asArray(hub.from).some(function (x) { return own.has(x); })) edges.push({ a: outsideNode('in', areaOf(screenFile(id)) || 'other', id), b: key, n: 1, link: link });
      });
    });
    all.outside.forEach(function (e) {
      if (!own.has(e.b)) return;
      const key = 'in:' + e.f;
      if (!entries[key]) entries[key] = { key: key, title: humanizeFileStem(e.f), pages: new Set(), outside: 'in', dashed: true, h: 72, code: true, open: function () { openFileOnMap(e.f); } };
      edges.push({ a: key, b: e.b, n: 1, link: e });
    });

    const level = {};
    const isStep = function (key) { return own.has(key) || Boolean(routers[key]); };
    const inner = edges.filter(function (e) { return isStep(e.a) && isStep(e.b) && !e.back; });
    const touched = new Set();
    edges.forEach(function (e) { touched.add(e.a); touched.add(e.b); });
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
    linked.forEach(function (s) { // Pages that only link to each other in a circle.
      if (level[s.id] == null) { level[s.id] = 0; queue = [s.id]; walk(); }
    });
    const shared = titleCase(areaName).toLowerCase().split(' ');
    const shortName = function (id) {
      const words = niceName(id).replace(/ (Main )?Page$/, '').split(' ');
      const same = shared.every(function (word, i) { return (words[i] || '').toLowerCase() === word; });
      return same && words.length > shared.length ? words.slice(shared.length).join(' ') : words.join(' ');
    };
    const pageItem = function (scr) {
      return { key: scr.id, title: shortName(scr.id), sub: countLabel(textsOfScreen(scr).length, 'text'), color: 'L-interface', scr: scr };
    };
    let stepCount = 0;
    const listed = Object.fromEntries(Object.values(routers).reduce(function (list, n) {
      return list.concat(asArray(n.hub.opens).map(function (o, i) { return [o.b, i]; }));
    }, []));
    linked.sort(function (a, b) { return (listed[a.id] ?? 999) - (listed[b.id] ?? 999); });
    const steps = [];
    linked.forEach(function (s) { (steps[level[s.id]] = steps[level[s.id]] || []).push(pageItem(s)); });
    Object.values(routers).forEach(function (n) { const at = level[n.key] || 0; (steps[at] = steps[at] || []).unshift(n); });
    const alone = facts.screens.filter(function (s) { return !touched.has(s.id); });
    const others = function (map) {
      return Object.values(map).map(function (n) { return Object.assign(n, { sub: n.pages.size ? 'from ' + countLabel(n.pages.size, 'page') : n.code ? 'opened by this code' : '', color: 'L-outside' }); });
    };

    drawCanvas(main, {
      id: 'flow',
      label: 'User flow of ' + titleCase(areaName),
      card: { w: 196, h: 292 },
      untangle: !Object.keys(routers).length,
      showLabels: true,
      maxEdges: 200,
      columns: [{ title: 'Comes from', items: others(entries) }]
        .concat(steps.filter(Boolean).map(function (items) {
          if (items.every(function (item) { return item.hub; })) return { title: 'Decided by a value', items: items };
          const free = items.length > 4;
          const start = items.every(function (item) { return !reached.has(item.key); });
          return { title: free && start ? 'Pages, in no fixed order' : 'Step ' + (stepCount += 1) + (free ? ', one of these' : ''), items: items, frame: free };
        }),
          [{ title: 'Goes on to', items: others(exits) }, { title: 'No link found in the code', items: alone.map(pageItem) }]),
      edges: edges,
      menu: function (key) { return byId[key] ? screenMenu(byId[key]) : routers[key] ? fileMenu(routers[key].hub.f, routers[key].hub.l) : entries[key] && entries[key].code ? fileMenu(key.slice(3), 1) : [['Open this feature', function () { zoomTo(key.replace(/^(in|out):/, ''), 'flow'); }]]; },
      render: function (item) {
        if (item.outside) return el('span', { class: 'gate' }, el('b', {}, item.title), el('span', {}, item.sub));
        if (item.hub) return el('span', { class: 'gate' }, el('b', {}, item.title), el('span', {}, softBreak(item.sub)));
        const inside = asArray(item.scr.steps).length;
        return el('span', { class: 'page-card' },
          el('b', {}, el('span', {}, item.title)),
          el('span', { class: 'page-body' }, pagePreview(item.scr, 9)),
          el('span', { class: 'page-foot' }, [inside > 1 ? countLabel(inside, 'page') + ' inside' : '', asArray(item.scr.api).length ? countLabel(item.scr.api.length, 'API call') : '', asArray(item.scr.ov).length ? countLabel(item.scr.ov.length, 'dialog') : ''].filter(Boolean).join(' · ')));
      },
      tools: featureTools(areaName, facts, isJourney),
      overview: function (select) {
        return [
          el('h2', {}, titleCase(areaName)),
          el('p', { class: 'mut' }, facts.screens.length
            ? (linked.length > 1 && !inner.length
              ? 'These pages do not open each other directly in the code, so their order is not known. Select a page to see what people can do there.'
              : 'Pages from left to right, in the order people reach them. Select a page to see what people can do there.')
            : 'This part has no pages of its own. See its Code or Data.'),
          statList([['Pages', facts.screens.length], ['Links between them', inner.filter(function (e) { return !routers[e.b]; }).length], ['Texts', facts.texts.length], ['API calls', facts.api.length], ['State holders', facts.state.length], ['Actions', facts.actions.length]]),
          alone.length ? el('p', { class: 'alert' }, countLabel(alone.length, 'page') + ' without a known way in. The next page may be chosen by the server, or in a way the scan does not follow yet.') : null,
          panelSection('Pages', facts.screens.map(function (s) { return rowButton(shortName(s.id), null, function () { select(s.id); }); }), 14),
        ];
      },
      details: function (key, select) {
        if (byId[key]) return screenDetails(byId[key], select);
        const node = entries[key] || exits[key] || routers[key];
        if (node.hub) {
          return [
            el('h2', {}, 'Next page is chosen here'),
            el('p', { class: 'mut' }, 'This code picks the page by a value', node.hub.on ? [' (', el('code', {}, cut(node.hub.on, 50)), ')'] : null, ', often one sent by the server. So the order of these pages is not fixed in the app.'),
            el('p', { class: 'path' }, el('code', {}, node.hub.n), ' ', makeSourceLink(node.hub.f, node.hub.l)),
            panelSection('Value and page', asArray(node.hub.opens).map(function (o) { return sourceRow([el('code', {}, o.case || 'otherwise'), ' → ', niceName(o.b)], o.f || node.hub.f, o.l); }), 20),
            panelSection('Reached from', asArray(node.hub.from).map(function (id) { return rowButton(niceName(id), null, function () { if (!select(id)) openScreen(id); }); }), 12),
          ];
        }
        const mine = edges.filter(function (e) { return e.a === key || e.b === key; });
        return [
          el('h2', {}, node.title),
          el('p', { class: 'mut' }, node.outside === 'in' ? 'Opens pages of this feature.' : 'Opened from this feature.'),
          openButton(node.code ? 'Show the file' : 'Open feature', node.open),
          panelSection('Where in the code', mine.map(function (e) {
            const link = e.link;
            return sourceRow(niceName(link.a || humanizeFileStem(link.f)) + ' → ' + niceName(link.b), link.f, link.l);
          }), 10),
        ];
      },
    });
  }

  function viewFeatureData(main, facts) {
    const section = function (title, headers, rows) {
      return el('section', { class: 'mt' }, el('h2', {}, title, el('small', { class: 'mut' }, ' ' + rows.length)),
        rows.length ? buildTable(headers, rows) : el('p', { class: 'mut' }, 'None found.'));
    };
    appendAll(main,
      section('API calls', ['Call', 'Sends', 'Returns', 'Used in', 'Code'], facts.api.map(function (a) {
        return [[el('span', { class: 'verb ' + a.v }, a.v), ' ', el('code', {}, formatApiPath(a.u))],
          el('code', { class: 'wide' }, asArray(a.bk).join(', ') || a.b || '–'),
          el('code', {}, cut(String(a.ret || '–').replace(/^Future<(.*)>$/, '$1'), 50)), el('code', {}, a.m || '–'), makeSourceLink(a.f, a.l)];
      })),
      section('State holders', ['Name', 'Kind', 'What it can do', 'Code'], facts.state.map(function (l) {
        return [el('b', {}, l.n), l.k, el('code', {}, cut(asArray(l.m).map(function (m) { return typeof m === 'string' ? m : m.n || ''; }).join(', '), 160)), makeSourceLink(l.f, l.l)];
      })),
      section('Saved on the device', ['Key', 'What happens', 'Code'], facts.store.map(function (s) {
        return [el('code', {}, cut(s.k, 60)), s.op, makeSourceLink(s.f, s.l)];
      })));
  }

  /* ---------- map of one part */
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
      menu: function (key) { return fileMenu(files()[Number(key.slice(1))].f, 1); },
      label: 'Files in ' + titleCase(areaName),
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
              sub: [file.s ? 'Screen' : '', file.p ? countLabel(file.p, 'API call') : '', (file.n || 0) + ' lines'].filter(Boolean).join(' · '),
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
          ? el('button', { type: 'button', class: 'pill', onclick: function () { state.showAll = true; render(); } }, 'Show ' + (all.length - shown.length) + ' smaller files')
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
          statList([['Files', area.files.length], ['Lines', area.lines], ['Screens', area.scr], ['State holders', area.st], ['API calls', area.api]]),
          panelSection('To check', findingsForArea(areaName).map(findingRow), 4),
          panelSection('Screens', asArray(D.screens).filter(inArea).map(function (s) {
            return rowButton(niceName(s.id), null, function () { openScreen(s.id); });
          }), 6),
          panelSection('API calls', asArray(D.api).filter(inArea).map(function (a) {
            return sourceRow([el('span', { class: 'verb ' + a.v }, a.v), ' ', cut(formatApiPath(a.u), 40)], a.f, a.l);
          }), 5),
          panelSection('Saved on the device', asArray(D.store).filter(inArea).map(function (s) { return sourceRow(cut(s.k, 34), s.f, s.l, s.op); }), 4),
          panelSection('Dialogs and messages', asArray(D.ovl).filter(inArea).map(function (o) { return sourceRow(cut(o.n, 34), o.f, o.l, o.k); }), 4),
          panelSection('Uses code from', near(asArray(X.ae), 0, 1), 6),
          panelSection('Used by', near(asArray(X.ae), 1, 0), 6),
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
          openButton('Open file details', function () { openFileOnMap(file.f); }),
          statList([['Lines', file.n], ['Decisions', file.x], ['Changes in a year', file.ch]]),
          panelSection('To check', findingsForFile(file.f).map(findingRow), 4),
          panelSection('Classes', asArray(file.cl).map(function (name) { return el('code', {}, name); }), 6),
          panelSection('Uses', link(0, 1), 7),
          panelSection('Used by', link(1, 0), 7),
        ];
      },
    });
  }

  /* ---------- texts view */
  function viewTexts(main) {
    appendAll(main, el('h2', {}, 'Texts'),
      el('p', { class: 'mut' }, 'Every text people can see, with the pages and lines that show it.'));
    if (!TEXTS.length) {
      appendAll(main, el('p', { class: 'empty' }, 'No texts were found in this project.'));
      return;
    }
    textTable(main, TEXTS, '');
    if (LANGS.length > 1) {
      const more = el('section', { class: 'mt' });
      appendAll(main, more);
      viewLanguages(more);
    }
  }

  function textTable(main, items, empty, areaName) {
    if (!items.length) {
      appendAll(main, el('p', { class: 'empty' }, empty));
      return;
    }
    const isMissing = function (t) { return !t.fixed && LANGS.some(function (lang) { return !t.values[lang]; }); };
    const filters = [
      ['all', 'All', function () { return true; }],
      ['fixed', 'Written in code', function (t) { return t.fixed; }],
      ['missing', 'Missing a translation', isMissing],
      ['unused', 'Not used', function (t) { return !t.places.length; }],
    ].map(function (f) { return f.concat(items.filter(f[2]).length); }).filter(function (f) { return f[3]; });
    if (!filters.some(function (f) { return f[0] === state.textFilter; })) state.textFilter = 'all';
    const search = el('input', { type: 'search', placeholder: 'Find a text or key', 'aria-label': 'Find a text or key', dir: 'auto' });
    const tools = el('div', { class: 'bar2' });
    const box = el('div');
    let shown = 100;
    const placesCell = function (t) {
      if (areaName) t = Object.assign({}, t, { places: t.places.slice().sort(function (a, b) { return (files()[b[0]].a === areaName) - (files()[a[0]].a === areaName); }) });
      if (!t.places.length) return el('span', { class: 'mut' }, 'not used');
      const areas = Array.from(new Set(t.places.map(function (p) { return files()[p[0]].a; })));
      return [el('div', {}, areas.slice(0, 3).map(function (a) {
        return el('button', { type: 'button', class: 'tag', onclick: function () { zoomTo(a, 'texts'); } }, titleCase(a));
      }), areas.length > 3 ? el('small', { class: 'mut' }, '+' + (areas.length - 3)) : null),
      t.places.slice(0, 3).map(function (p) { return el('div', {}, makeSourceLink(files()[p[0]].f, p[1])); }),
      t.places.length > 3 ? el('small', { class: 'mut' }, 'and ' + (t.places.length - 3) + ' more places') : null];
    };
    const draw = function () {
      const term = search.value.trim().toLowerCase();
      const test = filters.find(function (f) { return f[0] === state.textFilter; })[2];
      const rows = items.filter(function (t) { return test(t) && (!term || t.search.includes(term)); });
      const lang = textLanguage();
      replaceAll(tools, search,
        filters.length > 1 ? segmented('Kind of text', filters.map(function (f) { return [f[0], f[1] + ' ' + f[3]]; }), state.textFilter, function (kind) { state.textFilter = kind; shown = 100; draw(); }) : null,
        LANGS.length > 1 ? el('select', { 'aria-label': 'Language', onchange: function (ev) { state.textLang = ev.target.value; draw(); } },
          LANGS.map(function (l) { return el('option', { value: l, selected: l === lang }, l); })) : null);
      replaceAll(box, rows.length
        ? buildTable(['Text', 'Key', 'Where'], rows.slice(0, shown).map(function (t) {
            const value = mainText(t);
            return [el('span', { class: 'say', dir: 'auto', lang: t.fixed ? null : lang }, value, !t.fixed && !t.values[lang] ? el('small', { class: 'mut' }, ' not translated') : null),
              t.key ? el('code', { class: 'mut' }, t.key) : el('span', { class: 'mut' }, 'written in code'), placesCell(t)];
          }))
        : el('p', { class: 'empty' }, 'No text matches.'),
      rows.length > shown ? el('button', { type: 'button', class: 'more', onclick: function () { shown += 300; draw(); } }, 'Show more (' + (rows.length - shown) + ' left)') : null);
    };
    search.oninput = function () {
      shown = 100;
      const at = search.selectionStart;
      draw();
      search.focus();
      search.setSelectionRange(at, at);
    };
    appendAll(main, tools, box);
    draw();
  }

  /* ---------- map of the screens */
  function screenColumns(levels, mode) {
    const item = function (scr) {
      return {
        key: scr.id,
        title: niceName(scr.id),
        sub: (mode === 'steps' && titleCase(areaOf(scr.f))) || realRoute(scr) || baseName(scr.f),
        color: 'L-interface',
        warn: 0,
      };
    };
    if (mode === 'steps') {
      const hasTabs = asArray(D.screens).some(function (s) { return s.kind === 'tab'; });
      const cols = levels.cols.map(function (col, i) {
        return { title: i ? countLabel(i, 'step') + ' away' : (hasTabs ? 'Start: main tabs' : 'Start'), items: col.map(item) };
      });
      if (levels.lost.length) cols.push({ title: 'No link found from start', items: levels.lost.map(item) });
      return cols;
    }
    const groups = {};
    asArray(D.screens).forEach(function (scr) {
      const area = areaOf(scr.f) || 'other';
      (groups[area] = groups[area] || []).push(item(scr));
    });
    const sorted = Object.entries(groups).sort(function (a, b) { return b[1].length - a[1].length; });
    const big = sorted.slice(0, 8).map(function (g) { return { title: titleCase(g[0]), items: g[1] }; });
    const rest = sorted.slice(8).reduce(function (list, g) { return list.concat(g[1]); }, []);
    return rest.length ? big.concat([{ title: 'Other features', items: rest }]) : big;
  }

  /** The route text, without the scanner's note for pages opened directly. */
  function realRoute(scr) {
    return scr.route && scr.route !== 'opened in place' ? scr.route : '';
  }

  function viewScreens(main) {
    const screens = asArray(D.screens);
    if (!screens.length) {
      appendAll(main, el('h2', {}, 'Screens'), el('p', { class: 'mut' }, 'No screens were found in this project.'));
      return;
    }
    const levels = computeScreenLevels();
    const reached = levels.cols.slice(1).reduce(function (n, col) { return n + col.length; }, 0);
    if (!state.screenMode) state.screenMode = reached < screens.length / 3 ? 'features' : 'steps';
    const edges = allPageLinks();

    drawCanvas(main, {
      id: 'screens',
      label: 'Map of the screens',
      menu: function (id) { return screenMenu(levels.byId[id]); },
      untangle: state.screenMode === 'steps',
      columns: screenColumns(levels, state.screenMode),
      edges: edges.map(function (e) { return { a: e.a, b: e.b, n: 1, label: edgeLabel(e) }; }),
      maxEdges: 160,
      selected: state.selectedScreen,
      onSelect: function (key) { state.selectedScreen = key; },
      tools: segmented('Arrange by', [['steps', 'By distance'], ['features', 'By feature']], state.screenMode, function (mode) {
        state.screenMode = mode;
        render();
      }),
      overview: function () {
        const busy = {};
        edges.forEach(function (e) { busy[e.b] = (busy[e.b] || 0) + 1; });
        const linked = new Set();
        edges.forEach(function (e) { linked.add(e.a); linked.add(e.b); });
        return [
          el('h2', {}, 'Screens'),
          el('p', { class: 'mut' }, 'Select a screen to see how people get there, where it leads and what it uses.'),
          statList([['Screens', screens.length], ['Links between them', edges.length], ['No link found', screens.length - linked.size]]),
          panelSection('Opened from most places', Object.entries(busy).sort(function (a, b) { return b[1] - a[1]; }).map(function (e) {
            return rowButton(niceName(e[0]), e[1], function () { openScreen(e[0]); render(); });
          }), 8),
        ];
      },
      details: function (id, select) { return screenDetails(levels.byId[id], select); },
    });
  }

  /** Everything known about one page, for the side panel. */
  function screenDetails(scr, select) {
        const id = scr.id;
        const seen = new Set();
        const edges = allPageLinks().filter(function (e) {
          const pair = e.a + '|' + e.b + '|' + edgeLabel(e);
          return seen.has(pair) ? false : seen.add(pair);
        });
        const edgeRow = function (edge, other) {
          return [
            el('button', { type: 'button', class: 'row', onclick: function () { if (!select(edge[other])) showPage(edge[other]); } }, el('span', {}, niceName(edge[other]))),
            edgeLabel(edge) ? el('small', { dir: 'auto' }, cut(edgeLabel(edge), 40)) : null,
            edge.hub ? el('small', {}, 'chosen by a value in ', el('code', {}, edge.hub)) : null,
            edge.if ? el('small', {}, 'only if ', el('code', {}, cut(edge.if, 60))) : null,
            makeSourceLink(edge.f, edge.l),
          ];
        };
        const area = areaOf(scr.f);
        return [
          el('h2', {}, softBreak(niceName(scr.id))),
          el('p', { class: 'mut path' }, realRoute(scr) ? [el('code', {}, scr.route), ' '] : null, makeSourceLink(scr.f, scr.l)),
          scr.arg ? el('p', { class: 'mut' }, 'Needs a ', el('code', {}, scr.arg), ' to open.') : null,
          el('figure', { class: 'phone' }, el('div', {}, pagePreview(scr, 14)), el('figcaption', {}, 'Built from its code, not a screenshot')),
          asArray(scr.steps).length > 1 ? panelSection('Steps inside this page', asArray(scr.steps).map(function (step, i) {
            const next = asArray(scr.stepEdges).filter(function (e) { return e.from === step.i; });
            return sourceRow((i + 1) + '. ' + niceName(step.n), step.f, step.l, next.map(function (e) {
              const target = asArray(scr.steps).findIndex(function (other) { return other.i === e.to; });
              return methodWords(String(e.m).split('.').pop()) + ' → step ' + (target + 1);
            }).join(', '));
          }), 8) : null,
          panelSection('What people can do here', actionsOfScreen(scr).map(function (t) {
            return sourceRow(triggerLabel(t), t.f, t.l, triggerHow(t));
          }), 6),
          panelSection('Opens', edges.filter(function (e) { return e.a === id; }).map(function (e) { return edgeRow(e, 'b'); }), 7),
          panelSection('Opened from', edges.filter(function (e) { return e.b === id; }).map(function (e) { return edgeRow(e, 'a'); }), 7),
          panelSection('Texts on this page', textsOfScreen(scr).map(textRow), 6),
          panelSection('Opened from outside a screen', pageLinks().outside.filter(function (e) { return e.b === id; }).map(function (e) {
            return sourceRow(humanizeFileStem(e.f), e.f, e.l, titleCase(areaOf(e.f)));
          }), 5),
          panelSection('Dialogs, menus and sheets', asArray(scr.ov).map(function (o) {
            return sourceRow(cut(o.t || String(o.k || '').replace(/^show/, ''), 40), o.f, o.l);
          }), 5),
          panelSection('Messages it can show', messagesOfScreen(scr), 6),
          panelSection('State it uses', asArray(scr.logic).map(function (name) { return el('code', {}, name); }), 6),
          panelSection('API calls it can cause', asArray(scr.api).map(function (entry) {
            const at = String(entry).indexOf(' ');
            const verb = at >= 0 ? entry.slice(0, at) : entry;
            const rest = at >= 0 ? entry.slice(at + 1) : '';
            return [el('span', { class: 'verb ' + verb }, verb), ' ', el('code', {}, formatApiPath(rest === 'None' ? '' : rest))];
          }), 6),
          area ? el('button', { type: 'button', class: 'more', onclick: function () { zoomTo(area, 'flow'); } }, 'Go to the feature ' + titleCase(area)) : null,
        ];
  }

  /** Messages the page's code shows, in the words written on the lines of the call. */
  function messagesOfScreen(scr) {
    const seen = new Set();
    return asArray(scr.msg).map(function (m) {
      const near = asArray(textsByFile()[fileIndex(m.f)]).filter(function (t) { return t.line >= m.l && t.line <= m.l + 4; });
      const words = realText(m.t) || Array.from(new Set(near.map(function (t) { return mainText(t.item); }))).slice(0, 2).join(' · ') || m.t;
      return [words || 'Text decided while running', m];
    }).filter(function (pair) { return seen.has(pair[0]) ? false : seen.add(pair[0]); })
      .map(function (pair) { return sourceRow(el('bdi', {}, cut(pair[0], 90)), pair[1].f, pair[1].l); });
  }

  function actionsOfScreen(scr) {
    const seen = new Set();
    return asArray(D.trig).filter(function (t) {
      return t.scr === scr.id && byPerson(t) && !isBack(t) && !seen.has(triggerLabel(t)) && seen.add(triggerLabel(t));
    });
  }

  /** Shows a page inside the user flow of its feature. */
  function showPage(id) {
    const area = areaOf(screenFile(id));
    if (!area) return;
    state.keepSelected = id;
    zoomTo(area, 'flow');
  }

  /** Direct links, links through a controller, and links through code that picks a page by value. */
  function allPageLinks() {
    const links = pageLinks().links.slice();
    asArray(D.hubs).forEach(function (hub) {
      asArray(hub.from).forEach(function (from) {
        asArray(hub.opens).forEach(function (o) {
          if (o.b !== from) links.push({ a: from, b: o.b, f: o.f || hub.f, l: o.l, hub: hub.n, txt: '' });
        });
      });
    });
    return links;
  }

  /* ---------- screens */
  function computeScreenLevels() {
    const screens = asArray(D.screens);
    const edges = allPageLinks();
    const byId = Object.fromEntries(screens.map(function (s) { return [s.id, s]; }));
    const level = {};
    let queue = screens.filter(function (s) { return s.kind === 'tab' || s.kind === 'home' || /^(\/|home|\/home)$/.test(s.route || ''); })
      .map(function (s) { return s.id; });
    if (!queue.length) {
      const incoming = new Set(edges.map(function (e) { return e.b; }));
      queue = screens.filter(function (s) { return !incoming.has(s.id); }).map(function (s) { return s.id; });
    }
    if (!queue.length && screens.length) queue = [screens[0].id];
    queue.forEach(function (id) { level[id] = 0; });
    while (queue.length) {
      const curr = queue.shift();
      for (const edge of edges) {
        if (edge.a === curr && level[edge.b] == null && byId[edge.b]) {
          level[edge.b] = level[curr] + 1;
          queue.push(edge.b);
        }
      }
    }
    const cols = [];
    const lost = [];
    screens.forEach(function (scr) {
      if (level[scr.id] == null) {
        lost.push(scr);
      } else {
        if (!cols[level[scr.id]]) cols[level[scr.id]] = [];
        cols[level[scr.id]].push(scr);
      }
    });
    return { cols: cols.filter(Boolean), lost: lost, byId: byId };
  }

  function dynamicPlaceholder(expr) {
    let parts = String(expr || '')
      .replace(/^r'\$' \+ /, '')
      .split('(')[0]
      .replace(/[!?]|<.*/g, '')
      .split('.')
      .filter(Boolean);
    if (String(expr || '').includes('(') && parts.length > 1) parts.pop();
    const last = parts.pop() || 'value';
    return /^(context|items|cart|""|read)$/.test(last) ? 'value' : last;
  }

  function renderWire(item) {
    const kind = item[0];
    const text = item[1];
    if (kind === 'slider') return el('span', { class: 'w slider' });
    const isDyn = /^\$?\{/.test(text || '');
    const known = realText(text);
    let value = known || String(text || '').replace(/\{([^{}]*)\}?/g, function (_, inner) {
      return dynamicPlaceholder(inner);
    });
    if (kind === 'image') value = /network/.test(text || '') ? 'image from network' : (text || 'image');
    if (kind === 'icon') value = '◦ ' + (text || 'icon button');
    if (kind === 'list') value = 'list';
    if (kind === 'button' && text === 'button') value = 'button (label varies)';
    if (kind === 'input' && text === 'input') value = 'text field';
    return el('span', { class: 'w ' + kind + (isDyn && !known ? ' dyn' : ''), dir: 'auto' }, value || '…');
  }

  function humanizeFileStem(filePath) {
    const stem = baseName(filePath).replace(/\.dart$/i, '');
    return stem ? titleCase(stem) : 'Service or loader';
  }

  /* ---------- flows */
  function buildFlowSteps(trigger) {
    const lanes = [];
    const ensureLane = function (id, kind) {
      let idx = lanes.findIndex(function (l) { return l.id === id; });
      if (idx < 0) {
        lanes.push({ id: id, k: kind });
        idx = lanes.length - 1;
      }
      return id;
    };
    const uiLane = ensureLane(trigger.w, 'ui');
    const stepList = [];
    const pushStep = function (step) {
      if (stepList.length < 70) stepList.push(step);
    };
    const walk = function (node, from) {
      const me = ensureLane(String(node.c || '').replace(/^var:/, ''), node.logic ? 'logic' : 'data');
      if (node.if && !/state is/.test(node.if)) {
        pushStep({ k: 'note', a: from, t: 'if ' + cut(node.if, 46), f: node.f, l: node.l });
      }
      pushStep({ k: 'call', a: from, b: me, t: node.m === 'call' ? 'call()' : node.m + '()', f: node.f, l: node.l });
      asArray(node.ch).forEach(function (child) {
        if (child.emit) {
          pushStep({ k: 'state', a: me, b: uiLane, t: cut(child.emit, 38), f: node.f, l: child.l });
          const rx = asArray(D.rx && D.rx[child.emit]);
          const mine = rx.filter(function (item) { return item.w === trigger.w; });
          const list = (mine.length ? mine : rx).slice(0, 5);
          list.forEach(function (item) {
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
          const codes = asArray(api.st).map(function (st) {
            return String(st).replace(/.*statusCode\s*/, '').replace('== ', '');
          }).join(', ');
          pushStep({
            k: 'back',
            a: 'Server',
            b: me,
            t: (codes ? 'checks ' + codes + ' · ' : '') + cut(String(api.ret || '').replace(/^Future<(.*)>$/, '$1') || 'response', 30),
            f: api.f,
            l: api.l,
          });
        } else if (child.store) {
          ensureLane('Device storage', 'ext');
          pushStep({
            k: 'store',
            a: me,
            b: 'Device storage',
            t: child.store.op + ' ' + cut(child.store.k, 20),
            f: child.store.f,
            l: child.store.l,
          });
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
    const lanes = built.lanes;
    const stepList = built.steps;
    const laneWidth = 186;
    const rowHeight = 33;
    const top = 62;
    const width = Math.max(laneWidth, lanes.length * laneWidth + 80);
    const height = top + stepList.length * rowHeight + 20;
    const xOf = function (id) {
      return lanes.findIndex(function (l) { return l.id === id; }) * laneWidth + laneWidth / 2;
    };
    const colors = {
      call: 'currentColor',
      state: 'var(--route)',
      api: 'var(--green)',
      back: 'var(--green)',
      store: 'var(--brown)',
      throw: 'var(--red)',
      react: 'var(--route)',
      note: 'var(--mut)',
    };
    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      width: width,
      height: height,
      role: 'img',
      'aria-label': 'Sequence of ' + stepList.length + ' steps starting at ' + trigger.w,
    });
    appendAll(svg, svgEl(
        'defs',
        {},
        ['call', 'state', 'api', 'back', 'store'].map(function (kind) {
          return svgEl(
            'marker',
            {
              id: 'm-' + kind,
              viewBox: '0 0 10 10',
              refX: 9,
              refY: 5,
              markerWidth: 7,
              markerHeight: 7,
              orient: 'auto-start-reverse',
            },
            svgEl('path', { d: 'M0 0L10 5L0 10z', fill: colors[kind] })
          );
        })
      )
    );

    const borderColor = {
      ui: 'var(--route)',
      logic: 'var(--blue)',
      data: 'var(--line)',
      ext: 'var(--brown)',
    };
    lanes.forEach(function (lane, idx) {
      const cx = idx * laneWidth + laneWidth / 2;
      const roleLabel = lane.k === 'ui'
        ? 'screen'
        : lane.k === 'logic'
          ? 'logic'
          : lane.k === 'ext'
            ? 'outside the app'
            : /UseCase$/.test(lane.id)
              ? 'use case'
              : /Repo/.test(lane.id)
                ? 'repository'
                : /Source/.test(lane.id)
                  ? 'data source'
                  : 'service';
      appendAll(svg, svgEl('line', { x1: cx, x2: cx, y1: 46, y2: height, stroke: 'var(--line)', 'stroke-width': 1.5 }),
        svgEl('rect', {
          x: cx - laneWidth / 2 + 6,
          y: 4,
          width: laneWidth - 12,
          height: 42,
          rx: 6,
          fill: 'var(--soft)',
          stroke: borderColor[lane.k],
          'stroke-width': 1.5,
        }),
        svgEl('text', { x: cx, y: 21, 'text-anchor': 'middle', 'font-size': 12, 'font-weight': 600 }, cut(lane.id, 25)),
        svgEl('text', { x: cx, y: 37, 'text-anchor': 'middle', 'font-size': 11, style: 'fill:var(--mut)' }, roleLabel)
      );
    });

    stepList.forEach(function (step, idx) {
      const y = top + idx * rowHeight + 18;
      const a = xOf(step.a);
      const col = colors[step.k] || 'currentColor';
      const href = buildSourceHref(step.f, step.l);
      const groupAttrs = {};
      let node;
      if (href) {
        groupAttrs.href = href;
        if (state.editor === 'github') {
          groupAttrs.target = '_blank';
          groupAttrs.rel = 'noopener noreferrer';
        }
        node = svgEl('a', groupAttrs);
      } else {
        node = svgEl('g');
      }
      node.append(svgEl('title', {}, step.t + ' — ' + step.f + ':' + step.l));
      if (step.b && step.b !== step.a) {
        const b = xOf(step.b);
        const dir = b > a ? 1 : -1;
        node.append(
          svgEl('line', {
            x1: a + 3 * dir,
            x2: b - 3 * dir,
            y1: y,
            y2: y,
            stroke: col,
            'stroke-width': 1.6,
            'stroke-dasharray': step.k === 'back' || step.k === 'state' ? '5 4' : null,
            'marker-end': 'url(#m-' + step.k + ')',
          }),
          svgEl('text', {
            x: a + (dir > 0 ? 10 : -10),
            y: y - 5,
            'text-anchor': dir > 0 ? 'start' : 'end',
            'font-size': 12.5,
            style: 'fill:' + col + ';paint-order:stroke;stroke:var(--card);stroke-width:4px',
          }, step.t)
        );
      } else {
        const prefix = step.k === 'call' ? 'calls own ' : step.k === 'react' ? '↳ ' : '';
        node.append(
          svgEl('circle', { cx: a, cy: y - 4, r: 4, fill: col }),
          svgEl('text', {
            x: a + 10,
            y: y,
            'font-size': 12.5,
            style: 'fill:' + col + ';paint-order:stroke;stroke:var(--card);stroke-width:4px',
          }, prefix + step.t)
        );
      }
      appendAll(svg, node);
    });
    return svg;
  }

  /** `validateFirstPage` as "Validate first page". */
  function methodWords(name) {
    const words = String(name || '').replace(/^_+/, '').replace(/([a-z0-9])([A-Z])/g, '$1 $2').replace(/_/g, ' ').toLowerCase();
    return words.charAt(0).toUpperCase() + words.slice(1);
  }

  function isBack(trigger) {
    return /PopScope|onWillPop|onPop/.test(trigger.on || '');
  }

  /** True when a person starts it; false when the page or a value change does. */
  function byPerson(trigger) {
    return isBack(trigger) || /tap|press|click|submit|onChanged|refresh|confirm|select|dismiss|swipe|drag/i.test((trigger.on || '').split('.').pop());
  }

  function triggerLabel(trigger) {
    if (trigger.scr === 'App start') return 'App launches';
    if (isBack(trigger)) return 'Go back';
    return edgeLabel(trigger) || methodWords(trigger.e || trigger.m);
  }

  /** How it starts, in words: "Tap · MainButton". */
  function triggerHow(trigger) {
    const parts = String(trigger.on || '').split('.');
    const event = parts.pop();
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
    const triggers = asArray(D.trig).filter(function (t) {
      if (areaName && areaOf(t.f) !== areaName && areaOf(screenFile(t.scr)) !== areaName) return false;
      const id = [t.scr, t.T, t.e || t.m, triggerLabel(t), byPerson(t)].join('|');
      return seen.has(id) ? false : seen.add(id);
    });
    if (!triggers.length) {
      appendAll(main, areaName ? null : el('h2', {}, 'Actions'),
        el('p', { class: 'empty' }, 'No taps could be followed to the logic ' + (areaName ? 'in this feature.' : 'in this project.') + ' This is a gap in the scan, not proof that nothing happens.'));
      return;
    }
    const grouped = {};
    triggers.forEach(function (t, idx) {
      if (!grouped[t.scr]) grouped[t.scr] = [];
      grouped[t.scr].push([t, idx]);
    });
    const right = el('div', { class: 'box' });
    const buttons = [];

    const showTrigger = function (idx) {
      buttons.forEach(function (btn, j) {
        if (btn) btn.setAttribute('aria-pressed', idx === j ? 'true' : 'false');
      });
      const trigger = triggers[idx];
      replaceAll(right, el('h2', {}, el('bdi', {}, triggerLabel(trigger))),
        el(
          'p',
          { class: 'sm mut' },
          triggerHow(trigger), ' in ', trigger.w, ', runs ', el('code', {}, trigger.T + '.' + (trigger.e || trigger.m)), ' ',
          makeSourceLink(trigger.f, trigger.l),
          '. Every branch in the code is shown, so one real run takes only some of these steps. Click a step to open its source.'
        ),
        el('div', { class: 'scroll' }, renderSequenceSvg(trigger))
      );
    };

    const entryButton = function (pair) {
      const trigger = pair[0];
      const idx = pair[1];
      const btn = el('button', { type: 'button', 'aria-pressed': 'false', onclick: function () { showTrigger(idx); } },
        el('span', { dir: 'auto' }, triggerLabel(trigger)), el('br'),
        el('span', { class: 'mut sm' }, triggerHow(trigger)));
      buttons[idx] = btn;
      return withMenu(btn, function () { return fileMenu(trigger.f, trigger.l); });
    };
    const list = el(
      'div',
      { class: 'box list' },
      Object.entries(grouped)
        .sort(function (a, b) {
          return (b[0] === 'App start') - (a[0] === 'App start');
        })
        .map(function (entry) {
          const screenName = entry[0];
          const items = entry[1];
          const own = items.filter(function (p) { return byPerson(p[0]); });
          const auto = items.filter(function (p) { return !byPerson(p[0]); });
          return [
            el('h3', {}, niceName(screenName)),
            own.sort(function (a, b) { return isBack(a[0]) - isBack(b[0]); }).map(entryButton),
            auto.length ? el('details', { class: 'auto', open: !own.length }, el('summary', {}, 'Runs by itself ', auto.length), auto.map(entryButton)) : null,
          ];
        })
    );

    const total = D.ntrig != null ? D.ntrig : triggers.length;
    appendAll(main, areaName ? null : el('h2', {}, 'Actions'),
      areaName ? null : el(
        'p',
        { class: 'mut' },
        'What happens after each tap, from the button to the server and back to the screen. ' +
          total +
          ' places in the interface start logic' +
          (triggers.length < total ? '; repeats on one page are shown once.' : '.')
      ),
      el('div', { class: 'two' }, list, right)
    );
    const firstApi = triggers.findIndex(function (t) {
      return byPerson(t) && JSON.stringify(t.tr || '').includes('"api"');
    });
    showTrigger(firstApi >= 0 ? firstApi : 0);
  }

  /* ---------- state */
  function renderStateMachine(holder) {
    const events = asArray(holder.ev).length
      ? holder.ev.map(function (ev) {
          return {
            n: ev.e,
            m: asArray(holder.m).find(function (method) { return method.n === ev.h; }),
          };
        })
      : asArray(holder.m)
          .filter(function (method) { return asArray(method.emit).length > 0; })
          .map(function (method) { return { n: method.n + '()', m: method }; });
    const states = Array.from(new Set(events.flatMap(function (ev) {
      return asArray(ev.m && ev.m.emit);
    })));
    if (!events.length || !states.length) return null;
    const eSlice = events.slice(0, 9);
    const sSlice = states.slice(0, 9);
    const rowH = 30;
    const height = Math.max(eSlice.length, sSlice.length) * rowH + 8;
    const width = 560;
    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      style: 'width:100%;min-width:440px;height:auto',
      role: 'img',
      'aria-label': 'Events on the left lead to states on the right',
    });
    eSlice.forEach(function (ev, i) {
      asArray(ev.m && ev.m.emit).forEach(function (targetState) {
        const j = sSlice.indexOf(targetState);
        if (j >= 0) {
          appendAll(svg, svgEl('path', {
            d: 'M212 ' + (i * rowH + 18) + 'C270 ' + (i * rowH + 18) + ' 280 ' + (j * rowH + 18) + ' 338 ' + (j * rowH + 18),
            fill: 'none',
            stroke: /fail|error/i.test(targetState) ? 'var(--red)' : 'var(--blue)',
            'stroke-width': 1.4,
            opacity: 0.75,
          }));
        }
      });
    });
    eSlice.forEach(function (ev, i) {
      appendAll(svg, svgEl('rect', { x: 2, y: i * rowH + 5, width: 210, height: 25, rx: 5, fill: 'var(--soft)', stroke: 'var(--line)' }),
        svgEl('text', { x: 12, y: i * rowH + 22, 'font-size': 12.5 }, cut(ev.n, 30))
      );
    });
    sSlice.forEach(function (targetState, i) {
      appendAll(svg, svgEl('rect', {
          x: 338,
          y: i * rowH + 5,
          width: 220,
          height: 25,
          rx: 12,
          fill: 'none',
          stroke: /fail|error/i.test(targetState) ? 'var(--red)' : 'var(--blue)',
        }),
        svgEl('text', { x: 350, y: i * rowH + 22, 'font-size': 12.5 }, cut(targetState, 31))
      );
    });
    return el('div', { class: 'scroll' }, svg);
  }

  function viewState(main) {
    const usedBy = {};
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.logic).forEach(function (name) {
        if (!usedBy[name]) usedBy[name] = [];
        usedBy[name].push(scr.id);
      });
    });
    const list = asArray(D.logic).slice().sort(function (a, b) {
      return asArray(b.states).length - asArray(a.states).length;
    });
    appendAll(main, el('h2', {}, 'Where state lives and how it changes'),
      el(
        'p',
        {},
        Object.entries(D.kinds || {}).map(function (entry) {
          return el('span', { class: 'tag k' }, entry[1] + ' × ' + entry[0]);
        }),
        Object.entries(D.prov || {}).map(function (entry) {
          return el('span', { class: 'tag' }, entry[1] + ' × ' + entry[0]);
        })
      ),
      el('p', { class: 'mut' }, 'Left: what can happen. Right: the states it can lead to. Red marks failure states.')
    );
    const grid = el('div', { class: 'grid wide' });
    const draw = function (query) {
      const term = String(query || '').toLowerCase();
      const matched = list.filter(function (item) {
        return String(item.n || '').toLowerCase().includes(term);
      });
      grid.replaceChildren.apply(
        grid,
        matched.slice(0, 24).map(function (holder) {
          const users = Array.from(new Set([].concat(usedBy[holder.n] || [], usedBy[holder.prov] || [])));
          return el(
            'div',
            { class: 'box' },
            el('h3', {}, holder.n, ' ', el('span', { class: 'tag k' }, holder.k)),
            el('p', { class: 'sm' }, makeSourceLink(holder.f, holder.l)),
            renderStateMachine(holder) || el(
              'p',
              { class: 'sm mut' },
              String(holder.k || '').includes('ValueNotifier')
                ? 'Watched values: ' + holder.x
                : 'No state change found by name: ' + cut(asArray(holder.m).map(function (m) { return m.n; }).join(', '), 120)
            ),
            asArray(holder.deps).length > 0
              ? el('p', { class: 'sm' }, 'Depends on: ', holder.deps.slice(0, 6).map(function (dep) {
                  return el('span', { class: 'tag' }, dep);
                }))
              : null,
            users.length > 0
              ? el('p', { class: 'sm', style: 'margin:0' }, 'Used by: ', users.slice(0, 8).map(function (scrId) {
                  return el('span', { class: 'tag' }, scrId);
                }))
              : null
          );
        })
      );
      if (matched.length > 24) {
        appendAll(grid, el('p', { class: 'mut' }, (matched.length - 24) + ' more. Use the filter to find them.'));
      }
      if (!matched.length) {
        appendAll(grid, el('p', { class: 'mut' }, 'No state holders match this filter.'));
      }
    };

    if (list.length > 12) {
      const filter = makeFilterInput('sq', 'Filter state holders', 'Filter by name', function () {
        draw(filter.input.value);
      });
      appendAll(main, filter.wrapper);
    }
    appendAll(main, grid);
    draw('');
  }

  /* ---------- network */
  function viewNetwork(main) {
    const apiList = asArray(D.api);
    const fromScreens = {};
    asArray(D.screens).forEach(function (scr) {
      asArray(scr.api).forEach(function (entry) {
        if (!fromScreens[entry]) fromScreens[entry] = [];
        fromScreens[entry].push(scr.id);
      });
    });
    const groups = {};
    const verbCounts = {};
    apiList.forEach(function (api) {
      verbCounts[api.v] = (verbCounts[api.v] || 0) + 1;
      const segs = formatApiPath(api.u)
        .replace(/^https?:\/\/[^/]+/, '')
        .split(/[/?]/)
        .filter(function (part) { return Boolean(part) && part !== 'api'; });
      const key = api.v === 'WS'
        ? 'Live messages over WebSocket'
        : !api.u
          ? 'Address built at runtime'
          : '/' + (segs[0] || '');
      if (!groups[key]) groups[key] = [];
      groups[key].push(api);
    });
    const localBaseFinding = FINDINGS.find(function (f) { return f.rule === 'local-base-url'; });
    appendAll(main, el('h2', {}, countLabel(apiList.length, 'API call') + ' in the code'),
      el(
        'p',
        {},
        Object.entries(verbCounts).map(function (entry) {
          return el('span', { class: 'tag' }, el('span', { class: 'verb ' + entry[0] }, entry[0]), ' ' + entry[1]);
        }),
        localBaseFinding ? el('span', { class: 'tag b' }, localBaseFinding.detail) : null
      )
    );
    const box = el('div');
    const draw = function (query) {
      const term = String(query || '').toLowerCase();
      const blocks = Object.entries(groups)
        .sort(function (a, b) {
          return (/^\//.test(b[0]) - /^\//.test(a[0])) || (b[1].length - a[1].length);
        })
        .map(function (entry) {
          const groupName = entry[0];
          const matched = entry[1].filter(function (api) {
            return (groupName + (api.u || '') + (api.c || '') + (api.m || '')).toLowerCase().includes(term);
          });
          if (!matched.length) return null;
          return el(
            'div',
            { class: 'box mt' },
            el('h3', {}, groupName),
            buildTable(
              ['Call', 'Sends', 'Returns', 'Checks', 'Reached from', 'Code'],
              matched.map(function (api) {
                const lookupKey = api.v + ' ' + (api.u || 'None');
                return [
                  [
                    el('span', { class: 'verb ' + api.v }, api.v),
                    ' ',
                    el('code', {}, cut(formatApiPath(api.u), 90)),
                    api.auth ? el('div', { class: 'sm mut' }, 'with login token') : null,
                  ],
                  asArray(api.bk).length
                    ? el('code', {}, api.bk.join(', '))
                    : api.b
                      ? el('code', {}, cut(api.b, 44))
                      : el('span', { class: 'mut' }, '–'),
                  el('code', {}, cut(String(api.ret || '–').replace(/^Future<(.*)>$/, '$1'), 40)),
                  asArray(api.st).length
                    ? el('code', {}, api.st.map(function (s) {
                        return String(s).replace(/.*statusCode\s*/, '').replace('== ', '');
                      }).join(', '))
                    : el('span', { class: 'mut' }, 'in shared client or not at all'),
                  asArray(fromScreens[lookupKey]).slice(0, 4).map(function (scrId) {
                    return el('span', { class: 'tag' }, scrId);
                  }),
                  makeSourceLink(api.f, api.l),
                ];
              })
            )
          );
        })
        .filter(Boolean);
      box.replaceChildren.apply(box, blocks.length ? blocks : [el('p', { class: 'mut' }, 'No API calls match this filter.')]);
    };

    if (apiList.length > 20) {
      const filter = makeFilterInput('nq', 'Filter API calls', 'Filter by path or class', function () {
        draw(filter.input.value);
      });
      appendAll(main, filter.wrapper);
    }
    appendAll(main, box);
    draw('');
  }

  /* ---------- storage and models */
  function viewData(main) {
    const groups = {};
    asArray(D.store).forEach(function (item) {
      if (!groups[item.k]) groups[item.k] = [];
      groups[item.k].push(item);
    });
    appendAll(main, el('h2', {}, 'What stays on the device'),
      el('p', { class: 'mut' }, 'Grouped by storage key, or by the expression used as the key.'),
      Object.keys(groups).length
        ? el(
            'div',
            { class: 'box' },
            buildTable(
              ['Key', 'Where', 'Read by', 'Written or cleared by'],
              Object.entries(groups).slice(0, 40).map(function (entry) {
                const key = entry[0];
                const items = entry[1];
                const reads = items.filter(function (x) { return /^(get|read|query)/.test(x.op || ''); });
                const writes = items.filter(function (x) { return !/^(get|read|query)/.test(x.op || ''); });
                const renderOps = function (ops) {
                  const unique = Array.from(new Map(ops.map(function (x) { return [x.c + x.m, x]; })).values());
                  return unique.map(function (x) {
                    return el('div', {}, el('code', {}, x.m + '()'), ' ', makeSourceLink(x.f, x.l));
                  });
                };
                return [
                  el('code', {}, cut(key, 50)),
                  el('code', {}, Array.from(new Set(items.map(function (x) { return x.on; }))).join(', ')),
                  renderOps(reads),
                  renderOps(writes),
                ];
              })
            )
          )
        : el('p', { class: 'mut' }, 'No device storage operations were found.')
    );

    const models = asArray(D.models);
    if (models.length) {
      appendAll(main, el('h2', { class: 'mt' }, 'Data models read from JSON'),
        el(
          'div',
          { class: 'grid' },
          models.map(function (model) {
            return el(
              'div',
              { class: 'box' },
              el('h3', {}, model.n),
              el(
                'p',
                { class: 'sm' },
                makeSourceLink(model.f, model.l),
                model.x ? el('span', { class: 'mut' }, ' extends ' + model.x) : null
              ),
              el(
                'ul',
                { class: 'plain' },
                asArray(model.fl).map(function (field) {
                  return el('li', {}, el('code', {}, field[0]), ' ', el('span', { class: 'mut' }, field[1]));
                })
              )
            );
          })
        )
      );
    } else {
      appendAll(main, el('p', { class: 'mt mut' }, 'No model classes with a fromJson factory were found.'));
    }
  }

  /* ---------- languages */
  function viewLanguages(main) {
    const i18n = D.i18n;
    if (i18n && Array.isArray(i18n.langs) && i18n.langs.length) {
      const incomplete = i18n.langs.filter(function (l) { return l.n < i18n.total; }).length;
      const summary = [
        incomplete ? incomplete + ' languages are incomplete.' : 'Every language is complete.',
        asArray(i18n.rtl).length ? 'Right-to-left: ' + i18n.rtl.join(', ') + '.' : '',
        i18n.unused != null ? i18n.unused + ' texts are not used by name anywhere in lib/.' : '',
      ].filter(Boolean).join(' ');
      appendAll(main, el('h2', {}, countLabel(i18n.langs.length, 'language') + ', ' + Number(i18n.total || 0).toLocaleString() + ' texts'),
        el('p', { class: 'mut' }, summary),
        el(
          'div',
          { class: 'box langs' },
          i18n.langs.map(function (lang) {
            const percent = i18n.total ? (lang.n / i18n.total) * 100 : 0;
            return el(
              'div',
              {},
              el('code', {}, lang.c),
              el(
                'div',
                { class: 'bar' },
                el('i', { style: 'width:' + percent + '%' + (percent < 90 ? ';background:var(--brown)' : '') })
              ),
              (percent === 100 ? '100' : Math.min(percent, 99.9).toFixed(percent > 99 ? 1 : 0)) + '%'
            );
          })
        )
      );
      const samples = asArray(i18n.sample);
      if (samples.length && samples[0].v) {
        const codes = Object.keys(samples[0].v);
        appendAll(main, el('h2', { class: 'mt' }, 'The same text in each language'),
          el(
            'div',
            { class: 'box' },
            buildTable(
              ['Key'].concat(codes),
              samples.map(function (sample) {
                return [el('code', {}, sample.k)].concat(
                  codes.map(function (code) {
                    const value = sample.v[code];
                    return el(
                      'span',
                      { lang: code, dir: asArray(i18n.rtl).includes(code) ? 'rtl' : null },
                      value || el('span', { class: 'mut' }, 'missing')
                    );
                  })
                );
              })
            )
          )
        );
      }
    } else {
      appendAll(main, el('h2', {}, 'One language, written directly in the code'),
        el('p', { class: 'mut' }, 'There are no translation files. To translate this project, each text below would have to move into one.')
      );
    }

    const hard = asArray(D.hard);
    const byWidget = {};
    hard.forEach(function (item) {
      const key = item.c || 'Other';
      if (!byWidget[key]) byWidget[key] = [];
      byWidget[key].push(item);
    });
    const hardCount = D.nhard != null ? D.nhard : hard.length;
    appendAll(main, el('h2', { class: 'mt' }, hardCount + ' texts outside translation'),
      el(
        'p',
        { class: 'mut' },
        i18n
          ? 'The first ' + hard.length + ' are shown. Some, such as names, may be meant to stay fixed.'
          : 'Grouped by the widget that shows them.'
      ),
      el(
        'div',
        { class: 'grid' },
        Object.entries(byWidget).map(function (entry) {
          const widgetName = entry[0];
          const items = entry[1];
          return el(
            'div',
            { class: 'box' },
            el('h3', {}, widgetName),
            el(
              'ul',
              { class: 'plain' },
              items.slice(0, 9).map(function (item) {
                return el('li', {}, cut(item.s, 70), ' ', makeSourceLink(item.f, item.l));
              }),
              items.length > 9 ? el('li', { class: 'mut' }, (items.length - 9) + ' more') : null
            )
          );
        })
      )
    );
  }

  /* ---------- platforms */
  function viewPlatforms(main) {
    const plat = D.plat || {};
    const has = D.has || {};
    const listOf = function (arr) {
      const items = asArray(arr);
      return items.length
        ? items.map(function (val) { return el('div', {}, el('code', {}, val)); })
        : el('span', { class: 'no' }, 'none');
    };
    const forPlatforms = function (fn) {
      return PLATFORM_NAMES.map(function (entry) {
        const key = entry[0];
        if (!has[key]) return el('span', { class: 'no' }, '–');
        if (!plat[key]) return el('span', { class: 'mut' }, 'default');
        return fn(plat[key], key);
      });
    };

    appendAll(main, el('h2', {}, 'How each platform differs'),
      el(
        'div',
        { class: 'box' },
        buildTable(
          [''].concat(PLATFORM_NAMES.map(function (entry) { return entry[1]; })),
          [
            ['In the project'].concat(PLATFORM_NAMES.map(function (entry) {
              return has[entry[0]] ? el('span', { class: 'yes' }, 'yes') : el('span', { class: 'no' }, 'no');
            })),
            ['App name'].concat(forPlatforms(function (p) { return p.name || '–'; })),
            ['App ID'].concat(forPlatforms(function (p) { return p.id ? el('code', {}, p.id) : '–'; })),
            ['Oldest version'].concat(forPlatforms(function (p) {
              return p.min ? (/flutter/.test(p.min) ? 'Flutter default' : p.min) : '–';
            })),
            ['Permissions'].concat(forPlatforms(function (p, key) {
              if (key === 'ios') {
                const perms = asArray(p.perm);
                return perms.length
                  ? perms.map(function (item) {
                      return el(
                        'details',
                        {},
                        el('summary', {}, String(item.k || '').replace(/^NS|UsageDescription$/g, '').replace(/([a-z])([A-Z])/g, '$1 $2')),
                        el('span', { class: 'sm' }, item.v)
                      );
                    })
                  : el('span', { class: 'no' }, 'none');
              }
              if (key === 'android') {
                const perms = asArray(p.perm);
                const debugOnly = asArray(p.dbg).filter(function (x) { return !perms.includes(x); });
                return [
                  listOf(perms),
                  debugOnly.map(function (x) {
                    return el('div', { class: 'sm mut' }, 'debug only: ', el('code', {}, x));
                  }),
                ];
              }
              return '–';
            })),
            ['Links that open it'].concat(forPlatforms(function (p) { return listOf(p.links); })),
            ['Runs in background'].concat(forPlatforms(function (p, key) { return key === 'ios' ? listOf(p.bg) : '–'; })),
            ['Native capabilities'].concat(forPlatforms(function (p, key) { return key === 'android' ? '–' : listOf(p.ent); })),
            ['Native extras'].concat(forPlatforms(function (p, key) { return listOf(key === 'android' ? p.comp : p.ext); })),
          ]
        )
      )
    );

    const npb = D.npb || 0;
    appendAll(main, el(
        'h2',
        { class: 'mt' },
        npb ? npb + ' places where the code checks the platform' : 'The Dart code is identical on every platform'
      )
    );
    if (!npb) {
      appendAll(main, el('p', { class: 'mut' }, 'No Platform, TargetPlatform or kIsWeb checks were found in lib/.'));
      return;
    }
    const counts = D.pbc || {};
    const maxCount = Math.max.apply(null, Object.values(counts).concat([1]));
    const checks = asArray(D.pb);
    appendAll(main, el(
        'div',
        { class: 'two' },
        el(
          'div',
          { class: 'box' },
          Object.entries(counts)
            .sort(function (a, b) { return b[1] - a[1]; })
            .map(function (entry) {
              return el(
                'div',
                { style: 'margin-bottom:8px' },
                el(
                  'div',
                  { class: 'sm', style: 'display:flex;justify-content:space-between' },
                  el('code', {}, entry[0]),
                  entry[1]
                ),
                el('div', { class: 'bar' }, el('i', { style: 'width:' + ((entry[1] / maxCount) * 100) + '%' }))
              );
            })
        ),
        el(
          'div',
          { class: 'box' },
          npb > checks.length ? el('p', { class: 'mut sm' }, 'First ' + checks.length + ' shown.') : null,
          buildTable(
            ['Check', 'In', 'Line'],
            checks.map(function (item) {
              return [
                el('code', {}, item.r),
                [el('div', {}, item.c), makeSourceLink(item.f, item.l)],
                el('code', {}, item.s),
              ];
            })
          )
        )
      )
    );
  }

  /* ---------- packages */
  function viewPackages(main) {
    const packages = asArray(D.pk);
    if (!packages.length) {
      appendAll(main, el('h2', {}, 'Packages'), el('p', { class: 'mut' }, 'No packages were listed.'));
      return;
    }
    const groups = {};
    packages.forEach(function (pkg) {
      const cat = pkg.cat || 'Other';
      if (!groups[cat]) groups[cat] = [];
      groups[cat].push(pkg);
    });
    const maxImp = Math.max.apply(null, packages.map(function (p) { return p.imp || 0; }).concat([1]));
    appendAll(main, el('h2', {}, countLabel(packages.length, 'package') + ', grouped by job'),
      el('p', { class: 'mut' }, 'The bar shows how many files import the package. Zero can still be fine, for example for fonts and icons.'),
      el(
        'div',
        { class: 'grid' },
        Object.entries(groups).map(function (entry) {
          const cat = entry[0];
          const items = entry[1].slice().sort(function (a, b) { return (b.imp || 0) - (a.imp || 0); });
          return el(
            'div',
            { class: 'box' },
            el('h3', {}, cat),
            items.map(function (pkg) {
              return el(
                'div',
                { style: 'margin-top:9px' },
                el(
                  'div',
                  { style: 'display:flex;justify-content:space-between;gap:8px' },
                  el(
                    'a',
                    {
                      href: 'https://pub.dev/packages/' + encodeURIComponent(pkg.n),
                      target: '_blank',
                      rel: 'noopener noreferrer',
                    },
                    pkg.n
                  ),
                  el('span', { class: 'sm mut' }, (pkg.v || '') + (pkg.dev ? ' · dev' : ' · ' + (pkg.imp || 0) + ' files'))
                ),
                !pkg.dev
                  ? el('div', { class: 'bar' }, el('i', { style: 'width:' + (((pkg.imp || 0) / maxImp) * 100) + '%' }))
                  : null
              );
            })
          );
        })
      )
    );
  }

  /* ---------- big picture */
  function viewFile(main, index) {
    const file = files()[index];
    if (!file) {
      zoomTo(null);
      return;
    }
    const incoming = asArray(X.imp).filter(function (p) { return p[1] === index; }).map(function (p) { return p[0]; });
    const outgoing = asArray(X.imp).filter(function (p) { return p[0] === index; }).map(function (p) { return p[1]; });
    const makeColumn = function (heading, indices) {
      return el(
        'div',
        { class: 'box' },
        el('h3', {}, heading + ' ' + indices.length),
        el(
          'ul',
          { class: 'plain' },
          indices.slice(0, 24).map(function (k) {
            return el('li', {}, makeFileButton(k), el('span', { class: 'mut sm' }, ' ' + titleCase(files()[k].a)));
          }),
          indices.length > 24 ? el('li', { class: 'mut' }, (indices.length - 24) + ' more') : null
        )
      );
    };

    const facts = []
      .concat(
        asArray(D.screens).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['Screen', x.id, x.l]; }),
        asArray(D.logic).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['State holder', x.n, x.l]; }),
        asArray(D.api).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['API call', x.v + ' ' + formatApiPath(x.u), x.l]; }),
        asArray(D.store).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['Storage', x.op + ' ' + x.k, x.l]; }),
        asArray(D.edges)
          .filter(function (x, j, arr) {
            return x.f === file.f && arr.findIndex(function (y) { return y.f === x.f && y.l === x.l && y.b === x.b; }) === j;
          })
          .map(function (x) { return ['Opens', x.b, x.l]; }),
        asArray(D.ovl).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['Shows ' + x.k, x.txt || x.n, x.l]; }),
        asArray(D.hard).filter(function (x) { return x.f === file.f; }).map(function (x) { return ['Fixed text', x.s, x.l]; })
      )
      .sort(function (a, b) { return (a[2] || 0) - (b[2] || 0); });

    const classes = asArray(X.cls).filter(function (c) { return c.q === index; });
    const fileFindings = findingsForFile(file.f);

    appendAll(main, makeBreadcrumbs([['Whole app', null], [titleCase(file.a), file.a], [baseName(file.f)]]),
      el('h2', {}, baseName(file.f)),
      el('p', {}, makeSourceLink(file.f, null, file.f)),
      el(
        'p',
        {},
        el('span', { class: 'tag k' }, LAYER_NAMES[file.y] || file.y),
        el('span', { class: 'tag' }, (file.n || 0) + ' lines'),
        el('span', { class: 'tag' }, (file.x || 0) + ' decision points'),
        el('span', { class: 'tag' }, countLabel(file.ch || 0, 'change') + ' in a year'),
        D.ntest > 0 ? el('span', { class: 'tag' + (file.t ? '' : ' b') }, file.t ? 'a test uses it' : 'no test uses it directly') : null
      ),
      fileFindings.length
        ? el(
            'div',
            { class: 'box notice', style: 'margin-bottom:14px' },
            el('h3', {}, countLabel(fileFindings.length, 'finding') + ' referencing this file'),
            el(
              'ul',
              { class: 'plain', style: 'margin:0' },
              fileFindings.map(function (f) {
                return el('li', {}, el('span', { class: 'badge ' + f.severity }, f.severity), ' ', f.title, ' ', el('code', { class: 'sm mut' }, f.rule));
              })
            )
          )
        : null,
      el(
        'div',
        { class: 'tri' },
        makeColumn('Used by', incoming),
        el(
          'div',
          { class: 'box' },
          el('h3', {}, 'Found in this file'),
          facts.length
            ? el(
                'ul',
                { class: 'plain' },
                facts.map(function (fact) {
                  return el(
                    'li',
                    {},
                    el('span', { class: 'mut' }, fact[0] + ' '),
                    el('code', {}, cut(fact[1], 60)),
                    ' ',
                    makeSourceLink(file.f, fact[2], 'line ' + fact[2])
                  );
                })
              )
            : el('p', { class: 'mut' }, 'No screens, state, API calls or storage here.'),
          classes.map(function (cls) {
            return el(
              'div',
              { class: 'cls' },
              el('b', {}, cls.n),
              cls.x ? el('span', { class: 'mut sm' }, ' extends ' + cls.x) : null,
              asArray(cls.fl).map(function (field) {
                return el('div', { class: 'sm' }, el('code', {}, field[0]), el('span', { class: 'mut' }, ' ' + field[1]));
              }),
              asArray(cls.m).map(function (method) {
                return el('div', { class: 'sm' }, el('code', {}, method + '()'));
              })
            );
          })
        ),
        makeColumn('Uses', outgoing)
      )
    );
  }

  /* ---------- diagrams */
  function viewDiagrams(main) {
    const box = el('div', { class: 'box mt' });
    const cards = el(
      'div',
      { class: 'cards' },
      DIAGRAM_LIST.map(function (entry) {
        return el(
          'button',
          {
            type: 'button',
            class: 'abox',
            'aria-pressed': entry[0] === state.diagram ? 'true' : 'false',
            onclick: function () {
              state.diagram = entry[0];
              main.replaceChildren();
              viewDiagrams(main);
            },
          },
          el('b', {}, entry[1]),
          el('span', { class: 'sm mut' }, entry[2])
        );
      }),
      [['map', 'Navigation graph', 'How do I reach a screen?'], ['flows', 'Sequence', 'What happens after a tap?'], ['state', 'State machine', 'Which states can it reach?']].map(function (entry) {
        return el(
          'button',
          {
            type: 'button',
            class: 'abox',
            onclick: function () { navigateTab(entry[0]); },
          },
          el('b', {}, entry[1]),
          el('span', { class: 'sm mut' }, entry[2])
        );
      })
    );
    appendAll(main, el('h2', {}, 'Engineering diagrams'),
      el('p', { class: 'mut' }, 'Drawn from the code and its change history. Nothing is sketched by hand.'),
      cards,
      box
    );
    const renderers = {
      context: drawContextDiagram,
      layers: drawLayersDiagram,
      matrix: drawMatrixDiagram,
      classes: drawClassesDiagram,
      hot: drawHotspotsDiagram,
    };
    state.redraw = null;
    renderers[state.diagram](box);
  }

  function drawContextDiagram(container) {
    const systems = {};
    asArray(X.sys).forEach(function (entry) {
      const key = entry[1];
      const count = entry[2];
      if (!systems[key]) systems[key] = { n: 0, a: 0 };
      systems[key].n += count;
      systems[key].a++;
    });
    const list = Object.entries(systems);
    const platforms = Object.entries(D.has || {})
      .filter(function (pair) { return pair[1]; })
      .map(function (pair) { return ({ ios: 'iOS', macos: 'macOS' })[pair[0]] || titleCase(pair[0]); });
    const appName = META.name || D.name || 'App';
    const height = Math.max(270, list.length * 74 + 20);
    const width = 900;
    const cy = height / 2;
    const makeBox = function (x, y, w, heading, desc, color) {
      return [
        svgEl('rect', { x: x, y: y, width: w, height: 54, rx: 7, fill: 'var(--soft)', stroke: color, 'stroke-width': 1.8 }),
        svgEl('text', { x: x + w / 2, y: y + 23, 'text-anchor': 'middle', 'font-weight': 600, 'font-size': 14 }, cut(heading, 24)),
        svgEl('text', { x: x + w / 2, y: y + 41, 'text-anchor': 'middle', 'font-size': 12, style: 'fill:var(--mut)' }, cut(desc, 30)),
      ];
    };
    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      style: 'width:100%;min-width:760px;height:auto',
      role: 'img',
      'aria-label': appName + ' talks to ' + list.map(function (x) { return x[0]; }).join(', '),
    });
    appendAll(svg, svgEl('path', { d: 'M172 ' + cy + 'H336', stroke: 'var(--mut)', 'stroke-width': 1.6 }),
      svgEl('text', { x: 254, y: cy - 8, 'text-anchor': 'middle', 'font-size': 12 }, countLabel(asArray(D.screens).length, 'screen'))
    );
    list.forEach(function (entry, i) {
      const sysName = entry[0];
      const counts = entry[1];
      const y = ((i + 0.5) * height) / list.length;
      const desc = sysName === 'Server'
        ? counts.n + ' API calls, ' + counts.a + ' parts'
        : sysName === 'Device storage'
          ? counts.n + ' reads and writes, ' + counts.a + ' parts'
          : 'used in ' + counts.n + ' files, ' + counts.a + ' parts';
      appendAll(svg, svgEl('path', { d: 'M566 ' + cy + 'C630 ' + cy + ' 640 ' + y + ' 690 ' + y, fill: 'none', stroke: 'var(--route)', 'stroke-width': 1.8 }),
        makeBox(690, y - 27, 200, sysName, desc, 'var(--brown)')
      );
    });
    appendAll(svg, makeBox(10, cy - 27, 162, 'Person using it', platforms.length + ' platforms', 'var(--mut)'),
      makeBox(336, cy - 27, 230, appName, platforms.join(', '), 'var(--route)')
    );
    if (asArray(D.ext).length) {
      appendAll(svg, svgEl('text', { x: 254, y: cy + 20, 'text-anchor': 'middle', 'font-size': 12, style: 'fill:var(--mut)' }, D.ext.length + ' other ways in'));
    }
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
    const svg = svgEl('svg', {
      viewBox: '0 0 880 ' + height,
      style: 'width:100%;min-width:640px;height:auto',
      role: 'img',
      'aria-label': 'Imports between layers',
    });
    asArray(X.le)
      .filter(function (edge) { return edge[0] !== 'shared' && counts[edge[0]] && counts[edge[1]]; })
      .forEach(function (edge) {
        const from = edge[0];
        const to = edge[1];
        const count = edge[2];
        const a = yOf(from);
        const z = yOf(to);
        const down = z > a;
        const dist = Math.abs(rows.indexOf(to) - rows.indexOf(from));
        const x = down ? 560 : 320;
        const bend = (down ? 1 : -1) * (30 + dist * 42);
        const color = isViolation(from, to) ? 'var(--red)' : 'var(--blue)';
        appendAll(svg, svgEl('path', {
            d: 'M' + x + ' ' + (a + 8) + 'C' + (x + bend) + ' ' + (a + 8) + ' ' + (x + bend) + ' ' + (z - 8) + ' ' + x + ' ' + (z - 8),
            fill: 'none',
            stroke: color,
            'stroke-width': 1 + Math.min(6, count / 60),
          }),
          svgEl('circle', { cx: x, cy: z - 8, r: 4, fill: color }),
          svgEl('text', {
            x: x + bend * 0.75,
            y: (a + z) / 2 + 4,
            'font-size': 12.5,
            'text-anchor': 'middle',
            style: 'fill:' + color + ';paint-order:stroke;stroke:var(--card);stroke-width:5px',
          }, count)
        );
      });
    rows.forEach(function (layer) {
      appendAll(svg, svgEl('rect', { x: 320, y: yOf(layer) - 26, width: 240, height: 52, rx: 7, fill: 'var(--soft)', stroke: 'var(--ink)' }),
        svgEl('text', { x: 440, y: yOf(layer) - 3, 'text-anchor': 'middle', 'font-weight': 600, 'font-size': 14 }, LAYER_NAMES[layer]),
        svgEl('text', { x: 440, y: yOf(layer) + 15, 'text-anchor': 'middle', 'font-size': 12, style: 'fill:var(--mut)' }, counts[layer] + ' files')
      );
    });
    const violations = asArray(X.viol);
    appendAll(container, el(
        'p',
        {},
        X.nviol ? countLabel(X.nviol, 'import') + ' point upwards, shown in red. ' : 'No import points the wrong way between these layers. ',
        el('span', { class: 'mut' }, 'Numbers are imports. Layers are inferred from folder and file names.')
      ),
      el('div', { class: 'scroll' }, svg),
      violations.length > 0
        ? el(
            'ul',
            { class: 'plain' },
            violations.slice(0, 12).map(function (v) {
              return el('li', {}, el('span', { class: 'tag b' }, v.w), makeFileButton(fileIndex(v.a)), ' uses ', makeFileButton(fileIndex(v.b)));
            })
          )
        : null
    );
  }

  function drawMatrixDiagram(container) {
    const names = Object.values(getAreas())
      .sort(function (a, b) { return b.lines - a.lines; })
      .slice(0, 24)
      .map(function (a) { return a.n; });
    if (!names.length) {
      appendAll(container, el('p', { class: 'mut' }, 'No areas to compare.'));
      return;
    }
    const areaEdges = asArray(X.ae);
    const values = {};
    areaEdges.forEach(function (e) { values[e[0] + '|' + e[1]] = e[2]; });
    const maxVal = Math.max.apply(null, areaEdges.map(function (e) { return e[2]; }).concat([1]));
    const cell = 24;
    const offset = 150;
    const width = offset + names.length * cell + 60;
    const height = 120 + names.length * cell;
    const out = el('p', { class: 'sm', 'aria-live': 'polite' }, 'Press a square to see which files make the link.');
    let twoWay = 0;

    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      width: width,
      height: height,
      role: 'img',
      'aria-label': 'Matrix of imports between parts of the app',
    });
    names.forEach(function (rowName, i) {
      appendAll(svg, svgEl('text', { x: offset - 8, y: 120 + i * cell + 16, 'text-anchor': 'end', 'font-size': 12 }, cut(titleCase(rowName), 20)),
        svgEl('text', { transform: 'translate(' + (offset + i * cell + 15) + ' 112) rotate(-50)', 'font-size': 12 }, cut(titleCase(rowName), 18))
      );
      names.forEach(function (colName, j) {
        const count = values[rowName + '|' + colName] || 0;
        const back = values[colName + '|' + rowName] || 0;
        if (count && back && i < j) twoWay++;
        const rect = svgEl('rect', {
          x: offset + j * cell,
          y: 120 + i * cell,
          width: cell - 2,
          height: cell - 2,
          rx: 2,
          fill: i === j ? 'var(--line)' : count ? (back ? 'var(--red)' : 'var(--blue)') : 'var(--soft)',
          'fill-opacity': count ? 0.22 + 0.78 * Math.sqrt(count / maxVal) : 1,
        });
        if (count) {
          const desc = titleCase(rowName) + ' uses ' + titleCase(colName) + ': ' + count + ' imports';
          const showDetail = function () {
            const examples = asArray(X.imp).filter(function (pair) {
              return files()[pair[0]] && files()[pair[1]] && files()[pair[0]].a === rowName && files()[pair[1]].a === colName;
            });
            const nodes = [titleCase(rowName) + ' uses ' + titleCase(colName) + ' through ' + countLabel(count, 'import') + '. '];
            examples.slice(0, 6).forEach(function (pair) {
              nodes.push(makeFileButton(pair[0]), ' uses ', makeFileButton(pair[1]), '. ');
            });
            out.replaceChildren.apply(out, nodes);
          };
          rect.setAttribute('tabindex', '0');
          rect.setAttribute('role', 'button');
          rect.setAttribute('aria-label', desc);
          rect.style.cursor = 'pointer';
          appendAll(rect, svgEl('title', {}, desc));
          rect.onclick = showDetail;
          rect.onkeydown = function (ev) {
            if (ev.key === 'Enter' || ev.key === ' ') {
              ev.preventDefault();
              showDetail();
            }
          };
        }
        appendAll(svg, rect);
      });
    });
    appendAll(container, el('p', {}, 'Each row uses the columns that are filled in. Darker means more imports. Red means the two parts use each other: ' + countLabel(twoWay, 'pair') + ' here.'),
      out,
      el('div', { class: 'scroll' }, svg)
    );
  }

  function drawClassesDiagram(container) {
    const byArea = {};
    asArray(X.cls).forEach(function (cls) {
      const file = files()[cls.q];
      if (!file) return;
      if (!byArea[file.a]) byArea[file.a] = [];
      byArea[file.a].push(cls);
    });
    const names = Object.keys(byArea).sort(function (a, b) {
      return byArea[b].length - byArea[a].length;
    });
    if (!names.length) {
      appendAll(container, el('p', { class: 'mut' }, 'No classes were recorded.'));
      return;
    }
    if (!state.diagramArea || !byArea[state.diagramArea]) {
      state.diagramArea = names[0];
    }
    const all = byArea[state.diagramArea];
    const byName = Object.fromEntries(all.map(function (c) { return [c.n, c]; }));
    const edges = [];
    all.forEach(function (cls) {
      [cls.x].concat(asArray(cls.i)).forEach(function (typeName) {
        const clean = String(typeName || '').replace(/<.*/, '');
        if (byName[clean] && clean !== cls.n) edges.push([cls.n, clean, 'is']);
      });
      asArray(cls.fl).forEach(function (field) {
        const tokens = String(field[1] || '').match(/\w+/g) || [];
        tokens.forEach(function (tok) {
          if (byName[tok] && tok !== cls.n) edges.push([cls.n, tok, 'has']);
        });
      });
    });
    const deg = {};
    edges.forEach(function (e) {
      deg[e[0]] = (deg[e[0]] || 0) + 1;
      deg[e[1]] = (deg[e[1]] || 0) + 1;
    });
    const picked = all.slice().sort(function (a, b) {
      return (deg[b.n] || 0) - (deg[a.n] || 0);
    }).slice(0, 18);
    const active = new Set(picked.map(function (c) { return c.n; }));
    const levels = {};
    const calcDepth = function (name, seen) {
      if (levels[name] != null) return levels[name];
      if (seen.includes(name)) return 0;
      const next = edges
        .filter(function (e) { return e[0] === name && active.has(e[1]); })
        .map(function (e) { return calcDepth(e[1], seen.concat([name])); });
      levels[name] = 1 + (next.length ? Math.max.apply(null, next) : -1);
      return levels[name];
    };
    picked.forEach(function (c) { calcDepth(c.n, []); });
    const maxDepth = Math.max.apply(null, picked.map(function (c) { return levels[c.n] || 0; }).concat([0]));
    const elements = {};
    const svg = svgEl('svg', { 'aria-hidden': 'true' });
    const root = el('div', { class: 'map cmap' }, svg);
    for (let d = maxDepth; d >= 0; d--) {
      const colItems = picked.filter(function (c) { return levels[c.n] === d; });
      if (!colItems.length) continue;
      appendAll(root, el(
          'div',
          { class: 'col' },
          colItems.map(function (cls) {
            const btn = el(
              'button',
              { type: 'button', class: 'cls', onclick: function () { zoomTo('~' + cls.q); } },
              el('b', {}, cls.n),
              cls.x ? el('span', { class: 'mut sm' }, 'extends ' + cut(cls.x, 30)) : null,
              asArray(cls.fl).slice(0, 7).map(function (f) {
                return el('span', { class: 'sm' }, el('code', {}, f[0]), el('span', { class: 'mut' }, ' ' + cut(f[1], 24)));
              }),
              asArray(cls.m).slice(0, 4).map(function (m) {
                return el('span', { class: 'sm' }, el('code', {}, m + '()'));
              })
            );
            elements[cls.n] = btn;
            return btn;
          })
        )
      );
    }

    const select = el(
      'select',
      {
        id: 'area-sel',
        onchange: function (ev) {
          state.diagramArea = ev.target.value;
          container.replaceChildren();
          drawClassesDiagram(container);
        },
      },
      names.map(function (name) {
        return el('option', { value: name, selected: name === state.diagramArea }, titleCase(name) + ' (' + byArea[name].length + ')');
      })
    );
    appendAll(container, el(
        'p',
        {},
        el('label', { for: 'area-sel' }, 'Part of the app '),
        select,
        el(
          'span',
          { class: 'mut' },
          ' Solid line: extends or implements. Dashed: holds a value of that type.' +
            (all.length > 18 ? ' The 18 most connected of ' + all.length + ' classes are shown.' : '')
        )
      ),
      el('div', { class: 'scroll' }, root)
    );
    state.redraw = function () {
      drawWires(
        root,
        svg,
        edges
          .filter(function (e) { return active.has(e[0]) && active.has(e[1]); })
          .map(function (e) {
            return {
              a: e[0],
              b: e[1],
              c: e[2] === 'is' ? 'var(--blue)' : 'var(--brown)',
              dash: e[2] === 'has' ? '5 4' : null,
              w: 1.6,
            };
          }),
        function (k) { return elements[k]; }
      );
    };
    state.redraw();
  }

  function drawHotspotsDiagram(container) {
    const entries = files()
      .map(function (file, idx) { return [file, idx]; })
      .filter(function (pair) { return pair[0].ch && pair[0].x; });
    if (!entries.length) {
      appendAll(container, el('p', { class: 'mut' }, 'Not enough git history or complexity data to plot hotspots.'));
      return;
    }
    const width = 900;
    const height = 440;
    const maxCh = Math.max.apply(null, entries.map(function (p) { return p[0].ch; }).concat([2]));
    const maxCx = Math.max.apply(null, entries.map(function (p) { return p[0].x; }).concat([2]));
    const xOf = function (v) { return 60 + Math.sqrt(v / maxCh) * (width - 220); };
    const yOf = function (v) { return height - 40 - Math.sqrt(v / maxCx) * (height - 70); };
    const top = entries.slice().sort(function (a, b) { return b[0].ch * b[0].x - a[0].ch * a[0].x; }).slice(0, 7);
    const topSet = new Set(top.map(function (p) { return p[1]; }));

    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      style: 'width:100%;min-width:680px;height:auto',
      role: 'img',
      'aria-label': 'Files by number of changes and complexity',
    });
    appendAll(svg, svgEl('path', { d: 'M60 20V' + (height - 40) + 'H' + (width - 20), fill: 'none', stroke: 'var(--mut)' }),
      svgEl('text', { x: width - 20, y: height - 14, 'text-anchor': 'end', 'font-size': 13 }, 'More changes in a year → (up to ' + maxCh + ')'),
      svgEl('text', { x: 66, y: 16, 'font-size': 13 }, '↑ More decision points (up to ' + maxCx + ')')
    );
    entries
      .slice()
      .sort(function (a, b) { return Number(topSet.has(a[1])) - Number(topSet.has(b[1])); })
      .forEach(function (pair) {
        const file = pair[0];
        const idx = pair[1];
        const isTop = topSet.has(idx);
        const desc = file.f + ': ' + file.ch + ' changes, ' + file.x + ' decision points';
        const circle = svgEl('circle', {
          cx: xOf(file.ch),
          cy: yOf(file.x),
          r: Math.max(isTop ? 11 : 0, 3 + Math.sqrt(file.n || 0) / 7),
          fill: isTop ? 'var(--red)' : 'var(--blue)',
          'fill-opacity': isTop ? 1 : 0.3,
          tabindex: '0',
          role: 'button',
          'aria-label': desc,
        });
        circle.style.cursor = 'pointer';
        appendAll(circle, svgEl('title', {}, desc));
        circle.onclick = function () { openFileOnMap(file.f); };
        circle.onkeydown = function (ev) {
          if (ev.key === 'Enter' || ev.key === ' ') {
            ev.preventDefault();
            openFileOnMap(file.f);
          }
        };
        appendAll(svg, circle);
      });
    top.forEach(function (pair, i) {
      appendAll(svg, svgEl('text', {
          x: xOf(pair[0].ch),
          y: yOf(pair[0].x) + 4.5,
          'text-anchor': 'middle',
          'font-size': 13,
          'font-weight': 700,
          style: 'fill:var(--card);pointer-events:none',
        }, i + 1)
      );
    });
    const commits = X.commits || 0;
    appendAll(container, el(
        'p',
        {},
        commits < 10
          ? 'Only ' + countLabel(commits, 'change') + ' in the last year, so this chart says little for this project.'
          : 'From ' + commits.toLocaleString() + ' changes in the last year. Files at the top right are complex and change often, so mistakes are more likely there.'
      ),
      el('div', { class: 'scroll' }, svg),
      el(
        'ol',
        { class: 'hotl' },
        top.map(function (pair) {
          return el('li', {}, makeFileButton(pair[1]), el('span', { class: 'mut sm' }, ' ' + pair[0].x + ' decision points, ' + countLabel(pair[0].ch, 'change')));
        })
      )
    );
  }

  /* ---------- code files */
  function squarify(items, x, y, w, h) {
    const out = [];
    const total = items.reduce(function (sum, it) { return sum + it.v; }, 0);
    if (!total || w <= 0 || h <= 0) return out;
    const scale = (w * h) / total;
    let row = [];
    const rest = items.map(function (it) { return Object.assign({}, it, { z: it.v * scale }); });
    const worst = function (list, side) {
      const t = list.reduce(function (sum, it) { return sum + it.z; }, 0);
      return Math.max.apply(null, list.map(function (it) {
        return Math.max((side * side * it.z) / (t * t), (t * t) / (side * side * it.z));
      }));
    };
    const commitRow = function () {
      const t = row.reduce(function (sum, it) { return sum + it.z; }, 0);
      if (w >= h) {
        const colW = t / h;
        let yy = y;
        row.forEach(function (it) {
          const rh = it.z / colW;
          out.push(Object.assign({}, it, { x: x, y: yy, w: colW, h: rh }));
          yy += rh;
        });
        x += colW;
        w -= colW;
      } else {
        const rowH = t / w;
        let xx = x;
        row.forEach(function (it) {
          const cw = it.z / rowH;
          out.push(Object.assign({}, it, { x: xx, y: y, w: cw, h: rowH }));
          xx += cw;
        });
        y += rowH;
        h -= rowH;
      }
      row = [];
    };
    while (rest.length) {
      const side = Math.min(w, h);
      if (!row.length || worst(row.concat([rest[0]]), side) <= worst(row, side)) {
        row.push(rest.shift());
      } else {
        commitRow();
      }
    }
    if (row.length) commitRow();
    return out;
  }

  function viewCodeFiles(main) {
    const allFiles = files();
    if (!allFiles.length) {
      appendAll(main, el('h2', {}, 'Code files'), el('p', { class: 'mut' }, 'No code files were recorded.'));
      return;
    }
    const width = 1180;
    const height = 620;
    const svg = svgEl('svg', {
      viewBox: '0 0 ' + width + ' ' + height,
      style: 'width:100%;min-width:720px;height:auto',
      role: 'img',
      'aria-label': 'Every code file, sized by its number of lines',
    });
    const maxCh = Math.max.apply(null, allFiles.map(function (f) { return f.ch || 0; }).concat([1]));
    const maxCx = Math.max.apply(null, allFiles.map(function (f) { return f.x || 0; }).concat([1]));
    const fillFor = function (file) {
      if (state.sizeBy === 'layer') return ['var(--L-' + file.y + ')', 0.85];
      if (state.sizeBy === 'changes') return ['var(--route)', 0.08 + 0.92 * Math.sqrt((file.ch || 0) / maxCh)];
      if (state.sizeBy === 'complexity') return ['var(--brown)', 0.08 + 0.92 * Math.sqrt((file.x || 0) / maxCx)];
      return [file.t ? 'var(--green)' : 'var(--red)', file.t ? 0.6 : 0.5];
    };

    const areaItems = Object.values(getAreas())
      .map(function (a) { return { v: a.lines, a: a }; })
      .filter(function (item) { return item.v > 0; })
      .sort(function (a, b) { return b.v - a.v; });

    squarify(areaItems, 0, 0, width, height).forEach(function (rect) {
      const showLabel = rect.h > 34 && rect.w > 60;
      const innerItems = rect.a.files
        .map(function (idx) { return { v: allFiles[idx].n || 0, i: idx }; })
        .filter(function (it) { return it.v > 0; })
        .sort(function (a, b) { return b.v - a.v; });
      squarify(innerItems, rect.x + 1.5, rect.y + (showLabel ? 18 : 1.5), rect.w - 3, rect.h - (showLabel ? 19.5 : 3)).forEach(function (cell) {
        const file = allFiles[cell.i];
        const colorPair = fillFor(file);
        const desc = file.f + ': ' + (file.n || 0) + ' lines, ' + (file.x || 0) + ' decision points, ' + (file.ch || 0) + ' changes in a year';
        const node = svgEl('rect', {
          x: cell.x,
          y: cell.y,
          width: Math.max(0, cell.w - 1),
          height: Math.max(0, cell.h - 1),
          fill: colorPair[0],
          'fill-opacity': colorPair[1],
        });
        node.style.cursor = 'pointer';
        node.append(svgEl('title', {}, desc));
        node.onclick = function () { openFileOnMap(file.f); };
        appendAll(svg, node);
      });
      if (showLabel) {
        appendAll(svg, svgEl('text', {
            x: rect.x + 4,
            y: rect.y + 13,
            'font-size': 12.5,
            'font-weight': 600,
          }, cut(titleCase(rect.a.n), Math.floor(rect.w / 7.5)))
        );
      }
    });

    const modes = [['layer', 'Role'], ['complexity', 'Complexity'], ['changes', 'Changes']];
    if (D.ntest) modes.push(['tests', 'Tests']);
    const toggle = el(
      'span',
      { class: 'seg', role: 'group', 'aria-label': 'Colour by' },
      modes.map(function (entry) {
        return el(
          'button',
          {
            type: 'button',
            'aria-pressed': entry[0] === state.sizeBy ? 'true' : 'false',
            onclick: function () {
              state.sizeBy = entry[0];
              main.replaceChildren();
              viewCodeFiles(main);
            },
          },
          entry[1]
        );
      })
    );
    const modeNote = {
      complexity: 'Darker means more decision points, such as if and switch.',
      changes: 'Darker means more changes in the last year.',
      tests: 'Green files are imported by a test. Red files are not, though they may still run in one.',
    };
    const tableBox = el('div', { class: 'box' });
    const drawTable = function (query) {
      const term = String(query || '').toLowerCase();
      const matched = allFiles
        .map(function (file, idx) { return [file, idx]; })
        .filter(function (pair) { return String(pair[0].f || '').toLowerCase().includes(term); })
        .sort(function (a, b) { return (b[0].n || 0) - (a[0].n || 0); });
      replaceAll(tableBox, buildTable(
          ['File', 'Part', 'Role', 'Lines', 'Decision points', 'Changes in a year', 'Used by', 'Uses'],
          matched.slice(0, 40).map(function (pair) {
            const file = pair[0];
            const idx = pair[1];
            return [
              makeFileButton(idx),
              titleCase(file.a),
              LAYER_NAMES[file.y] || file.y,
              file.n || 0,
              file.x || 0,
              file.ch || 0,
              file.in || 0,
              file.out || 0,
            ];
          })
        ),
        matched.length > 40 ? el('p', { class: 'mut' }, (matched.length - 40) + ' more. Filter to find them.') : null
      );
    };
    const filter = makeFilterInput('fq', 'Filter files', 'Filter by file or folder', function () {
      drawTable(filter.input.value);
    });
    appendAll(main, el('h2', {}, 'All ' + allFiles.length + ' code files'),
      el('p', { class: 'mut' }, 'Each rectangle is a file, and its size is its number of lines. Press one to open it. Generated files are left out.'),
      el('div', { class: 'bar2' }, toggle),
      state.sizeBy === 'layer' ? layerLegend() : el('p', { class: 'sm mut' }, modeNote[state.sizeBy]),
      el('div', { class: 'box scroll' }, svg),
      el('h2', { class: 'mt' }, 'File list'),
      filter.wrapper,
      tableBox
    );
    drawTable('');
  }

  /* ---------- health */
  function viewHealth(main) {
    const bySeverity = function (a, b) { return (SEVERITY_ORDER[a.severity] ?? 9) - (SEVERITY_ORDER[b.severity] ?? 9); };
    const count = function (sev) { return FINDINGS.filter(function (f) { return f.severity === sev; }).length; };
    const list = el('div', { class: 'findings' });
    const draw = function () {
      const groups = {};
      FINDINGS.slice().sort(bySeverity).forEach(function (finding) {
        if (state.healthSeverity !== 'all' && finding.severity !== state.healthSeverity) return;
        (groups[finding.rule] = groups[finding.rule] || []).push(finding);
      });
      const entries = Object.entries(groups);
      if (!entries.length) {
        replaceAll(list, el('p', { class: 'empty' }, FINDINGS.length ? 'Nothing of this kind.' : 'No problems found by the current rules.'));
        return;
      }
      replaceAll(list, entries.map(function (entry, i) {
        const items = entry[1];
        const fixes = new Set(items.map(function (f) { return f.fix; }));
        return el('details', { open: i < 3 },
          el('summary', {}, el('i', { class: 'dot sev-' + items[0].severity }), el('b', {}, titleCase(entry[0].replace(/-/g, ' '))),
            el('span', { class: 'mut' }, SEVERITY_LABELS[items[0].severity] || items[0].severity), el('small', {}, items.length)),
          fixes.size === 1 && items[0].fix ? el('p', { class: 'fix' }, items[0].fix) : null,
          items.map(function (finding) {
            const evidence = asArray(finding.evidence);
            return el('article', {},
              el('h3', {}, finding.title),
              finding.detail && finding.detail !== finding.title ? el('p', { class: 'mut' }, finding.detail) : null,
              fixes.size > 1 && finding.fix ? el('p', { class: 'fix' }, finding.fix) : null,
              el('p', { class: 'links' }, evidence.slice(0, 12).map(function (ev) { return makeSourceLink(ev.file, ev.line); }),
                evidence.length && fileIndex(evidence[0].file) >= 0
                  ? el('button', { type: 'button', class: 'lnk', onclick: function () { openFileOnMap(evidence[0].file); } }, 'Show in map')
                  : null));
          }));
      }));
    };
    const tools = el('div', { class: 'bar2' });
    const drawTools = function () {
      replaceAll(tools, segmented('Severity', [
        ['all', 'All ' + FINDINGS.length], ['bug', 'Likely bugs ' + count('bug')], ['risk', 'Risks ' + count('risk')], ['note', 'Notes ' + count('note')],
      ], state.healthSeverity, function (value) { state.healthSeverity = value; drawTools(); draw(); }));
    };
    appendAll(main, el('h2', {}, 'Health'),
      el('p', { class: 'mut' }, 'Found by fixed rules, each with its place in the code. Treat them as leads to check, not verdicts.'), tools, list);
    drawTools();
    draw();
  }

  /* ---------- coverage */
  function viewCoverage(main) {
    const cov = D.cov || {};
    const makeRow = function (label, pair, note) {
      if (!Array.isArray(pair) || pair.length < 2) return null;
      const total = pair[0];
      const resolved = pair[1];
      const widthPct = total ? (resolved / total) * 100 : 0;
      return el(
        'div',
        { style: 'margin-bottom:12px' },
        el(
          'div',
          { style: 'display:flex;justify-content:space-between;gap:10px' },
          el('span', {}, label),
          el('b', {}, pct(resolved, total) + ' (' + resolved + ' of ' + total + ')')
        ),
        el('div', { class: 'bar' }, el('i', { style: 'width:' + widthPct + '%' + (widthPct < 90 ? ';background:var(--brown)' : '') })),
        note ? el('div', { class: 'sm mut' }, note) : null
      );
    };

    const routeNote = [
      asArray(D.ext).length ? D.ext.length + ' start outside a screen, such as web links and notifications.' : '',
      D.selfnav ? D.selfnav + ' reopen the same screen.' : '',
    ].filter(Boolean).join(' ');
    const trigNote = cov.callbacks != null
      ? 'The interface has ' + Number(cov.callbacks).toLocaleString() + ' callbacks in total. Many only change local widget state; this scan does not separate those from missed logic calls.'
      : '';
    const unresolved = asArray(D.unres);

    appendAll(main, el('h2', {}, 'How much of the code was understood'),
      el('p', { class: 'mut' }, 'Coverage is reported per category. There is no single overall percentage, because an average would hide weak areas behind strong ones.'),
      el(
        'div',
        { class: 'grid', style: 'grid-template-columns:repeat(auto-fit,minmax(min(100%,380px),1fr));align-items:start' },
        el(
          'div',
          { class: 'box' },
          el('h3', {}, 'Resolved per category'),
          makeRow('Files read without errors', cov.files),
          makeRow('Places that navigate, matched to a screen', cov.routes, routeNote),
          makeRow('API calls with a known address', cov.api),
          makeRow('Recognised logic calls traced', cov.trig, trigNote)
        ),
        el(
          'div',
          { class: 'box' },
          el('h3', {}, 'Links it could not follow'),
          unresolved.length
            ? el(
                'ul',
                { class: 'plain' },
                unresolved.map(function (item) {
                  return el('li', {}, el('code', {}, cut(item.x, 70)), ' ', makeSourceLink(item.f, item.l));
                })
              )
            : el('p', { class: 'mut' }, 'None.')
        ),
        el(
          'div',
          { class: 'box' },
          el('h3', {}, 'What code alone cannot show'),
          el(
            'ul',
            { class: 'plain' },
            [
              'Real server responses. Those need recorded traffic from a running app.',
              'Why a rule exists. That needs a person’s note.',
              'Permissions that packages add when the app is built.',
              'How a screen really looks. Wireframes show the parts, not the design.',
            ].map(function (text) { return el('li', {}, text); })
          )
        )
      )
    );
  }

  /* ---------- search */
  function searchProject(query) {
    const term = String(query || '').toLowerCase();
    const results = [];
    const add = function (kind, title, detail, action) {
      if (results.length < 60) results.push([kind, title, detail, action]);
    };
    Object.keys(getAreas()).forEach(function (areaName) {
      if (areaName.replace(/_/g, ' ').toLowerCase().includes(term)) {
        add('Part', titleCase(areaName), '', function () { zoomTo(areaName); });
      }
    });
    asArray(D.screens).forEach(function (scr) {
      if (String(scr.id || '').toLowerCase().includes(term)) {
        add('Screen', niceName(scr.id), titleCase(areaOf(scr.f)) || realRoute(scr), function () {
          state.selectedScreen = scr.id;
          navigateTab('map');
        });
      }
    });
    asArray(D.api).forEach(function (api) {
      if (String(api.u || '').toLowerCase().includes(term)) {
        add('API', api.v + ' ' + cut(formatApiPath(api.u), 50), baseName(api.f), function () {
          openFileOnMap(api.f);
        });
      }
    });
    asArray(X.cls).forEach(function (cls) {
      if (String(cls.n || '').toLowerCase().includes(term) && files()[cls.q]) {
        add('Class', cls.n, baseName(files()[cls.q].f), function () {
          openFileOnMap(files()[cls.q].f);
        });
      }
    });
    files().forEach(function (file) {
      if (String(file.f || '').toLowerCase().includes(term)) {
        add('File', baseName(file.f), file.a || '', function () {
          openFileOnMap(file.f);
        });
      }
    });
    TEXTS.forEach(function (item) {
      if (item.search.includes(term)) {
        add('Text', cut(mainText(item), 60), item.places.length ? titleCase(files()[item.places[0][0]].a) : 'not used', function () {
          if (item.places.length) openFileOnMap(files()[item.places[0][0]].f);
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
        .filter(function (tab) { return tab[1].toLowerCase().includes(term.toLowerCase()); })
        .map(function (tab) { return ['Go to', tab[1], '', function () { navigateTab(tab[0]); }]; });
      const matches = term.length < 2 ? pages : pages.concat(searchProject(term)).slice(0, 40);
      state.searchIndex = 0;
      if (!matches.length) {
        input.removeAttribute('aria-activedescendant');
        replaceAll(box, el('p', {}, 'Nothing found for “' + cut(term, 40) + '”.'));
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
        }, el('small', {}, item[0]), el('span', {}, item[1]), item[2] ? el('em', {}, item[2]) : null);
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

  /* ---------- routing & render */
  const VIEWS = {
    big: viewBigPicture,
    map: viewScreens,
    flows: viewFlows,
    state: viewState,
    network: viewNetwork,
    data: viewData,
    journey: viewJourney,
    texts: viewTexts,
    platforms: viewPlatforms,
    packages: viewPackages,
    diagrams: viewDiagrams,
    code: viewCodeFiles,
    health: viewHealth,
    coverage: viewCoverage,
  };

  function render() {
    state.redraw = null;
    renderHeader();
    const main = $('main');
    main.replaceChildren();
    main.classList.remove('bleed');
    const viewFn = VIEWS[state.tab] || VIEWS.big;
    viewFn(main);
  }

  function applyHash() {
    const raw = window.location.hash.slice(1);
    state.fileNotFound = null;
    if (!raw) {
      state.tab = 'big';
      state.zoom = null;
      render();
      return;
    }
    if (raw.startsWith('file=')) {
      let decoded = raw.slice(5);
      try {
        decoded = decodeURIComponent(decoded);
      } catch (_) {
        // Keep raw value if percent-encoding is malformed.
      }
      const norm = normalizeRelPath(decoded);
      const idx = fileIndex(norm);
      state.tab = 'big';
      if (idx >= 0) {
        state.zoom = '~' + idx;
        state.fileNotFound = null;
      } else {
        state.zoom = null;
        state.fileNotFound = norm;
      }
      render();
      return;
    }
    const dash = raw.indexOf('-');
    const tabKey = dash >= 0 ? raw.slice(0, dash) : raw;
    const rest = dash >= 0 ? raw.slice(dash + 1) : '';
    if (VIEWS[tabKey]) {
      state.tab = tabKey;
      state.focus = null;
      try {
        const parts = rest.split('~');
        state.zoom = parts[0] ? decodeURIComponent(parts[0]) : null;
        if (FEATURE_TABS.some(function (t) { return t[0] === parts[1]; })) state.featureTab = parts[1];
      } catch (_) {
        state.zoom = rest || null;
      }
    } else {
      state.tab = 'big';
      state.zoom = null;
    }
    render();
  }

  window.addEventListener('popstate', applyHash);
  window.addEventListener('hashchange', applyHash);
  window.addEventListener('resize', function () {
    if (state.redraw) state.redraw();
  });
  document.addEventListener('DOMContentLoaded', function () {
    setupShell();
    setupMenus();
    setupSearch();
    applyHash();
  });
}());

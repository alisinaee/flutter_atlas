  /* ---------- core constants, state, helpers, texts, links, menus */
  const STORAGE_EDITOR_KEY = 'flutter_atlas_editor';
  const LAYERS = ['interface', 'logic', 'domain', 'data', 'shared'];
  const LAYER_NAMES = {
    interface: msg('Interface'),
    logic: msg('State & logic'),
    domain: msg('Domain & models'),
    data: msg('Data & network'),
    shared: msg('Shared'),
  };
  const SEVERITY_ORDER = { bug: 0, risk: 1, note: 2 };
  const SEVERITY_LABELS = {
    bug: msg('Likely bug'),
    risk: msg('Risk'),
    note: msg('Worth knowing'),
  };
  const TABS = [
    ['overview', msg('Dashboard')],
    ['big', msg('App map')],
    ['journey', msg('User flow')],
    ['map', msg('Screens')],
    ['flows', msg('Actions')],
    ['texts', msg('Texts')],
    ['network', msg('API calls')],
    ['state', msg('State')],
    ['data', msg('Storage')],
    ['code', msg('Files')],
    ['diagrams', msg('Diagrams')],
    ['packages', msg('Packages')],
    ['platforms', msg('Platforms')],
    ['health', msg('Health')],
    ['coverage', msg('Coverage')],
  ];
  const DIAGRAM_LIST = [
    ['context', msg('System context'), msg('What does the app talk to?')],
    ['layers', msg('Layers'), msg('Do dependencies point the right way?')],
    ['matrix', msg('Dependency matrix'), msg('Which parts are tangled together?')],
    ['classes', msg('Classes and data'), msg('What are the types, and how do they relate?')],
    ['hot', msg('Change hotspots'), msg('Which complex code keeps changing?')],
    ['nav', msg('Navigation graph'), msg('How do I reach a screen?')],
    ['sequence', msg('Sequence'), msg('What happens after a tap?')],
    ['state', msg('State machine'), msg('Which states can it reach?')],
  ];
  const PLATFORM_NAMES = [
    ['android', 'Android'],
    ['ios', 'iOS'],
    ['web', msg('Web')],
    ['macos', 'macOS'],
    ['windows', 'Windows'],
    ['linux', 'Linux'],
  ];
  const FEATURE_TABS = [
    ['flow', msg('User flow')],
    ['actions', msg('Actions')],
    ['data', msg('Data')],
    ['texts', msg('Texts')],
    ['code', msg('Code')],
  ];

  const payload = parsePayload();
  const META = payload.meta || {};
  const D = payload.map || {};
  const X = payload.code || {};
  const FINDINGS = Array.isArray(payload.findings) ? payload.findings : [];
  const PROJECT_ROOT = normalizeRoot(payload.projectRoot);
  /* Present only when the project has a flutter_atlas layer, panel or notes. */
  const PROJECT = payload.project || null;
  const PANEL = payload.panel || {};
  const NOTES = Array.isArray(payload.notes) ? payload.notes : [];
  const CUSTOM_VIEWS = PROJECT && Array.isArray(PROJECT.views) ? PROJECT.views : [];
  const SAFE_REPO_URL = sanitizeRepositoryUrl(META.repositoryUrl);
  const HAS_GITHUB = Boolean(SAFE_REPO_URL && META.commit);

  const state = {
    tab: 'overview',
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
    showUnlinked: true,
    showMinimap: true,
    textFilter: 'all',
    textArea: 'all',
    textLang: null,
    textCompare: false,
    textMode: 'cards',
    searchIndex: -1,
    areaCache: null,
    screenById: null,
    fileIndexMap: null,
    textIndex: null,
    screenFileCache: null,
    importsOf: null,
    pageLinks: null,
    toastTimer: null,
    keepSelected: null,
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

  function $(id) { return document.getElementById(id); }
  function asArray(value) { return Array.isArray(value) ? value : []; }

  function normalizeRoot(root) {
    if (typeof root !== 'string') return null;
    const trimmed = root.trim();
    if (!trimmed) return null;
    return trimmed.replace(/\\/g, '/').replace(/\/+$/, '');
  }

  function normalizeRelPath(relPath) {
    return String(relPath || '').replace(/\\/g, '/').replace(/^(\.\/|\/)+/, '');
  }

  function sanitizeRepositoryUrl(raw) {
    if (typeof raw !== 'string') return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    try {
      const parsed = new URL(trimmed);
      if (parsed.protocol !== 'https:' || !parsed.hostname || parsed.username || parsed.password) return null;
      return 'https://' + parsed.host + parsed.pathname.replace(/\/+$/, '').replace(/\.git$/i, '');
    } catch (_) {
      return null;
    }
  }

  function encodePathSegments(relPath) {
    return normalizeRelPath(relPath).split('/').filter(Boolean).map(encodeURIComponent).join('/');
  }

  function encodeAbsPathForScheme(absPath) {
    const normalized = String(absPath || '').replace(/\\/g, '/');
    const isWindowsDrive = /^[A-Za-z]:\//.test(normalized);
    const hasLeadingSlash = normalized.startsWith('/');
    const segments = normalized.split('/').filter(Boolean).map(function (seg, idx) {
      if (idx === 0 && isWindowsDrive && /^[A-Za-z]:$/.test(seg)) return seg;
      return encodeURIComponent(seg);
    });
    return (isWindowsDrive || hasLeadingSlash ? '/' : '') + segments.join('/');
  }

  function joinAbsPath(root, relFile) {
    const rel = normalizeRelPath(relFile);
    return rel ? root + '/' + rel : root;
  }

  function readSavedEditor() {
    try { return window.localStorage ? window.localStorage.getItem(STORAGE_EDITOR_KEY) : null; }
    catch (_) { return null; }
  }

  function saveEditor(value) {
    try { if (window.localStorage) window.localStorage.setItem(STORAGE_EDITOR_KEY, value); }
    catch (_) { /* Storage may be blocked. */ }
  }

  function availableEditors() {
    const options = [];
    if (PROJECT_ROOT) {
      options.push(['vscode', 'VS Code'], ['cursor', 'Cursor'], ['idea', 'Android Studio / IntelliJ']);
    }
    if (HAS_GITHUB) options.push(['github', 'GitHub']);
    options.push(['text', msg('Plain text')]);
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
      return SAFE_REPO_URL + '/blob/' + encodeURIComponent(META.commit) + '/' + encodePathSegments(file) + (cleanLine ? '#L' + cleanLine : '');
    }
    if (!PROJECT_ROOT) return null;
    const absPath = joinAbsPath(PROJECT_ROOT, file);
    if (state.editor === 'vscode') return 'vscode://file' + encodeAbsPathForScheme(absPath) + (cleanLine ? ':' + cleanLine : '');
    if (state.editor === 'cursor') return 'cursor://file' + encodeAbsPathForScheme(absPath) + (cleanLine ? ':' + cleanLine : '');
    if (state.editor === 'idea') return 'idea://open?file=' + encodeURIComponent(absPath) + (cleanLine ? '&line=' + cleanLine : '');
    return null;
  }

  function buildRepoTreeHref() {
    return HAS_GITHUB ? SAFE_REPO_URL + '/tree/' + encodeURIComponent(META.commit) : null;
  }

  /* Safe DOM helpers: never use innerHTML with project data. */
  function el(tag, attrs) {
    const node = document.createElement(tag);
    const props = attrs || {};
    for (const key of Object.keys(props)) {
      const val = props[key];
      if (val == null || (val === false && !key.startsWith('aria'))) continue;
      if (key.startsWith('on') && typeof val === 'function') node[key] = val;
      else node.setAttribute(key, val === true && !key.startsWith('aria') ? '' : String(val));
    }
    for (let i = 2; i < arguments.length; i++) appendChildValue(node, arguments[i]);
    return node;
  }

  function svgEl(tag, attrs) {
    const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
    const props = attrs || {};
    for (const key of Object.keys(props)) {
      const val = props[key];
      if (val != null) node.setAttribute(key, String(val));
    }
    for (let i = 2; i < arguments.length; i++) appendChildValue(node, arguments[i]);
    return node;
  }

  function appendChildValue(parent, value) {
    if (value == null || value === false) return;
    if (Array.isArray(value)) {
      for (const item of value) appendChildValue(parent, item);
      return;
    }
    parent.append(value instanceof Node ? value : document.createTextNode(typeof value === 'number' ? formatNumber(value) : String(value)));
  }

  function appendAll(parent) {
    for (let i = 1; i < arguments.length; i++) appendChildValue(parent, arguments[i]);
  }

  function replaceAll(parent) {
    parent.replaceChildren();
    for (let i = 1; i < arguments.length; i++) appendChildValue(parent, arguments[i]);
  }

  function makeSourceLink(file, line, customLabel) {
    const label = customLabel || (baseName(file) + (line ? ':' + line : ''));
    const href = buildSourceHref(file, line);
    if (!href) {
      return withMenu(el('span', { class: 'mono src-plain', title: file + (line ? ':' + line : '') }, label), function () { return fileMenu(file, line); });
    }
    const attrs = { href: href, class: 'mono', title: file + (line ? ':' + line : '') };
    if (state.editor === 'github') { attrs.target = '_blank'; attrs.rel = 'noopener noreferrer'; }
    return withMenu(el('a', attrs, label), function () { return fileMenu(file, line); });
  }

  function cut(value, maxLen) {
    const text = String(value == null ? '' : value);
    return text.length > maxLen ? text.slice(0, maxLen - 1) + '…' : text;
  }

  function formatApiPath(url) {
    if (!url) return msg('address built at runtime');
    return String(url)
      .replace(/^\{_?base\w*\}/i, '')
      .replace(/\{([^{}]*)\}/g, function (_, inner) {
        return '{' + inner.replace(/\(.*/, '').split('.').pop() + '}';
      })
      .replace(/=\{[^&]*/g, '=…');
  }

  function niceName(name) {
    return String(name || '').replace(/(Screen|View)$/, '').replace(/([a-z])([A-Z])/g, '$1 $2') || String(name || '');
  }

  function titleCase(text) {
    /* The scanner's own name for files outside any feature folder; every other name is the project's. */
    if (text === 'app start') return msg('App start');
    return String(text || '').replace(/_/g, ' ').replace(/^./, function (c) { return c.toUpperCase(); });
  }
  function baseName(filePath) { return String(filePath || '').split('/').pop(); }
  function humanizeFileStem(filePath) {
    const stem = baseName(filePath).replace(/\.dart$/i, '');
    return stem ? titleCase(stem) : msg('Service or loader');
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

  function files() { return asArray(X.files); }

  function fileIndex(filePath) {
    if (!state.fileIndexMap) {
      state.fileIndexMap = Object.create(null);
      files().forEach(function (item, idx) {
        state.fileIndexMap[normalizeRelPath(item.f)] = idx;
      });
    }
    const idx = state.fileIndexMap[normalizeRelPath(filePath)];
    return idx == null ? -1 : idx;
  }

  function areaOf(filePath) {
    const idx = fileIndex(filePath);
    return idx >= 0 ? files()[idx].a : undefined;
  }

  function findingsForFile(filePath) {
    const norm = normalizeRelPath(filePath);
    return FINDINGS.filter(function (finding) {
      return asArray(finding.evidence).some(function (ev) { return normalizeRelPath(ev.file) === norm; });
    });
  }

  function findingsForArea(areaName) {
    return FINDINGS.filter(function (finding) {
      return asArray(finding.evidence).some(function (ev) { return areaOf(ev.file) === areaName; });
    });
  }

  function getAreas() {
    if (state.areaCache) return state.areaCache;
    const map = {};
    files().forEach(function (file, idx) {
      const key = file.a || 'other';
      if (!map[key]) map[key] = { n: key, files: [], lines: 0, scr: 0, api: 0, st: 0, lay: {}, warn: 0, bugs: 0 };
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
          if (finding.severity === 'bug') map[a].bugs++;
        }
      });
    });
    state.areaCache = map;
    return map;
  }

  function areaNamesSorted() {
    return Object.keys(getAreas()).sort(function (a, b) { return a.localeCompare(b); });
  }

  function layerBar(lay) {
    const total = Object.values(lay).reduce(function (a, b) { return a + b; }, 0);
    if (!total) return null;
    return el('span', { class: 'lbar', 'aria-hidden': 'true' }, LAYERS.map(function (layer) {
      return lay[layer] ? el('i', { class: 'L-' + layer, style: 'width:' + ((lay[layer] / total) * 100) + '%' }) : null;
    }));
  }

  function layerLegend() {
    return el('p', { class: 'sm legend' }, LAYERS.map(function (layer) {
      return el('span', {}, el('i', { class: 'L-' + layer }), LAYER_NAMES[layer]);
    }));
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
      let d, ex, ey;
      if (q.top > r.bottom - 4) {
        const y1 = r.bottom - origin.top, y2 = q.top - origin.top, mid = (y2 - y1) / 2;
        d = 'M' + cx + ' ' + y1 + 'C' + cx + ' ' + (y1 + mid) + ' ' + dx + ' ' + (y2 - mid) + ' ' + dx + ' ' + y2;
        ex = dx; ey = y2;
      } else if (q.bottom < r.top + 4) {
        const y1 = r.top - origin.top, y2 = q.bottom - origin.top, mid = (y1 - y2) / 2;
        d = 'M' + cx + ' ' + y1 + 'C' + cx + ' ' + (y1 - mid) + ' ' + dx + ' ' + (y2 + mid) + ' ' + dx + ' ' + y2;
        ex = dx; ey = y2;
      } else {
        const right = q.left > r.left;
        const x1 = (right ? r.right : r.left) - origin.left;
        const x2 = (right ? q.left : q.right) - origin.left;
        const y1 = r.top + r.height / 2 - origin.top;
        const y2 = q.top + q.height / 2 - origin.top;
        const bend = Math.max(12, Math.abs(x2 - x1) / 2) * (right ? 1 : -1);
        d = 'M' + x1 + ' ' + y1 + 'C' + (x1 + bend) + ' ' + y1 + ' ' + (x2 - bend) + ' ' + y2 + ' ' + x2 + ' ' + y2;
        ex = x2; ey = y2;
      }
      const stroke = pair.c || 'var(--line-strong)';
      const width = pair.w || 1.4;
      const opacity = pair.o || 1;
      appendAll(svg,
        svgEl('path', { d: d, fill: 'none', stroke: stroke, 'stroke-width': width, 'stroke-dasharray': pair.dash || null, opacity: opacity }),
        svgEl('circle', { cx: ex, cy: ey, r: width + 1.6, fill: stroke, opacity: opacity })
      );
    });
  }

  /* Navigation & routing helpers */
  function zoomTo(target, tab) {
    state.fileNotFound = null;
    state.focus = null;
    state.featureTab = tab || state.featureTab || 'flow';
    state.zoom = target;
    state.tab = 'big';
    if (target && target.startsWith('~')) {
      const file = files()[Number(target.slice(1))];
      pushHash(file ? '#file=' + encodeURIComponent(file.f) : '#big');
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

  function openScreen(id) {
    state.selectedScreen = id;
    navigateTab('map');
  }

  function navigateTab(tabName) {
    state.fileNotFound = null;
    state.zoom = null;
    state.focus = null;
    state.tab = tabName;
    pushHash('#' + tabName);
    render();
    window.scrollTo(0, 0);
  }

  function pushHash(hash) {
    if (window.location.hash !== hash) window.history.pushState(null, '', hash);
  }

  function formatScanTime(raw) {
    if (!raw) return null;
    const date = new Date(raw);
    if (Number.isNaN(date.getTime())) return String(raw);
    try {
      return date.toLocaleString(UI_LANG, { year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' });
    } catch (_) {
      return date.toISOString();
    }
  }

  /* ---------- texts people see */
  const LANGS = asArray((X.texts || {}).langs);
  const RTL = /^(ar|fa|he|ur|ps|ckb|sd|ug|yi|dv)\b/i;
  const TEXTS = asArray((X.texts || {}).keys).map(function (t) {
    const vals = t.v || {};
    const places = asArray(t.u);
    return {
      key: t.k,
      values: vals,
      places: places,
      fixed: false,
      search: (String(t.k || '') + ' ' + Object.values(vals).join(' ')).toLowerCase(),
    };
  }).concat(asArray((X.texts || {}).fixed).map(function (t) {
    return {
      key: '',
      fixed: true,
      values: { '': String(t.s || '') },
      places: [[t.q, t.l]],
      search: String(t.s || '').toLowerCase(),
    };
  }));
  const TEXT_BY_KEY = Object.fromEntries(TEXTS.filter(function (t) { return t.key; }).map(function (t) { return [t.key, t]; }));

  function textLanguage() {
    if (LANGS.includes(state.textLang)) return state.textLang;
    return LANGS.includes('en') ? 'en' : LANGS[0];
  }

  function mainText(item) {
    return item.values[textLanguage()] || item.values[''] || Object.values(item.values)[0] || item.key || '';
  }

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
    if (!state.screenById) {
      state.screenById = Object.create(null);
      asArray(D.screens).forEach(function (s) { state.screenById[s.id] = s; });
    }
    return state.screenById[id] ? state.screenById[id].f : '';
  }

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
          if (!file || seen.has(to) || file.s || file.y !== 'interface' || (files()[start] && file.a !== files()[start].a)) return;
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

  function dynamicPlaceholder(expr) {
    const parts = String(expr || '').replace(/^r'\$' \+ /, '').split('(')[0].replace(/[!?]|<.*/g, '').split('.').filter(Boolean);
    if (String(expr || '').includes('(') && parts.length > 1) parts.pop();
    const last = parts.pop() || msg('value');
    return /^(context|items|cart|""|read)$/.test(last) ? msg('value') : last;
  }

  function renderWire(item) {
    const kind = item[0];
    const text = item[1];
    if (kind === 'slider') return el('span', { class: 'w slider' });
    const isDyn = /^\$?\{/.test(text || '');
    const known = realText(text);
    let value = known || String(text || '').replace(/\{([^{}]*)\}?/g, function (_, inner) { return dynamicPlaceholder(inner); });
    if (kind === 'image') value = /network/.test(text || '') ? msg('image from network') : (text || msg('image'));
    if (kind === 'icon') value = '◦ ' + (text || msg('icon button'));
    if (kind === 'list') value = msg('list');
    if (kind === 'button' && text === 'button') value = msg('button (label varies)');
    if (kind === 'input' && text === 'input') value = msg('text field');
    return el('span', { class: 'w ' + kind + (isDyn && !known ? ' dyn' : ''), dir: 'auto' }, value || '…');
  }

  function pagePreview(scr, limit) {
    const wire = asArray(scr.wire).filter(function (w) {
      return !/^(…|\{[^}]*\}?)?$/.test(w[1] || '') || realText(w[1]) || w[0] === 'image' || w[0] === 'input';
    }).slice(0, limit);
    const shown = new Set(wire.map(function (w) { return realText(w[1]) || w[1]; }));
    const more = textsOfScreen(scr).map(function (t) { return mainText(t.item); })
      .filter(function (text) { return !shown.has(text); }).slice(0, Math.max(0, limit - wire.length));
    if (!wire.length && !more.length) return el('span', { class: 'w list' }, msg('No fixed texts or standard widgets found'));
    return wire.map(renderWire).concat(more.map(function (text) { return el('span', { class: 'w', dir: 'auto' }, text); }));
  }

  /* ---------- navigation & feature facts */
  function edgeLabel(edge) {
    if (!edge) return '';
    if (Object.prototype.hasOwnProperty.call(TEXT_BY_KEY, edge.txt)) return mainText(TEXT_BY_KEY[edge.txt]);
    return realText(edge.txt) || (edge.txt && !/[{$]/.test(edge.txt) ? edge.txt : '');
  }

  function realRoute(scr) {
    return scr.route && scr.route !== 'opened in place' ? scr.route : '';
  }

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

  function navAreas() {
    const counts = {};
    const add = function (a, b) { if (a && b && a !== b) counts[a + '|' + b] = (counts[a + '|' + b] || 0) + 1; };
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

  function computeScreenLevels() {
    const screens = asArray(D.screens);
    const edges = allPageLinks();
    const byId = Object.fromEntries(screens.map(function (s) { return [s.id, s]; }));
    const level = {};
    let queue = screens.filter(function (s) { return s.kind === 'tab' || s.kind === 'home' || /^(\/|home|\/home)$/.test(s.route || ''); }).map(function (s) { return s.id; });
    if (!queue.length) {
      const incoming = new Set(edges.map(function (e) { return e.b; }));
      queue = screens.filter(function (s) { return !incoming.has(s.id); }).map(function (s) { return s.id; });
    }
    if (!queue.length && screens.length) queue = [screens[0].id];
    const startIds = new Set(queue);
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
    const cols = [], lost = [];
    screens.forEach(function (scr) {
      if (level[scr.id] == null) lost.push(scr);
      else (cols[level[scr.id]] = cols[level[scr.id]] || []).push(scr);
    });
    return { cols: cols.filter(Boolean), lost: lost, byId: byId, startIds: startIds };
  }

  function featureFacts(areaName) {
    const inArea = function (item) { return areaOf(item.f) === areaName; };
    const area = getAreas()[areaName];
    const own = new Set(area ? area.files : []);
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
      flow: facts.screens.length,
      actions: facts.actions.length,
      data: facts.api.length + facts.state.length + facts.store.length,
      texts: facts.texts.length,
      code: area ? area.files.length : 0,
    };
    return facts;
  }

  function featureSummary(areaName) {
    const facts = featureFacts(areaName);
    const list = function (items, write) { return items.length ? items.slice(0, 40).map(write).join('\n') : '- none found'; };
    return '# ' + titleCase(areaName) + ' (' + (META.name || '') + ')\n\nPages:\n' +
      list(facts.screens, function (s) { return '- ' + s.id + ' ' + s.f + ':' + s.l; }) +
      '\n\nAPI calls:\n' + list(facts.api, function (a) { return '- ' + a.v + ' ' + (a.u ? formatApiPath(a.u) : 'address built at runtime') + ' ' + a.f + ':' + a.l; }) +
      '\n\nState:\n' + list(facts.state, function (l) { return '- ' + l.n + ' ' + l.f + ':' + l.l; });
  }

  /* ---------- right-click menus, clipboard & toast */
  const MENUS = new WeakMap();

  function withMenu(node, entries) {
    MENUS.set(node, entries);
    return node;
  }

  function tidyMenu(entries) {
    return entries.filter(function (e) { return e !== undefined; }).filter(function (e, i, list) {
      return e !== null || (i > 0 && i < list.length - 1 && list[i - 1] !== null);
    });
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
      if (ev.shiftKey || String(window.getSelection())) return;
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

  function copyText(text, what) {
    const done = function () { toast(msg('{what} copied', { what: what || msg('Text') })); };
    const byHand = function () {
      const area = el('textarea', { style: 'position:fixed;opacity:0' });
      area.value = text;
      document.body.append(area);
      area.select();
      let ok = false;
      try { ok = document.execCommand('copy'); } catch (_) { ok = false; }
      area.remove();
      if (ok) done();
      else toast(msg('Copying is blocked by this browser'));
    };
    if (window.navigator.clipboard && window.isSecureContext) {
      window.navigator.clipboard.writeText(text).then(done, byHand);
    } else {
      byHand();
    }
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
      href ? [msg('Open in the editor'), function () { window.location.href = href; }] : undefined,
      fileIndex(file) >= 0 ? [msg('Show file details'), function () { openFileOnMap(file); }] : undefined,
      areaOf(file) ? [msg('Go to feature {feature}', { feature: titleCase(areaOf(file)) }), function () { zoomTo(areaOf(file)); }, 'goto'] : undefined,
      null,
      [msg('Copy path'), function () { copyText(place, msg('Path')); }],
      [msg('Copy as a question for AI'), function () { copyText('In ' + (META.name || 'this Flutter project') + ', explain what ' + place + ' does and what depends on it.', msg('Question')); }],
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
      area && !(state.tab === 'big' && state.zoom === area) ? [msg('Go to feature {feature}', { feature: titleCase(area) }), function () { zoomTo(area, 'flow'); }] : undefined,
      state.tab !== 'map' ? [msg('Show among all screens'), function () { openScreen(scr.id); }] : undefined,
    ].concat(fileMenu(scr.f, scr.l).filter(function (e) { return !e || e[2] !== 'goto'; }), [
      [msg('Copy page summary'), function () { copyText(lines(), msg('Summary')); }],
    ]);
  }

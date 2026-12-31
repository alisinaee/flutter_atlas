  /* ---------- language of the report itself (not of the scanned app) */
  /*
   * The English text in the code is the key: msg('Open menu'). Catalogs live in
   * web/i18n/<code>.json; tool/embed_assets.dart packs them into UI_KEYS and
   * UI_CATALOGS. A text without a translation is shown in English.
   *
   * The first argument is always a single-quoted literal, so that
   * tool/ui_messages.dart can find it. Names, paths, routes and texts of the
   * scanned project are facts: they are never passed as the message itself.
   */
  const UI_LANG_KEY = 'flutter_atlas_language';
  const UI_LANGUAGES = [
    ['en', 'English'],
    ['zh-CN', '简体中文'],
    ['es', 'Español'],
    ['pt-BR', 'Português (Brasil)'],
    ['fr', 'Français'],
    ['de', 'Deutsch'],
    ['ru', 'Русский'],
    ['ja', '日本語'],
    ['ko', '한국어'],
    ['ar', 'العربية'],
    ['fa', 'فارسی'],
  ];
  const UI_RTL = ['ar', 'fa'];
  const UI_LANG = pickUiLanguage();
  const UI_IS_RTL = UI_RTL.includes(UI_LANG);
  const UI_PLURALS = new Intl.PluralRules(UI_LANG);
  const UI_TEXTS = new Map(UI_KEYS.map(function (key, idx) {
    return [key, (UI_CATALOGS[UI_LANG] || [])[idx]];
  }));

  document.documentElement.lang = UI_LANG;
  document.documentElement.dir = UI_IS_RTL ? 'rtl' : 'ltr';

  /** The supported language for a tag such as `pt-PT`, or null. */
  function matchUiLanguage(tag) {
    const wanted = String(tag || '').toLowerCase();
    if (!wanted || /^zh-(hant|tw|hk|mo)/.test(wanted)) return null;
    const found = UI_LANGUAGES.find(function (entry) { return entry[0].toLowerCase() === wanted; }) ||
      UI_LANGUAGES.find(function (entry) { return entry[0].split('-')[0] === wanted.split('-')[0]; });
    return found ? found[0] : null;
  }

  /** `?lang=` first, then the saved choice, then the languages of the browser. */
  function pickUiLanguage() {
    let saved = null;
    try { saved = window.localStorage.getItem(UI_LANG_KEY); } catch (_) { /* Storage may be blocked. */ }
    const asked = [new URLSearchParams(window.location.search).get('lang'), saved]
      .concat(window.navigator.languages || []);
    for (const tag of asked) {
      const found = matchUiLanguage(tag);
      if (found) return found;
    }
    return 'en';
  }

  /** Remembers [code] and reloads; the address keeps the open page. */
  function setUiLanguage(code) {
    const url = new URL(window.location.href);
    let stored = false;
    try {
      window.localStorage.setItem(UI_LANG_KEY, code);
      stored = true;
    } catch (_) { /* Storage may be blocked. */ }
    if (stored && !url.searchParams.has('lang')) {
      window.location.reload();
      return;
    }
    if (stored) url.searchParams.delete('lang');
    else url.searchParams.set('lang', code);
    window.location.replace(url.href);
  }

  function formatNumber(n) { return Number(n).toLocaleString(UI_LANG); }

  /** Keeps a name or path in one piece inside a right-to-left sentence. */
  function isolate(value) {
    return UI_IS_RTL && !(value instanceof Node) && !Array.isArray(value) ? '\u2068' + value + '\u2069' : value;
  }

  /** Splits [text] at its `{name}` slots and puts the values of [vars] there. */
  function fillMessage(text, vars) {
    return text.split(/(\{\w+\})/).map(function (part) {
      const slot = /^\{(\w+)\}$/.exec(part);
      if (!slot || !vars || !(slot[1] in vars)) return part;
      const value = vars[slot[1]];
      return isolate(typeof value === 'number' ? formatNumber(value) : value);
    });
  }

  /** The translation of [source] as text: msg('Showing {shown} of {total}', {…}). */
  function msg(source, vars) {
    return fillMessage(UI_TEXTS.get(source) || source, vars).join('');
  }

  /** Like msg, for values that are elements. Returns children for el(). */
  function msgNodes(source, vars) {
    return fillMessage(UI_TEXTS.get(source) || source, vars);
  }

  /** A counted text: plural('{n} page', '{n} pages', count). [other] is the key. */
  function plural(one, other, n, vars) {
    const entry = UI_TEXTS.get(other);
    let text = n === 1 ? one : other;
    if (typeof entry === 'string') text = entry;
    else if (entry) text = entry[UI_PLURALS.select(n)] || entry.other;
    return fillMessage(text, Object.assign({ n: n }, vars)).join('');
  }

  /** Translates index.html: `data-msg` for the text, `data-msg-attrs` for attributes. */
  function translateTemplate() {
    document.querySelectorAll('[data-msg]').forEach(function (node) {
      node.textContent = UI_TEXTS.get(node.textContent) || node.textContent;
    });
    document.querySelectorAll('[data-msg-attrs]').forEach(function (node) {
      node.dataset.msgAttrs.split(' ').forEach(function (name) {
        const source = node.getAttribute(name);
        node.setAttribute(name, UI_TEXTS.get(source) || source);
      });
    });
  }

  function renderUiLanguages() {
    const select = $('lang-sel');
    replaceAll(select, UI_LANGUAGES.map(function (entry) {
      return el('option', { value: entry[0], lang: entry[0], selected: entry[0] === UI_LANG }, entry[1]);
    }));
    select.onchange = function () { setUiLanguage(select.value); };
  }

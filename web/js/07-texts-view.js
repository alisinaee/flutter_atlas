  /* ---------- texts studio: RTL/LTR-safe cards, inline locale comparison, zero-jank search */
  function viewTexts(main) {
    appendAll(main, makeSectionHead('Texts', 'Every text people see in the app, with translations, keys, copy actions, and exact source locations.'));
    const omitted = asArray((X.texts || {}).omitted);
    if (omitted.length) {
      appendAll(main, el('p', { class: 'mut' },
        countLabel(omitted.length, 'language') + ' left out of this report: ',
        el('code', {}, omitted.join(', ')),
        '. Scan again without --languages to include ' + (omitted.length > 1 ? 'them' : 'it') + '.'));
    }
    const unreadable = asArray((X.texts || {}).unres);
    if (unreadable.length) {
      appendAll(main, el('details', { class: 'langs-summary' },
        el('summary', {},
          'Translations that could not be read',
          el('span', { class: 'badge warn' }, String(unreadable.length))
        ),
        el('div', { class: 'langs-summary-body' },
          el('ul', {}, unreadable.map(function (entry) {
            return el('li', {}, makeSourceLink(entry.f, entry.l), ' ', entry.why);
          }))
        )));
    }
    if (!TEXTS.length) {
      appendAll(main, el('div', { class: 'empty-state' }, 'No texts were found in this project.'));
      return;
    }
    const i18n = D.i18n;
    if (i18n && Array.isArray(i18n.langs) && i18n.langs.length > 1) {
      const incomplete = i18n.langs.filter(function (l) { return l.n < i18n.total; }).length;
      appendAll(main, el('details', { class: 'langs-summary' },
        el('summary', {},
          countLabel(i18n.langs.length, 'language') + ' · ' + Number(i18n.total || 0).toLocaleString() + ' keys',
          incomplete ? el('span', { class: 'badge warn' }, incomplete + ' incomplete') : el('span', { class: 'badge ok' }, 'All complete'),
          asArray(i18n.rtl).length ? el('span', { class: 'chip info' }, 'RTL: ' + i18n.rtl.join(', ')) : null,
          i18n.unused ? el('span', { class: 'chip' }, i18n.unused + ' unused') : null
        ),
        el('div', { class: 'langs-summary-body' },
          el('div', { class: 'langs' }, i18n.langs.map(function (lang) {
            const percent = i18n.total ? (lang.n / i18n.total) * 100 : 0;
            return el('div', {},
              el('code', {}, lang.c),
              el('div', { class: 'bar ' + (percent >= 99 ? 'ok' : 'warn') }, el('i', { style: 'width:' + percent + '%' })),
              (percent === 100 ? '100' : Math.min(percent, 99.9).toFixed(percent > 99 ? 1 : 0)) + '%'
            );
          }))
        )
      ));
    }
    textTable(main, TEXTS, 'No texts were found.');
  }

  function textTable(main, items, empty, areaName) {
    if (!items.length) {
      appendAll(main, el('div', { class: 'empty-state' }, empty));
      return;
    }
    const isMissing = function (t) { return !t.fixed && LANGS.some(function (lang) { return !t.values[lang]; }); };
    const statusOf = function (t) {
      if (t.fixed) return ['Hardcoded', 'warn'];
      if (!t.places.length) return ['Unused', ''];
      if (isMissing(t)) return ['Missing', 'err'];
      return ['Translated', 'ok'];
    };

    const filters = [
      ['all', 'All', function () { return true; }],
      ['translated', 'Translated', function (t) { return !t.fixed && t.places.length && !isMissing(t); }],
      ['fixed', 'Hardcoded', function (t) { return t.fixed; }],
      ['missing', 'Missing', isMissing],
      ['unused', 'Unused', function (t) { return !t.places.length; }],
    ].map(function (f) { return f.concat(items.filter(f[2]).length); }).filter(function (f) { return f[0] === 'all' || f[3] > 0; });

    if (!filters.some(function (f) { return f[0] === state.textFilter; })) state.textFilter = 'all';
    if (areaName) state.textArea = 'all';

    let searchVal = '';
    let shown = 60;
    const host = el('div');

    const toolbar = makeSectionToolbar({
      id: areaName ? 'feat-texts-search' : 'texts-search',
      placeholder: 'Search text, key, or file…',
      onSearch: function (val) {
        searchVal = val.trim().toLowerCase();
        shown = 60;
        draw();
      },
    });

    const syncToolbar = function () {
      const lang = textLanguage();
      toolbar.setFilters(
        filters.length > 1 ? segmented('Text status', filters.map(function (f) { return [f[0], f[1] + ' ' + f[3].toLocaleString()]; }), state.textFilter, function (kind) {
          state.textFilter = kind;
          shown = 60;
          syncToolbar();
          draw();
        }) : null,
        !areaName ? makeAreaSelect(state.textArea, function (val) {
          state.textArea = val;
          shown = 60;
          draw();
        }, 'Filter texts by feature') : null
      );
      toolbar.setRight(
        LANGS.length > 1 ? el('select', {
          'aria-label': 'Primary language',
          onchange: function (ev) { state.textLang = ev.target.value; draw(); },
        }, LANGS.map(function (l) { return el('option', { value: l, selected: l === lang }, l.toUpperCase()); })) : null,
        LANGS.length > 1 ? el('button', {
          type: 'button',
          class: 'btn btn-sm' + (state.textCompare ? ' pill on' : ''),
          onclick: function () { state.textCompare = !state.textCompare; syncToolbar(); draw(); },
        }, state.textCompare ? 'Comparing all' : 'Compare languages') : null,
        segmented('Layout', [['cards', 'Cards'], ['table', 'Table']], state.textMode, function (mode) {
          state.textMode = mode;
          syncToolbar();
          draw();
        })
      );
    };

    const matchesItem = function (t) {
      if (state.textArea !== 'all' && !areaName) {
        const inSelected = t.places.some(function (p) { return files()[p[0]] && files()[p[0]].a === state.textArea; });
        if (!inSelected) return false;
      }
      if (!searchVal) return true;
      if (t.search.includes(searchVal)) return true;
      return t.places.some(function (p) {
        const f = files()[p[0]];
        return f && (String(f.f).toLowerCase().includes(searchVal) || String(f.a || '').toLowerCase().includes(searchVal));
      });
    };

    const draw = function () {
      const test = filters.find(function (f) { return f[0] === state.textFilter; })[2];
      const rows = items.filter(function (t) { return test(t) && matchesItem(t); });
      const lang = textLanguage();
      toolbar.setCount(rows.length, items.length, 'texts');

      if (!rows.length) {
        replaceAll(host, el('div', { class: 'empty-state' }, 'No texts match your search or filters.'));
        return;
      }

      const slice = rows.slice(0, shown);
      if (state.textMode === 'cards') {
        replaceAll(host,
          el('div', { class: 'texts-grid' }, slice.map(function (t) {
            const val = mainText(t);
            const missingCurrent = !t.fixed && !t.values[lang];
            const st = statusOf(t);
            return el('article', { class: 'text-card' },
              el('div', { class: 'text-card-top' },
                el('div', { class: 'text-card-key' },
                  el('span', { class: 'badge ' + st[1] }, st[0]),
                  t.key ? el('code', { title: t.key }, t.key) : null
                ),
                el('div', { class: 'text-card-actions' },
                  t.key ? makeCopyButton(t.key, 'Key', 'Key') : null,
                  makeCopyButton(val, 'Text', 'Copy')
                )
              ),
              el('div', { class: 'text-value' + (missingCurrent ? ' missing-val' : ''), dir: 'auto', lang: t.fixed ? null : lang },
                missingCurrent ? 'Missing translation for ' + lang : val
              ),
              state.textCompare && !t.fixed && LANGS.length > 1
                ? el('div', { class: 'lang-compare' }, LANGS.map(function (code) {
                    const lv = t.values[code];
                    return el('div', { class: 'lang-compare-row' },
                      el('code', {}, code),
                      el('span', { dir: RTL.test(code) ? 'rtl' : 'auto', lang: code, class: lv ? '' : 'mut' },
                        lv || el('span', { class: 'badge err' }, 'missing'))
                    );
                  }))
                : null,
              el('div', { class: 'text-card-foot' }, makeExpandablePlaces(t.places, areaName, 2))
            );
          })),
          makePagination(slice.length, rows.length, 60, function () { shown += 60; draw(); }, function () { shown = rows.length; draw(); })
        );
      } else {
        replaceAll(host,
          makeDataTable({
            rows: rows,
            shown: shown,
            pageSize: 60,
            emptyText: 'No texts match.',
            onShowMore: function () { shown += 60; draw(); },
            onShowAll: function () { shown = rows.length; draw(); },
            columns: [
              {
                label: 'Text (' + (lang || 'code') + ')',
                render: function (t) {
                  const val = mainText(t);
                  const missingCurrent = !t.fixed && !t.values[lang];
                  return el('div', {},
                    el('span', { class: 'say', dir: 'auto', lang: t.fixed ? null : lang }, val,
                      missingCurrent ? el('span', { class: 'badge err', style: 'margin-left:6px' }, 'missing ' + lang) : null),
                    state.textCompare && !t.fixed && LANGS.length > 1
                      ? el('div', { class: 'lang-compare', style: 'margin-top:6px' }, LANGS.filter(function (c) { return c !== lang; }).map(function (c) {
                          return el('div', { class: 'lang-compare-row' }, el('code', {}, c), el('span', { dir: RTL.test(c) ? 'rtl' : 'auto', lang: c }, t.values[c] || el('span', { class: 'mut' }, 'missing')));
                        }))
                      : null
                  );
                },
              },
              {
                label: 'Key',
                render: function (t) {
                  return t.key
                    ? el('div', { style: 'display:flex;flex-wrap:nowrap;gap:6px;align-items:center;max-width:220px' },
                        el('code', { class: 'mut', style: 'overflow:hidden;text-overflow:ellipsis;white-space:nowrap', title: t.key }, t.key),
                        makeCopyButton(t.key, 'Key'))
                    : el('span', { class: 'badge warn' }, 'Hardcoded');
                },
              },
              {
                label: 'Status',
                render: function (t) {
                  const st = statusOf(t);
                  return el('span', { class: 'badge ' + st[1] }, st[0]);
                },
              },
              {
                label: 'Where used',
                render: function (t) { return makeExpandablePlaces(t.places, areaName, 2); },
              },
              {
                label: '',
                render: function (t) { return makeCopyButton(mainText(t), 'Text'); },
              },
            ],
          })
        );
      }
    };

    appendAll(main, toolbar.node, host);
    syncToolbar();
    draw();
  }

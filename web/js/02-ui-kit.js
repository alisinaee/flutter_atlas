  /* ---------- reusable studio UI kit */
  /* Where a fact comes from: the scan, a project override, or a note. */
  function isOverride(item) {
    return Boolean(item && item.src && item.src.kind === 'override');
  }

  function overrideNote(src) {
    return el('div', { class: 'src-note' },
      el('span', { class: 'src-tag override' }, msgNodes('Project override · {source}', { source: makeSourceLink(src.file, src.line, src.file + ':' + src.line) })),
      src.reason ? el('span', { class: 'src-reason', dir: 'auto' }, src.reason) : null);
  }

  /** The label of one row. "Static" is written only where an override is listed beside it. */
  function sourceMark(item, mixed) {
    if (isOverride(item)) return overrideNote(item.src);
    return mixed ? el('span', { class: 'src-tag' }, msg('Static')) : null;
  }

  function inferredNotes(notes) {
    if (!notes.length) return null;
    return el('div', { class: 'notes' }, notes.map(function (note) {
      const target = [note.targetKind, note.targetId].filter(Boolean).join(' ');
      return el('div', { class: 'src-note' },
        el('span', { class: 'src-tag inferred' }, msg('Inferred · unverified')),
        el('span', { class: 'src-reason', dir: 'auto' }, note.text),
        target ? el('small', { class: 'mut' }, target) : null,
        note.file ? makeSourceLink(note.file, note.line) : null);
    }));
  }

  function screenNotes(scr) {
    return NOTES.filter(function (note) {
      if (note.targetKind === 'screen' && note.targetId) return note.targetId === scr.id;
      return !note.targetId && note.file === scr.f;
    });
  }

  function apiNotes(api) {
    return NOTES.filter(function (note) {
      if (note.targetKind === 'api' && note.targetId) return note.targetId === api.u || note.targetId === api.v + ' ' + api.u;
      return note.file === api.f && note.line === api.l;
    });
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

  function makeSectionHead(title, subtitle, actions) {
    return el('div', { class: 'section-head' },
      el('div', {}, el('h2', {}, title), subtitle ? el('p', {}, subtitle) : null),
      actions ? el('div', { class: 'section-head-actions' }, actions) : null
    );
  }

  function makeBreadcrumbs(items) {
    return el('nav', { class: 'crumb', 'aria-label': msg('Breadcrumb') }, items.map(function (item, idx) {
      const label = item[0];
      const target = item[1];
      return [
        idx > 0 ? el('span', { class: 'mut', 'aria-hidden': 'true' }, '›') : null,
        target === undefined
          ? el('b', {}, label)
          : el('button', { class: 'lnk', type: 'button', onclick: function () { zoomTo(target); } }, label),
      ];
    }));
  }

  function makeFileButton(index, extra) {
    const file = files()[index];
    if (!file) return el('span', { class: 'mut' }, msg('unknown file'));
    return el('button', {
      class: 'lnk',
      type: 'button',
      title: msg('Open {file} details', { file: file.f }),
      onclick: function () { openFileOnMap(file.f); },
    }, baseName(file.f), extra);
  }

  function makeScreenChip(screenId) {
    if (!screenId) return null;
    return el('button', {
      type: 'button',
      class: 'chip screen',
      title: msg('Open screen {screen}', { screen: niceName(screenId) }),
      onclick: function () { openScreen(screenId); },
    }, niceName(screenId));
  }

  function makeAreaChip(areaName, tab) {
    if (!areaName) return null;
    return el('button', {
      type: 'button',
      class: 'chip area',
      title: msg('Open feature {feature}', { feature: titleCase(areaName) }),
      onclick: function () { zoomTo(areaName, tab || 'flow'); },
    }, titleCase(areaName));
  }

  function makeCopyButton(text, label, buttonLabel) {
    return el('button', {
      type: 'button',
      class: 'copy-btn',
      title: msg('Copy {what}', { what: label || msg('text') }),
      onclick: function (ev) {
        ev.stopPropagation();
        copyText(text, label || msg('Text'));
      },
    }, icon('copy', 'ico-sm'), buttonLabel ? el('span', {}, buttonLabel) : null);
  }

  function makeRoleBadge(role, customText) {
    if (!role || role === 'step') return null;
    const labels = {
      start: msg('Start'),
      hub: msg('Router'),
      end: msg('End'),
      unlinked: msg('No link'),
    };
    return el('span', { class: 'role-badge ' + role }, customText || labels[role] || role);
  }

  function makeExpandablePlaces(places, areaName, initialLimit) {
    const max = initialLimit || 2;
    if (!places || !places.length) {
      return el('span', { class: 'chip unlinked' }, msg('Not used'));
    }
    const sorted = areaName
      ? places.slice().sort(function (a, b) {
          const fa = files()[a[0]], fb = files()[b[0]];
          return ((fb && fb.a === areaName) ? 1 : 0) - ((fa && fa.a === areaName) ? 1 : 0);
        })
      : places;
    const areas = Array.from(new Set(sorted.map(function (p) { return files()[p[0]] ? files()[p[0]].a : ''; }).filter(Boolean)));
    const linksBox = el('div', { class: 'places-links' });
    let expanded = false;
    const toggleBtn = sorted.length > max
      ? el('button', {
          type: 'button',
          class: 'lnk sm',
          onclick: function () {
            expanded = !expanded;
            renderLinks();
          },
        })
      : null;
    const renderLinks = function () {
      const shown = expanded ? sorted : sorted.slice(0, max);
      replaceAll(linksBox, shown.map(function (p) {
        const f = files()[p[0]];
        return f ? makeSourceLink(f.f, p[1]) : null;
      }));
      if (toggleBtn) {
        toggleBtn.textContent = expanded ? msg('Show less') : plural('+{n} more place', '+{n} more places', sorted.length - max);
      }
    };
    renderLinks();
    return el('div', { class: 'places-wrap' },
      areas.length ? el('div', { class: 'places-chips' },
        areas.slice(0, 3).map(function (a) { return makeAreaChip(a, 'texts'); }),
        areas.length > 3 ? el('small', { class: 'mut' }, msg('+{n} more', { n: areas.length - 3 })) : null
      ) : null,
      linksBox,
      toggleBtn
    );
  }

  /**
   * Persistent toolbar: the search input DOM node is created ONCE and never
   * replaced when results update, so typing never loses focus or cursor.
   */
  function makeSectionToolbar(config) {
    const input = el('input', {
      type: 'search',
      id: config.id || null,
      value: config.initialQuery || '',
      placeholder: config.placeholder || msg('Search…'),
      'aria-label': config.placeholder || msg('Search'),
      dir: 'auto',
    });
    const clearBtn = el('button', {
      type: 'button',
      class: 'search-clear',
      'aria-label': msg('Clear search'),
      hidden: !input.value,
      onclick: function () {
        input.value = '';
        clearBtn.hidden = true;
        if (config.onSearch) config.onSearch('');
        input.focus();
      },
    }, '×');
    input.oninput = function () {
      clearBtn.hidden = !input.value;
      if (config.onSearch) config.onSearch(input.value);
    };

    const countBadge = el('span', { class: 'result-count', 'aria-live': 'polite' }, '');
    const searchBox = el('div', { class: 'search-box' }, icon('search'), input, clearBtn);
    const filtersHost = el('div', { class: 'toolbar-row' });
    const rightHost = el('div', { class: 'toolbar-row' });
    const node = el('div', { class: 'section-toolbar' }, searchBox, countBadge, filtersHost, el('div', { class: 'toolbar-spacer' }), rightHost);

    return {
      node: node,
      input: input,
      setCount: function (shown, total, label) {
        if (total != null && shown !== total) countBadge.textContent = msg('{shown} of {total}', { shown: shown, total: total });
        else countBadge.textContent = label ? msg('{n} {label}', { n: shown, label: label }) : formatNumber(shown);
      },
      setFilters: function () {
        filtersHost.replaceChildren();
        for (let i = 0; i < arguments.length; i++) appendChildValue(filtersHost, arguments[i]);
      },
      setRight: function () {
        rightHost.replaceChildren();
        for (let i = 0; i < arguments.length; i++) appendChildValue(rightHost, arguments[i]);
      },
    };
  }

  function makeAreaSelect(current, onChange, labelPrefix) {
    const names = areaNamesSorted();
    if (names.length < 2) return null;
    return el('select', {
      'aria-label': labelPrefix || msg('Filter by feature'),
      onchange: function (ev) { onChange(ev.target.value); },
    },
    el('option', { value: 'all', selected: current === 'all' }, msg('All features')),
    names.map(function (name) {
      return el('option', { value: name, selected: current === name }, titleCase(name));
    }));
  }

  function buildTable(headers, rows) {
    return el('div', { class: 'table-wrap' },
      el('table', {},
        el('thead', {}, el('tr', {}, headers.map(function (h) { return el('th', { scope: 'col' }, h); }))),
        el('tbody', {}, rows.map(function (row) {
          return el('tr', {}, row.map(function (cell) { return el('td', {}, cell); }));
        }))
      )
    );
  }

  /**
   * Renders a sortable sticky-header table with built-in pagination.
   * `columns`: [{ label, sortKey?, render(row), className? }]
   */
  function makeDataTable(opts) {
    const rows = opts.rows || [];
    if (!rows.length) {
      return el('div', { class: 'empty-state' }, opts.emptyText || msg('No matching items found.'));
    }
    const pageSize = opts.pageSize || 50;
    const shownCount = Math.min(rows.length, opts.shown || pageSize);
    const slice = rows.slice(0, shownCount);

    const headRow = el('tr', {}, opts.columns.map(function (col) {
      if (!col.sortKey || !opts.onSort) {
        return el('th', { scope: 'col' }, col.label);
      }
      const active = opts.sortBy === col.sortKey;
      const dir = active ? (opts.sortDir || 'desc') : null;
      const arrow = active ? (dir === 'asc' ? ' ↑' : ' ↓') : '';
      return el('th', {
        scope: 'col',
        class: 'sortable',
        'aria-sort': active ? (dir === 'asc' ? 'ascending' : 'descending') : 'none',
      }, el('button', {
        type: 'button',
        onclick: function () {
          const nextDir = active && dir === 'desc' ? 'asc' : active && dir === 'asc' ? 'desc' : (col.defaultDir || 'desc');
          opts.onSort(col.sortKey, nextDir);
        },
      }, col.label + arrow));
    }));

    const bodyRows = slice.map(function (row) {
      return el('tr', {}, opts.columns.map(function (col) {
        return el('td', { class: col.className || null }, col.render(row));
      }));
    });

    const pager = rows.length > shownCount
      ? el('div', { class: 'pagination-bar' },
          el('span', {}, msg('Showing {shown} of {total}', { shown: shownCount, total: rows.length })),
          el('div', { class: 'pagination-actions' },
            opts.onShowMore ? el('button', { type: 'button', class: 'btn btn-sm', onclick: opts.onShowMore }, msg('Show {n} more', { n: Math.min(pageSize, rows.length - shownCount) })) : null,
            opts.onShowAll && (rows.length - shownCount) <= 1000 ? el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: opts.onShowAll }, msg('Show all ({total})', { total: rows.length })) : null
          )
        )
      : (rows.length > pageSize ? el('div', { class: 'pagination-bar' }, el('span', {}, plural('Showing all {n} items', 'Showing all {n} items', rows.length))) : null);

    return el('div', {},
      el('div', { class: 'table-wrap' }, el('table', {}, el('thead', {}, headRow), el('tbody', {}, bodyRows))),
      pager
    );
  }

  function makePagination(shown, total, step, onMore, onAll) {
    if (total <= shown) return null;
    return el('div', { class: 'pagination-bar' },
      el('span', {}, msg('Showing {shown} of {total}', { shown: shown, total: total })),
      el('div', { class: 'pagination-actions' },
        el('button', { type: 'button', class: 'btn btn-sm', onclick: onMore }, msg('Show {n} more', { n: Math.min(step, total - shown) })),
        total - shown <= 800 ? el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: onAll }, msg('Show all ({total})', { total: total })) : null
      )
    );
  }

  /* Inspector panel helpers */
  function statList(pairs) {
    return el('dl', { class: 'stats' }, pairs.filter(function (p) { return p && p[1] != null && p[1] !== 0; }).map(function (p) {
      return el('div', {}, el('dt', {}, p[0]), el('dd', {}, typeof p[1] === 'number' ? formatNumber(p[1]) : p[1]));
    }));
  }

  function panelSection(title, rows, limit) {
    if (!rows || !rows.length) return null;
    const max = limit || 8;
    const list = el('ul', {}, rows.slice(0, max).map(function (row) { return el('li', {}, row); }));
    const more = rows.length > max
      ? el('button', { type: 'button', class: 'more', onclick: function () {
          appendAll(list, rows.slice(max).map(function (row) { return el('li', {}, row); }));
          more.remove();
        } }, msg('Show {n} more', { n: rows.length - max }))
      : null;
    return el('section', {}, el('h3', {}, title, el('small', {}, rows.length)), list, more);
  }

  function rowButton(label, note, onclick) {
    return el('button', { type: 'button', class: 'row', onclick: onclick },
      el('span', {}, label),
      note != null ? el('small', {}, note) : null
    );
  }

  function sourceRow(label, file, line, note) {
    return [el('span', { class: 'row-t' }, label, note ? el('small', {}, note) : null), makeSourceLink(file, line)];
  }

  /** Text from the scan, mostly English: it keeps its own reading direction. */
  function factText(value) {
    return value ? el('bdi', {}, value) : null;
  }

  function findingRow(finding) {
    const first = asArray(finding.evidence)[0];
    return [
      el('i', { class: 'dot sev-' + finding.severity }),
      el('span', { class: 'row-t' }, factText(softBreak(finding.title))),
      first ? makeSourceLink(first.file, first.line) : null,
    ];
  }

  function openButton(label, onclick) {
    return el('button', { type: 'button', class: 'primary', onclick: onclick }, label);
  }

  /* ---------- dashboard (landing page) */
  function viewDashboard(main) {
    const areasObj = getAreas();
    const allAreas = Object.values(areasObj).sort(function (a, b) {
      return b.scr - a.scr || b.lines - a.lines;
    });
    const featureAreas = allAreas.filter(function (a) { return a.scr > 0; });
    const sharedAreas = allAreas.filter(function (a) { return a.scr === 0; });
    const screens = asArray(D.screens);
    const links = allPageLinks();
    const linkedScreenIds = new Set();
    links.forEach(function (e) { linkedScreenIds.add(e.a); linkedScreenIds.add(e.b); });
    const unlinkedScreens = screens.filter(function (s) { return !linkedScreenIds.has(s.id); }).length;
    const totalLines = files().reduce(function (sum, f) { return sum + (f.n || 0); }, 0);
    const bugs = FINDINGS.filter(function (f) { return f.severity === 'bug'; });
    const risks = FINDINGS.filter(function (f) { return f.severity === 'risk'; });
    const notes = FINDINGS.filter(function (f) { return f.severity === 'note'; });

    const apiList = asArray(D.api);
    const verbCounts = {};
    apiList.forEach(function (a) { verbCounts[a.v] = (verbCounts[a.v] || 0) + 1; });
    const verbSub = Object.entries(verbCounts).sort(function (a, b) { return b[1] - a[1]; }).slice(0, 3)
      .map(function (e) { return e[0] + ' ' + e[1]; }).join(' · ') || 'No HTTP calls';

    /* Hero banner */
    const heroMeta = [];
    if (META.package) heroMeta.push(el('code', {}, META.package));
    if (META.commit) {
      const shortCommit = String(META.commit).slice(0, 7);
      const treeHref = buildRepoTreeHref();
      heroMeta.push(treeHref
        ? el('a', { href: treeHref, target: '_blank', rel: 'noopener noreferrer', class: 'mono' }, shortCommit)
        : el('span', { class: 'mono' }, shortCommit));
      if (META.dirty) heroMeta.push(el('span', { class: 'badge dirty' }, 'uncommitted changes'));
    }
    if (META.generatedAt) heroMeta.push('Scanned ' + formatScanTime(META.generatedAt));

    const hero = el('section', { class: 'dash-hero' },
      el('div', {},
        state.fileNotFound ? el('p', { class: 'alert', role: 'status' }, 'This file is not in the map: ', el('code', {}, state.fileNotFound)) : null,
        el('h2', {}, META.name || D.name || 'Flutter project atlas'),
        el('div', { class: 'dash-hero-meta' }, heroMeta)
      ),
      el('div', { class: 'dash-hero-cta' },
        el('button', { type: 'button', class: 'btn-primary', onclick: function () { navigateTab('big'); } }, 'Explore App Map'),
        el('button', { type: 'button', class: 'btn', onclick: function () { navigateTab('journey'); } }, 'User Flow'),
        el('button', { type: 'button', class: 'btn', onclick: function () { navigateTab('health'); } }, 'Health Check')
      )
    );

    /* 6 clickable KPI cards */
    const kpi = function (label, value, sub, onClick) {
      return el('button', { type: 'button', class: 'kpi-card', onclick: onClick },
        el('span', { class: 'kpi-label' }, label),
        el('span', { class: 'kpi-value' }, Number(value || 0).toLocaleString()),
        el('span', { class: 'kpi-sub' }, sub)
      );
    };
    const kpis = el('section', { class: 'kpi-grid', 'aria-label': 'Project overview metrics' },
      kpi('Features', featureAreas.length, countLabel(sharedAreas.length, 'shared part'), function () { navigateTab('big'); }),
      kpi('Screens', screens.length, unlinkedScreens ? unlinkedScreens + ' without link found' : 'All linked in code', function () { navigateTab('map'); }),
      kpi('Actions', D.ntrig != null ? D.ntrig : asArray(D.trig).length, 'UI triggers traced', function () { navigateTab('flows'); }),
      kpi('API calls', apiList.length, verbSub, function () { navigateTab('network'); }),
      kpi('Texts', TEXTS.length, LANGS.length ? countLabel(LANGS.length, 'language') : 'Written in code', function () { navigateTab('texts'); }),
      kpi('Code files', files().length, totalLines.toLocaleString() + ' lines in lib/', function () { navigateTab('code'); })
    );

    /* Health summary strip */
    const healthStrip = el('section', { class: 'health-strip', 'aria-label': 'Health findings summary' },
      el('strong', {}, 'Health'),
      FINDINGS.length
        ? [
            el('button', { type: 'button', class: 'health-pill bug', onclick: function () { state.healthSeverity = 'bug'; navigateTab('health'); } },
              el('i', { class: 'dot sev-bug' }), countLabel(bugs.length, 'likely bug')),
            el('button', { type: 'button', class: 'health-pill risk', onclick: function () { state.healthSeverity = 'risk'; navigateTab('health'); } },
              el('i', { class: 'dot sev-risk' }), countLabel(risks.length, 'risk')),
            el('button', { type: 'button', class: 'health-pill', onclick: function () { state.healthSeverity = 'note'; navigateTab('health'); } },
              el('i', { class: 'dot sev-note' }), countLabel(notes.length, 'note')),
          ]
        : el('button', { type: 'button', class: 'health-pill ok', onclick: function () { navigateTab('health'); } },
            'No findings from current rules')
    );

    /* Left column: searchable Features overview grid */
    let dashAreaQuery = '';
    let dashAreaMode = featureAreas.length ? 'features' : 'all';
    const featureGridHost = el('div', { class: 'feature-grid' });
    const toolbar = makeSectionToolbar({
      id: 'dash-feature-search',
      placeholder: 'Filter features or modules…',
      onSearch: function (val) {
        dashAreaQuery = val.trim().toLowerCase();
        drawFeatures();
      },
    });
    const drawFeatures = function () {
      const source = dashAreaMode === 'features' ? featureAreas : allAreas;
      const matched = source.filter(function (a) {
        return !dashAreaQuery || a.n.replace(/_/g, ' ').toLowerCase().includes(dashAreaQuery);
      });
      toolbar.setCount(matched.length, source.length, dashAreaMode === 'features' ? 'features' : 'parts');
      if (!matched.length) {
        replaceAll(featureGridHost, el('div', { class: 'empty-state', style: 'grid-column:1/-1' }, 'No features match this filter.'));
        return;
      }
      replaceAll(featureGridHost, matched.slice(0, 24).map(function (area) {
        const textCount = TEXTS.filter(function (t) {
          return t.places.some(function (p) { return files()[p[0]] && files()[p[0]].a === area.n; });
        }).length;
        return el('article', { class: 'feature-card' },
          el('div', { class: 'feature-card-head' },
            el('b', {}, titleCase(area.n)),
            area.bugs
              ? el('span', { class: 'badge bug' }, countLabel(area.bugs, 'bug'))
              : area.warn
                ? el('span', { class: 'badge risk' }, area.warn)
                : null
          ),
          el('div', { class: 'feature-card-meta' },
            area.scr ? el('span', {}, countLabel(area.scr, 'page')) : null,
            area.api ? el('span', {}, countLabel(area.api, 'API')) : null,
            el('span', {}, countLabel(area.files.length, 'file')),
            el('span', {}, area.lines.toLocaleString() + ' ln')
          ),
          layerBar(area.lay),
          el('div', { class: 'feature-card-actions' },
            area.scr ? el('button', { type: 'button', class: 'btn btn-sm', onclick: function () { zoomTo(area.n, 'flow'); } }, 'Flow') : null,
            textCount ? el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { zoomTo(area.n, 'texts'); } }, 'Texts ' + textCount) : null,
            el('button', { type: 'button', class: 'btn btn-sm btn-ghost', onclick: function () { zoomTo(area.n, 'code'); } }, 'Code')
          )
        );
      }));
    };
    if (sharedAreas.length && featureAreas.length) {
      const setDashMode = function (mode) {
        dashAreaMode = mode;
        toolbar.setFilters(segmented('Parts filter', [
          ['features', 'Features ' + featureAreas.length],
          ['all', 'All parts ' + allAreas.length],
        ], dashAreaMode, setDashMode));
        drawFeatures();
      };
      toolbar.setFilters(segmented('Parts filter', [
        ['features', 'Features ' + featureAreas.length],
        ['all', 'All parts ' + allAreas.length],
      ], dashAreaMode, setDashMode));
    }
    const featuresCard = el('section', { class: 'card' },
      el('div', { class: 'card-head' },
        el('h3', {}, 'Features & modules'),
        el('button', { type: 'button', class: 'lnk sm', onclick: function () { navigateTab('big'); } }, 'Open full map →')
      ),
      toolbar.node,
      featureGridHost,
      layerLegend()
    );
    drawFeatures();

    /* Right column: Priority findings + Per-category coverage + Tech stack */
    const topFindings = FINDINGS.slice().sort(function (a, b) {
      return (SEVERITY_ORDER[a.severity] ?? 9) - (SEVERITY_ORDER[b.severity] ?? 9);
    }).slice(0, 5);
    const findingsCard = el('section', { class: 'card' },
      el('div', { class: 'card-head' },
        el('h3', {}, 'Needs attention'),
        FINDINGS.length ? el('button', { type: 'button', class: 'lnk sm', onclick: function () { state.healthSeverity = 'all'; navigateTab('health'); } }, 'View all ' + FINDINGS.length + ' →') : null
      ),
      topFindings.length
        ? el('div', { class: 'finding-mini' }, topFindings.map(function (f) {
            const ev = asArray(f.evidence)[0];
            return el('div', { class: 'finding-mini-item ' + f.severity },
              el('div', { class: 'finding-mini-body' },
                el('b', {}, f.title),
                el('small', {}, SEVERITY_LABELS[f.severity] || f.severity, ev ? [' · ', makeSourceLink(ev.file, ev.line)] : null)
              )
            );
          }))
        : el('p', { class: 'mut', style: 'margin:0' }, 'No findings reported by the current rules.')
    );

    const cov = D.cov || {};
    const covRow = function (label, pair, added) {
      if (!Array.isArray(pair) || pair.length < 2) return null;
      const total = pair[0], resolved = pair[1];
      const w = total ? (resolved / total) * 100 : 0;
      return el('div', { class: 'cov-mini-row' },
        el('div', { class: 'cov-mini-top' },
          el('span', {}, label),
          el('b', {}, added || pct(resolved, total) + ' (' + resolved + ' of ' + total + ')')
        ),
        el('div', { class: 'bar ' + (total && w >= 90 ? 'ok' : w < 90 && total ? 'warn' : '') },
          el('i', { style: 'width:' + w + '%' }))
      );
    };
    const unresolvedCount = asArray(D.unres).length;
    const covCard = el('section', { class: 'card' },
      el('div', { class: 'card-head' },
        el('h3', {}, 'Scan coverage'),
        el('button', { type: 'button', class: 'lnk sm', onclick: function () { navigateTab('coverage'); } }, 'Details →')
      ),
      el('p', { class: 'sm mut', style: 'margin-bottom:10px' }, 'Reported per category (never combined into one score).'),
      covRow('Files parsed', cov.files),
      covRow('Routes resolved', cov.routes, overrideCoverage('routes')),
      covRow('API addresses resolved', cov.api, overrideCoverage('api')),
      covRow('Logic calls traced', cov.trig),
      unresolvedCount ? el('p', { class: 'sm mut', style: 'margin:10px 0 0' },
        el('button', { type: 'button', class: 'lnk sm', onclick: function () { navigateTab('coverage'); } },
          countLabel(unresolvedCount, 'unresolved link') + ' listed')) : null
    );

    const activePlatforms = PLATFORM_NAMES.filter(function (p) { return (D.has || {})[p[0]]; });
    const topPkgs = asArray(D.pk).filter(function (p) { return !p.dev; })
      .sort(function (a, b) { return (b.imp || 0) - (a.imp || 0); }).slice(0, 6);
    const stackCard = el('section', { class: 'card' },
      el('div', { class: 'card-head' }, el('h3', {}, 'Tech stack')),
      Object.keys(D.kinds || {}).length
        ? el('div', { class: 'stack-row' },
            el('div', { class: 'stack-label' }, 'State management'),
            Object.entries(D.kinds || {}).map(function (e) { return el('span', { class: 'chip info' }, e[0] + ' · ' + e[1]); })
          )
        : null,
      activePlatforms.length
        ? el('div', { class: 'stack-row' },
            el('div', { class: 'stack-label' }, 'Platforms'),
            activePlatforms.map(function (p) {
              return el('button', { type: 'button', class: 'chip', onclick: function () { navigateTab('platforms'); } }, p[1]);
            })
          )
        : null,
      topPkgs.length
        ? el('div', { class: 'stack-row' },
            el('div', { class: 'stack-label' }, 'Most imported packages'),
            topPkgs.map(function (pkg) {
              return el('button', { type: 'button', class: 'chip', onclick: function () { navigateTab('packages'); } }, pkg.n);
            })
          )
        : null
    );

    appendAll(main, hero, kpis, healthStrip, el('div', { class: 'dash-grid' },
      el('div', { class: 'dash-col' }, featuresCard),
      el('div', { class: 'dash-col' }, findingsCard, covCard, stackCard)
    ));
  }

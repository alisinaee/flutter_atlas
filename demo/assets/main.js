(() => {
  'use strict';

  const PREVIEW_META = {
    map: {
      caption: 'Categorized Start→End DAG with inline search & trace paths',
      href: './play.html?app=lichess&tab=big',
    },
    api: {
      caption: 'Grouped HTTP/WS endpoints, request/response schemas & example JSON',
      href: './play.html?app=lichess&tab=network',
    },
    texts: {
      caption: 'Hardcoded vs l10n catalog with RTL/LTR filters and copyable keys',
      href: './play.html?app=lichess&tab=texts',
    },
    health: {
      caption: 'Precision static rules with file:line evidence & stdio MCP server',
      href: './play.html?app=lichess&tab=health',
    },
  };

  const FEATURES = [
    {
      tab: 'overview',
      title: 'Dashboard Overview',
      desc: 'KPI summary cards, module breakdown, health counts, and quick jumps across the project.',
      icon: 'M3 3h7v9H3zM14 3h7v5h-7zM14 12h7v9h-7zM3 16h7v5H3z',
    },
    {
      tab: 'big',
      title: 'App Map (Start → End)',
      desc: 'Categorized layered DAG from Entry to Infrastructure with inline search, trace & minimap.',
      icon: 'M4 6h5v4H4zM15 4h5v4h-5zM15 16h5v4h-5zM9 8h3v10h3M12 6h3',
    },
    {
      tab: 'journey',
      title: 'User Flow & Wireframes',
      desc: 'Visual screen-to-screen navigation flows with reachable routes and dialog overlays.',
      icon: 'M5 4h6v16H5zM13 4h6v7h-6zM13 13h6v7h-6z',
    },
    {
      tab: 'map',
      title: 'Screens & Navigation',
      desc: 'Every screen, route path, parameters, guards, and incoming/outgoing edges with evidence.',
      icon: 'M9 18l6-6-6-6M3 5v14M21 5v14',
    },
    {
      tab: 'network',
      title: 'Swagger API & OpenAPI 3.1',
      desc: 'REST, WS, Firestore & Supabase calls, @JsonKey wire names, DTO schemas & OpenAPI 3.1 export.',
      icon: 'M4 12h16M12 4a15 15 0 0 1 0 16M12 4a15 15 0 0 0 0 16M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20',
    },
    {
      tab: 'data',
      title: 'Models & Storage',
      desc: 'Freezed DTOs, JSON wire names, SharedPrefs, Hive, Drift, Isar, ObjectBox & HydratedBloc.',
      icon: 'M12 3c4.97 0 9 1.79 9 4s-4.03 4-9 4-9-1.79-9-4 4.03-4 9-4zm-9 4v10c0 2.21 4.03 4 9 4s9-1.79 9-4V7',
    },
    {
      tab: 'texts',
      title: 'Texts Studio (RTL/LTR)',
      desc: 'ARB, Slang, easy_localization (YAML/CSV) & GetX Translations with direction filters & key copy.',
      icon: 'M4 7h16M9 7v10M15 7v10M6 17h12',
    },
    {
      tab: 'flows',
      title: 'Actions & Sequences',
      desc: 'Trace UI button taps through controllers, state changes, repositories, and network calls.',
      icon: 'M13 2L3 14h7l-1 8 10-12h-7l1-8z',
    },
    {
      tab: 'state',
      title: 'State Management',
      desc: 'Riverpod, BLoC, Cubit, Signals, Hooks, Redux, ChangeNotifier & observing screens.',
      icon: 'M12 2v4M12 18v4M4.93 4.93l2.83 2.83M16.24 16.24l2.83 2.83M2 12h4M18 12h4',
    },
    {
      tab: 'diagrams',
      title: 'Engineering Diagrams',
      desc: '8 inline diagrams: context, layers, matrix, classes, hotspots, navigation, sequence & state.',
      icon: 'M8 3h4v4H8zM3 13h4v4H3zM13 13h4v4h-4zM10 7v3M5 13v-3h10v3',
    },
    {
      tab: 'health',
      title: 'Health Rules & SARIF',
      desc: '35 static rules (cycles, deep links, secrets, ref-after-await, deny_imports) + SARIF 2.1.0.',
      icon: 'M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10zM9 12l2 2 4-4',
    },
    {
      tab: 'coverage',
      title: 'Coverage & Unresolved',
      desc: 'Per-category resolution counts with explicit file:line entries for everything unresolved.',
      icon: 'M21 12a9 9 0 1 1-9-9v9zM12 3a9 9 0 0 1 9 9',
    },
  ];

  function el(tag, attrs, ...children) {
    const node = document.createElement(tag);
    if (attrs) {
      for (const [k, v] of Object.entries(attrs)) {
        if (v == null || v === false) continue;
        if (k === 'class') node.className = v;
        else if (k === 'style') node.setAttribute('style', v);
        else node.setAttribute(k, v === true ? '' : String(v));
      }
    }
    for (const child of children.flat()) {
      if (child == null || child === false) continue;
      node.appendChild(typeof child === 'string' || typeof child === 'number'
        ? document.createTextNode(String(child))
        : child);
    }
    return node;
  }

  function svgIcon(pathD, size = 17) {
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('width', String(size));
    svg.setAttribute('height', String(size));
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('stroke-width', '2');
    svg.setAttribute('stroke-linecap', 'round');
    svg.setAttribute('stroke-linejoin', 'round');
    svg.setAttribute('aria-hidden', 'true');
    const path = document.createElementNS(ns, 'path');
    path.setAttribute('d', pathD);
    svg.appendChild(path);
    return svg;
  }

  function fmt(num) {
    return Number(num || 0).toLocaleString('en-US');
  }

  function setupPreviewTabs() {
    const tabs = Array.from(document.querySelectorAll('.preview-tab'));
    const panels = Array.from(document.querySelectorAll('[data-preview-panel]'));
    const caption = document.getElementById('preview-caption');
    const cta = document.getElementById('preview-cta');
    if (!tabs.length) return;

    tabs.forEach((tab) => {
      tab.addEventListener('click', () => {
        const key = tab.getAttribute('data-preview');
        tabs.forEach((t) => t.setAttribute('aria-selected', t === tab ? 'true' : 'false'));
        panels.forEach((p) => {
          p.hidden = p.getAttribute('data-preview-panel') !== key;
        });
        const meta = PREVIEW_META[key];
        if (meta && caption && cta) {
          caption.textContent = meta.caption;
          cta.href = meta.href;
        }
      });
    });
  }

  function renderApps() {
    const grid = document.getElementById('apps-grid');
    if (!grid) return;
    const apps = Array.isArray(window.ATLAS_DEMO_APPS) ? window.ATLAS_DEMO_APPS : [];
    if (!apps.length) {
      grid.replaceChildren(
        el('div', { class: 'card', style: 'padding:1.5rem;color:var(--muted);' },
          'Run `dart run tool/build_demo.dart` to generate the real sample app reports.')
      );
      return;
    }

    const cards = apps.map((app) => {
      const s = app.stats || {};
      const cov = Array.isArray(app.coverage) ? app.coverage : [];
      const repoLabel = app.commit ? `commit ${app.commit}` : 'GitHub';

      const statItems = [
        ['Files', s.files],
        ['Screens', s.screens],
        ['APIs', s.apis],
        ['Models', s.models],
        ['Texts', s.texts],
        ['Findings', s.findings],
      ];

      return el('article', { class: 'app-card', style: `--app-accent:${app.accent || '#8b5cf6'}` },
        el('div', { class: 'app-card-head' },
          el('div', null,
            el('h3', { class: 'app-card-title' }, app.name),
            el('span', { class: 'app-card-pkg' }, `${app.package} · ${app.sizeKb} KB offline HTML`)
          ),
          el('a', {
            class: 'app-repo-link',
            href: app.repoUrl,
            target: '_blank',
            rel: 'noopener',
            title: `Open ${app.name} on GitHub`,
          }, repoLabel, ' ↗')
        ),
        el('p', { class: 'app-card-desc' }, app.subtitle),
        el('div', { class: 'tag-row' },
          (app.tags || []).map((tag) => el('span', { class: 'tag' }, tag))
        ),
        el('div', { class: 'stat-grid' },
          statItems.map(([label, value]) => el('div', { class: 'stat-box' },
            el('span', { class: 'stat-val' }, fmt(value)),
            el('span', { class: 'stat-lbl' }, label)
          ))
        ),
        cov.length
          ? el('div', { class: 'cov-row', 'aria-label': 'Per-category coverage' },
              cov.map((c) => el('span', { class: 'cov-pill' }, `${c.label}: ${c.resolved}/${c.total}`))
            )
          : null,
        el('div', { class: 'app-card-actions' },
          el('a', {
            class: 'btn btn-primary btn-sm',
            href: `./play.html?app=${encodeURIComponent(app.slug)}&tour=1&mode=general`,
          }, 'Open Live Studio'),
          el('a', {
            class: 'btn btn-sm',
            href: `./reports/${encodeURIComponent(app.slug)}/index.html`,
            target: '_blank',
            rel: 'noopener',
          }, 'Fullscreen ↗')
        )
      );
    });

    grid.replaceChildren(...cards);
  }

  function renderFeatures() {
    const grid = document.getElementById('features-grid');
    if (!grid) return;

    const cards = FEATURES.map((feat, idx) =>
      el('a', {
        class: 'feature-card',
        href: `./play.html?app=lichess&tab=${feat.tab}&tour=1&mode=all&step=${idx + 1}`,
      },
        el('span', { class: 'feature-icon' }, svgIcon(feat.icon)),
        el('h3', null, feat.title),
        el('p', null, feat.desc),
        el('span', { class: 'feature-jump' }, 'Try in Live Studio →')
      )
    );

    grid.replaceChildren(...cards);
  }

  function setupCopyButtons() {
    const status = document.getElementById('copy-status');
    document.querySelectorAll('.copy-btn[data-copy-target]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const targetId = btn.getAttribute('data-copy-target');
        const target = document.getElementById(targetId);
        if (!target) return;
        const text = target.textContent || '';
        const original = btn.textContent;
        try {
          await navigator.clipboard.writeText(text);
          btn.textContent = 'Copied!';
          btn.classList.add('is-copied');
          if (status) status.textContent = 'Copied snippet to clipboard.';
        } catch (_) {
          btn.textContent = 'Select & copy';
        }
        setTimeout(() => {
          btn.textContent = original;
          btn.classList.remove('is-copied');
        }, 1600);
      });
    });
  }

  setupPreviewTabs();
  renderApps();
  renderFeatures();
  setupCopyButtons();
})();

(() => {
  'use strict';

  const QUICK_VIEWS = [
    ['overview', 'Dashboard'],
    ['big', 'App Map'],
    ['journey', 'User Flow'],
    ['map', 'Screens'],
    ['network', 'Swagger API'],
    ['data', 'Data & Models'],
    ['texts', 'Texts'],
    ['health', 'Health'],
    ['coverage', 'Coverage'],
  ];

  const GENERAL_STEPS = [
    {
      group: 'Overview',
      tab: 'overview',
      where: 'Dashboard (#overview)',
      title: 'Dashboard Overview',
      task: 'Start with the real KPI cards, health counts, and searchable module breakdown generated purely by static analysis.',
      hint: 'Click any KPI card or feature card inside the report to jump straight into its evidence.',
    },
    {
      group: 'Architecture',
      tab: 'big',
      where: 'App Map (#big)',
      title: 'Categorized Start → End Graph',
      task: 'Explore how entry points flow through feature modules, state controllers, and infrastructure layers.',
      hint: 'Use the inline search bar to highlight a module, or click any node to trace upstream & downstream paths.',
    },
    {
      group: 'API & Models',
      tab: 'network',
      where: 'Swagger API (#network)',
      title: 'Swagger-Style API Explorer',
      task: 'Inspect grouped endpoints, HTTP/WS/Firestore/Supabase calls, @JsonKey wire names, DTO models, and caller source lines.',
      hint: 'Export the app\'s HTTP calls anytime with `flutter_atlas export --format openapi`.',
    },
    {
      group: 'UX & Copy',
      tab: 'texts',
      where: 'Texts Studio (#texts)',
      title: 'Texts & Localization Audit',
      task: 'Review hardcoded UI copy alongside ARB, Slang, easy_localization, and GetX keys with RTL/LTR filters.',
      hint: 'Pass `--languages en,fa` to `scan` or `render` to keep large multilingual reports compact.',
    },
    {
      group: 'Quality',
      tab: 'health',
      where: 'Health (#health)',
      title: 'Precision Health Rules',
      task: 'Check 35 static rules (cycles, deep links, secrets, ref-after-await, deny_imports) — every finding cites file:line.',
      hint: 'In CI, run `flutter_atlas check --fail-on bug --format sarif` with a baseline file.',
    },
  ];

  const ALL_STEPS = [
    GENERAL_STEPS[0],
    GENERAL_STEPS[1],
    {
      group: 'Architecture',
      tab: 'journey',
      where: 'User Flow (#journey)',
      title: 'User Flow & Wireframes',
      task: 'See screens arranged by navigation flow, complete with modal overlays and reachable transitions.',
      hint: 'Click any screen wireframe to focus its incoming and outgoing navigation edges.',
    },
    {
      group: 'Architecture',
      tab: 'map',
      where: 'Screens (#map)',
      title: 'Screens & Navigation Edges',
      task: 'Browse every discovered screen, route pattern, guard, and argument passed between pages.',
      hint: 'Use search to find a screen name or route path instantly.',
    },
    GENERAL_STEPS[2],
    {
      group: 'API & Models',
      tab: 'data',
      where: 'Data & Models (#data)',
      title: 'Models & Device Storage',
      task: 'Inspect extracted @freezed classes, DTOs, enums, and SharedPreferences/Hive/SQLite storage operations.',
      hint: 'Check which screens and controllers read or write each local storage key.',
    },
    GENERAL_STEPS[3],
    {
      group: 'Behavior',
      tab: 'flows',
      where: 'Actions (#flows)',
      title: 'Actions & Call Sequences',
      task: 'Follow button taps and callbacks through controllers, state mutations, and backend calls.',
      hint: 'Search for a handler or widget name to trace its full sequence.',
    },
    {
      group: 'Behavior',
      tab: 'state',
      where: 'State (#state)',
      title: 'State Management',
      task: 'See Riverpod providers, BLoCs, Cubits, and Notifiers paired with every observing screen.',
      hint: 'Spot widely shared holders or orphaned state classes quickly.',
    },
    {
      group: 'Dependencies',
      tab: 'diagrams',
      where: 'Diagrams (#diagrams)',
      title: 'Inline Engineering Diagrams',
      task: 'Switch across 8 inline diagrams — context, layers, matrix, classes, hotspots, navigation, sequence & state — without losing your flow.',
      hint: 'Click any node, class, or hotspot to inspect details inline, or jump to the full view only when you want.',
    },
    GENERAL_STEPS[4],
    {
      group: 'Quality',
      tab: 'coverage',
      where: 'Coverage (#coverage)',
      title: 'Coverage & Unresolved',
      task: 'Inspect transparent per-category resolution ratios and every symbol static analysis could not resolve.',
      hint: 'flutter_atlas never hides unresolved items or mixes categories into one overall percentage.',
    },
  ];

  const apps = Array.isArray(window.ATLAS_DEMO_APPS) ? window.ATLAS_DEMO_APPS : [];
  const params = new URLSearchParams(window.location.search);

  let currentApp = apps.find((a) => a.slug === params.get('app')) || apps[0] || {
    slug: 'lichess',
    name: 'Lichess Mobile',
    accent: '#8b5cf6',
    reportUrl: './reports/lichess/index.html',
    stats: {},
  };
  let mode = params.get('mode') === 'all' ? 'all' : 'general';
  let tourOpen = params.get('tour') !== '0';
  let currentTab = params.get('tab') || 'overview';
  let stepIndex = 0;
  let loadedSlug = null;
  let autoplayTimer = null;
  let autoplayCountdown = 0;
  const visited = new Set();

  function stepsList() {
    return mode === 'all' ? ALL_STEPS : GENERAL_STEPS;
  }

  // Initialize step index from query param step or tab
  const initialSteps = stepsList();
  const qStep = parseInt(params.get('step') || '', 10);
  if (!Number.isNaN(qStep) && qStep >= 1 && qStep <= initialSteps.length) {
    stepIndex = qStep - 1;
    if (!params.get('tab')) currentTab = initialSteps[stepIndex].tab;
  } else {
    const match = initialSteps.findIndex((s) => s.tab === currentTab);
    if (match >= 0) stepIndex = match;
  }

  const els = {
    switcher: document.getElementById('app-switcher'),
    fullscreen: document.getElementById('fullscreen-link'),
    tourToggle: document.getElementById('tour-toggle'),
    tourBadge: document.getElementById('tour-toggle-badge'),
    coach: document.getElementById('coach'),
    coachCount: document.getElementById('coach-count'),
    coachProgress: document.getElementById('coach-progress-fill'),
    coachModeSwitch: document.getElementById('coach-mode-switch'),
    coachOutline: document.getElementById('coach-outline'),
    coachWhere: document.getElementById('coach-where'),
    coachAppLabel: document.getElementById('coach-app-label'),
    coachTitle: document.getElementById('coach-title'),
    coachTask: document.getElementById('coach-task'),
    coachHint: document.getElementById('coach-hint'),
    coachPrev: document.getElementById('coach-prev'),
    coachNext: document.getElementById('coach-next'),
    coachAutoplay: document.getElementById('coach-autoplay'),
    coachSkip: document.getElementById('coach-skip'),
    coachCollapse: document.getElementById('coach-collapse'),
    countdown: document.getElementById('coach-countdown'),
    countdownText: document.getElementById('coach-countdown-text'),
    countdownCancel: document.getElementById('coach-countdown-cancel'),
    countdownNow: document.getElementById('coach-countdown-now'),
    quickStats: document.getElementById('quickbar-stats'),
    quickPills: document.getElementById('quickbar-pills'),
    frame: document.getElementById('atlas-frame'),
    loader: document.getElementById('frame-loader'),
    loaderText: document.getElementById('frame-loader-text'),
  };

  function el(tag, attrs, ...children) {
    const node = document.createElement(tag);
    if (attrs) {
      for (const [k, v] of Object.entries(attrs)) {
        if (v == null || v === false) continue;
        if (k === 'class') node.className = v;
        else if (k === 'style') node.setAttribute('style', v);
        else if (k.startsWith('on') && typeof v === 'function') node.addEventListener(k.slice(2), v);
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

  function syncUrl() {
    const u = new URL(window.location.href);
    u.searchParams.set('app', currentApp.slug);
    u.searchParams.set('tab', currentTab);
    u.searchParams.set('tour', tourOpen ? '1' : '0');
    u.searchParams.set('mode', mode);
    u.searchParams.set('step', String(stepIndex + 1));
    window.history.replaceState(null, '', u.toString());
  }

  function setFrameTarget(tab, forceReload = false) {
    currentTab = tab;
    const baseUrl = `./reports/${encodeURIComponent(currentApp.slug)}/index.html`;
    els.fullscreen.href = `${baseUrl}#${tab}`;

    if (forceReload || loadedSlug !== currentApp.slug) {
      loadedSlug = currentApp.slug;
      els.loader.hidden = false;
      els.loaderText.textContent = `Loading ${currentApp.name} offline report…`;
      els.frame.src = `${baseUrl}#${tab}`;
    } else {
      try {
        els.frame.contentWindow.location.hash = `#${tab}`;
      } catch (_) {
        els.frame.src = `${baseUrl}#${tab}`;
      }
    }

    renderQuickPills();
    syncUrl();
  }

  els.frame.addEventListener('load', () => {
    els.loader.hidden = true;
    try {
      const hash = els.frame.contentWindow.location.hash.replace(/^#/, '');
      if (hash && hash !== currentTab) {
        els.frame.contentWindow.location.hash = `#${currentTab}`;
      }
    } catch (_) {
      // Ignore cross-origin edge case.
    }
  });

  function renderSwitcher() {
    const buttons = apps.map((app) =>
      el('button', {
        type: 'button',
        role: 'tab',
        class: 'app-switch-btn',
        'aria-selected': app.slug === currentApp.slug ? 'true' : 'false',
        onclick: () => switchApp(app),
      },
        el('span', { class: 'app-dot', style: `background:${app.accent || '#8b5cf6'}` }),
        app.slug === 'wonderous' ? 'Wonderous'
          : app.slug === 'shop' ? 'Shop'
          : app.slug === 'hacki' ? 'Hacki'
          : 'Lichess'
      )
    );
    els.switcher.replaceChildren(...buttons);
  }

  function renderQuickStats() {
    const s = currentApp.stats || {};
    els.quickStats.replaceChildren(
      el('strong', null, currentApp.name),
      ` · ${Number(s.files || 0).toLocaleString()} files · `,
      `${Number(s.screens || 0).toLocaleString()} screens · `,
      `${Number(s.apis || 0).toLocaleString()} APIs · `,
      `${Number(s.models || 0).toLocaleString()} models`
    );
    els.coachAppLabel.textContent = currentApp.slug;
  }

  function renderQuickPills() {
    const pills = QUICK_VIEWS.map(([tab, label]) =>
      el('button', {
        type: 'button',
        class: `qpill${tab === currentTab ? ' is-active' : ''}`,
        onclick: () => {
          const list = stepsList();
          const idx = list.findIndex((s) => s.tab === tab);
          if (idx >= 0) stepIndex = idx;
          visited.add(`${mode}:${stepIndex}`);
          setFrameTarget(tab);
          renderTour();
        },
      }, label)
    );
    els.quickPills.replaceChildren(...pills);
  }

  function renderTour() {
    const list = stepsList();
    if (stepIndex >= list.length) stepIndex = list.length - 1;
    if (stepIndex < 0) stepIndex = 0;

    const step = list[stepIndex];
    visited.add(`${mode}:${stepIndex}`);

    els.coach.setAttribute('data-collapsed', tourOpen ? 'false' : 'true');
    els.tourToggle.setAttribute('data-active', tourOpen ? 'true' : 'false');
    els.tourToggle.setAttribute('aria-expanded', tourOpen ? 'true' : 'false');

    const countText = `${stepIndex + 1}/${list.length}`;
    els.coachCount.textContent = countText;
    els.tourBadge.textContent = countText;
    els.coachProgress.style.width = `${Math.round(((stepIndex + 1) / list.length) * 100)}%`;

    els.coachModeSwitch.querySelectorAll('button').forEach((btn) => {
      btn.setAttribute('aria-selected', btn.getAttribute('data-mode') === mode ? 'true' : 'false');
    });

    // Group outline
    const groups = new Map();
    list.forEach((s, i) => {
      if (!groups.has(s.group)) groups.set(s.group, []);
      groups.get(s.group).push({ s, i });
    });

    const nodes = [];
    for (const [groupName, items] of groups.entries()) {
      nodes.push(el('div', null,
        el('p', { class: 'tour-group-label' }, groupName),
        items.map(({ s, i }) => {
          const isActive = i === stepIndex;
          const isDone = !isActive && visited.has(`${mode}:${i}`);
          return el('button', {
            type: 'button',
            class: `tour-step-btn${isActive ? ' is-active' : ''}${isDone ? ' is-done' : ''}`,
            onclick: () => {
              stopAutoplay();
              goToStep(i);
            },
          },
            el('span', { class: 'tour-step-num' }, isDone ? '✓' : String(i + 1)),
            el('span', null, s.title)
          );
        })
      ));
    }
    els.coachOutline.replaceChildren(...nodes);

    els.coachWhere.textContent = step.where;
    els.coachTitle.textContent = step.title;
    els.coachTask.textContent = step.task;
    els.coachHint.textContent = step.hint;
    els.coachPrev.disabled = stepIndex === 0;
    els.coachNext.textContent = stepIndex === list.length - 1 ? 'Restart ↺' : 'Next →';
  }

  function goToStep(idx) {
    const list = stepsList();
    if (idx < 0) idx = 0;
    if (idx >= list.length) idx = 0;
    stepIndex = idx;
    setFrameTarget(list[stepIndex].tab);
    renderTour();
  }

  function switchApp(app) {
    if (app.slug === currentApp.slug) return;
    currentApp = app;
    renderSwitcher();
    renderQuickStats();
    setFrameTarget(currentTab, true);
  }

  function stopAutoplay() {
    if (autoplayTimer) {
      clearInterval(autoplayTimer);
      autoplayTimer = null;
    }
    els.coachAutoplay.setAttribute('aria-pressed', 'false');
    els.coachAutoplay.classList.remove('is-active');
    els.coachAutoplay.textContent = 'Watch all';
    els.countdown.hidden = true;
  }

  function startAutoplay() {
    stopAutoplay();
    autoplayCountdown = 6;
    els.coachAutoplay.setAttribute('aria-pressed', 'true');
    els.coachAutoplay.classList.add('is-active');
    els.coachAutoplay.textContent = 'Playing…';
    els.countdown.hidden = false;
    els.countdownText.textContent = `Next step in ${autoplayCountdown}s…`;

    autoplayTimer = setInterval(() => {
      autoplayCountdown -= 1;
      if (autoplayCountdown <= 0) {
        goToStep(stepIndex + 1);
        autoplayCountdown = 6;
      }
      els.countdownText.textContent = `Next step in ${autoplayCountdown}s…`;
    }, 1000);
  }

  // Event wiring
  els.coachPrev.addEventListener('click', () => {
    stopAutoplay();
    goToStep(stepIndex - 1);
  });

  els.coachNext.addEventListener('click', () => {
    stopAutoplay();
    goToStep(stepIndex + 1);
  });

  els.tourToggle.addEventListener('click', () => {
    tourOpen = !tourOpen;
    if (!tourOpen) stopAutoplay();
    renderTour();
    syncUrl();
  });

  els.coachSkip.addEventListener('click', () => {
    tourOpen = false;
    stopAutoplay();
    renderTour();
    syncUrl();
  });

  els.coachCollapse.addEventListener('click', () => {
    tourOpen = false;
    stopAutoplay();
    renderTour();
    syncUrl();
  });

  els.coachAutoplay.addEventListener('click', () => {
    if (autoplayTimer) stopAutoplay();
    else startAutoplay();
  });

  els.countdownCancel.addEventListener('click', stopAutoplay);
  els.countdownNow.addEventListener('click', () => {
    goToStep(stepIndex + 1);
    autoplayCountdown = 6;
    els.countdownText.textContent = `Next step in ${autoplayCountdown}s…`;
  });

  els.coachModeSwitch.querySelectorAll('button').forEach((btn) => {
    btn.addEventListener('click', () => {
      stopAutoplay();
      const nextMode = btn.getAttribute('data-mode');
      if (nextMode === mode) return;
      mode = nextMode;
      const idx = stepsList().findIndex((s) => s.tab === currentTab);
      stepIndex = idx >= 0 ? idx : 0;
      renderTour();
      syncUrl();
    });
  });

  renderSwitcher();
  renderQuickStats();
  renderTour();
  setFrameTarget(currentTab, true);
})();

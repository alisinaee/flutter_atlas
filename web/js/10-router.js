  /* ---------- routing & startup */
  const VIEWS = {
    overview: viewDashboard,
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

  Object.assign(VIEWS, customViewRoutes());

  function render() {
    state.redraw = null;
    renderHeader();
    const main = $('main');
    main.replaceChildren();
    main.classList.remove('bleed');
    const viewFn = VIEWS[state.tab] || VIEWS.overview;
    viewFn(main);
  }

  function applyHash() {
    const raw = window.location.hash.slice(1);
    state.fileNotFound = null;
    if (!raw) {
      state.tab = isTab(PANEL.landing) ? PANEL.landing : 'overview';
      state.zoom = null;
      render();
      return;
    }
    if (raw.startsWith('file=')) {
      let decoded = raw.slice(5);
      try { decoded = decodeURIComponent(decoded); } catch (_) { /* Keep raw. */ }
      const norm = normalizeRelPath(decoded);
      const idx = fileIndex(norm);
      if (idx >= 0) {
        state.tab = 'big';
        state.zoom = '~' + idx;
        state.fileNotFound = null;
      } else {
        state.tab = 'overview';
        state.zoom = null;
        state.fileNotFound = norm;
      }
      render();
      return;
    }
    const dash = raw.indexOf('-');
    const tabKey = dash >= 0 ? raw.slice(0, dash) : raw;
    const rest = dash >= 0 ? raw.slice(dash + 1) : '';
    if (isTab(tabKey)) {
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
      state.tab = 'overview';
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

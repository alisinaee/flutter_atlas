  /* ---------- graph & canvas engine: categorized layered Start → End flows */
  const HEAD_H = 38;
  const VIEWS_KEY = 'flutter_atlas_views';
  const VIEW_MODES = [['graph', msg('Graph')], ['columns', msg('Columns')], ['list', msg('List')]];
  const SPACINGS = [['0.7', msg('Tight')], ['1', msg('Normal')], ['1.6', msg('Wide')]];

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
    try { window.localStorage.setItem(VIEWS_KEY, JSON.stringify(state.views)); }
    catch (_) { /* Storage may be blocked. */ }
  }

  /** Assigns explicit or inferred semantic roles: start | step | hub | end | unlinked. */
  function computeNodeRoles(allItems, edges) {
    const inDeg = {}, outDeg = {};
    Object.keys(allItems).forEach(function (k) { inDeg[k] = 0; outDeg[k] = 0; });
    edges.forEach(function (e) {
      if (allItems[e.a] && allItems[e.b] && e.a !== e.b) {
        outDeg[e.a]++;
        inDeg[e.b]++;
      }
    });
    const roles = {};
    Object.keys(allItems).forEach(function (k) {
      const item = allItems[k];
      if (item.role) roles[k] = item.role;
      else if (item.hub) roles[k] = 'hub';
      else if (item.outside === 'in') roles[k] = 'start';
      else if (item.outside === 'out') roles[k] = 'end';
      else if (inDeg[k] === 0 && outDeg[k] === 0) roles[k] = 'unlinked';
      else if (inDeg[k] === 0 && outDeg[k] > 0) roles[k] = 'start';
      else if (outDeg[k] === 0 && inDeg[k] > 0) roles[k] = 'end';
      else roles[k] = 'step';
    });
    return { roles: roles, inDeg: inDeg, outDeg: outDeg };
  }

  /** Returns all ancestors (upstream) and descendants (downstream) of `startKey`. */
  function tracePaths(startKey, edges) {
    const upNodes = new Set(), upEdges = new Set();
    const downNodes = new Set(), downEdges = new Set();
    const qUp = [startKey], seenUp = new Set([startKey]);
    while (qUp.length) {
      const cur = qUp.shift();
      edges.forEach(function (e) {
        if (e.b === cur && !e.back) {
          upEdges.add(e.a + '|' + e.b);
          if (!seenUp.has(e.a)) { seenUp.add(e.a); upNodes.add(e.a); qUp.push(e.a); }
        }
      });
    }
    const qDown = [startKey], seenDown = new Set([startKey]);
    while (qDown.length) {
      const cur = qDown.shift();
      edges.forEach(function (e) {
        if (e.a === cur && !e.back) {
          downEdges.add(e.a + '|' + e.b);
          if (!seenDown.has(e.b)) { seenDown.add(e.b); downNodes.add(e.b); qDown.push(e.b); }
        }
      });
    }
    return { upNodes: upNodes, upEdges: upEdges, downNodes: downNodes, downEdges: downEdges };
  }

  /** Orders each column by average neighbor rank to reduce edge crossings. */
  function untangle(columns, edges) {
    const near = {};
    edges.forEach(function (e) {
      (near[e.a] = near[e.a] || []).push(e.b);
      (near[e.b] = near[e.b] || []).push(e.a);
    });
    for (let round = 0; round < 5; round++) {
      const place = {};
      columns.forEach(function (c) {
        c.items.forEach(function (item, i) { place[item.key] = i / Math.max(1, c.items.length); });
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

  /** Categorized grid-column layout with framed group containers. */
  function layoutColumns(columns, viewW, viewH, card, gap) {
    let best = null;
    const gapY = 14 * gap;
    const gapX = 20 * gap;
    const gapGroup = 84 * gap;
    const padX = 16;
    const longest = Math.max.apply(null, columns.map(function (c) { return c.items.length; }).concat([1]));
    const minRows = card.h > 100 ? 1 : 3;
    const maxRows = Math.max(minRows, Math.min(longest, 14));
    for (let rows = minRows; rows <= maxRows; rows++) {
      const pos = {};
      const heads = [];
      let x = padX;
      let bottom = 0;
      columns.forEach(function (column) {
        const subCols = Math.ceil(column.items.length / rows);
        const width = Math.max(card.w, subCols * card.w + (subCols - 1) * gapX);
        const head = {
          x: x,
          y: 0,
          w: width,
          title: column.title,
          note: column.items.length,
          color: column.color,
          role: column.role || null,
          frame: true,
        };
        heads.push(head);
        let y = HEAD_H + 14;
        column.items.forEach(function (item, i) {
          if (i % rows === 0) y = HEAD_H + 14;
          const h = item.h || card.h;
          pos[item.key] = { x: x + Math.floor(i / rows) * (card.w + gapX), y: y, h: h };
          y += h + gapY;
          head.bottom = Math.max(head.bottom || 0, y - gapY + 14);
          bottom = Math.max(bottom, head.bottom);
        });
        x += width + gapGroup;
      });
      const layout = { pos: pos, heads: heads, w: x - gapGroup + padX, h: bottom + 16 };
      layout.fit = Math.min(viewW / Math.max(1, layout.w), viewH / Math.max(1, layout.h));
      if (!best || layout.fit > best.fit) best = layout;
    }
    return best;
  }

  /**
   * Categorized Left-to-Right Layered DAG Flow layout.
   * Start nodes sit on the far left, intermediate steps & decision hubs progress
   * rightward, terminal/End nodes anchor the right edge, and unlinked nodes sit
   * inside a dedicated framed tray below the flow.
   */
  function layoutLayeredGraph(columns, edges, roles, card, gap) {
    const allItems = [];
    const colMeta = {};
    columns.forEach(function (c) {
      c.items.forEach(function (item) {
        allItems.push(item);
        colMeta[item.key] = c.title;
      });
    });
    const linked = allItems.filter(function (item) { return roles[item.key] !== 'unlinked'; });
    const alone = allItems.filter(function (item) { return roles[item.key] === 'unlinked'; });

    const outAdj = {}, inAdj = {};
    linked.forEach(function (item) { outAdj[item.key] = []; inAdj[item.key] = []; });
    const linkedSet = new Set(linked.map(function (i) { return i.key; }));
    edges.forEach(function (e) {
      if (linkedSet.has(e.a) && linkedSet.has(e.b) && e.a !== e.b && !e.back) {
        if (!outAdj[e.a].includes(e.b)) outAdj[e.a].push(e.b);
        if (!inAdj[e.b].includes(e.a)) inAdj[e.b].push(e.a);
      }
    });

    // Assign topological layer depths with cycle protection.
    const depth = {};
    const starts = linked.filter(function (i) { return roles[i.key] === 'start' || inAdj[i.key].length === 0; });
    let queue = starts.map(function (i) { return i.key; });
    if (!queue.length && linked.length) queue = [linked[0].key];
    queue.forEach(function (k) { depth[k] = 0; });
    const visits = {};
    while (queue.length) {
      const u = queue.shift();
      outAdj[u].forEach(function (v) {
        if (roles[v] === 'start') return;
        const cand = (depth[u] || 0) + 1;
        visits[v] = (visits[v] || 0) + 1;
        if (depth[v] == null || (cand > depth[v] && visits[v] <= 4 && cand <= 10)) {
          depth[v] = cand;
          queue.push(v);
        }
      });
    }
    linked.forEach(function (i) { if (depth[i.key] == null) depth[i.key] = 1; });
    // Push explicit 'end' items to the rightmost column for unmistakable visual termination.
    const maxNonEnd = linked.reduce(function (m, i) { return roles[i.key] === 'end' ? m : Math.max(m, depth[i.key]); }, 0);
    linked.forEach(function (i) {
      if (roles[i.key] === 'end' && depth[i.key] <= maxNonEnd) depth[i.key] = maxNonEnd + 1;
    });

    const buckets = [];
    linked.forEach(function (i) {
      const d = depth[i.key];
      (buckets[d] = buckets[d] || []).push(i);
    });
    const layers = buckets.filter(Boolean).map(function (items, idx, arr) {
      const allStart = items.every(function (i) { return roles[i.key] === 'start'; });
      const allHub = items.every(function (i) { return roles[i.key] === 'hub'; });
      const allEnd = items.every(function (i) { return roles[i.key] === 'end'; });
      let title = msg('Step {n}', { n: idx });
      let role = null;
      if (idx === 0 || allStart) { title = msg('Start · Entry points'); role = 'start'; }
      else if (allHub) { title = msg('Decision routers'); role = 'hub'; }
      else if (idx === arr.length - 1 && allEnd) { title = msg('End · Destinations'); role = 'end'; }
      else if (items.length && items.every(function (i) { return i.outside === 'out'; })) { title = msg('Exits to other features'); role = 'end'; }
      return { title: title, role: role, items: items };
    });

    untangle(layers, edges);

    const gapY = 18 * gap;
    const gapX = 96 * gap;
    const subGapX = 20 * gap;
    const padX = 20;
    const pos = {};
    const heads = [];
    let x = padX;
    let bottom = 0;

    layers.forEach(function (layer) {
      // Wrap very tall columns into sub-columns so the graph stays compact and readable.
      const maxPerCol = card.h > 100 ? 3 : Math.max(6, Math.ceil(Math.sqrt(layer.items.length * 1.4)));
      const subCols = Math.ceil(layer.items.length / maxPerCol);
      const colW = subCols * card.w + (subCols - 1) * subGapX;
      const head = { x: x, y: 0, w: colW, title: layer.title, note: layer.items.length, role: layer.role, frame: true, bottom: 0 };
      heads.push(head);
      for (let sc = 0; sc < subCols; sc++) {
        let y = HEAD_H + 16;
        const chunk = layer.items.slice(sc * maxPerCol, (sc + 1) * maxPerCol);
        chunk.forEach(function (item) {
          const h = item.h || card.h;
          pos[item.key] = { x: x + sc * (card.w + subGapX), y: y, h: h };
          y += h + gapY;
          head.bottom = Math.max(head.bottom, y - gapY + 14);
          bottom = Math.max(bottom, head.bottom);
        });
      }
      x += colW + gapX;
    });

    let width = Math.max(400, x - gapX + padX);
    // Dedicated framed tray for unlinked items below the main flow.
    if (alone.length) {
      const trayTop = bottom ? bottom + 56 : 0;
      const perRow = Math.max(3, Math.min(8, Math.floor((width - padX * 2) / (card.w + 18))));
      const trayW = Math.max(perRow * (card.w + 18) - 18, Math.min(width - padX * 2, alone.length * (card.w + 18) - 18));
      const head = {
        x: padX,
        y: trayTop,
        w: trayW,
        title: msg('No link found in code'),
        note: alone.length,
        role: 'unlinked',
        frame: true,
        bottom: trayTop + HEAD_H + 14,
      };
      alone.forEach(function (item, i) {
        const h = item.h || card.h;
        const rx = padX + (i % perRow) * (card.w + 18);
        const ry = trayTop + HEAD_H + 14 + Math.floor(i / perRow) * (card.h + 16);
        pos[item.key] = { x: rx, y: ry, h: h };
        head.bottom = Math.max(head.bottom, ry + h + 14);
        bottom = Math.max(bottom, head.bottom);
        width = Math.max(width, rx + card.w + padX);
      });
      heads.push(head);
    }

    return { pos: pos, heads: heads, w: width, h: bottom + 24 };
  }

  /** Smooth cubic bezier edge; back-edges & same-column edges loop distinctly. */
  function edgePath(p, q, card, isBack) {
    const pw = card.w, ph = p.h || card.h, qh = q.h || card.h;
    const y1 = p.y + Math.min(ph / 2, 56);
    const y2 = q.y + Math.min(qh / 2, 56);
    if (isBack || (q.x < p.x + pw && q.x + pw > p.x)) {
      const sideX = Math.max(p.x, q.x) + pw;
      const bow = 36 + Math.min(110, Math.abs(y2 - y1) * 0.22);
      return {
        d: 'M' + (p.x + pw) + ' ' + y1 + 'C' + (sideX + bow) + ' ' + y1 + ' ' + (sideX + bow) + ' ' + y2 + ' ' + (q.x + pw + 2) + ' ' + y2,
        x: sideX + bow * 0.75,
        y: (y1 + y2) / 2,
      };
    }
    if (q.x >= p.x + pw) {
      const x1 = p.x + pw;
      const x2 = q.x - 2;
      const bend = Math.max(28, (x2 - x1) * 0.48);
      return {
        d: 'M' + x1 + ' ' + y1 + 'C' + (x1 + bend) + ' ' + y1 + ' ' + (x2 - bend) + ' ' + y2 + ' ' + x2 + ' ' + y2,
        x: (x1 + x2) / 2,
        y: (y1 + y2) / 2,
      };
    }
    // Backward horizontal edge: arc cleanly above/below both cards.
    const x1 = p.x;
    const x2 = q.x + pw + 2;
    const lift = Math.min(p.y, q.y) - 34;
    return {
      d: 'M' + x1 + ' ' + y1 + 'C' + (x1 - 42) + ' ' + lift + ' ' + (x2 + 42) + ' ' + lift + ' ' + x2 + ' ' + y2,
      x: (x1 + x2) / 2,
      y: lift,
    };
  }

  /**
   * Main interactive canvas used by App map, User flow, Screens, and Feature Code.
   * Includes categorized frames, Start/Router/End/Unlinked roles, inline search,
   * category filter, Show/Hide unlinked, path tracing, inline legend, and minimap.
   */
  function drawCanvas(main, opts) {
    const saved = Object.assign({ mode: opts.mode || 'graph', gap: '1' }, state.views[opts.id]);
    const gapSize = Number(saved.gap) || 1;
    const cardSize = opts.card || { w: 212, h: 62 };

    const allItems = {};
    const itemCategory = {};
    opts.columns.forEach(function (c) {
      c.items.forEach(function (item) {
        allItems[item.key] = item;
        itemCategory[item.key] = item.category || c.title;
      });
    });

    const everyEdge = opts.edges.filter(function (e) { return allItems[e.a] && allItems[e.b] && e.a !== e.b; });
    const roleData = computeNodeRoles(allItems, everyEdge);
    const roles = roleData.roles;
    const totalUnlinked = Object.keys(allItems).filter(function (k) { return roles[k] === 'unlinked'; }).length;

    if (state.focus && !allItems[state.focus]) state.focus = null;
    const categories = Array.from(new Set(opts.columns.filter(function (c) { return c.items.length; }).map(function (c) { return c.title; })));
    const stateCats = (state.canvasCat = state.canvasCat || {});
    let activeCat = stateCats[opts.id] || 'all';
    if (activeCat !== 'all' && !categories.includes(activeCat)) activeCat = 'all';
    let traceMode = null; // null | 'up' | 'down'
    let searchTerm = '';
    let searchHits = [];
    let searchCursor = 0;

    const kept = new Set(Object.keys(allItems).filter(function (k) {
      if (state.hidden.has(opts.id + ':' + k)) return false;
      if (!state.showUnlinked && roles[k] === 'unlinked' && state.focus !== k) return false;
      return true;
    }));
    const hiddenCount = Object.keys(allItems).filter(function (k) { return state.hidden.has(opts.id + ':' + k); }).length;

    if (state.focus) {
      const near = new Set([state.focus]);
      everyEdge.forEach(function (e) {
        if (e.a === state.focus) near.add(e.b);
        if (e.b === state.focus) near.add(e.a);
      });
      kept.forEach(function (k) { if (!near.has(k)) kept.delete(k); });
    }

    const columns = opts.columns.map(function (c) {
      return Object.assign({}, c, {
        items: c.items.filter(function (item) {
          return kept.has(item.key) && (activeCat === 'all' || c.title === activeCat);
        }),
      });
    }).filter(function (c) { return c.items.length; });

    const items = {};
    columns.forEach(function (c) { c.items.forEach(function (item) { items[item.key] = item; }); });
    const edges = everyEdge.filter(function (e) { return items[e.a] && items[e.b]; });
    if (opts.untangle && saved.mode === 'columns') untangle(columns, edges);

    const svg = svgEl('svg', { 'aria-hidden': 'true' });
    const world = el('div', { class: 'world' }, svg);
    const view = el('div', { class: 'cv', role: 'group', 'aria-label': opts.label }, world);
    const inspector = el('aside', { class: 'insp', 'aria-label': msg('Details'), 'aria-live': 'polite' });
    const zoomPctBtn = el('button', { type: 'button', class: 'zoom-pct', title: msg('Reset zoom'), onclick: function () { fit(true, true); } }, '100%');
    const minimapEl = el('div', { class: 'minimap', hidden: !state.showMinimap || saved.mode !== 'graph' });
    const cards = {};
    const cam = { x: 0, y: 0, k: 1 };
    let selected = null;
    let layout = null;
    let moved = false;

    const setView = function (change) { saveView(opts.id, change); state.keepSelected = selected; render(); };
    const isNarrow = function () { return window.innerWidth <= 820; };
    const freeArea = function () {
      const side = isNarrow() ? 0 : 374;
      return { w: Math.max(200, view.clientWidth - side - 36), h: Math.max(200, view.clientHeight - 130) };
    };

    const drawMinimap = function () {
      if (!layout || !state.showMinimap || isNarrow() || saved.mode !== 'graph') {
        minimapEl.hidden = true;
        return;
      }
      minimapEl.hidden = false;
      const mw = 176, mh = 114, pad = 8;
      const scale = Math.min((mw - pad * 2) / Math.max(1, layout.w), (mh - pad * 2) / Math.max(1, layout.h));
      const ox = (mw - layout.w * scale) / 2;
      const oy = (mh - layout.h * scale) / 2;
      const ms = svgEl('svg', { viewBox: '0 0 ' + mw + ' ' + mh });
      Object.keys(layout.pos).forEach(function (k) {
        const p = layout.pos[k];
        const r = roles[k];
        const fill = r === 'start' ? 'var(--start)' : r === 'hub' ? 'var(--hub)' : r === 'end' ? 'var(--end)' : r === 'unlinked' ? 'var(--line-strong)' : 'var(--accent)';
        ms.append(svgEl('rect', {
          x: ox + p.x * scale,
          y: oy + p.y * scale,
          width: Math.max(3, cardSize.w * scale),
          height: Math.max(2, (p.h || cardSize.h) * scale),
          rx: 1,
          fill: fill,
          opacity: k === selected ? 1 : 0.65,
        }));
      });
      const free = freeArea();
      const vx = ox + (-cam.x / cam.k) * scale;
      const vy = oy + (-cam.y / cam.k) * scale;
      const vw = (free.w / cam.k) * scale;
      const vh = (view.clientHeight / cam.k) * scale;
      ms.append(svgEl('rect', { class: 'minimap-vp', x: vx, y: vy, width: Math.max(6, vw), height: Math.max(6, vh), rx: 2 }));
      minimapEl.replaceChildren(ms);
      minimapEl.onclick = function (ev) {
        const rect = minimapEl.getBoundingClientRect();
        const wx = ((ev.clientX - rect.left) - ox) / scale;
        const wy = ((ev.clientY - rect.top) - oy) / scale;
        cam.x = free.w / 2 - wx * cam.k + 16;
        cam.y = view.clientHeight / 2 - wy * cam.k;
        applyCamera(true);
      };
    };

    const applyCamera = function (smooth) {
      world.classList.toggle('smooth', Boolean(smooth));
      world.style.transform = 'translate(' + cam.x + 'px,' + cam.y + 'px) scale(' + cam.k + ')';
      view.style.backgroundPosition = cam.x + 'px ' + cam.y + 'px';
      view.classList.toggle('far', cam.k < 0.48);
      zoomPctBtn.textContent = Math.round(cam.k * 100) + '%';
      drawMinimap();
    };

    const zoomAt = function (factor, cx, cy, smooth) {
      const k = Math.min(2.4, Math.max(0.12, cam.k * factor));
      cam.x = cx - (cx - cam.x) * (k / cam.k);
      cam.y = cy - (cy - cam.y) * (k / cam.k);
      cam.k = k;
      applyCamera(smooth);
    };

    const fit = function (smooth, whole) {
      if (!layout) return;
      const free = freeArea();
      const topBar = stage.querySelector('.cv-top');
      const bottomBar = stage.querySelector('.cv-bottom');
      const topOffset = (topBar ? topBar.offsetHeight : 46) + 28;
      const bottomOffset = (bottomBar ? bottomBar.offsetHeight : 46) + 28;
      const availH = Math.max(180, view.clientHeight - topOffset - bottomOffset);
      const floor = whole ? 0.12 : 0.22;
      cam.k = Math.min(1.02, Math.max(floor, Math.min(free.w / Math.max(1, layout.w), availH / Math.max(1, layout.h))));
      cam.x = 18 + Math.max(0, (free.w - layout.w * cam.k) / 2);
      cam.y = topOffset + Math.max(0, (availH - layout.h * cam.k) / 2);
      applyCamera(smooth);
    };

    const reveal = function (key) {
      const p = layout && layout.pos[key];
      if (!p) return;
      const free = freeArea();
      cam.x = 20 + free.w / 2 - (p.x + cardSize.w / 2) * cam.k;
      cam.y = 70 + (view.clientHeight - 130) / 2 - (p.y + (p.h || cardSize.h) / 2) * cam.k;
      applyCamera(true);
    };

    const quiet = edges.slice().sort(function (a, b) { return (b.n || 1) - (a.n || 1); }).slice(0, opts.maxEdges || 140);
    const heaviest = quiet.length ? quiet[0].n || 1 : 1;

    const drawEdges = function (key) {
      const seen = new Set();
      const labels = [];
      const trace = key && traceMode ? tracePaths(key, edges) : null;
      const line = function (e, kind) {
        const id = e.a + '|' + e.b;
        if (seen.has(id)) return;
        seen.add(id);
        const p = layout.pos[e.a], q = layout.pos[e.b];
        if (!p || !q) return;
        const isBack = Boolean(e.back) || (q.x < p.x);
        const path = edgePath(p, q, cardSize, isBack);
        const width = kind === 'quiet' ? 1.2 + 1.5 * Math.sqrt((e.n || 1) / heaviest) * (heaviest > 1 ? 1 : 0) : 2.1;
        const cls = 'e ' + kind + (isBack && kind !== 'dim' ? ' back' : '');
        appendAll(svg, svgEl('path', {
          d: path.d,
          class: cls,
          'stroke-width': width,
          'marker-end': kind === 'dim' ? null : 'url(#arrow-' + kind + ')',
        }));
        if (e.label && (kind !== 'quiet' && kind !== 'dim' || opts.showLabels)) {
          labels.push([path, e.label]);
        }
      };
      const marker = function (name) {
        return svgEl('marker', {
          id: 'arrow-' + name,
          class: name,
          viewBox: '0 0 8 8',
          refX: 7,
          refY: 4,
          markerWidth: 9,
          markerHeight: 9,
          orient: 'auto',
          markerUnits: 'userSpaceOnUse',
        }, svgEl('path', { d: 'M0 0L8 4L0 8z' }));
      };
      replaceAll(svg, svgEl('defs', {}, marker('out'), marker('in'), marker('up'), marker('down'), marker('quiet')));

      if (trace) {
        edges.forEach(function (e) {
          const id = e.a + '|' + e.b;
          if (traceMode === 'up' && trace.upEdges.has(id)) line(e, 'up');
          else if (traceMode === 'down' && trace.downEdges.has(id)) line(e, 'down');
          else line(e, 'dim');
        });
      } else if (key) {
        edges.forEach(function (e) {
          if (e.a === key) line(e, 'out');
          else if (e.b === key) line(e, 'in');
          else line(e, 'dim');
        });
      } else {
        quiet.forEach(function (e) { line(e, 'quiet'); });
      }
      if (labels.length > 16) labels.length = 0;
      world.querySelectorAll('.e-label').forEach(function (n) { n.remove(); });
      appendAll(world, labels.map(function (l) {
        return el('span', { class: 'e-label', dir: 'auto', style: 'left:' + l[0].x + 'px;top:' + l[0].y + 'px' }, cut(l[1], 28));
      }));
    };

    const panel = function (key) {
      const close = key
        ? el('button', { type: 'button', class: 'icon-btn insp-x', 'aria-label': msg('Close details'), onclick: function () { traceMode = null; select(null); } }, icon('close'))
        : null;
      inspector.classList.toggle('idle', !key);
      if (!key) {
        replaceAll(inspector, opts.overview(select));
        inspector.scrollTop = 0;
        return;
      }
      const traceBar = saved.mode !== 'list'
        ? el('div', { class: 'insp-actions', style: 'margin:6px 0 12px;padding-bottom:10px;border-bottom:1px solid var(--line)' },
            el('button', {
              type: 'button',
              class: 'btn btn-sm' + (traceMode === 'up' ? ' pill on' : ''),
              onclick: function () { traceMode = traceMode === 'up' ? null : 'up'; applySelectionClasses(); panel(key); },
            }, msg('Trace from Start')),
            el('button', {
              type: 'button',
              class: 'btn btn-sm' + (traceMode === 'down' ? ' pill on' : ''),
              onclick: function () { traceMode = traceMode === 'down' ? null : 'down'; applySelectionClasses(); panel(key); },
            }, msg('Trace to End')),
            el('button', {
              type: 'button',
              class: 'btn btn-sm btn-ghost',
              onclick: function () { state.focus = key; state.keepSelected = key; render(); },
            }, msg('Isolate'))
          )
        : null;
      replaceAll(inspector, close, el('div', { style: 'margin-bottom:6px' }, makeRoleBadge(roles[key])), traceBar, opts.details(key, select));
      inspector.scrollTop = 0;
    };

    const applySelectionClasses = function () {
      const trace = selected && traceMode ? tracePaths(selected, edges) : null;
      const near = new Set(selected ? [selected] : []);
      if (trace) {
        if (traceMode === 'up') trace.upNodes.forEach(function (k) { near.add(k); });
        else trace.downNodes.forEach(function (k) { near.add(k); });
      } else if (selected) {
        edges.forEach(function (e) {
          if (e.a === selected) near.add(e.b);
          if (e.b === selected) near.add(e.a);
        });
      }
      view.classList.toggle('picked', Boolean(selected));
      Object.keys(cards).forEach(function (k) {
        cards[k].classList.toggle('near', Boolean(selected) && near.has(k));
        cards[k].classList.toggle('path-up', Boolean(trace && traceMode === 'up' && trace.upNodes.has(k)));
        cards[k].classList.toggle('path-down', Boolean(trace && traceMode === 'down' && trace.downNodes.has(k)));
        cards[k].setAttribute('aria-pressed', k === selected ? 'true' : 'false');
      });
      if (layout) drawEdges(selected);
      drawMinimap();
    };

    const select = function (key) {
      if (key && !items[key]) return false;
      if (key !== selected) traceMode = null;
      selected = key;
      applySelectionClasses();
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
        [msg('Trace from Start'), function () { selected = item.key; traceMode = 'up'; applySelectionClasses(); panel(item.key); }],
        [msg('Trace to End'), function () { selected = item.key; traceMode = 'down'; applySelectionClasses(); panel(item.key); }],
        [msg('Show only its connections'), function () { state.focus = item.key; state.keepSelected = item.key; render(); }],
        [msg('Hide from this map'), function () { state.hidden.add(opts.id + ':' + item.key); render(); }],
      ]);
    };

    const applySearch = function (term) {
      const wasSearching = Boolean(searchTerm);
      searchTerm = String(term || '').trim().toLowerCase();
      view.classList.toggle('searching', Boolean(searchTerm));
      searchHits = [];
      Object.keys(cards).forEach(function (k) {
        const item = items[k];
        const hit = searchTerm && (String(item.title || '') + ' ' + String(item.sub || '') + ' ' + String(itemCategory[k] || '')).toLowerCase().includes(searchTerm);
        cards[k].classList.toggle('search-hit', Boolean(hit));
        if (hit) searchHits.push(k);
      });
      searchCursor = 0;
      searchCountEl.textContent = searchTerm ? plural('{n} hit', '{n} hits', searchHits.length) : '';
      if (searchHits.length && saved.mode !== 'list') reveal(searchHits[0]);
      else if (wasSearching && !searchTerm && saved.mode !== 'list') fit(true);
    };

    const build = function () {
      const free = freeArea();
      layout = saved.mode === 'graph'
        ? layoutLayeredGraph(columns, edges, roles, cardSize, gapSize)
        : layoutColumns(columns, free.w, free.h, cardSize, gapSize);
      svg.setAttribute('width', layout.w + 80);
      svg.setAttribute('height', layout.h + 40);
      const hasIn = new Set(edges.map(function (e) { return e.b; }));
      const hasOut = new Set(edges.map(function (e) { return e.a; }));
      replaceAll(world, svg,
        layout.heads.filter(function (h) { return h.frame && h.bottom > h.y; }).map(function (h) {
          const topY = h.y + HEAD_H - 8;
          return el('div', {
            class: 'lane-frame' + (h.role ? ' role-' + h.role : ''),
            style: 'left:' + (h.x - 14) + 'px;top:' + topY + 'px;width:' + (h.w + 28) + 'px;height:' + (h.bottom - topY) + 'px',
          });
        }),
        layout.heads.map(function (h) {
          return el('div', {
            class: 'col-h' + (h.role ? ' role-' + h.role : ''),
            style: 'left:' + h.x + 'px;top:' + h.y + 'px;max-width:' + h.w + 'px',
          }, h.color ? el('i', { class: 'dot ' + h.color }) : null, el('b', {}, h.title), el('span', {}, h.note));
        }),
        columns.map(function (c) {
          return c.items.map(function (item) {
            const p = layout.pos[item.key];
            if (!p) return null;
            const role = roles[item.key] || 'step';
            const big = opts.render && opts.render(item, role);
            const cls = 'node role-' + role +
              (item.dashed ? ' dashed' : '') +
              (hasIn.has(item.key) ? ' has-in' : '') +
              (hasOut.has(item.key) ? ' has-out' : '') +
              (big ? ' big-card' : item.title.length > (item.warn || item.open ? 18 : 24) ? ' long' : '');
            const card = el('button', {
              type: 'button',
              class: cls,
              style: 'left:' + p.x + 'px;top:' + p.y + 'px;width:' + cardSize.w + 'px;height:' + (p.h || cardSize.h) + 'px',
              'aria-pressed': 'false',
              onclick: function (ev) { press(item, ev); },
              onmouseenter: function () { if (!selected) drawEdges(item.key); },
              onmouseleave: function () { if (!selected) drawEdges(null); },
              onfocus: function () { if (card.matches(':focus-visible')) reveal(item.key); },
            },
            big || [
              el('i', { class: 'dot ' + (item.color || '') }),
              el('span', { class: 'node-t' },
                el('b', {}, softBreak(item.title)),
                el('span', {}, item.sub || ''),
                role !== 'step' ? el('div', { class: 'node-meta' }, makeRoleBadge(role)) : null
              ),
              item.warn ? el('em', { title: msg('{n} to check', { n: item.warn }) }, item.warn) : null,
              item.open && !item.instant ? el('span', { class: 'go', title: msg('Open') }, icon('go')) : null,
            ]);
            cards[item.key] = card;
            return withMenu(card, function () { return itemMenu(item); });
          });
        })
      );
      if (searchTerm) applySearch(searchTerm);
    };

    const listView = function () {
      const incoming = {}, outgoing = {};
      edges.forEach(function (e) {
        outgoing[e.a] = (outgoing[e.a] || 0) + 1;
        incoming[e.b] = (incoming[e.b] || 0) + 1;
      });
      return el('div', { class: 'cv-list' }, columns.map(function (c) {
        return el('section', {},
          el('h3', {}, c.title, el('small', { class: 'mut' }, c.items.length)),
          el('div', { class: 'table-wrap' },
            el('table', {},
              el('thead', {}, el('tr', {}, [msg('Role'), msg('Name'), msg('Details'), msg('Out →'), msg('← In')].map(function (h) { return el('th', { scope: 'col' }, h); }))),
              el('tbody', {}, c.items.map(function (item) {
                const role = roles[item.key];
                const row = el('tr', {},
                  el('td', {}, makeRoleBadge(role, role === 'step' ? msg('Step') : null) || el('span', { class: 'role-badge step' }, msg('Step'))),
                  el('td', {}, el('button', { type: 'button', class: 'lnk', 'aria-pressed': 'false', onclick: function (ev) { press(item, ev); } }, item.title)),
                  el('td', { class: 'mut' }, item.sub || ''),
                  el('td', {}, outgoing[item.key] || el('span', { class: 'mut' }, '–')),
                  el('td', {}, incoming[item.key] || el('span', { class: 'mut' }, '–'))
                );
                cards[item.key] = row.querySelector('button');
                return withMenu(row, function () { return itemMenu(item); });
              }))
            )
          )
        );
      }));
    };

    // Pointer pan/pinch handlers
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
      const dx = ev.clientX - p.x, dy = ev.clientY - p.y;
      if (!moved && Math.hypot(ev.clientX - p.sx, ev.clientY - p.sy) < 5) return;
      if (!moved) { moved = true; view.setPointerCapture(ev.pointerId); view.classList.add('drag'); }
      p.x = ev.clientX; p.y = ev.clientY;
      if (pointers.size === 2) {
        const two = Array.from(pointers.values());
        const dist = Math.hypot(two[0].x - two[1].x, two[0].y - two[1].y);
        const box = view.getBoundingClientRect();
        if (pinch) zoomAt(dist / pinch, (two[0].x + two[1].x) / 2 - box.left, (two[0].y + two[1].y) / 2 - box.top);
        pinch = dist;
        return;
      }
      cam.x += dx; cam.y += dy;
      applyCamera();
    };
    const release = function (ev) { pointers.delete(ev.pointerId); pinch = 0; view.classList.remove('drag'); };
    view.onpointerup = release;
    view.onpointercancel = release;
    view.onclick = function (ev) { if (!moved && selected && !ev.target.closest('.node')) { traceMode = null; select(null); } moved = false; };
    view.addEventListener('wheel', function (ev) {
      ev.preventDefault();
      if (ev.ctrlKey || ev.metaKey) {
        const box = view.getBoundingClientRect();
        zoomAt(Math.exp(-ev.deltaY * 0.01), ev.clientX - box.left, ev.clientY - box.top);
      } else {
        cam.x -= ev.deltaX; cam.y -= ev.deltaY;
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

    const searchInput = el('input', {
      type: 'search',
      placeholder: msg('Find in graph…'),
      'aria-label': msg('Find in graph'),
      oninput: function () { applySearch(searchInput.value); },
      onkeydown: function (ev) {
        if (ev.key === 'Enter' && searchHits.length) {
          ev.preventDefault();
          searchCursor = (searchCursor + (ev.shiftKey ? -1 : 1) + searchHits.length) % searchHits.length;
          select(searchHits[searchCursor]);
        }
      },
    });
    const searchCountEl = el('small', {}, '');
    const searchChip = el('div', { class: 'cv-search' }, icon('search'), searchInput, searchCountEl);

    const catSelect = categories.length > 2
      ? el('select', {
          class: 'cv-cat',
          'aria-label': msg('Filter category'),
          onchange: function () {
            stateCats[opts.id] = catSelect.value;
            render();
          },
        },
        el('option', { value: 'all', selected: activeCat === 'all' }, msg('All categories ({n})', { n: categories.length })),
        categories.map(function (c) { return el('option', { value: c, selected: activeCat === c }, c); }))
      : null;

    withMenu(view, function () {
      return [
        isList ? undefined : [msg('Fit everything on screen'), function () { fit(true, true); }],
        null,
      ].concat(VIEW_MODES.filter(function (m) { return m[0] !== saved.mode; }).map(function (m) {
        const label = { graph: msg('Show as graph'), columns: msg('Show as columns'), list: msg('Show as list') }[m[0]];
        return [label, function () { setView({ mode: m[0] }); }];
      }), [
        null,
        totalUnlinked ? [state.showUnlinked ? msg('Hide unlinked items') : msg('Show unlinked items'), function () { state.showUnlinked = !state.showUnlinked; render(); }] : undefined,
        state.focus ? [msg('Show everything again'), function () { state.focus = null; render(); }] : undefined,
        hiddenCount ? [msg('Show {n} hidden', { n: hiddenCount }), showHidden] : undefined,
      ]);
    });

    const legend = !isList
      ? el('div', { class: 'cv-legend', 'aria-label': msg('Graph legend') },
          el('span', {}, el('i', { class: 'lg-dot', style: 'background:var(--start)' }), msg('Start')),
          el('span', {}, el('i', { class: 'lg-dot', style: 'background:var(--hub)' }), msg('Router')),
          el('span', {}, el('i', { class: 'lg-dot', style: 'background:var(--end)' }), msg('End')),
          el('span', {}, el('i', { class: 'lg-line', style: 'background:var(--accent)' }), msg('Opens')),
          el('span', {}, el('i', { class: 'lg-line', style: 'background:var(--in)' }), msg('From')),
          el('span', {}, el('i', { class: 'lg-dash' }), msg('Loop'))
        )
      : null;

    const body = isList ? listView() : view;
    const stage = el('div', {
      class: 'stage' + (isList ? ' as-list' : ''),
      onkeydown: function (ev) {
        if (ev.key === 'Escape' && selected) { traceMode = null; select(null); }
        else if (isList || ev.target.closest('input,select')) return;
        else if (ev.key === '+' || ev.key === '=') middleZoom(1.25);
        else if (ev.key === '-') middleZoom(0.8);
        else if (ev.key === '0') fit(true, true);
      },
    },
    body,
    el('div', { class: 'cv-top' },
      opts.tools,
      catSelect,
      searchChip,
      totalUnlinked ? el('button', {
        type: 'button',
        class: 'pill' + (!state.showUnlinked ? ' on' : ''),
        onclick: function () { state.showUnlinked = !state.showUnlinked; state.keepSelected = selected; render(); },
      }, state.showUnlinked
        ? msg('Hide unlinked ({n})', { n: totalUnlinked })
        : msg('Show unlinked ({n})', { n: totalUnlinked })) : null,
      state.focus ? el('button', { type: 'button', class: 'pill on', onclick: function () { state.focus = null; render(); } }, msg('Only {name}', { name: allItems[state.focus].title }), icon('close')) : null,
      hiddenCount ? el('button', { type: 'button', class: 'pill', onclick: showHidden }, msg('Show {n} hidden', { n: hiddenCount })) : null
    ),
    el('div', { class: 'cv-bottom' },
      segmented(msg('View'), VIEW_MODES, saved.mode, function (mode) { setView({ mode: mode }); }),
      isList ? null : segmented(msg('Spacing'), SPACINGS, saved.gap, function (gap) { setView({ gap: gap }); }),
      isList ? null : el('div', { class: 'cv-zoom', role: 'group', 'aria-label': msg('Zoom') },
        el('button', { type: 'button', 'aria-label': msg('Zoom out'), onclick: function () { middleZoom(0.8); } }, icon('minus')),
        zoomPctBtn,
        el('button', { type: 'button', 'aria-label': msg('Zoom in'), onclick: function () { middleZoom(1.25); } }, icon('plus')),
        el('button', { type: 'button', 'aria-label': msg('Fit entire map'), title: msg('Fit'), onclick: function () { fit(true, true); } }, icon('fit')),
        el('button', { type: 'button', 'aria-label': msg('Toggle minimap'), title: msg('Minimap'), onclick: function () { state.showMinimap = !state.showMinimap; drawMinimap(); } }, icon('minimap'))
      ),
      legend
    ),
    minimapEl,
    inspector);

    main.classList.add('bleed');
    appendAll(main, stage);
    if (!isList) {
      build();
      fit();
    } else {
      const tb = stage.querySelector('.cv-top');
      const bb = stage.querySelector('.cv-bottom');
      if (tb) body.style.paddingTop = (tb.offsetHeight + 18) + 'px';
      if (bb) body.style.paddingBottom = (bb.offsetHeight + 24) + 'px';
    }
    const wanted = state.keepSelected || opts.selected;
    state.keepSelected = null;
    if (!wanted || !select(wanted)) {
      if (layout) drawEdges(null);
      panel(null);
    }
    state.redraw = isList ? null : function () { build(); fit(); select(selected); };
  }

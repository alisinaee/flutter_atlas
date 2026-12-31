  /* ---------- project views: tabs and pages built from flutter_atlas/views */

  /* Every value here is project text: it only ever reaches the page as text nodes. */

  const CUSTOM_PREFIX = 'custom:';
  const NODE_SIZE = { w: 184, h: 52, gapX: 148, gapY: 22, pad: 16, loop: 56 };

  CUSTOM_VIEWS.forEach(function (view) {
    TABS.push([CUSTOM_PREFIX + view.id, view.title || view.id]);
  });

  function isTab(key) {
    return TABS.some(function (tab) { return tab[0] === key; });
  }

  /** The sidebar groups with project views, panel order and hidden tabs applied. */
  function navGroups() {
    const groups = NAV_GROUPS.map(function (group) { return [group[0], group[1].slice()]; });
    CUSTOM_VIEWS.forEach(function (view) {
      const name = view.group || 'Project views';
      let group = groups.find(function (item) { return item[0] === name; });
      if (!group) { group = [name, []]; groups.push(group); }
      group[1].push(CUSTOM_PREFIX + view.id);
    });
    const hidden = new Set(asArray(PANEL.hiddenTabs));
    hidden.delete('coverage');
    const order = asArray(PANEL.order);
    if (!order.length) {
      return groups.map(function (group) {
        return [group[0], group[1].filter(function (key) { return !hidden.has(key); })];
      }).filter(function (group) { return group[1].length; });
    }
    const available = new Set();
    groups.forEach(function (group) {
      group[1].forEach(function (key) { if (!hidden.has(key)) available.add(key); });
    });
    const pinned = [];
    const seen = new Set();
    order.forEach(function (key) {
      if (available.has(key) && !seen.has(key)) {
        seen.add(key);
        pinned.push(key);
      }
    });
    const rest = groups.map(function (group) {
      return [group[0], group[1].filter(function (key) { return available.has(key) && !seen.has(key); })];
    }).filter(function (group) { return group[1].length; });
    return pinned.length ? [['', pinned]].concat(rest) : rest;
  }

  function customViewRoutes() {
    const routes = {};
    CUSTOM_VIEWS.forEach(function (view) {
      routes[CUSTOM_PREFIX + view.id] = function (main) { viewCustom(main, view); };
    });
    return routes;
  }

  function viewCustom(main, view) {
    const file = view.id.startsWith('invalid_') ? null : 'flutter_atlas/views/' + view.id + '.json';
    appendAll(main, makeSectionHead(view.title || view.id, [msg('Project view'), file ? [' · ', makeSourceLink(file, null, file)] : null]));
    if (view.error) {
      appendAll(main, el('div', { class: 'alert pv-error', role: 'alert' },
        el('h3', {}, msg('This view cannot be shown')),
        el('ul', {}, asArray(view.error).map(function (message) { return el('li', { dir: 'auto' }, message); }))));
      return;
    }
    appendAll(main, el('div', { class: 'pv' }, asArray(view.blocks).map(renderBlock)));
  }

  const BLOCKS = {
    kpi_row: kpiRowBlock,
    markdown: markdownBlock,
    data_table: dataTableBlock,
    endpoint_list: endpointListBlock,
    file_links: fileLinksBlock,
    flow_graph: flowGraphBlock,
    card_grid: cardGridBlock,
  };

  function renderBlock(block, index) {
    const draw = Object.prototype.hasOwnProperty.call(BLOCKS, block.type) ? BLOCKS[block.type] : null;
    return el('section', { class: 'pv-block' },
      block.title ? el('h3', { dir: 'auto' }, block.title) : null,
      draw ? draw(block, index) : null);
  }

  /** A link to the line a view names, marked when the line moved or changed. */
  function evidenceLink(evidence) {
    if (!evidence) return null;
    const status = evidence.state;
    return el('span', { class: 'pv-evidence' },
      makeSourceLink(evidence.file, evidence.line, evidence.label),
      status === 'stale' ? el('span', { class: 'chip warn' }, msg('Stale: the line changed')) : null,
      status === 'moved' ? el('span', { class: 'chip' }, msg('Line moved')) : null);
  }

  function openTabButton(tab) {
    if (!tab || !isTab(tab)) return null;
    return el('button', { type: 'button', class: 'lnk sm', onclick: function () { navigateTab(tab); } }, msg('Open {name}', { name: tabLabel(tab) }));
  }

  function openScreenButton(id) {
    if (!id) return null;
    return el('button', { type: 'button', class: 'lnk sm', onclick: function () { openScreen(id); } }, msg('Show screen {name}', { name: niceName(id) }));
  }

  function kpiRowBlock(block) {
    return el('div', { class: 'pv-kpis' }, asArray(block.items).map(function (item) {
      return el('div', { class: 'pv-card' },
        el('span', { class: 'kpi-label', dir: 'auto' }, item.label),
        typeof item.value === 'number'
          ? el('span', { class: 'kpi-value' }, formatNumber(item.value))
          : el('span', { class: 'pv-value', dir: 'auto' }, item.value),
        evidenceLink(item.evidence),
        openTabButton(item.tab));
    }));
  }

  /* ---------- markdown: paragraphs, headings, lists, bold, code, https links */

  const MD_INLINE = /`([^`]*)`|\*\*([^*]+(?:\*[^*]+)*)\*\*|\[([^\[\]]*)\]\(((?:[^()\s]|\([^()\s]*\))*)\)/g;
  const MD_ITEM = /^\s*(?:([-*+])|\d{1,9}[.)])\s+(.*)$/;
  const MD_HEADING = /^(#{1,6})\s+(.*)$/;
  const MD_FENCE = /^\s*```/;

  function safeLink(url) {
    if (!/^https:\/\//i.test(url)) return null;
    try {
      const parsed = new URL(url);
      return parsed.username || parsed.password ? null : parsed.href;
    } catch (_) {
      return null;
    }
  }

  /** Text and elements of one line; anything not understood stays as written. */
  function markdownInline(text) {
    const src = String(text);
    const out = [];
    let last = 0;
    for (const match of src.matchAll(MD_INLINE)) {
      let node = null;
      if (match[1] !== undefined) node = el('code', {}, match[1]);
      else if (match[2] !== undefined) node = el('strong', {}, markdownInline(match[2]));
      else {
        const href = safeLink(match[4]);
        if (href) node = el('a', { href: href, target: '_blank', rel: 'noopener noreferrer' }, match[3] || match[4]);
      }
      if (!node) continue;
      out.push(src.slice(last, match.index), node);
      last = match.index + match[0].length;
    }
    out.push(src.slice(last));
    return out;
  }

  function markdownNodes(source) {
    const lines = String(source).split(/\r?\n/);
    const out = [];
    let paragraph = [];
    let list = null;
    const flush = function () {
      if (paragraph.length) out.push(el('p', { dir: 'auto' }, markdownInline(paragraph.join(' '))));
      paragraph = [];
      list = null;
    };
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const heading = MD_HEADING.exec(line);
      const item = MD_ITEM.exec(line);
      if (MD_FENCE.test(line)) {
        flush();
        const code = [];
        while (++i < lines.length && !MD_FENCE.test(lines[i])) code.push(lines[i]);
        out.push(el('pre', { tabindex: '0' }, el('code', {}, code.join('\n'))));
      } else if (!line.trim()) {
        flush();
      } else if (heading) {
        flush();
        out.push(el('h' + Math.min(6, heading[1].length + 3), { dir: 'auto' }, markdownInline(heading[2])));
      } else if (item) {
        const tag = item[1] ? 'ul' : 'ol';
        if (!list || list.tagName.toLowerCase() !== tag) {
          flush();
          list = el(tag, {});
          out.push(list);
        }
        appendAll(list, el('li', { dir: 'auto' }, markdownInline(item[2])));
      } else if (list && /^\s/.test(line)) {
        appendAll(list.lastChild, ' ', markdownInline(line.trim()));
      } else {
        if (list) flush();
        paragraph.push(line.trim());
      }
    }
    flush();
    return out;
  }

  function markdownBlock(block) {
    return el('div', { class: 'pv-md' }, markdownNodes(block.content));
  }

  /* ---------- tables, endpoints, files, cards */

  function scrollTable(label, headers, rows) {
    const table = buildTable(headers, rows);
    table.setAttribute('tabindex', '0');
    table.setAttribute('role', 'region');
    table.setAttribute('aria-label', label);
    return table;
  }

  function tableCell(cell) {
    if (typeof cell === 'boolean') return el('span', { class: cell ? 'yes' : 'no' }, cell ? msg('Yes') : msg('No'));
    if (typeof cell === 'number') return formatNumber(cell);
    if (cell && typeof cell === 'object') return evidenceLink(cell);
    return el('span', { dir: 'auto' }, cell);
  }

  function dataTableBlock(block) {
    return scrollTable(block.title || msg('Table'), asArray(block.columns), asArray(block.rows).map(function (row) {
      return asArray(row).map(tableCell);
    }));
  }

  function endpointListBlock(block) {
    const all = asArray(D.api);
    const list = asArray(block.items).map(function (index) { return all[index]; }).filter(Boolean);
    if (!list.length) return el('div', { class: 'empty-state' }, msg('No endpoints match this filter.'));
    const mixed = list.some(isOverride);
    const marked = mixed || list.some(function (api) { return apiNotes(api).length; });
    const headers = [msg('Verb'), msg('Endpoint'), msg('Code')].concat(marked ? [msg('Source')] : []);
    return scrollTable(block.title || msg('Endpoints'), headers, list.map(function (api) {
      const verb = String(api.v || '');
      const verbClass = /^[A-Z0-9_-]+$/i.test(verb) ? verb : '';
      const row = [
        el('span', { class: 'verb' + (verbClass ? ' ' + verbClass : '') }, verb),
        el('div', {}, el('span', { class: 'swagger-path' }, formatApiPath(api.u)),
          api.description ? el('div', { class: 'sm mut', dir: 'auto' }, api.description) : null),
        makeSourceLink(api.f, api.l),
      ];
      if (marked) row.push(el('div', {}, sourceMark(api, mixed), inferredNotes(apiNotes(api))));
      return row;
    }));
  }

  function fileLinksBlock(block) {
    return el('ul', { class: 'plain' }, asArray(block.items).map(function (item) {
      return el('li', {}, evidenceLink(item));
    }));
  }

  function cardGridBlock(block) {
    return el('div', { class: 'pv-cards' }, asArray(block.items).map(function (card) {
      return el('div', { class: 'pv-card' },
        el('b', { dir: 'auto' }, card.title),
        card.text ? el('p', { class: 'sm', dir: 'auto' }, card.text) : null,
        openScreenButton(card.screen),
        openTabButton(card.tab),
        evidenceLink(card.evidence));
    }));
  }

  /* ---------- flow graph: a small layered layout, left to right */

  /** Columns by longest path; an edge that closes a cycle is marked "back". */
  function layerFlow(nodes, edges) {
    const next = new Map(nodes.map(function (node) { return [node.id, []]; }));
    const entered = new Set();
    edges.forEach(function (edge) {
      if (!next.has(edge.from) || !next.has(edge.to)) return;
      next.get(edge.from).push(edge);
      if (edge.from !== edge.to) entered.add(edge.to);
    });
    const open = new Set();
    const done = new Set();
    const back = new Set();
    const order = [];
    const visit = function (id) {
      if (done.has(id)) return;
      open.add(id);
      next.get(id).forEach(function (edge) {
        if (open.has(edge.to)) back.add(edge);
        else visit(edge.to);
      });
      open.delete(id);
      done.add(id);
      order.unshift(id);
    };
    const roots = nodes.filter(function (node) { return !entered.has(node.id); });
    roots.concat(nodes).forEach(function (node) { visit(node.id); });
    const column = new Map(nodes.map(function (node) { return [node.id, 0]; }));
    order.forEach(function (id) {
      next.get(id).forEach(function (edge) {
        if (!back.has(edge)) column.set(edge.to, Math.max(column.get(edge.to), column.get(id) + 1));
      });
    });
    return { column: column, back: back };
  }

  /** Card positions; each column is ordered by where its predecessors sit. */
  function placeFlow(nodes, edges, layers) {
    const columns = [];
    nodes.forEach(function (node) {
      const at = layers.column.get(node.id);
      (columns[at] = columns[at] || []).push(node);
    });
    const pos = new Map();
    let rows = 0;
    columns.forEach(function (items, c) {
      const rank = new Map(items.map(function (node, i) {
        const above = edges.filter(function (e) { return e.to === node.id && !layers.back.has(e) && pos.has(e.from); });
        const sum = above.reduce(function (total, e) { return total + pos.get(e.from).y; }, 0);
        return [node, above.length ? sum / above.length : i * (NODE_SIZE.h + NODE_SIZE.gapY)];
      }));
      items.sort(function (a, b) { return rank.get(a) - rank.get(b); });
      items.forEach(function (node, row) {
        pos.set(node.id, {
          x: NODE_SIZE.pad + c * (NODE_SIZE.w + NODE_SIZE.gapX),
          y: NODE_SIZE.pad + row * (NODE_SIZE.h + NODE_SIZE.gapY),
        });
      });
      rows = Math.max(rows, items.length);
    });
    return {
      pos: pos,
      columns: columns,
      w: NODE_SIZE.pad * 2 + columns.length * (NODE_SIZE.w + NODE_SIZE.gapX) - NODE_SIZE.gapX,
      h: NODE_SIZE.pad * 2 + rows * (NODE_SIZE.h + NODE_SIZE.gapY) - NODE_SIZE.gapY + (layers.back.size ? NODE_SIZE.loop : 0),
    };
  }

  function flowPath(from, to, isBack, height) {
    const w = NODE_SIZE.w, h = NODE_SIZE.h;
    if (isBack) {
      const self = from === to;
      const x1 = from.x + w / 2 + (self ? 30 : 0);
      const x2 = to.x + w / 2 - (self ? 30 : 0);
      const low = height - 6;
      return {
        d: 'M' + x1 + ' ' + (from.y + h) + 'C' + x1 + ' ' + low + ' ' + x2 + ' ' + low + ' ' + x2 + ' ' + (to.y + h + 2),
        x: (x1 + x2) / 2,
        y: (from.y + h + to.y + h) / 8 + low * 0.75 - 4,
      };
    }
    const x1 = from.x + w, y1 = from.y + h / 2;
    const x2 = to.x - 2, y2 = to.y + h / 2;
    const bend = Math.max(28, (x2 - x1) / 2);
    return {
      d: 'M' + x1 + ' ' + y1 + 'C' + (x1 + bend) + ' ' + y1 + ' ' + (x2 - bend) + ' ' + y2 + ' ' + x2 + ' ' + y2,
      x: (x1 + x2) / 2,
      y: (y1 + y2) / 2 - 6,
    };
  }

  function flowSvg(edges, layers, place, markerId) {
    const marker = svgEl('marker', { id: markerId, viewBox: '0 0 8 8', refX: 7, refY: 4, markerWidth: 7, markerHeight: 7, orient: 'auto' },
      svgEl('path', { d: 'M0 0L8 4L0 8z', class: 'pv-arrow' }));
    const drawn = edges.filter(function (e) { return place.pos.has(e.from) && place.pos.has(e.to); }).map(function (edge) {
      const isBack = layers.back.has(edge);
      return { edge: edge, back: isBack, path: flowPath(place.pos.get(edge.from), place.pos.get(edge.to), isBack, place.h) };
    });
    return svgEl('svg', { width: place.w, height: place.h, 'aria-hidden': 'true' },
      svgEl('defs', {}, marker),
      drawn.map(function (item) {
        return svgEl('path', { d: item.path.d, class: 'pv-edge' + (item.back ? ' back' : ''), 'marker-end': 'url(#' + markerId + ')' });
      }),
      drawn.filter(function (item) { return item.edge.label; }).map(function (item) {
        return svgEl('text', { x: item.path.x, y: item.path.y, 'text-anchor': 'middle', class: 'pv-edge-label' }, cut(item.edge.label, 22));
      }));
  }

  function flowNode(node, at) {
    const label = node.label || node.id;
    const ev = node.evidence;
    const evLabel = ev && ev.file ? ev.file + (ev.line ? ':' + ev.line : '') : '';
    const props = {
      class: 'pv-node',
      style: 'left:' + at.x + 'px;top:' + at.y + 'px;width:' + NODE_SIZE.w + 'px;height:' + NODE_SIZE.h + 'px',
      title: evLabel ? label + ' (' + evLabel + ')' : label,
    };
    const text = el('span', { dir: 'auto' }, label);
    if (!node.screen) return el('div', props, text, ev ? evidenceLink(ev) : null);
    props.type = 'button';
    props.onclick = function () { openScreen(node.screen); };
    const spoken = { label: label, screen: niceName(node.screen), source: evLabel };
    props['aria-label'] = evLabel
      ? msg('{label}, show screen {screen}, {source}', spoken)
      : msg('{label}, show screen {screen}', spoken);
    return el('button', props, text, el('small', {}, evLabel ? msg('Screen · {source}', { source: baseName(ev.file) + (ev.line ? ':' + ev.line : '') }) : msg('Screen')));
  }

  /** The same graph as sentences, with the source of nodes that name one. */
  function flowText(nodes, edges) {
    const names = new Map(nodes.map(function (node) { return [node.id, node.label || node.id]; }));
    return el('details', { class: 'pv-flow-text' },
      el('summary', {}, msg('Links as text ({count})', { count: edges.length })),
      el('ul', { class: 'plain sm' },
        edges.map(function (e) {
          return el('li', { dir: 'auto' }, names.get(e.from) + ' → ' + names.get(e.to) + (e.label ? ': ' + e.label : ''));
        }),
        nodes.filter(function (node) { return node.evidence; }).map(function (node) {
          return el('li', {}, (node.label || node.id) + ' ', evidenceLink(node.evidence));
        })));
  }

  function flowGraphBlock(block, index) {
    const nodes = asArray(block.nodes);
    const edges = asArray(block.edges);
    if (!nodes.length) return el('div', { class: 'empty-state' }, msg('This graph has no nodes.'));
    const layers = layerFlow(nodes, edges);
    const place = placeFlow(nodes, edges, layers);
    const world = el('div', { class: 'pv-world', style: 'width:' + place.w + 'px;height:' + place.h + 'px' },
      flowSvg(edges, layers, place, 'pv-arrow-' + index),
      place.columns.map(function (items) {
        return items.map(function (node) { return flowNode(node, place.pos.get(node.id)); });
      }));
    return el('div', {},
      el('div', { class: 'pv-flow', tabindex: '0', role: 'group', 'aria-label': block.title || msg('Flow graph') }, world),
      flowText(nodes, edges));
  }

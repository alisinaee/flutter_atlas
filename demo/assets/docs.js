(() => {
  'use strict';

  const docs = Array.isArray(window.ATLAS_DOCS) ? window.ATLAS_DOCS : [];
  const els = {
    nav: document.getElementById('docs-nav'),
    article: document.getElementById('docs-article'),
    toc: document.getElementById('docs-toc-list'),
    pager: document.getElementById('docs-pager'),
    search: document.getElementById('docs-search'),
    results: document.getElementById('docs-search-results'),
    sidebar: document.getElementById('docs-sidebar'),
    menuBtn: document.getElementById('docs-menu-btn'),
  };

  let activeId = docs[0] ? docs[0].id : 'overview';

  function escHtml(str) {
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function slugify(text) {
    return String(text)
      .toLowerCase()
      .replace(/[`*_~]/g, '')
      .replace(/[^a-z0-9\s-]/g, '')
      .trim()
      .replace(/\s+/g, '-');
  }

  function resolveDocHref(rawHref) {
    const clean = rawHref.trim();
    const map = {
      'README.md': '#overview',
      '../README.md': '#overview',
      'doc/goals.md': '#goals',
      'goals.md': '#goals',
      'doc/architecture.md': '#architecture',
      'architecture.md': '#architecture',
      'doc/roadmap.md': '#roadmap',
      'roadmap.md': '#roadmap',
      'doc/rules.md': '#rules',
      'rules.md': '#rules',
      'doc/ai-setup.md': '#ai-setup',
      'ai-setup.md': '#ai-setup',
      'doc/schema.md': '#schema',
      'schema.md': '#schema',
      'doc/workspaces.md': '#workspaces',
      'workspaces.md': '#workspaces',
    };
    const ghPrefix = 'https://github.com/alisinaee/flutter_atlas/blob/main/';
    if (clean.startsWith(ghPrefix)) {
      const rel = clean.slice(ghPrefix.length).split('#')[0];
      if (map[rel]) return map[rel];
    }
    const [pathPart, hashPart] = clean.split('#');
    if (map[pathPart]) {
      return hashPart ? map[pathPart] : map[pathPart];
    }
    if (/^https?:\/\//i.test(clean) || clean.startsWith('#')) return clean;
    return `https://github.com/alisinaee/flutter_atlas/blob/main/${clean.replace(/^\.\//, '')}`;
  }

  function formatInline(raw) {
    const tokens = [];
    let text = escHtml(raw);

    // Protect inline code spans first
    text = text.replace(/`([^`]+)`/g, (_, code) => {
      const idx = tokens.length;
      tokens.push(`<code>${code}</code>`);
      return `\u0000CODE${idx}\u0000`;
    });

    // Links [label](href)
    text = text.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, label, href) => {
      const resolved = resolveDocHref(href);
      const ext = /^https?:\/\//i.test(resolved) ? ' target="_blank" rel="noopener"' : '';
      return `<a href="${escHtml(resolved)}"${ext}>${label}</a>`;
    });

    // Bold & italic
    text = text.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
    text = text.replace(/(^|[\s(])\*([^*\n]+)\*/g, '$1<em>$2</em>');

    // Restore code spans
    return text.replace(/\u0000CODE(\d+)\u0000/g, (_, i) => tokens[Number(i)]);
  }

  function renderMarkdown(md) {
    const lines = String(md || '').replace(/\r\n/g, '\n').split('\n');
    const html = [];
    const headings = [];
    let i = 0;

    const rawAssetPrefix = 'https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/';

    const rewriteAssetUrl = (url) => {
      const clean = String(url || '').trim();
      if (clean.startsWith(rawAssetPrefix)) {
        return '../assets/readme/' + clean.slice(rawAssetPrefix.length);
      }
      return clean;
    };

    const sanitizeRichHtml = (block) => {
      const tpl = document.createElement('template');
      tpl.innerHTML = block;
      const allowedTags = new Set(['P', 'A', 'IMG', 'B', 'STRONG', 'EM', 'BR', 'CODE', 'TABLE', 'THEAD', 'TBODY', 'TR', 'TH', 'TD']);
      const walk = (node) => {
        for (const child of Array.from(node.childNodes)) {
          if (child.nodeType === Node.COMMENT_NODE) {
            child.remove();
            continue;
          }
          if (child.nodeType !== Node.ELEMENT_NODE) continue;
          if (!allowedTags.has(child.tagName)) {
            child.replaceWith(document.createTextNode(child.textContent || ''));
            continue;
          }
          for (const attr of Array.from(child.attributes)) {
            const name = attr.name.toLowerCase();
            if (name === 'href') {
              const resolved = resolveDocHref(attr.value);
              child.setAttribute('href', resolved);
              if (/^https?:\/\//i.test(resolved)) {
                child.setAttribute('target', '_blank');
                child.setAttribute('rel', 'noopener');
              }
            } else if (name === 'src') {
              child.setAttribute('src', rewriteAssetUrl(attr.value));
            } else if (!['alt', 'width', 'height', 'align', 'valign'].includes(name)) {
              child.removeAttribute(attr.name);
            }
          }
          walk(child);
        }
      };
      walk(tpl.content);
      return tpl.innerHTML;
    };

    while (i < lines.length) {
      const line = lines[i];

      // Safe HTML blocks used in README.md (<p align="center">...</p> and <table>...</table>)
      if (/^<(p|table)\b/i.test(line.trim())) {
        const tag = line.trim().match(/^<(p|table)\b/i)[1].toLowerCase();
        const closeRe = new RegExp(`</${tag}>\\s*$`, 'i');
        const blockLines = [line];
        while (!closeRe.test(lines[i]) && i + 1 < lines.length) {
          i += 1;
          blockLines.push(lines[i]);
        }
        i += 1;
        html.push(sanitizeRichHtml(blockLines.join('\n')));
        continue;
      }

      // Fenced code blocks
      const fence = line.match(/^```(\w*)\s*$/);
      if (fence) {
        const lang = fence[1] || 'text';
        const codeLines = [];
        i += 1;
        while (i < lines.length && !/^```\s*$/.test(lines[i])) {
          codeLines.push(lines[i]);
          i += 1;
        }
        i += 1;
        const codeId = `cb-${html.length}`;
        html.push(
          `<div class="code-wrap"><div class="code-head"><span>${escHtml(lang)}</span>` +
          `<button type="button" class="copy-btn" data-copy-id="${codeId}">Copy</button></div>` +
          `<pre><code id="${codeId}">${escHtml(codeLines.join('\n'))}</code></pre></div>`
        );
        continue;
      }

      // Blank line
      if (!line.trim()) {
        i += 1;
        continue;
      }

      // Horizontal rule
      if (/^---+$/.test(line.trim())) {
        html.push('<hr />');
        i += 1;
        continue;
      }

      // Heading
      const heading = line.match(/^(#{1,4})\s+(.+)$/);
      if (heading) {
        const level = heading[1].length;
        const rawTitle = heading[2].trim();
        const id = slugify(rawTitle);
        if (level === 2 || level === 3) {
          headings.push({ level, text: rawTitle.replace(/`/g, ''), id });
        }
        html.push(`<h${level} id="${escHtml(id)}">${formatInline(rawTitle)}</h${level}>`);
        i += 1;
        continue;
      }

      // Blockquote
      if (/^>\s?/.test(line)) {
        const quoteLines = [];
        while (i < lines.length && /^>\s?/.test(lines[i])) {
          quoteLines.push(lines[i].replace(/^>\s?/, ''));
          i += 1;
        }
        html.push(`<blockquote>${formatInline(quoteLines.join(' '))}</blockquote>`);
        continue;
      }

      // Table
      if (line.includes('|') && i + 1 < lines.length && /^\s*\|?[\s:|-]+\|[\s:|-]*$/.test(lines[i + 1])) {
        const splitRow = (row) => {
          const trimmed = row.trim().replace(/^\|/, '').replace(/(?<!\\)\|$/, '');
          const cells = [];
          let buf = '';
          for (let k = 0; k < trimmed.length; k += 1) {
            if (trimmed[k] === '\\' && trimmed[k + 1] === '|') {
              buf += '|';
              k += 1;
            } else if (trimmed[k] === '|') {
              cells.push(buf.trim());
              buf = '';
            } else {
              buf += trimmed[k];
            }
          }
          cells.push(buf.trim());
          return cells;
        };
        const head = splitRow(line);
        i += 2;
        const rows = [];
        while (i < lines.length && lines[i].includes('|') && lines[i].trim()) {
          rows.push(splitRow(lines[i]));
          i += 1;
        }
        html.push(
          '<div class="docs-table-wrap"><table><thead><tr>' +
          head.map((c) => `<th>${formatInline(c)}</th>`).join('') +
          '</tr></thead><tbody>' +
          rows.map((r) => '<tr>' + head.map((_, idx) => `<td>${formatInline(r[idx] || '')}</td>`).join('') + '</tr>').join('') +
          '</tbody></table></div>'
        );
        continue;
      }

      // Unordered list
      if (/^\s*[-*]\s+/.test(line)) {
        const items = [];
        while (i < lines.length && /^\s*[-*]\s+/.test(lines[i])) {
          items.push(lines[i].replace(/^\s*[-*]\s+/, ''));
          i += 1;
        }
        html.push('<ul>' + items.map((it) => `<li>${formatInline(it)}</li>`).join('') + '</ul>');
        continue;
      }

      // Ordered list
      if (/^\s*\d+\.\s+/.test(line)) {
        const items = [];
        while (i < lines.length && /^\s*\d+\.\s+/.test(lines[i])) {
          items.push(lines[i].replace(/^\s*\d+\.\s+/, ''));
          i += 1;
        }
        html.push('<ol>' + items.map((it) => `<li>${formatInline(it)}</li>`).join('') + '</ol>');
        continue;
      }

      // Paragraph
      const para = [];
      while (
        i < lines.length &&
        lines[i].trim() &&
        !/^(#{1,4}\s|```|>\s?|[-*]\s+|\d+\.\s+|---+$)/.test(lines[i]) &&
        !(lines[i].includes('|') && i + 1 < lines.length && /^\s*\|?[\s:|-]+\|/.test(lines[i + 1]))
      ) {
        para.push(lines[i].trim());
        i += 1;
      }
      html.push(`<p>${formatInline(para.join(' '))}</p>`);
    }

    return { html: html.join('\n'), headings };
  }

  function renderNav() {
    const groups = new Map();
    docs.forEach((doc) => {
      if (!groups.has(doc.group)) groups.set(doc.group, []);
      groups.get(doc.group).push(doc);
    });

    const parts = [];
    for (const [group, items] of groups.entries()) {
      const links = items.map((d) =>
        `<a class="docs-nav-link${d.id === activeId ? ' is-active' : ''}" href="#${escHtml(d.id)}" data-doc-id="${escHtml(d.id)}">${escHtml(d.title)}</a>`
      ).join('');
      parts.push(`<div class="docs-nav-group"><p class="docs-nav-group-title">${escHtml(group)}</p>${links}</div>`);
    }
    els.nav.innerHTML = parts.join('');
    els.nav.querySelectorAll('a').forEach((a) => {
      a.addEventListener('click', () => {
        els.sidebar.classList.remove('is-open');
        els.menuBtn.setAttribute('aria-expanded', 'false');
      });
    });
  }

  function renderDoc(id) {
    const idx = docs.findIndex((d) => d.id === id);
    const doc = idx >= 0 ? docs[idx] : docs[0];
    if (!doc) {
      els.article.innerHTML = '<p>No docs found. Run <code>dart run tool/build_demo.dart</code>.</p>';
      return;
    }

    activeId = doc.id;
    document.title = `${doc.title} — flutter_atlas Docs`;
    renderNav();

    const { html, headings } = renderMarkdown(doc.markdown);
    els.article.innerHTML =
      `<span class="doc-source-badge">${escHtml(doc.sourcePath)}</span>\n${html}`;

    // Wire copy buttons inside code blocks
    els.article.querySelectorAll('.copy-btn[data-copy-id]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const target = document.getElementById(btn.getAttribute('data-copy-id'));
        if (!target) return;
        const orig = btn.textContent;
        try {
          await navigator.clipboard.writeText(target.textContent || '');
          btn.textContent = 'Copied!';
          btn.classList.add('is-copied');
        } catch (_) {
          btn.textContent = 'Select & copy';
        }
        setTimeout(() => {
          btn.textContent = orig;
          btn.classList.remove('is-copied');
        }, 1500);
      });
    });

    // Right TOC
    if (headings.length) {
      els.toc.innerHTML = headings
        .map((h) => `<li class="toc-h${h.level}"><a href="#${escHtml(h.id)}" data-toc-id="${escHtml(h.id)}">${escHtml(h.text)}</a></li>`)
        .join('');
      els.toc.querySelectorAll('a[data-toc-id]').forEach((link) => {
        link.addEventListener('click', (e) => {
          e.preventDefault();
          const target = document.getElementById(link.getAttribute('data-toc-id'));
          if (target) target.scrollIntoView({ behavior: 'smooth', block: 'start' });
        });
      });
    } else {
      els.toc.innerHTML = '<li style="padding-left:0.85rem;font-size:0.76rem;color:var(--muted-dim);">No subheadings</li>';
    }

    // Pager
    const prev = idx > 0 ? docs[idx - 1] : null;
    const next = idx >= 0 && idx < docs.length - 1 ? docs[idx + 1] : null;
    els.pager.innerHTML = [
      prev
        ? `<a class="pager-link prev" href="#${escHtml(prev.id)}"><span class="pager-dir">&larr; Previous</span><span class="pager-title">${escHtml(prev.title)}</span></a>`
        : '<div></div>',
      next
        ? `<a class="pager-link next" href="#${escHtml(next.id)}"><span class="pager-dir">Next &rarr;</span><span class="pager-title">${escHtml(next.title)}</span></a>`
        : '<div></div>',
    ].join('');

    window.scrollTo({ top: 0, behavior: 'instant' });
  }

  function runSearch(query) {
    const q = query.trim().toLowerCase();
    if (!q) {
      els.results.hidden = true;
      els.results.innerHTML = '';
      return;
    }

    const hits = [];
    docs.forEach((doc) => {
      const idx = doc.markdown.toLowerCase().indexOf(q);
      if (idx >= 0 || doc.title.toLowerCase().includes(q)) {
        const start = Math.max(0, idx - 50);
        const end = Math.min(doc.markdown.length, Math.max(idx, 0) + 120);
        const snippet = doc.markdown.slice(start, end).replace(/\s+/g, ' ').trim();
        hits.push({ doc, snippet });
      }
    });

    els.results.hidden = false;
    if (!hits.length) {
      els.results.innerHTML = `<p style="margin:0;color:var(--muted);font-size:0.88rem;">No docs matched <strong>${escHtml(query)}</strong>.</p>`;
      return;
    }

    els.results.innerHTML =
      `<p class="eyebrow" style="margin-bottom:0.5rem;">${hits.length} matching page${hits.length === 1 ? '' : 's'}</p>` +
      hits
        .map(({ doc, snippet }) =>
          `<a class="search-hit" href="#${escHtml(doc.id)}" data-hit-id="${escHtml(doc.id)}">` +
          `<div class="search-hit-title">${escHtml(doc.title)} <span style="font-weight:400;color:var(--muted);font-size:0.75rem;">(${escHtml(doc.sourcePath)})</span></div>` +
          `<div class="search-hit-snippet">${escHtml(snippet)}…</div></a>`
        )
        .join('');

    els.results.querySelectorAll('a[data-hit-id]').forEach((a) => {
      a.addEventListener('click', () => {
        els.search.value = '';
        els.results.hidden = true;
      });
    });
  }

  function applyHash() {
    const raw = window.location.hash.replace(/^#/, '');
    if (docs.some((d) => d.id === raw)) {
      renderDoc(raw);
    } else if (!raw) {
      renderDoc(docs[0] ? docs[0].id : 'overview');
    } else {
      const target = document.getElementById(raw);
      if (target) target.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }

  els.search.addEventListener('input', (e) => runSearch(e.target.value));
  document.addEventListener('keydown', (e) => {
    if (e.key === '/' && document.activeElement !== els.search) {
      e.preventDefault();
      els.search.focus();
    } else if (e.key === 'Escape' && document.activeElement === els.search) {
      els.search.value = '';
      runSearch('');
      els.search.blur();
    }
  });

  els.menuBtn.addEventListener('click', () => {
    const open = els.sidebar.classList.toggle('is-open');
    els.menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  });

  window.addEventListener('hashchange', applyHash);
  applyHash();
})();

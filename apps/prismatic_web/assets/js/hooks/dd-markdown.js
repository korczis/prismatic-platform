/**
 * DD Markdown Content Hook
 *
 * Enhances rendered markdown with:
 * - Mermaid diagram rendering (```mermaid code blocks)
 * - Syntax highlighting via highlight.js (loaded from CDN)
 * - Copy-to-clipboard for code blocks
 * - Collapsible sections
 */

// Dynamic import of Mermaid (lazy loaded on first use)
let mermaidLoaded = false;
let mermaidReady = false;

async function ensureMermaid() {
  if (mermaidReady) return window.mermaid;
  if (mermaidLoaded) {
    // Wait for it to load
    return new Promise((resolve) => {
      const check = setInterval(() => {
        if (mermaidReady) {
          clearInterval(check);
          resolve(window.mermaid);
        }
      }, 50);
    });
  }

  mermaidLoaded = true;

  // Load mermaid from CDN
  const script = document.createElement('script');
  script.src = 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.min.js';
  script.async = true;

  return new Promise((resolve, reject) => {
    script.onload = () => {
      window.mermaid.initialize({
        startOnLoad: false,
        theme: 'dark',
        themeVariables: {
          darkMode: true,
          background: '#030712',
          primaryColor: '#3b82f6',
          primaryTextColor: '#e5e7eb',
          primaryBorderColor: '#374151',
          lineColor: '#6b7280',
          secondaryColor: '#1e3a5f',
          tertiaryColor: '#1e1e2e',
          noteBkgColor: '#1e293b',
          noteTextColor: '#e5e7eb',
          actorBkg: '#1e3a5f',
          actorTextColor: '#e5e7eb',
          actorLineColor: '#6b7280',
        },
        fontFamily: 'ui-monospace, SFMono-Regular, "SF Mono", Menlo, monospace',
        fontSize: 13,
        flowchart: { htmlLabels: true, curve: 'basis' },
        sequence: { useMaxWidth: true },
        gantt: { useMaxWidth: true },
      });
      mermaidReady = true;
      resolve(window.mermaid);
    };
    script.onerror = reject;
    document.head.appendChild(script);
  });
}

// Dynamic import of highlight.js (lazy loaded)
let hlReady = false;
let hlLoaded = false;

async function ensureHighlightJs() {
  if (hlReady) return window.hljs;
  if (hlLoaded) {
    return new Promise((resolve) => {
      const check = setInterval(() => {
        if (hlReady) {
          clearInterval(check);
          resolve(window.hljs);
        }
      }, 50);
    });
  }

  hlLoaded = true;

  // Load highlight.js CSS (GitHub Dark theme)
  const link = document.createElement('link');
  link.rel = 'stylesheet';
  link.href = 'https://cdn.jsdelivr.net/npm/highlight.js@11/styles/github-dark.min.css';
  document.head.appendChild(link);

  // Load highlight.js script
  const script = document.createElement('script');
  script.src = 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/core.min.js';
  script.async = true;

  return new Promise((resolve, reject) => {
    script.onload = async () => {
      // Load common languages
      const langs = [
        ['elixir', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/elixir.min.js'],
        ['javascript', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/javascript.min.js'],
        ['bash', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/bash.min.js'],
        ['json', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/json.min.js'],
        ['yaml', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/yaml.min.js'],
        ['sql', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/sql.min.js'],
        ['markdown', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/markdown.min.js'],
        ['python', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/python.min.js'],
        ['xml', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/xml.min.js'],
        ['css', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/css.min.js'],
        ['dockerfile', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/dockerfile.min.js'],
        ['rust', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/rust.min.js'],
      ];

      await Promise.allSettled(langs.map(([name, url]) => {
        return new Promise((res) => {
          const s = document.createElement('script');
          s.src = url;
          s.async = true;
          s.onload = () => {
            try {
              const mod = window.hljsDefineLang || s._module;
              // highlight.js auto-registers when loaded as script tags
            } catch(e) {}
            res();
          };
          s.onerror = res;
          document.head.appendChild(s);
        });
      }));

      // Give languages time to register
      setTimeout(() => {
        hlReady = true;
        resolve(window.hljs);
      }, 100);
    };
    script.onerror = reject;
    document.head.appendChild(script);
  });
}

async function processMarkdownContent(el) {
  // 1. Find mermaid code blocks and render them
  const codeBlocks = el.querySelectorAll('pre code');
  const mermaidBlocks = [];
  const codeHighlightBlocks = [];

  codeBlocks.forEach((block) => {
    const classNames = block.className || '';
    const isMermaid = classNames.includes('language-mermaid') ||
                      classNames.includes('mermaid') ||
                      block.textContent.trim().startsWith('graph ') ||
                      block.textContent.trim().startsWith('sequenceDiagram') ||
                      block.textContent.trim().startsWith('classDiagram') ||
                      block.textContent.trim().startsWith('stateDiagram') ||
                      block.textContent.trim().startsWith('erDiagram') ||
                      block.textContent.trim().startsWith('flowchart') ||
                      block.textContent.trim().startsWith('gantt') ||
                      block.textContent.trim().startsWith('pie') ||
                      block.textContent.trim().startsWith('journey');

    if (isMermaid) {
      mermaidBlocks.push(block);
    } else {
      codeHighlightBlocks.push(block);
    }
  });

  // Process mermaid diagrams
  if (mermaidBlocks.length > 0) {
    try {
      const mermaid = await ensureMermaid();
      for (let i = 0; i < mermaidBlocks.length; i++) {
        const block = mermaidBlocks[i];
        const pre = block.parentElement;
        const code = block.textContent;
        const id = `mermaid-${Date.now()}-${i}`;

        // Create container
        const container = document.createElement('div');
        container.className = 'mermaid-diagram my-4 p-4 bg-gray-950 rounded-lg border border-white/10 overflow-x-auto';
        container.id = id;

        try {
          const { svg } = await mermaid.render(id + '-svg', code);
          container.innerHTML = svg;

          // Style the SVG
          const svgEl = container.querySelector('svg');
          if (svgEl) {
            svgEl.style.maxWidth = '100%';
            svgEl.style.height = 'auto';
          }
        } catch (e) {
          container.innerHTML = `<div class="text-red-400 text-sm p-3"><pre class="text-xs opacity-70">${code}</pre><p class="mt-2 text-red-300">Mermaid rendering error: ${e.message}</p></div>`;
        }

        pre.replaceWith(container);
      }
    } catch (e) {
      console.warn('Mermaid loading failed:', e);
    }
  }

  // Process syntax highlighting
  if (codeHighlightBlocks.length > 0) {
    try {
      const hljs = await ensureHighlightJs();
      if (hljs) {
        codeHighlightBlocks.forEach((block) => {
          if (!block.dataset.highlighted) {
            try {
              hljs.highlightElement(block);
              block.dataset.highlighted = 'true';
            } catch (e) {
              // Silently fail for unsupported languages
            }
          }
        });
      }
    } catch (e) {
      console.warn('Highlight.js loading failed:', e);
    }
  }

  // 3. Add copy buttons to all code blocks
  el.querySelectorAll('pre').forEach((pre) => {
    if (pre.querySelector('.copy-btn')) return; // Already has button

    const btn = document.createElement('button');
    btn.className = 'copy-btn absolute top-2 right-2 px-2 py-1 text-[10px] font-medium text-gray-400 bg-gray-800 border border-white/10 rounded hover:bg-gray-700 hover:text-white transition-colors opacity-0 group-hover:opacity-100';
    btn.textContent = 'Copy';
    btn.onclick = async () => {
      const code = pre.querySelector('code');
      if (code) {
        await navigator.clipboard.writeText(code.textContent);
        btn.textContent = 'Copied!';
        btn.classList.add('text-emerald-400');
        setTimeout(() => {
          btn.textContent = 'Copy';
          btn.classList.remove('text-emerald-400');
        }, 2000);
      }
    };

    pre.style.position = 'relative';
    pre.classList.add('group');
    pre.appendChild(btn);
  });
}

export const DDMarkdownContent = {
  mounted() {
    processMarkdownContent(this.el);
  },
  updated() {
    processMarkdownContent(this.el);
  }
};

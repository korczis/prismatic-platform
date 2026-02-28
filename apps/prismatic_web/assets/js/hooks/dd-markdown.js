/**
 * DD Markdown Content Hook
 *
 * Enhances rendered markdown with:
 * - Mermaid diagram rendering (```mermaid code blocks)
 * - Syntax highlighting via highlight.js (loaded from CDN)
 * - Copy-to-clipboard for code blocks with language labels
 * - Collapsible sections
 * - Mobile-optimized code block rendering
 * - Progressive loading indicators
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

  // Load highlight.js CSS (GitHub Dark Dimmed theme - better for dark backgrounds)
  const link = document.createElement('link');
  link.rel = 'stylesheet';
  link.href = 'https://cdn.jsdelivr.net/npm/highlight.js@11/styles/github-dark-dimmed.min.css';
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
        ['typescript', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/typescript.min.js'],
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
        ['go', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/go.min.js'],
        ['ruby', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/ruby.min.js'],
        ['shell', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/shell.min.js'],
        ['diff', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/diff.min.js'],
        ['plaintext', 'https://cdn.jsdelivr.net/npm/highlight.js@11/lib/languages/plaintext.min.js'],
      ];

      await Promise.allSettled(langs.map(([name, url]) => {
        return new Promise((res) => {
          const s = document.createElement('script');
          s.src = url;
          s.async = true;
          s.onload = () => {
            try {
              // highlight.js auto-registers when loaded as script tags
            } catch (e) { }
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

// Language display name mapping
const LANG_DISPLAY = {
  'language-elixir': 'Elixir',
  'language-javascript': 'JavaScript',
  'language-js': 'JavaScript',
  'language-typescript': 'TypeScript',
  'language-ts': 'TypeScript',
  'language-bash': 'Bash',
  'language-shell': 'Shell',
  'language-sh': 'Shell',
  'language-json': 'JSON',
  'language-yaml': 'YAML',
  'language-yml': 'YAML',
  'language-sql': 'SQL',
  'language-python': 'Python',
  'language-py': 'Python',
  'language-xml': 'XML',
  'language-html': 'HTML',
  'language-css': 'CSS',
  'language-dockerfile': 'Dockerfile',
  'language-docker': 'Dockerfile',
  'language-rust': 'Rust',
  'language-go': 'Go',
  'language-ruby': 'Ruby',
  'language-rb': 'Ruby',
  'language-diff': 'Diff',
  'language-markdown': 'Markdown',
  'language-md': 'Markdown',
  'language-toml': 'TOML',
  'language-plaintext': 'Text',
  'language-text': 'Text',
};

function detectLanguage(block) {
  const classNames = block.className || '';
  for (const [cls, name] of Object.entries(LANG_DISPLAY)) {
    if (classNames.includes(cls)) return name;
  }
  return null;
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

  // 3. Add enhanced code block chrome (language label + copy button)
  el.querySelectorAll('pre').forEach((pre) => {
    if (pre.querySelector('.dd-code-chrome')) return; // Already enhanced
    if (pre.closest('.mermaid-diagram')) return; // Skip mermaid containers

    // Make pre relative for absolute positioning of chrome
    pre.style.position = 'relative';
    pre.classList.add('group');

    const codeEl = pre.querySelector('code');
    const langName = codeEl ? detectLanguage(codeEl) : null;

    // Create chrome bar
    const chrome = document.createElement('div');
    chrome.className = 'dd-code-chrome absolute top-0 left-0 right-0 flex items-center justify-between px-3 py-1.5 bg-white/[0.03] border-b border-white/5 rounded-t-lg z-10';

    // Language label
    const langLabel = document.createElement('span');
    langLabel.className = 'text-[10px] font-medium uppercase tracking-wider text-gray-500';
    langLabel.textContent = langName || 'code';
    chrome.appendChild(langLabel);

    // Copy button
    const btn = document.createElement('button');
    btn.className = 'dd-copy-btn inline-flex items-center gap-1 px-2 py-0.5 text-[10px] font-medium text-gray-400 bg-white/5 border border-white/10 rounded hover:bg-white/10 hover:text-white transition-all opacity-0 group-hover:opacity-100 focus:opacity-100';
    btn.setAttribute('aria-label', 'Copy code to clipboard');
    btn.innerHTML = '<svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 5H6a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2v-1M8 5a2 2 0 002 2h2a2 2 0 002-2M8 5a2 2 0 012-2h2a2 2 0 012 2m0 0h2a2 2 0 012 2v3m2 4H10m0 0l3-3m-3 3l3 3"/></svg> Copy';

    btn.onclick = async (e) => {
      e.preventDefault();
      e.stopPropagation();
      const code = pre.querySelector('code');
      if (code) {
        try {
          await navigator.clipboard.writeText(code.textContent);
          btn.innerHTML = '<svg class="w-3 h-3 text-emerald-400" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"/></svg> <span class="text-emerald-400">Copied!</span>';
          setTimeout(() => {
            btn.innerHTML = '<svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 5H6a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2v-1M8 5a2 2 0 002 2h2a2 2 0 002-2M8 5a2 2 0 012-2h2a2 2 0 012 2m0 0h2a2 2 0 012 2v3m2 4H10m0 0l3-3m-3 3l3 3"/></svg> Copy';
          }, 2000);
        } catch (err) {
          // Fallback for older browsers
          const textArea = document.createElement('textarea');
          textArea.value = code.textContent;
          textArea.style.position = 'fixed';
          textArea.style.left = '-9999px';
          document.body.appendChild(textArea);
          textArea.select();
          document.execCommand('copy');
          document.body.removeChild(textArea);
          btn.innerHTML = '<svg class="w-3 h-3 text-emerald-400" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"/></svg> <span class="text-emerald-400">Copied!</span>';
          setTimeout(() => {
            btn.innerHTML = '<svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 5H6a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2v-1M8 5a2 2 0 002 2h2a2 2 0 002-2M8 5a2 2 0 012-2h2a2 2 0 012 2m0 0h2a2 2 0 012 2v3m2 4H10m0 0l3-3m-3 3l3 3"/></svg> Copy';
          }, 2000);
        }
      }
    };

    // On mobile, always show the copy button
    if (window.matchMedia('(max-width: 640px)').matches) {
      btn.classList.remove('opacity-0', 'group-hover:opacity-100');
    }

    chrome.appendChild(btn);
    pre.insertBefore(chrome, pre.firstChild);

    // Add top padding to code to account for chrome bar
    if (codeEl) {
      codeEl.style.paddingTop = '2rem';
    }
  });

  // 4. Auto-embed video links (YouTube, Loom)
  // Look for paragraphs that contain *only* a link
  el.querySelectorAll('p').forEach((p) => {
    if (p.textContent.trim().match(/^https?:\/\//)) {
      const link = p.querySelector('a');
      if (link && link.href === p.textContent.trim()) {
        const url = link.href;

        // YouTube
        const ytMatch = url.match(/(?:https?:\/\/)?(?:www\.)?(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})/);
        if (ytMatch) {
          const videoId = ytMatch[1];
          const wrapper = document.createElement('div');
          wrapper.className = 'relative w-full my-4 rounded-lg overflow-hidden shadow-lg';
          wrapper.style.paddingBottom = '56.25%'; // 16:9 aspect ratio
          const iframe = document.createElement('iframe');
          iframe.className = 'absolute inset-0 w-full h-full';
          iframe.src = `https://www.youtube.com/embed/${videoId}`;
          iframe.frameBorder = '0';
          iframe.allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture';
          iframe.allowFullscreen = true;
          wrapper.appendChild(iframe);
          p.replaceWith(wrapper);
          return;
        }

        // Loom
        const loomMatch = url.match(/(?:https?:\/\/)?(?:www\.)?loom\.com\/share\/([a-z0-9]+)/);
        if (loomMatch) {
          const videoId = loomMatch[1];
          const wrapper = document.createElement('div');
          wrapper.className = 'relative w-full my-4 rounded-lg overflow-hidden shadow-lg';
          wrapper.style.paddingBottom = '56.25%';
          const iframe = document.createElement('iframe');
          iframe.className = 'absolute inset-0 w-full h-full';
          iframe.src = `https://www.loom.com/embed/${videoId}`;
          iframe.frameBorder = '0';
          iframe.allowFullScreen = true;
          wrapper.appendChild(iframe);
          p.replaceWith(wrapper);
          return;
        }
      }
    }
  });

  // 5. Smart Tables - Wrap tables in responsive container
  el.querySelectorAll('table').forEach((table) => {
    if (table.parentElement.classList.contains('dd-table-wrapper')) return;

    const wrapper = document.createElement('div');
    wrapper.className = 'dd-table-wrapper overflow-x-auto my-6 rounded-lg border border-white/10 bg-white/[0.02] -mx-3 sm:mx-0';
    table.parentNode.insertBefore(wrapper, table);
    wrapper.appendChild(table);

    table.classList.add('w-full', 'text-sm', 'text-left', 'text-gray-300');
    table.querySelectorAll('th').forEach(th => th.classList.add('px-3', 'sm:px-4', 'py-2', 'sm:py-3', 'bg-white/5', 'font-semibold', 'text-white', 'whitespace-nowrap'));
    table.querySelectorAll('td').forEach(td => td.classList.add('px-3', 'sm:px-4', 'py-2', 'sm:py-3', 'border-t', 'border-white/5'));
  });

  // 6. Add line numbers to long code blocks (desktop only)
  if (!window.matchMedia('(max-width: 640px)').matches) {
    el.querySelectorAll('pre code').forEach((code) => {
      if (code.dataset.lineNumbers) return;
      const lines = code.textContent.split('\n');
      if (lines.length >= 5) {
        code.dataset.lineNumbers = 'true';
        code.classList.add('dd-line-numbers');
      }
    });
  }
}

export const DDMarkdownContent = {
  mounted() {
    processMarkdownContent(this.el);
  },
  updated() {
    processMarkdownContent(this.el);
  }
};

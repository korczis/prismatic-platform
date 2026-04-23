// Blog-specific LiveView hooks: ReadingProgress, ScrollSpy, CopyCode.
//
// ReadingProgress — listens to window scroll, computes what fraction of the
// target element has passed the top of the viewport, writes the ratio as a
// CSS width on the inner bar. Tiny DOM touch, no React-style diffs.
//
// ScrollSpy — observes h2/h3 inside the target, highlights the corresponding
// TOC anchor whose href matches the current "most visible" heading.
//
// CopyCode — injects a "Copy" button into every <pre><code> block inside the
// article body on mount, so users can grab code snippets cleanly. Button label
// animates to "Copied!" for ~1.5s after success.

const ReadingProgress = {
  mounted() {
    this._bar = this.el.querySelector('#reading-progress-bar');
    this._targetSel = this.el.dataset.target || 'body';
    this._onScroll = () => this._update();
    window.addEventListener('scroll', this._onScroll, { passive: true });
    window.addEventListener('resize', this._onScroll);
    this._update();
  },

  destroyed() {
    window.removeEventListener('scroll', this._onScroll);
    window.removeEventListener('resize', this._onScroll);
  },

  _update() {
    const target = document.querySelector(this._targetSel);
    if (!target || !this._bar) return;

    const rect = target.getBoundingClientRect();
    const viewportH = window.innerHeight;
    // How far we've scrolled past the top of the article, clamped to the
    // article's own height. When the top of the article sits at the top of
    // the viewport, progress is 0%. When the bottom passes the top, it's 100%.
    const scrolled = Math.max(0, -rect.top);
    const total = Math.max(1, target.offsetHeight - viewportH);
    const ratio = Math.min(1, scrolled / total);
    this._bar.style.width = `${(ratio * 100).toFixed(2)}%`;
  },
};

const ScrollSpy = {
  mounted() {
    this._selector = this.el.dataset.selector || 'h2, h3';
    this._links = Array.from(this.el.querySelectorAll('a[data-toc-target]'));
    if (this._links.length === 0) return;

    this._observer = new IntersectionObserver(
      (entries) => this._onIntersect(entries),
      {
        rootMargin: '-20% 0px -70% 0px',
        threshold: 0,
      },
    );

    document.querySelectorAll(this._selector).forEach((h) => {
      this._observer.observe(h);
    });
  },

  destroyed() {
    if (this._observer) this._observer.disconnect();
  },

  _onIntersect(entries) {
    const visible = entries.filter((e) => e.isIntersecting);
    if (visible.length === 0) return;

    const id = visible[0].target.id;
    if (!id) return;

    this._links.forEach((link) => {
      const active = link.dataset.tocTarget === id;
      link.classList.toggle('border-indigo-500', active);
      link.classList.toggle('border-transparent', !active);
      link.classList.toggle('text-white', active);
    });
  },
};

const CopyCode = {
  mounted() {
    this._inject();
  },

  updated() {
    this._inject();
  },

  _inject() {
    const blocks = this.el.querySelectorAll('pre > code');
    blocks.forEach((code) => {
      const pre = code.parentElement;
      if (pre.dataset.copyButton === 'true') return;
      pre.dataset.copyButton = 'true';
      pre.classList.add('relative', 'group');

      const btn = document.createElement('button');
      btn.type = 'button';
      btn.textContent = 'Copy';
      btn.className =
        'absolute top-2 right-2 px-2 py-1 text-xs bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded opacity-0 group-hover:opacity-100 transition-opacity';
      btn.addEventListener('click', async () => {
        try {
          await navigator.clipboard.writeText(code.textContent || '');
          const prev = btn.textContent;
          btn.textContent = 'Copied!';
          setTimeout(() => {
            btn.textContent = prev;
          }, 1500);
        } catch (_err) {
          btn.textContent = 'Copy failed';
        }
      });

      pre.appendChild(btn);
    });
  },
};

export { ReadingProgress, ScrollSpy, CopyCode };

/**
 * VisualizationP5 — Generic p5.js LiveView hook (Dashboard Phase 2).
 *
 * Scales the ChartVisualizer lifecycle pattern to p5.js instance-mode sketches.
 * Lazy-loads p5 from CDN if needed, dispatches sketch creation via SKETCH_REGISTRY,
 * and tears down via p5Instance.remove() (NOT .destroy(), which doesn't exist).
 *
 * HEEx server contract:
 *   <div id="my-canvas"
 *        phx-hook="VisualizationP5"
 *        phx-update="ignore"
 *        data-config={Jason.encode!(%{
 *          sketch_type: "particles",
 *          sketch_config: %{particle_count: 100},
 *          frame_rate: 60,
 *          theme: %{bg:, palette:, ...}
 *        })}
 *   />
 */

// Lazy singleton p5 loader
let p5Promise = null;
function ensureP5() {
  if (p5Promise) return p5Promise;
  if (window.p5) {
    p5Promise = Promise.resolve();
    return p5Promise;
  }
  p5Promise = new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = 'https://cdn.jsdelivr.net/npm/p5@1.9.4/lib/p5.min.js';
    s.onload = resolve;
    s.onerror = () => reject(new Error('p5.js CDN load failed'));
    document.head.appendChild(s);
  });
  return p5Promise;
}

// --- SKETCH_REGISTRY (stubs for Phase 2; implementations in separate files) ---
// Each factory: (p5, config, theme) => sketchFn where sketchFn(p) is the p5 setup/draw
const SKETCH_REGISTRY = {
  particles: (config, theme) => {
    return (p) => {
      p.setup = () => {
        const w = p.windowWidth;
        const h = p.windowHeight;
        p.createCanvas(w, h);
        p.background(theme.bg);
      };
      p.draw = () => {
        // Stub: particle animation goes here
      };
    };
  },
  gas_flow: (config, theme) => {
    return (p) => {
      p.setup = () => {
        p.createCanvas(p.windowWidth, p.windowHeight);
        p.background(theme.bg);
      };
      p.draw = () => {
        // Stub: gas flow visualization goes here
      };
    };
  },
  topology: (config, theme) => {
    return (p) => {
      p.setup = () => {
        p.createCanvas(p.windowWidth, p.windowHeight);
        p.background(theme.bg);
      };
      p.draw = () => {
        // Stub: network topology goes here
      };
    };
  },
};

const VisualizationP5 = {
  async mounted() {
    await ensureP5();
    this._launch();
  },

  updated() {
    // Config changed: snapshot instance reference before teardown so a
    // relaunch failure can be reported without leaving the element permanently
    // blank. Teardown is unconditional; a failed relaunch pushes a server event.
    const hadInstance = !!this._p5;
    this._teardown();
    try {
      this._launch();
    } catch (_relaunchError) {
      // _launch itself is async via ensureP5 but the sync-dispatch path
      // (registry miss, bad config) can throw synchronously. Catch and report.
      if (hadInstance) {
        this.pushEvent('p5_visualizer:error', {
          id: this.el.id,
          phase: 'update',
          reason: 'relaunch_failed',
        });
      }
    }
  },

  destroyed() {
    this._teardown();
  },

  _launch() {
    const config = this._readConfig();
    if (!config) return;

    const factory = SKETCH_REGISTRY[config.sketch_type];
    if (!factory) {
      this._showError(`Unknown sketch_type: ${config.sketch_type}`);
      this.pushEvent('p5_visualizer:error', {
        id: this.el.id,
        phase: 'dispatch',
        reason: 'unknown_sketch_type',
      });
      return;
    }

    try {
      const sketchFn = factory(config.sketch_config, config.theme);
      // p5 instance mode: new p5(sketchFn, parentElement)
      this._p5 = new window.p5(sketchFn, this.el);
      if (config.frame_rate) this._p5.frameRate(config.frame_rate);
    } catch (e) {
      const reason = e instanceof Error ? e.message : String(e);
      this._showError(`Sketch initialization failed: ${reason}`);
      this.pushEvent('p5_visualizer:error', {
        id: this.el.id,
        phase: 'setup',
        reason: reason,
      });
      return;
    }

    this.pushEvent('p5_visualizer:mounted', { id: this.el.id });
  },

  _teardown() {
    if (this._p5) {
      // p5 instance-mode cleanup: .remove() tears down rAF loop, removes canvas, clears listeners
      // (NOT .destroy() which doesn't exist in p5)
      this._p5.remove();
      this._p5 = null;
    }
  },

  _readConfig() {
    const raw = this.el.dataset.config;
    if (!raw) return null;
    try {
      return JSON.parse(raw);
    } catch (_parseError) {
      // Surface serialization bug to server instead of failing silently.
      this.pushEvent('p5_visualizer:error', {
        id: this.el.id,
        phase: 'read',
        reason: 'config_parse_failed',
      });
      return null;
    }
  },

  _showError(msg) {
    const div = document.createElement('div');
    div.role = 'alert';
    div.className =
      'w-full h-full flex items-center justify-center rounded-lg bg-red-950/20 border border-red-900/30 p-2';
    const p = document.createElement('p');
    p.className = 'text-sm text-red-400';
    p.textContent = msg;
    div.appendChild(p);
    this.el.appendChild(div);
  },
};

export default VisualizationP5;

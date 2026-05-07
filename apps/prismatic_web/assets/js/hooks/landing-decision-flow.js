// Landing decision pipeline — P5.js animated signal flow.
// Illustrates the 4-stage pipeline: Evidence → Hypothesis → Scoring → Decision.
// Pulses travel left-to-right across the canvas; color-coded by signal type.
// Uses lazy CDN loading (mirrors academy_p5_hooks.js pattern) so bundle stays thin.
const P5_CDN = 'https://cdn.jsdelivr.net/npm/p5@1.9.0/lib/p5.min.js';

function loadP5() {
  if (window.p5) return Promise.resolve(window.p5);
  return new Promise((resolve, reject) => {
    const existing = document.querySelector(`script[src="${P5_CDN}"]`);
    if (existing) {
      existing.addEventListener('load', () => resolve(window.p5));
      existing.addEventListener('error', reject);
      return;
    }
    const s = document.createElement('script');
    s.src = P5_CDN;
    s.async = true;
    s.onload = () => resolve(window.p5);
    s.onerror = reject;
    document.head.appendChild(s);
  });
}

export const LandingDecisionFlow = {
  mounted() {
    this.destroyed_ = false;
    this.reduceMotion =
      window.matchMedia &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    loadP5()
      .then((p5) => {
        if (this.destroyed_) return;
        // p5 unconditionally calls `window.addEventListener('deviceorientation' | 'devicemotion', ...)`
        // in its constructor. Without a Permissions-Policy that allows sensors,
        // the browser logs a noisy "Permissions policy violation" for every
        // sketch instance. This visualization is purely 2D — no motion needed.
        // Stub addEventListener for those 3 events while p5 boots, then restore.
        const origAdd = window.addEventListener.bind(window);
        const sensorEvents = new Set(['deviceorientation', 'devicemotion', 'deviceorientationabsolute']);
        window.addEventListener = function (type, listener, options) {
          if (sensorEvents.has(type)) return;
          return origAdd(type, listener, options);
        };
        try {
          this.sketch = new p5((p) => this.defineSketch(p), this.el);
        } finally {
          window.addEventListener = origAdd;
        }
      })
      .catch(() => {
        this.el.setAttribute('data-p5', 'unavailable');
      });
  },

  destroyed() {
    this.destroyed_ = true;
    if (this.sketch && this.sketch.remove) this.sketch.remove();
  },

  defineSketch(p) {
    const stages = [
      { x: 0.08, label: 'EVIDENCE', color: [220, 38, 38] },
      { x: 0.34, label: 'HYPOTHESIS', color: [255, 255, 255] },
      { x: 0.62, label: 'SCORING', color: [200, 200, 200] },
      { x: 0.92, label: 'DECISION', color: [220, 38, 38] },
    ];
    const particles = [];
    const reduce = this.reduceMotion;
    let w = 0, h = 0;

    const spawn = () => {
      const lane = Math.random();
      particles.push({
        t: 0,
        lane,
        speed: 0.0022 + Math.random() * 0.004,
        size: 2 + Math.random() * 3,
        hue: Math.random() < 0.5 ? [220, 38, 38] : [255, 255, 255],
        contradict: Math.random() < 0.14,
      });
    };

    p.setup = () => {
      const parent = this.el;
      w = parent.clientWidth || 800;
      h = parent.clientHeight || 180;
      const canvas = p.createCanvas(w, h);
      canvas.style('display', 'block');
      p.frameRate(reduce ? 10 : 45);
      for (let i = 0; i < 12; i++) spawn();
    };

    p.windowResized = () => {
      const parent = this.el;
      w = parent.clientWidth || 800;
      h = parent.clientHeight || 180;
      p.resizeCanvas(w, h);
    };

    p.draw = () => {
      p.clear();
      p.background(0, 0);

      // Rail line between stages
      p.stroke(255, 255, 255, 18);
      p.strokeWeight(1);
      p.line(stages[0].x * w, h * 0.5, stages[3].x * w, h * 0.5);

      // Stage markers
      stages.forEach((s) => {
        p.noStroke();
        p.fill(s.color[0], s.color[1], s.color[2], 40);
        p.circle(s.x * w, h * 0.5, 24);
        p.fill(s.color[0], s.color[1], s.color[2]);
        p.circle(s.x * w, h * 0.5, 8);
        p.fill(220);
        p.textFont('Inter, system-ui, sans-serif');
        p.textSize(9);
        p.textStyle(p.BOLD);
        p.textAlign(p.CENTER);
        p.text(s.label, s.x * w, h * 0.5 + 28);
      });

      // Advance particles
      for (let i = particles.length - 1; i >= 0; i--) {
        const part = particles[i];
        part.t += part.speed;
        if (part.t >= 1) {
          particles.splice(i, 1);
          continue;
        }
        const xStart = stages[0].x * w;
        const xEnd = stages[3].x * w;
        const x = xStart + (xEnd - xStart) * part.t;
        const yBase = h * 0.5;
        const yOff = Math.sin(part.t * Math.PI * 4 + part.lane * 6.28) * (part.contradict ? 14 : 5);
        p.noStroke();
        if (part.contradict) {
          // Contradiction — red pulse
          p.fill(220, 38, 38, 220);
        } else {
          p.fill(part.hue[0], part.hue[1], part.hue[2], 180);
        }
        p.circle(x, yBase + yOff, part.size);
      }

      if (particles.length < 28 && p.frameCount % 6 === 0) spawn();
    };
  },
};

export default LandingDecisionFlow;

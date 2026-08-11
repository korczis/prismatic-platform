/* Prismatic DD static workspace — Chart.js + p5.js + Alpine.js + Flowbite. No server, no fetch. */
(function () {
  "use strict";
  var DD = window.DD || {};
  var reduceMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  /* ---------- theme palette ---------- */
  var C = { cyan:"#38bdf8", blue:"#4f8cff", green:"#34d399", amber:"#f5a524", red:"#f43f5e",
            purple:"#a78bfa", grid:"#1e2a3a", fg:"#8a9bb0" };

  /* ---------- Chart.js defaults ---------- */
  function chartsReady() { return typeof window.Chart !== "undefined"; }
  if (chartsReady()) {
    Chart.defaults.color = C.fg;
    Chart.defaults.borderColor = C.grid;
    Chart.defaults.font.family = "Inter, system-ui, sans-serif";
    Chart.defaults.plugins.legend.labels.boxWidth = 12;
  }

  /* chart registry so we destroy before recreate (avoids 'canvas already in use') */
  var charts = {};
  function destroyChart(id) { if (charts[id]) { try { charts[id].destroy(); } catch (e) {} delete charts[id]; } }
  function makeChart(id, cfg) {
    var el = document.getElementById(id);
    if (!el || !chartsReady()) { fallbackChart(id); return; }
    destroyChart(id);
    try { charts[id] = new Chart(el.getContext("2d"), cfg); } catch (e) { console.warn(e); fallbackChart(id); }
  }
  function fallbackChart(id) {
    var el = document.getElementById(id);
    if (el && el.parentNode) { var p = document.createElement("p"); p.className = "small muted";
      p.textContent = "Graf nelze vykreslit (Chart.js nedostupný)."; el.parentNode.appendChild(p); }
  }

  function buildOverviewCharts() {
    makeChart("chart-severity", {
      type: "doughnut",
      data: { labels: DD.severity.labels, datasets: [{ data: DD.severity.values,
        backgroundColor: DD.severity.colors, borderColor: "#0f1620", borderWidth: 2 }] },
      options: { cutout: "62%", plugins: { legend: { position: "right" } } }
    });
  }
  function buildRiskCharts() {
    makeChart("chart-radar", {
      type: "radar",
      data: { labels: DD.riskDimensions.labels, datasets: [{ label: "Riziko (0–100)",
        data: DD.riskDimensions.values, fill: true,
        backgroundColor: "rgba(244,63,94,.15)", borderColor: C.red, pointBackgroundColor: C.red }] },
      options: { scales: { r: { min: 0, max: 100, ticks: { stepSize: 20, backdropColor: "transparent", color: C.fg },
        grid: { color: C.grid }, angleLines: { color: C.grid }, pointLabels: { color: "#cdd8e6", font: { size: 11 } } } },
        plugins: { legend: { display: false } } }
    });
    makeChart("chart-category", {
      type: "bar",
      data: { labels: DD.byCategory.labels, datasets: [{ label: "Počet zjištění", data: DD.byCategory.values,
        backgroundColor: "rgba(79,140,255,.55)", borderColor: C.blue, borderWidth: 1, borderRadius: 5 }] },
      options: { plugins: { legend: { display: false } },
        scales: { y: { grid: { color: C.grid }, ticks: { precision: 0 } }, x: { grid: { display: false } } } }
    });
    makeChart("chart-waves", {
      type: "line",
      data: { labels: DD.waves.labels, datasets: [{ label: "Důvěra zdroje", data: DD.waves.confidence,
        tension: .35, borderColor: C.green, backgroundColor: "rgba(52,211,153,.12)", fill: true,
        pointBackgroundColor: C.green }] },
      options: { plugins: { legend: { display: false } },
        scales: { y: { min: 0, max: 1, grid: { color: C.grid }, ticks: { stepSize: .25 } }, x: { grid: { display: false } } } }
    });
  }

  /* ---------- p5: entity graph ---------- */
  var graphSketch = null;
  function startGraph() {
    if (graphSketch || typeof window.p5 === "undefined") { if (!window.p5) graphFallback(); return; }
    var host = document.getElementById("graph-host");
    if (!host) return;
    graphSketch = new p5(function (s) {
      var nodes = DD.entities.map(function (n) { return Object.assign({}, n, { px: 0, py: 0, vx: 0, vy: 0 }); });
      var byId = {}; nodes.forEach(function (n) { byId[n.id] = n; });
      var edges = DD.edges.filter(function (e) { return byId[e.from] && byId[e.to]; });
      var W, H, hovered = null;
      var riskColor = { low: C.green, medium: C.amber, high: C.red };

      s.setup = function () {
        W = host.clientWidth; H = host.clientHeight;
        var cv = s.createCanvas(W, H); cv.parent(host);
        nodes.forEach(function (n) { n.px = n.x * W; n.py = n.y * H; });
        if (reduceMotion) { for (var i = 0; i < 220; i++) step(); s.noLoop(); }
        s.textFont("Inter, sans-serif");
      };
      s.windowResized = function () { W = host.clientWidth; H = host.clientHeight; s.resizeCanvas(W, H); };

      function step() {
        // repulsion
        for (var i = 0; i < nodes.length; i++) for (var j = i + 1; j < nodes.length; j++) {
          var a = nodes[i], b = nodes[j], dx = a.px - b.px, dy = a.py - b.py;
          var d2 = dx*dx + dy*dy + 0.01, d = Math.sqrt(d2);
          var f = 5200 / d2; var fx = (dx/d)*f, fy = (dy/d)*f;
          a.vx += fx; a.vy += fy; b.vx -= fx; b.vy -= fy;
        }
        // springs
        edges.forEach(function (e) {
          var a = byId[e.from], b = byId[e.to], dx = b.px - a.px, dy = b.py - a.py;
          var d = Math.sqrt(dx*dx + dy*dy) + .01, k = (d - 150) * 0.012;
          var fx = (dx/d)*k, fy = (dy/d)*k;
          a.vx += fx; a.vy += fy; b.vx -= fx; b.vy -= fy;
        });
        // centering + integrate
        nodes.forEach(function (n) {
          n.vx += (W/2 - n.px) * 0.0012; n.vy += (H/2 - n.py) * 0.0012;
          n.vx *= 0.82; n.vy *= 0.82; n.px += n.vx; n.py += n.vy;
          n.px = Math.max(60, Math.min(W - 60, n.px)); n.py = Math.max(34, Math.min(H - 34, n.py));
        });
      }

      s.draw = function () {
        if (!reduceMotion) step();
        s.clear();
        // edges
        s.strokeWeight(1.2);
        edges.forEach(function (e) {
          var a = byId[e.from], b = byId[e.to];
          var hot = hovered && (hovered.id === e.from || hovered.id === e.to);
          s.stroke(hot ? "rgba(56,189,248,.9)" : "rgba(120,140,170,.28)");
          s.line(a.px, a.py, b.px, b.py);
          if (hot) {
            s.noStroke(); s.fill("rgba(220,230,242,.85)"); s.textSize(10); s.textAlign(s.CENTER);
            s.text(e.label, (a.px+b.px)/2, (a.py+b.py)/2 - 4);
          }
        });
        // nodes
        nodes.forEach(function (n) {
          var col = riskColor[n.risk] || C.cyan;
          var hot = hovered && hovered.id === n.id;
          s.push(); s.translate(n.px, n.py);
          if (hot) { s.noFill(); s.stroke(col); s.strokeWeight(2); drawShape(n.type, 17); }
          s.noStroke(); s.fill(col); drawShape(n.type, 11);
          s.fill("rgba(8,11,17,.9)"); drawShape(n.type, 5);
          s.noStroke(); s.fill(hot ? "#ffffff" : "#cdd8e6"); s.textSize(11); s.textAlign(s.CENTER);
          s.text(n.label, 0, 26);
          s.pop();
        });
      };
      function drawShape(type, r) {
        if (type === "person" || type === "ubo") {
          if (type === "ubo") { s.triangle(0,-r, r,r, -r,r); } else { s.circle(0,0,r*2); }
        } else if (type === "asset") { s.quad(0,-r, r,0, 0,r, -r,0); }
        else { s.rectMode(s.CENTER); s.rect(0,0,r*2.1,r*1.5,3); }
      }
      s.mouseMoved = function () { hovered = pick(); if (reduceMotion) s.redraw(); };
      s.mousePressed = function () {
        var n = pick();
        if (n && window.Alpine && Alpine.store("dd")) Alpine.store("dd").select(n);
      };
      function pick() {
        for (var i = nodes.length - 1; i >= 0; i--) {
          var n = nodes[i], dx = s.mouseX - n.px, dy = s.mouseY - n.py;
          if (dx*dx + dy*dy < 220) return n;
        }
        return null;
      }
    });
  }
  function stopGraph() { if (graphSketch) { try { graphSketch.remove(); } catch (e) {} graphSketch = null; } }
  function graphFallback() {
    var host = document.getElementById("graph-host");
    if (host && !host.dataset.fb) { host.dataset.fb = "1";
      host.innerHTML = '<p class="small muted" style="padding:20px">Graf entit vyžaduje p5.js. Seznam entit níže v tabulce.</p>'; }
  }

  /* ---------- p5: signal flow ---------- */
  var signalSketch = null;
  function startSignal() {
    if (signalSketch || typeof window.p5 === "undefined") return;
    var host = document.getElementById("signal-host");
    if (!host) return;
    signalSketch = new p5(function (s) {
      var W, H, lanes = ["Zdroje", "Důkazy", "Rizika", "Rozhodnutí"], parts = [];
      var cols = [C.cyan, C.blue, C.amber, C.green];
      s.setup = function () { W = host.clientWidth; H = host.clientHeight; var c = s.createCanvas(W,H); c.parent(host);
        for (var i=0;i<46;i++) parts.push(spawn()); s.textFont("Inter, sans-serif"); if (reduceMotion) s.noLoop(); };
      s.windowResized = function () { W = host.clientWidth; H = host.clientHeight; s.resizeCanvas(W,H); };
      function spawn(){ return { x: s.random(-W,0), y: s.random(H*0.2,H*0.8), sp: s.random(0.6,1.8), seg: 0 }; }
      s.draw = function () {
        s.clear();
        var seg = W / lanes.length;
        for (var i=0;i<lanes.length;i++){
          var x = seg*i + seg/2;
          s.noStroke(); s.fill("rgba(120,140,170,.5)"); s.textSize(11); s.textAlign(s.CENTER);
          s.text(lanes[i], x, H-8);
          if (i<lanes.length-1){ s.stroke("rgba(120,140,170,.2)"); s.line(seg*(i+1), 10, seg*(i+1), H-22); }
        }
        parts.forEach(function(p){
          p.x += p.sp * 1.4; var li = Math.min(lanes.length-1, Math.floor(p.x / seg));
          var col = cols[Math.max(0,li)];
          s.noStroke(); s.fill(col); s.circle(p.x, p.y, 4);
          s.fill(col.replace(")", ",0.18)").replace("rgb","rgba"));
          if (p.x > W+20) { Object.assign(p, spawn()); }
        });
      };
    });
  }
  function stopSignal() { if (signalSketch) { try { signalSketch.remove(); } catch (e) {} signalSketch = null; } }

  /* ---------- tabs ---------- */
  function activate(tab) {
    document.querySelectorAll(".tab-btn").forEach(function (b) {
      b.setAttribute("aria-selected", b.dataset.tab === tab ? "true" : "false");
    });
    document.querySelectorAll(".tab-panel").forEach(function (p) {
      p.classList.toggle("active", p.dataset.panel === tab);
    });
    // lifecycle: destroy everything not on this tab, build what's needed
    if (tab === "overview") { buildOverviewCharts(); startSignal(); } else { stopSignal(); }
    if (tab === "graph") { startGraph(); } else { stopGraph(); }
    if (tab === "risk") { buildRiskCharts(); } else { ["chart-radar","chart-category","chart-waves"].forEach(destroyChart); }
    if (tab !== "overview") destroyChart("chart-severity");
    try { history.replaceState(null, "", "#" + tab); } catch (e) {}
  }
  function initTabs() {
    document.querySelectorAll(".tab-btn").forEach(function (b) {
      b.addEventListener("click", function () { activate(b.dataset.tab); });
      b.addEventListener("keydown", function (e) {
        if (e.key === "Enter" || e.key === " ") { e.preventDefault(); activate(b.dataset.tab); }
      });
    });
    var start = (location.hash || "#overview").slice(1);
    if (!document.querySelector('.tab-panel[data-panel="' + start + '"]')) start = "overview";
    activate(start);
  }

  /* ---------- gauge ---------- */
  function initGauge() {
    var g = document.querySelector(".gauge");
    if (!g) return;
    var val = DD.subject ? DD.subject.riskScore : 0;
    var r = 36, circ = 2 * Math.PI * r, off = circ * (1 - val / 100);
    var col = val >= 67 ? C.red : val >= 34 ? C.amber : C.green;
    g.style.setProperty("--col", col);
    g.innerHTML =
      '<svg width="84" height="84" viewBox="0 0 84 84">' +
      '<circle cx="42" cy="42" r="36" fill="none" stroke="#1a2433" stroke-width="8"/>' +
      '<circle cx="42" cy="42" r="36" fill="none" stroke="' + col + '" stroke-width="8" stroke-linecap="round"' +
      ' stroke-dasharray="' + circ.toFixed(1) + '" stroke-dashoffset="' + off.toFixed(1) + '"/></svg>' +
      '<div class="v" style="color:' + col + '">' + val + '<small>/ 100</small></div>';
  }

  /* ---------- Alpine: store + findings table ---------- */
  document.addEventListener("alpine:init", function () {
    window.Alpine.store("dd", {
      selected: null,
      focus: null,
      select: function (n) { this.selected = n; }
    });
    window.Alpine.data("participantsView", function () {
      return {
        sort: "priority",
        expanded: {},
        all: (DD.participants || []),
        init: function () {
          var self = this;
          this.$watch("$store.dd.focus", function (id) {
            if (id) { self.expanded[id] = true;
              self.$nextTick(function () { var el = document.getElementById("p-" + id); if (el) el.scrollIntoView({ behavior: "smooth", block: "center" }); }); }
          });
        },
        toggle: function (id) { this.expanded[id] = !this.expanded[id]; },
        get rows() {
          var s = this.sort;
          return this.all.slice().sort(function (a, b) {
            if (s === "risk") return b.riskScore - a.riskScore;
            if (s === "confidence") return a.confidence - b.confidence; // nejnejistější první
            return a.priority - b.priority || b.riskScore - a.riskScore;
          });
        },
        bandClass: function (band) { return { "Vysoké": "sev-high", "Střední": "sev-medium", "Nízké": "sev-low" }[band] || "sev-info"; },
        stateClass: function (st) { return { ok: "chk-ok", warn: "chk-warn", bad: "chk-bad" }[st] || ""; },
        stateGlyph: function (st) { return { ok: "✓", warn: "!", bad: "✕" }[st] || "·"; },
        findingTitle: function (id) { var f = (DD.findings || []).find(function (x) { return x.id === id; }); return f ? f.title : id; }
      };
    });
    window.Alpine.data("findingsTable", function () {
      return {
        q: "", sev: "all", cat: "all",
        all: (DD.findings || []),
        get cats() { return ["all"].concat(Array.from(new Set(this.all.map(function (f) { return f.category; })))); },
        get rows() {
          var q = this.q.toLowerCase(), sev = this.sev, cat = this.cat;
          return this.all.filter(function (f) {
            if (sev !== "all" && f.severity !== sev) return false;
            if (cat !== "all" && f.category !== cat) return false;
            if (q && (f.title + " " + f.source + " " + f.id).toLowerCase().indexOf(q) === -1) return false;
            return true;
          });
        },
        sevLabel: function (s) { return { critical:"Kritická", high:"Vysoká", medium:"Střední", low:"Nízká", info:"Info" }[s] || s; }
      };
    });
  });

  /* ---------- boot ---------- */
  function boot() {
    initGauge();
    initTabs();
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", boot);
  else boot();

  // expose for print/debug
  window.DD_APP = { activate: activate };
})();

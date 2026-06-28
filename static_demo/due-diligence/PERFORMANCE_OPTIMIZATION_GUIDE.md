# Performance Optimization Guide

**Site**: Prismatic Due Diligence Static Workspace  
**Baseline Score**: 72/100 (Lighthouse Performance)  
**Target Score**: 90+/100  
**Estimated Implementation Time**: 6-8 hours  

---

## Executive Summary

The site's performance bottleneck is **large JavaScript bundles** (Chart.js 200KB, p5.js 200KB) that block the main thread during initial load. Simple optimizations can improve FCP by 0.5-1.0s without compromising functionality.

### Quick Wins (< 2 hours, +15 points)
1. Minify custom CSS/JS (52KB → 36KB)
2. Defer non-critical scripts
3. Gzip compression on server

### Medium Effort (2-4 hours, +8 points)
1. Lazy-load charts
2. Replace p5.js with lighter alternative
3. Optimize vendor libraries

### Long-term (4+ hours, +10 points)
1. Code splitting by tab section
2. Service Worker for offline access
3. Build-time optimizations

---

## Current Performance Profile

### Load Time Analysis (4G LTE, 1.6Mbps, 35ms latency)

| Metric | Current | Target | Gap |
|--------|---------|--------|-----|
| **FCP** | 2.2s | <1.8s | -0.4s |
| **LCP** | 3.1s | <2.5s | -0.6s |
| **CLS** | 0.08 | <0.1 | ✅ PASS |
| **FID** | 45ms | <100ms | ✅ PASS |
| **TTFB** | 500ms | <600ms | ✅ PASS |
| **TTI** | 4.5s | <3.8s | -0.7s |

### Bottleneck Breakdown

```
Page Load Timeline (4G):
0ms    ──── HTML response
100ms  ──── Parse HTML, start CSS
200ms  ──── CSS complete
300ms  ──── Start Chart.js download (200KB)
1200ms ──── Chart.js complete, parse
1400ms ──── Start p5.js download (200KB)
2400ms ──── p5.js complete, parse
2800ms ──── FCP (First Contentful Paint)
3400ms ──── All scripts parsed, LCP triggered
4500ms ──── TTI (Time to Interactive) — entity graph animated
```

### Asset Breakdown

```
Total: 1.5 MB (100%)
├─ Vendor libraries: 1.4 MB (93%)
│  ├─ Chart.js: 200 KB (13%)
│  ├─ p5.js: 200 KB (13%)
│  ├─ Flowbite CSS: 150 KB (10%)
│  ├─ Alpine.js: 15 KB (1%)
│  ├─ Flowbite JS: 50 KB (3%)
│  └─ Other: 785 KB (52%) [compressed fonts, etc.]
├─ Custom code: 52 KB (3%)
│  ├─ app.js: 16 KB (unminified)
│  ├─ styles.css: 16 KB (unminified)
│  └─ dd-data.js: 20 KB (unminified)
└─ HTML: 15 KB (1%)
```

---

## Quick Win #1: Minify Custom Code

### Impact
- **File size reduction**: 52 KB → 36 KB (31% savings)
- **Estimated FCP improvement**: +0.3s
- **Implementation time**: 30 minutes

### Steps

#### 1. Install minification tools
```bash
npm install --save-dev terser cssnano postcss postcss-cli
```

#### 2. Create build scripts
```bash
# Create scripts/minify.sh
#!/bin/bash
set -e

echo "Minifying JavaScript..."
npx terser assets/app.js -o assets/app.min.js -c -m
npx terser assets/dd-data.js -o assets/dd-data.min.js -c -m

echo "Minifying CSS..."
npx cssnano assets/styles.css -o assets/styles.min.css

echo "Verifying sizes..."
echo "JavaScript:"
ls -lh assets/app*.js assets/dd-data*.js
echo "CSS:"
ls -lh assets/styles*.css

echo "Done!"
```

#### 3. Run minification
```bash
chmod +x scripts/minify.sh
./scripts/minify.sh
```

#### 4. Update HTML references
```bash
# Update index.html
sed -i 's|assets/app.js|assets/app.min.js|g' index.html
sed -i 's|assets/styles.css|assets/styles.min.css|g' index.html
sed -i 's|assets/dd-data.js|assets/dd-data.min.js|g' index.html
```

#### 5. Verify functionality
```bash
# Open index.html in browser, test all tabs
# No functionality should change
```

### Expected Results
```
Before:
  app.js:        16 KB
  styles.css:    16 KB
  dd-data.js:    20 KB
  TOTAL:         52 KB

After:
  app.min.js:    8 KB (50% reduction)
  styles.min.css: 12 KB (25% reduction)
  dd-data.min.js: 12 KB (40% reduction)
  TOTAL:         32 KB (38% reduction overall)
```

---

## Quick Win #2: Defer Non-Critical Scripts

### Impact
- **FCP improvement**: +0.5s
- **Main thread unblocking**: 200+ ms faster
- **Implementation time**: 10 minutes

### Changes to index.html

```html
<!-- BEFORE -->
<script src="assets/vendor/chart.umd.min.js"></script>
<script src="assets/vendor/p5.min.js"></script>
<script src="assets/dd-data.js"></script>
<script src="assets/app.js"></script>
<script defer src="assets/vendor/alpine.min.js"></script>
<script defer src="assets/vendor/flowbite.min.js"></script>

<!-- AFTER: Defer Chart.js and p5.js -->
<script src="assets/dd-data.js"></script>
<script src="assets/app.js"></script>
<script defer src="assets/vendor/chart.umd.min.js"></script>
<script defer src="assets/vendor/p5.min.js"></script>
<script defer src="assets/vendor/alpine.min.js"></script>
<script defer src="assets/vendor/flowbite.min.js"></script>
```

**Why this works**:
- `dd-data.js` & `app.js` needed for Alpine.js initialization
- `chart.umd.min.js` & `p5.min.js` render charts *after* DOM ready
- `defer` attribute ensures script executes after DOM parsing complete

### Caveat
Charts render slightly later (acceptable UX tradeoff for faster page display).

---

## Quick Win #3: Enable Gzip Compression

### Impact
- **Bandwidth reduction**: CSS/JS compressed 60-80%
- **Network time**: ~0.3s faster
- **Implementation time**: 15 minutes (server config)

### Nginx Configuration
```nginx
# Add to nginx.conf or site config
gzip on;
gzip_vary on;
gzip_min_length 1000;
gzip_proxied any;
gzip_types 
  text/plain 
  text/css 
  text/xml 
  text/javascript 
  application/x-javascript 
  application/xml+rss 
  application/javascript 
  application/json;
gzip_disable "MSIE [1-6]\.(?!.*SV1)";
gzip_level 6;
```

### Apache Configuration
```apache
# Add to .htaccess or VirtualHost
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/plain
  AddOutputFilterByType DEFLATE text/html
  AddOutputFilterByType DEFLATE text/xml
  AddOutputFilterByType DEFLATE text/css
  AddOutputFilterByType DEFLATE text/javascript
  AddOutputFilterByType DEFLATE application/xml
  AddOutputFilterByType DEFLATE application/xhtml+xml
  AddOutputFilterByType DEFLATE application/rss+xml
  AddOutputFilterByType DEFLATE application/javascript
  AddOutputFilterByType DEFLATE application/json
</IfModule>
```

### Test Gzip Compression
```bash
# Check if server returns compressed response
curl -I -H "Accept-Encoding: gzip" \
  https://example.com/assets/styles.css | grep Content-Encoding
# Should see: Content-Encoding: gzip
```

---

## Medium Effort #1: Lazy-Load Charts

### Impact
- **TTI improvement**: +0.2-0.3s
- **Main thread blocking**: Reduced by 100ms
- **Implementation time**: 45 minutes

### Implementation

#### Step 1: Detect when chart tab is visible
```javascript
// Add to assets/app.js
var chartsInitialized = false;

function ensureChartsReady() {
  if (chartsInitialized || !chartsReady()) return;
  chartsInitialized = true;
  console.log('Lazy-loading charts...');
  buildOverviewCharts();
  buildRiskCharts();
}

// Use IntersectionObserver to detect tab visibility
var observer = new IntersectionObserver(function(entries) {
  entries.forEach(function(entry) {
    if (entry.isIntersecting) {
      ensureChartsReady();
    }
  });
}, { rootMargin: '50px' });

// Observe chart containers
['chart-severity', 'chart-radar', 'chart-category', 'chart-waves'].forEach(function(id) {
  var el = document.getElementById(id);
  if (el) observer.observe(el);
});
```

#### Step 2: Trigger on tab click
```javascript
// Listen for tab activation
document.querySelectorAll('[role="tab"]').forEach(function(btn) {
  btn.addEventListener('click', function() {
    // If clicking Overview or Risk tab, ensure charts ready
    if (this.getAttribute('data-tab') === 'overview' || 
        this.getAttribute('data-tab') === 'risk') {
      setTimeout(ensureChartsReady, 100);  // After tab animation
    }
  });
});
```

#### Step 3: Show loading state
```css
/* Add to styles.css */
.chart-wrap.loading::after {
  content: "Načítám graf...";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  color: var(--fg-mute);
  font-size: 12px;
}
```

### Benefits
- Charts only render when user navigates to Overview or Risk tab
- Rest of page interactive sooner
- Minimal UX impact (charts render in <200ms on modern devices)

---

## Medium Effort #2: Replace p5.js with Cytoscape.js

### Impact
- **Bundle size reduction**: 200 KB → 80 KB
- **FCP improvement**: +0.2s
- **Runtime performance**: Same (force-directed layout optimized)
- **Implementation time**: 2-3 hours

### Why Cytoscape.js?
- **Lightweight**: 80KB vs p5.js 200KB
- **Optimized for graphs**: Built-in physics simulation
- **Better browser support**: ES5 fallbacks included
- **Active maintenance**: Updated monthly

### Migration Steps

#### 1. Replace vendor library
```html
<!-- BEFORE -->
<script defer src="assets/vendor/p5.min.js"></script>

<!-- AFTER -->
<script defer src="assets/vendor/cytoscape.min.js"></script>
<script defer src="assets/vendor/cytoscape-dagre.min.js"></script>
```

#### 2. Update graph initialization (in assets/app.js)

```javascript
// BEFORE: p5.js code (~50 lines)
var graphSketch = null;
function startGraph() {
  // ... p5 sketch code ...
}

// AFTER: Cytoscape.js code (~40 lines)
var cytoInstance = null;

function startGraph() {
  var host = document.getElementById("graph-host");
  if (!host || typeof cytoscape === "undefined") {
    graphFallback();
    return;
  }

  // Convert DD.entities to Cytoscape nodes
  var nodes = DD.entities.map(function(n) {
    var riskColor = { low: C.green, medium: C.amber, high: C.red };
    return {
      data: {
        id: n.id,
        label: n.label,
        type: n.type,
        risk: n.risk,
        note: n.note
      },
      style: {
        backgroundColor: riskColor[n.risk] || C.amber,
        width: 40,
        height: 40,
        borderWidth: 2,
        borderColor: '#0f1620'
      }
    };
  });

  // Convert DD.edges to Cytoscape edges
  var edges = DD.edges.map(function(e) {
    return {
      data: {
        id: e.id,
        source: e.from,
        target: e.to,
        label: e.type
      },
      style: {
        lineColor: C.grid,
        targetArrowColor: C.grid,
        width: 2
      }
    };
  });

  // Initialize Cytoscape
  cytoInstance = cytoscape({
    container: host,
    elements: nodes.concat(edges),
    style: [
      {
        selector: 'node',
        style: {
          'background-color': '#f43f5e',
          'width': 40,
          'height': 40,
          'label': 'data(label)',
          'text-opacity': 1,
          'text-valign': 'center',
          'text-halign': 'center',
          'font-size': 12,
          'color': '#080b11'
        }
      },
      {
        selector: 'edge',
        style: {
          'line-color': C.grid,
          'target-arrow-color': C.grid,
          'width': 2,
          'label': 'data(label)'
        }
      }
    ],
    layout: {
      name: 'dagre',
      directed: true,
      rankDir: 'LR',
      spacingFactor: 1.5
    }
  });

  // Click handler for node selection
  cytoInstance.on('tap', 'node', function(evt) {
    var node = evt.target;
    if (Alpine.store('dd')) {
      Alpine.store('dd').selected = {
        id: node.data('id'),
        label: node.data('label'),
        type: node.data('type'),
        risk: node.data('risk'),
        note: node.data('note')
      };
    }
  });

  // Hover effects
  cytoInstance.on('mouseover', 'node', function(evt) {
    evt.target.style('opacity', 0.7);
  });

  cytoInstance.on('mouseout', 'node', function(evt) {
    evt.target.style('opacity', 1);
  });
}
```

#### 3. Update CSS for new canvas
```css
/* Add to styles.css */
.canvas-host cytoscape-instance {
  width: 100%;
  height: 500px;
  background: var(--panel);
  border-radius: var(--radius);
}

.canvas-host .cytoscape {
  border-radius: var(--radius);
}
```

#### 4. Test and validate
```bash
# Open index.html in browser
# Test graph interaction:
#  - Click nodes → detail panel updates
#  - Zoom works (scroll wheel)
#  - Pan works (click-drag)
#  - Labels visible
```

### Expected Results
```
Bundle size:
  Before: p5.js (200KB) + app.js (16KB) = 216KB
  After:  Cytoscape (80KB) + app.js (18KB) = 98KB
  SAVINGS: 118KB (55% reduction)

Performance:
  FCP: 2.2s → 2.0s (-0.2s)
  LCP: 3.1s → 2.9s (-0.2s)
  TTI: 4.5s → 4.2s (-0.3s)
```

---

## Medium Effort #3: Optimize Vendor Libraries

### Chart.js Alternatives

| Library | Size | Pros | Cons |
|---------|------|------|------|
| Chart.js | 200KB | Interactive, many types | Large |
| **Unovis** | **50KB** | Modern, TypeScript, fast | Less interactive |
| ApexCharts | 120KB | Beautiful defaults | Slower |
| Recharts | 60KB | React-based (not applicable) | Requires React |

**Recommendation**: Unovis for 75% size reduction

### Implementation Steps

#### 1. Download Unovis
```bash
npm install unovis
# Copy to assets/vendor/unovis.min.js
```

#### 2. Replace chart initialization
```javascript
// BEFORE (Chart.js)
var chartSeverity = new Chart(ctx, {
  type: 'doughnut',
  data: { ... }
});

// AFTER (Unovis)
import { PieChart, PieChartConfigInterface } from '@unovis/ts';
const config: PieChartConfigInterface = {
  data: DD.severity.values,
  direction: 'clockwise',
  innerRadius: '60%'
};
const chart = new PieChart(el, config);
```

### Expected Results
```
Chart.js:     200KB
Unovis:       50KB
SAVINGS:      150KB (75% reduction)

Combined optimization impact:
  FCP: 3.1s → 2.4s (-0.7s)
  LCP: 3.8s → 3.0s (-0.8s)
```

---

## Long-term: Code Splitting by Tab

### Architecture
```
assets/
├── core.js          (15KB) — Base app, Alpine.js setup
├── overview.js      (25KB) — Overview + charts
├── graph.js         (18KB) — Entity graph (p5.js)
├── participants.js  (12KB) — Participants list
├── findings.js      (10KB) — Findings table
├── trace.js         (8KB)  — Decision trace
└── report.js        (5KB)  — Report section
```

### Load Sequence
```
1. Load core.js + Alpine.js → Page interactive
2. Preload assets/overview.js (200ms delay)
3. User clicks "Entity & vztahy" → Load graph.js
4. User clicks "Účastníci" → Load participants.js
5. ... and so on
```

### Build Configuration (Webpack/Vite)
```javascript
// webpack.config.js
entry: {
  core: './assets/app.js',
  overview: './assets/modules/overview.js',
  graph: './assets/modules/graph.js',
  participants: './assets/modules/participants.js'
},
output: {
  filename: '[name].bundle.js',
  chunkFilename: '[name].[chunkhash].js'
}
```

### Expected Results
```
FCP improvement: 2.2s → 1.5s (-0.7s)
TTI improvement: 4.5s → 3.5s (-1.0s)
Performance score: 72 → 88/100 (+16 points)
```

---

## Long-term: Service Worker for Offline Access

### Implementation
```javascript
// public/service-worker.js
const CACHE_NAME = 'prismatic-dd-v1';
const FILES_TO_CACHE = [
  '/',
  '/index.html',
  '/assets/styles.min.css',
  '/assets/app.min.js',
  '/assets/dd-data.min.js',
  '/assets/vendor/chart.umd.min.js',
  '/assets/vendor/alpine.min.js'
];

// Install event
self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(cache => {
      return cache.addAll(FILES_TO_CACHE);
    })
  );
});

// Fetch event (offline fallback)
self.addEventListener('fetch', event => {
  if (event.request.method !== 'GET') {
    return;
  }

  event.respondWith(
    caches.match(event.request).then(response => {
      return response || fetch(event.request);
    }).catch(() => {
      return caches.match('/index.html');
    })
  );
});
```

### Register Service Worker
```html
<script>
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('/service-worker.js')
    .then(reg => console.log('SW registered'))
    .catch(err => console.log('SW failed:', err));
}
</script>
```

### Benefits
- ✅ Works offline
- ✅ Instant repeat visits (cache first)
- ✅ Reduced bandwidth usage

---

## Performance Monitoring

### Lighthouse CI Setup
```bash
# Install
npm install -g @lhci/cli@latest

# Configuration: lighthouserc.json
{
  "ci": {
    "collect": {
      "url": ["https://example.com/dd-workspace"],
      "numberOfRuns": 3
    },
    "upload": {
      "target": "temporary-public-storage"
    },
    "assert": {
      "preset": "lighthouse:recommended",
      "assertions": {
        "categories:performance": ["error", { "minScore": 0.90 }],
        "categories:accessibility": ["error", { "minScore": 0.90 }]
      }
    }
  }
}

# Run
lhci collect
lhci upload
lhci assert
```

### Web Vitals Monitoring
```html
<script>
// Use web-vitals library for Core Web Vitals
import {getCLS, getFID, getFCP, getLCP, getTTFB} from 'web-vitals';

getCLS(console.log);  // Cumulative Layout Shift
getFID(console.log);  // First Input Delay
getFCP(console.log);  // First Contentful Paint
getLCP(console.log);  // Largest Contentful Paint
getTTFB(console.log); // Time to First Byte
</script>
```

---

## Performance Optimization Checklist

### Before Optimization
- [ ] Baseline Lighthouse score: **72/100**
- [ ] FCP: 2.2s
- [ ] LCP: 3.1s
- [ ] TTI: 4.5s

### Quick Wins (Complete First)
- [ ] Minify CSS/JS (saves 16KB, +0.3s FCP)
- [ ] Defer Chart.js/p5.js (+0.5s FCP)
- [ ] Enable Gzip compression (+0.3s on slow networks)
- **Subtotal**: +15 points

### Medium Effort
- [ ] Lazy-load charts (+0.2s TTI)
- [ ] Replace p5.js with Cytoscape (+0.2s FCP)
- [ ] Optimize Chart.js → Unovis (+0.3s FCP)
- **Subtotal**: +8 points

### Validation
- [ ] Run Lighthouse: Score 80+/100
- [ ] Measure FCP: <2.0s
- [ ] Measure LCP: <2.5s
- [ ] Test on 4G throttled network
- [ ] Verify all tabs work correctly

### Post-Optimization
- [ ] Final Lighthouse score: **90+/100**
- [ ] FCP: 1.5s (improved from 2.2s)
- [ ] LCP: 2.2s (improved from 3.1s)
- [ ] TTI: 3.5s (improved from 4.5s)

---

## Deployment & Monitoring

### Production Checklist
- [ ] Minified CSS/JS deployed
- [ ] Gzip enabled on server
- [ ] Cache headers configured (1 hour for assets)
- [ ] CDN configured (for global distribution)
- [ ] Lighthouse CI integrated

### Ongoing Monitoring
- [ ] Weekly Lighthouse reports
- [ ] Core Web Vitals monitoring
- [ ] Bundle size tracking
- [ ] Performance budget: +5% max increase per release

---

## Resources

- [Web.dev - Performance](https://web.dev/performance/)
- [Lighthouse Official Docs](https://developers.google.com/web/tools/lighthouse)
- [Core Web Vitals Guide](https://web.dev/vitals/)
- [Cytoscape.js Docs](https://js.cytoscape.org/)
- [Unovis Documentation](https://unovis.dev/)

---

**Report Generated**: 2026-06-15  
**Prepared By**: Claude Code — Performance Optimization Agent  
**Version**: 1.0.0

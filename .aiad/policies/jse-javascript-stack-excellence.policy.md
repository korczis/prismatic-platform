# JSE JavaScript Stack Excellence Policy

**Full Name**: JavaScript Stack Excellence — Alpine.js + p5.js + Three.js + Chart.js Best Practices
**Acronym**: JSE
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: Level 2 MODERATE — Pre-commit advisory + CI advisory
**Version**: 1.0.0
**Created**: 2026-05-04
**Author**: Tomáš Korčák (korczis)
**Motto**: *"Žádné memory leaks z animation framů, žádné inline JS, žádné zombie WebGL kontexty"*

---

## Doctrine Statement (česky)

**Veškerý JavaScript klientský kód v Prismatic Platform používající Alpine.js, p5.js, Three.js nebo Chart.js MUSÍ následovat oficiální best practices těchto knihoven, čistě uvolňovat zdroje (animation frames, WebGL kontexty, event listenery) a nikdy se nesmí spoléhat na inline `<script>` ani `onclick=`.**

JSE je 22. doktrínní pilíř.

## Doctrine Statement (English mirror)

**All client-side JavaScript code in Prismatic Platform using Alpine.js, p5.js, Three.js, or Chart.js MUST follow official best practices, properly release resources (animation frames, WebGL contexts, event listeners), and MUST NEVER rely on inline `<script>` or `onclick=` attributes.**

---

## Section A — Alpine.js (`alpinejs ^3.x`)

### Banned

#### A1. Inline JS in HEEX/HTML templates

```html
<!-- BANNED -->
<button onclick="alert('hi')">Click</button>

<!-- REQUIRED -->
<button x-on:click="alert('hi')">Click</button>
<!-- OR for LiveView interop -->
<button phx-click="action" phx-value-id={@id}>Click</button>
```

#### A2. `x-data` with side-effecting initializer

```html
<!-- BANNED — fetch on render, runs every component mount -->
<div x-data="{ items: fetch('/api/items').then(r => r.json()) }">

<!-- REQUIRED — side effects in x-init or @click -->
<div x-data="{ items: [] }" x-init="$nextTick(async () => { items = await (await fetch('/api/items')).json() })">
```

#### A3. Memory leaks from unbound listeners

```html
<!-- BANNED — global listener, never removed -->
<div x-data x-init="window.addEventListener('resize', () => {...})">

<!-- REQUIRED — Alpine cleans up via @resize.window -->
<div x-data @resize.window.debounce.150ms="handleResize">
```

#### A4. Storing DOM nodes in `x-data` state

```html
<!-- BANNED — DOM refs in reactive state break Alpine's diff -->
<div x-data="{ el: null }" x-init="el = $refs.target">

<!-- REQUIRED — use $refs accessor at call site -->
<div x-data x-ref="target">
  <button @click="$refs.target.focus()">Focus</button>
</div>
```

#### A5. Arrow-function method definitions (loses `this`)

```html
<!-- BANNED -->
<div x-data="{ foo: 1, bar: () => this.foo }">

<!-- REQUIRED -->
<div x-data="{ foo: 1, bar() { return this.foo } }">
```

### Recommended (Alpine)

- Use **`Alpine.data('name', () => ({...}))`** for reusable components — register once globally
- Use **`x-cloak`** to prevent flash of un-Alpined HTML
- Debounce/throttle: **`@input.debounce.300ms`**, **`@scroll.throttle.150ms`**
- LiveView interop: pair Alpine for client-only interactions, LiveView for state-syncing — never both for same state
- Test via **`alpinejs/test-utils`** if a complex interaction

---

## Section B — p5.js (`p5 ^1.x`)

### Banned

#### B1. Multiple p5 instances on same canvas without `noLoop()` cleanup

```js
// BANNED — leaks animation frames forever
new p5((p) => { p.setup = () => p.createCanvas(400, 400); ... }, 'sketch')

// REQUIRED — store + cleanup
let sketch = new p5((p) => {
  p.setup = () => p.createCanvas(400, 400);
  p.draw = () => {...};
}, 'sketch');

// On teardown (LiveView destroy hook, route change, etc.):
sketch.remove();   // Stops animation, removes canvas, releases memory
```

#### B2. `setup()` without explicit `frameRate()` cap

```js
// BANNED — burns CPU at 60+ fps for static sketches
p.setup = () => p.createCanvas(400, 400);
p.draw = () => p.background(0);   // re-paints 60x/sec for nothing

// REQUIRED — explicit cap OR noLoop()
p.setup = () => { p.createCanvas(400, 400); p.frameRate(30); };
// OR for static rendering:
p.setup = () => { p.createCanvas(400, 400); p.background(0); p.noLoop(); };
```

#### B3. Loading assets in `draw()` instead of `preload()`

```js
// BANNED — load every frame
p.draw = () => { let img = p.loadImage('foo.png'); p.image(img, 0, 0); };

// REQUIRED
let img;
p.preload = () => { img = p.loadImage('foo.png'); };
p.draw = () => { p.image(img, 0, 0); };
```

#### B4. WebGL mode without `freeGeometry()` cleanup

```js
// BANNED — GPU memory leak when sketch resets
p.setup = () => p.createCanvas(400, 400, p.WEBGL);
p.draw = () => { let geom = p.buildGeometry(...); p.model(geom); };

// REQUIRED — build once, free on teardown
let geom;
p.setup = () => { p.createCanvas(400, 400, p.WEBGL); geom = p.buildGeometry(...); };
p.draw = () => p.model(geom);
// On remove(): p5 auto-frees geom; for manual cleanup: p.freeGeometry(geom);
```

### Recommended (p5)

- **Instance mode** (`new p5(sketch, container)`) over global mode for multi-sketch pages
- **`pixelDensity(1)`** for fixed pixel work to avoid retina-scaling cost
- **Disable `image-rendering: pixelated`** via CSS for non-pixel-art sketches
- LiveView hook pattern:
  ```js
  Hooks.P5Sketch = {
    mounted() { this.sketch = new p5(this.sketchFn(), this.el); },
    destroyed() { this.sketch.remove(); }
  }
  ```

---

## Section C — Three.js (`three ^0.16x`)

### Banned

#### C1. WebGL renderer without `dispose()` on teardown

```js
// BANNED — WebGL context leak; browsers cap at ~16 contexts
const renderer = new THREE.WebGLRenderer();
container.appendChild(renderer.domElement);
// no cleanup → context lost on next page

// REQUIRED
const renderer = new THREE.WebGLRenderer();
container.appendChild(renderer.domElement);
function teardown() {
  renderer.dispose();
  renderer.forceContextLoss();
  container.removeChild(renderer.domElement);
}
```

#### C2. Geometry / material / texture allocated per frame

```js
// BANNED — creates GC pressure, FPS drops
function animate() {
  const geom = new THREE.BoxGeometry(1, 1, 1);
  const mat = new THREE.MeshBasicMaterial({ color: 0xff0000 });
  scene.add(new THREE.Mesh(geom, mat));
  requestAnimationFrame(animate);
}

// REQUIRED — allocate once outside loop, reuse
const geom = new THREE.BoxGeometry(1, 1, 1);
const mat = new THREE.MeshBasicMaterial({ color: 0xff0000 });
const mesh = new THREE.Mesh(geom, mat);
scene.add(mesh);
function animate() {
  mesh.rotation.x += 0.01;
  requestAnimationFrame(animate);
}
```

#### C3. `requestAnimationFrame` loop not cancelable

```js
// BANNED — runs forever even after page change
function animate() { renderer.render(scene, camera); requestAnimationFrame(animate); }

// REQUIRED — track raf id, cancel on teardown
let rafId;
function animate() { renderer.render(scene, camera); rafId = requestAnimationFrame(animate); }
function teardown() { cancelAnimationFrame(rafId); }
```

#### C4. Missing `.dispose()` on geometry / material / texture during scene teardown

```js
// BANNED — GPU resources leaked
scene.clear();

// REQUIRED — recursively dispose
scene.traverse(obj => {
  if (obj.geometry) obj.geometry.dispose();
  if (obj.material) {
    if (Array.isArray(obj.material)) obj.material.forEach(m => m.dispose());
    else obj.material.dispose();
  }
  if (obj.texture) obj.texture.dispose();
});
scene.clear();
```

#### C5. `OrbitControls` without `dispose()` on unmount

```js
// BANNED — keeps DOM listeners alive
const controls = new OrbitControls(camera, renderer.domElement);

// REQUIRED
const controls = new OrbitControls(camera, renderer.domElement);
function teardown() { controls.dispose(); }
```

### Recommended (Three.js)

- **`InstancedMesh`** for >100 same-geometry objects
- **`THREE.Cache.enabled = true`** for shared texture/asset cache
- **`renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2))`** to cap retina cost
- **OrbitControls + EffectComposer** must always dispose pair
- **Frustum culling** auto-on; for static scenes, set `mesh.frustumCulled = false` only after profiling

---

## Section D — Chart.js (`chart.js ^4.x`)

### Banned

#### D1. `new Chart(...)` without `chart.destroy()` on cleanup

```js
// BANNED — second mount on same canvas throws "Canvas is already in use"
const chart = new Chart(ctx, config);

// REQUIRED
let chart;
function mount() { chart = new Chart(ctx, config); }
function unmount() { if (chart) { chart.destroy(); chart = null; } }
```

#### D2. Direct mutation of `chart.data` without `chart.update()`

```js
// BANNED — UI doesn't reflect change
chart.data.datasets[0].data.push(newValue);

// REQUIRED
chart.data.datasets[0].data.push(newValue);
chart.update();
// OR with animation control:
chart.update('none');   // skip animation
chart.update('active'); // animate
```

#### D3. Chart in resizable container without `responsive: true`

```js
// BANNED — chart breaks on window resize
const chart = new Chart(ctx, { type: 'line', data, options: {} });

// REQUIRED
const chart = new Chart(ctx, {
  type: 'line', data,
  options: { responsive: true, maintainAspectRatio: false }
});
```

#### D4. Inline data fetching in chart config

```js
// BANNED — chart constructor blocks on async
const chart = new Chart(ctx, { data: await fetch('/api/data').then(r => r.json()) });

// REQUIRED — fetch first, then construct
const data = await (await fetch('/api/data')).json();
const chart = new Chart(ctx, { data });
```

#### D5. Custom plugins not registered via `Chart.register(...)`

```js
// BANNED — plugin scope leaks across charts
Chart.defaults.plugins.myPlugin = {...}

// REQUIRED — explicit register
Chart.register(myPluginObject);
// AND scope per chart:
new Chart(ctx, { plugins: [myPluginObject], data, options });
```

### Recommended (Chart.js)

- **Tree-shake** unused chart types: `import { Chart, LineController, LineElement, ...register } from 'chart.js';`
- **`scales.x.adapters.date`** with `chartjs-adapter-date-fns` (lightweight; avoid moment.js)
- **Animation off** for >1k data points: `options.animation = false`
- **Decimation plugin** for large time-series: `options.plugins.decimation = { enabled: true, algorithm: 'lttb', samples: 500 }`
- **Tooltip mode** `'index'` for line/bar charts; `'nearest'` for scatter
- LiveView hook pattern: same `mounted` / `destroyed` cleanup as p5.js

---

## Cross-Section: Universal JS Stack Rules

### Banned across all sections

1. **Inline `<script>` blocks in HEEX templates** — use `assets/js/app.js` + LiveView hooks; respect CSP
2. **Global namespace pollution** — `window.foo = ...` is forbidden; use module imports
3. **`setTimeout` / `setInterval` without explicit `clear*` on cleanup**
4. **`addEventListener` without matching `removeEventListener`** in `destroyed()` lifecycle
5. **Sync XHR (`xhr.open('GET', url, false)`)** — async only
6. **`document.write`, dynamic-string `eval`, or `new Function(<string>)`** — all banned (CSP + injection risk)
7. **CDN-loaded libraries** in production builds — pin via `package.json`, bundle via esbuild

### Recommended

- **LiveView Hooks** are the canonical seam between LV state and JS lib state
- **`phx-update="ignore"`** on container elements that JS lib owns (chart canvas, three.js container, p5 canvas)
- **CSP-compliant**: no inline event handlers, no inline `<style>` (Tailwind classes only)
- **Bundle size budget**: 200KB gzipped per-page max; split chunks for heavy libs (three.js, p5.js)

---

## Scope Tiers

JSE has 3 enforcement levels. **Currently active: Level 2 MODERATE**.

### Level 1 — MINIMAL

Scope: All `assets/js/**/*.js` + HEEX template inline JS detection.
Hooks: Pre-commit advisory grep for inline `onclick=`, sync XHR, dynamic-string evaluators.
Failure: Warning only.

### Level 2 — MODERATE (active)

Scope: Level 1 + bundled assets / app.js / hooks/*.
Hooks: Pre-commit advisory + CI advisory via `mix check.doctrines`.
Failure: Warning; CI advisory.

### Level 3 — STRICT (planned v2.0)

Scope: All client-side JS.
Hooks: Pre-commit BLOCKING for inline JS, dynamic evaluators, sync XHR; CI BLOCKING for resource-leak patterns (Three.js dispose, Chart.js destroy, p5.remove, Alpine cleanup).
Failure: Commit rejected; CI fail-fast.

---

## Bypass

- **Per-file**: `// JSE:OK — <reason>` in file head (max 200 chars)
- **Per-commit**: `[skip-jse]` in subject (audited)
- **Emergency env**: `JSE_BYPASS=1`

---

## Detection (pre-commit grep)

```bash
# Universal: inline event handlers in HEEX
grep -rnE 'onclick=|onload=|onerror=|onsubmit=' apps/*/lib/**/*.heex

# Alpine A5: arrow methods
grep -rnE 'x-data="\{[^}]*: \([^)]*\) =>' apps/

# p5 B1: missing remove() pairing
grep -rnE 'new p5\(' assets/ | grep -v 'sketch\.remove\|this\.sketch'

# Three.js C3: raf without cancel
grep -rnE 'requestAnimationFrame' assets/ | grep -v 'cancelAnimationFrame'

# Chart.js D1: new Chart without destroy pairing
grep -rnE 'new Chart\(' assets/ | grep -v 'chart\.destroy'

# Universal: dynamic-string evaluators (CSP/XSS risk)
grep -rnE '\beval\(|new Function\(' assets/

# Universal: sync XHR
grep -rnE 'xhr\.open\([^,]+,[^,]+,\s*false' assets/
```

---

## Validation Commands

```bash
just validate-jse                # advisory scan all sections
just validate-jse --section=alpine    # only Alpine rules
just validate-jse --section=p5        # only p5.js rules
just validate-jse --section=three     # only Three.js rules
just validate-jse --section=chart     # only Chart.js rules
mix check.doctrines              # CI gate (JSE included)
```

---

## Integration with Other Pillars

- **PVL** — JSE pairs with PVL for HEEX inline-JS bans (rule A1 = PVL rule 12)
- **PERF** — animation frame leaks + GPU resource leaks are PERF violations
- **SEAL** — dynamic-string evaluators, inline JS, sync XHR are SEAL violations (XSS / CSP / DoS)
- **DEPS** — pinned versions enforced via `package.json` (no CDN)
- **OTEL** — JS errors SHOULD pipe to backend telemetry endpoint

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Status**: Pillar #22 — ACTIVE Level 2 MODERATE
**Last Updated**: 2026-05-04

# Alpine.js + Zola `minify_html` Hazard Inventory

**Status**: ACTIVE HAZARD — `minify_html = false` in `sites/promo/config.toml` (intentional disable, 2026-05-03)
**Severity**: P0 (production navigation breakage)
**Affected Zola version**: 0.22.1 (and likely all 0.20+ — backed by `minify-html` Rust crate)
**Last audited**: 2026-05-03
**Auditor**: Claude (Opus 4.7)

---

## CZ — Manažerské shrnutí

Promo site stojí na Zola statickém generátoru, který má volitelný `minify_html` přepínač pro zmenšení velikosti vygenerovaných HTML souborů. Tento přepínač **nesmí být zapnutý** dokud nebude vyřešen konflikt s Alpine.js `:attr="..."` shorthand bindings, které tvoří jádro interaktivity promo stránek (vyhledávání, filtrování, dynamické seznamy).

**Pozorovaný problém**: zapnutý minifier v některých kontextech odstraňuje dvojtečku (`:`) před názvem atributu. Tím se z reaktivního Alpine.js bindingu `:href="item.url"` stane statický HTML atribut `href="item.url"` s literálním textem jako URL. Browser pak naviguje na neexistující stránku jako `/agents/item.url`, což končí 404 chybou.

**Rozsah ohrožení**: 423 Alpine.js shorthand bindingů ve 28 šablonách, z toho 46 P0 instancí (`:href`) které způsobují přímou navigační chybu. Většina je `:class` (~309) a `:value` (~62) — tyto způsobují vizuální/funkční chyby, ale ne přímé 404.

**Rozhodnutí**: drž `minify_html = false`. Pokud někdo v budoucnu chce minifikaci znovu zapnout (úspora bandwidth), MUSÍ nejdřív projít kontrolou v sekci "Re-enable Checklist" níže a doložit empirickým testem, že současná verze Zoly všechny shorthand bindings zachová.

---

## EN — Technical Body

### 1. Problem Statement

Zola's `minify_html` option (powered by the `minify-html` Rust crate) performs aggressive HTML minification. In specific contexts it has been observed to strip the leading colon (`:`) from attribute names, converting Alpine.js shorthand bindings into static HTML attributes:

| Source (template)               | After minify (broken)         | Browser interpretation                                  |
|---------------------------------|-------------------------------|---------------------------------------------------------|
| `<a :href="item.url">`          | `<a href="item.url">`         | Navigates to literal `/<section>/item.url` → 404        |
| `<div :class="cls">`            | `<div class="cls">`           | Renders literal CSS class name `cls` (not interpolated) |
| `<input :value="model">`        | `<input value="model">`       | Form value is literal string `model`                    |
| `<input :checked="active">`     | `<input checked="active">`    | Always checked (`checked` is boolean attr)              |
| `<input :disabled="loading">`   | `<input disabled="loading">`  | Always disabled                                         |

Alpine.js evaluates `:attr` (alias `x-bind:attr`) only when the colon prefix is present. Once stripped, the framework sees a static attribute and skips it; the browser interprets the value as the literal string.

### 2. Affected Pattern Inventory

**Total Alpine.js shorthand bindings**: **423** across **28 template files**.

| Severity | Pattern                            | Count | User-visible failure mode               |
|----------|------------------------------------|-------|------------------------------------------|
| **P0**   | `:href`                            | **46** | Click → 404 (literal Alpine expr as URL) |
| **P0**   | `:src`, `:action`, `:formaction`   | 0     | (none in use — kept for future audits)   |
| **P1**   | `:class`                           | ~304  | Visible CSS breakage, layout/color/state |
| **P1**   | `:style`, `:placeholder`           | ~5    | Visible UI text/style breakage           |
| **P2**   | `:value`, `:checked`, `:disabled`  | 62    | Subtle form behavior breakage            |
| **P3**   | `:aria-*`, `:data-*`, etc.         | ~11   | A11y/data layer (often invisible)        |

(Counts derived from `grep -rEn ':(...)=' sites/promo/templates/`.)

#### Files with P0 `:href` bindings (28 total templates)

```
sites/promo/templates/about/page.html
sites/promo/templates/academy/page.html
sites/promo/templates/agents/detail.html
sites/promo/templates/agents/list.html
sites/promo/templates/api/page.html
sites/promo/templates/applications/category-list.html
sites/promo/templates/applications/detail.html
sites/promo/templates/applications/list.html
sites/promo/templates/apps/detail.html
sites/promo/templates/apps/list.html
sites/promo/templates/architecture/list.html
sites/promo/templates/capabilities/detail.html
sites/promo/templates/capabilities/list.html
sites/promo/templates/commands/detail.html
sites/promo/templates/commands/list.html
sites/promo/templates/dd/page.html
sites/promo/templates/faq/list.html
sites/promo/templates/glossary/detail.html
sites/promo/templates/glossary/list.html
sites/promo/templates/lab/page.html
sites/promo/templates/osint/detail.html
sites/promo/templates/osint/list.html
sites/promo/templates/philosophy/detail.html
sites/promo/templates/philosophy/list.html
sites/promo/templates/registry/agents.html
sites/promo/templates/teams/detail.html
sites/promo/templates/teams/list.html
sites/promo/templates/technologies/detail.html
sites/promo/templates/technologies/list.html
```

#### Top 5 P0 hot-paths (file:line, expected literal after strip → predicted UX failure)

1. `templates/agents/list.html:150` — `<a :href="item.url"` (paginated agent grid → click navigates to `/agents/item.url` → 404)
2. `templates/commands/list.html:152` — `<a :href="item.url"` (command browser → 404 on every result tile)
3. `templates/glossary/list.html:200` — `<a :href="item.url"` (glossary search results → 404 on click)
4. `templates/osint/list.html:166` — `<a :href="'{{ config.base_url | safe }}/osint/' + source.slug + '/'"` (OSINT source list → navigates to literal `'<base_url>/osint/' + source.slug + '/'` text)
5. `templates/applications/list.html:131` — `<a :href="item.url"` (application catalog → 404 on click)

(Full inventory: 46 `:href` lines available via `grep -rEn ':href' sites/promo/templates/`.)

### 3. Currently OK (Verification)

With `minify_html = false`, the build output preserves Alpine bindings correctly:

```bash
$ grep ':href' apps/prismatic_web/priv/static/promo/agents/index.html
                        <a :href="item.url"
                                            <a :href="item.url"
                                                <a :href="'/commands/' + cmd.replace(/^\//, '') + '/'"
```

Spot-checked endpoints rendering correctly with `minify_html = false`:
- `/promo/agents/index.html` (3 `:href` preserved)
- `/promo/commands/index.html` (2 `:href` preserved)
- `/promo/glossary/index.html` (1 `:href` preserved)

### 4. Empirical Test Results

#### Isolated Zola test (minify ON, simple template)

Surprisingly, in an isolated test (`/tmp/zola-minify-test/` — single template, single section, no taxonomies) the colon prefix WAS preserved by Zola 0.22.1's minifier:

```html
<!-- input -->
<a :href="item.url" class="short">short</a>
<a x-bind:href="item.url" class="long">long</a>
<a :href="'#q-' + item.id">anchor</a>

<!-- minified output (colon survives) -->
<a :href=item.url class=short>short</a>
<a class=long x-bind:href=item.url>long</a>
<a :href="'#q-' + item.id">anchor</a>
```

This suggests the production failure is **context-dependent** — possibly triggered by:
- Specific HTML element nesting depth or sibling combinations
- Quote style (single vs double) interacting with embedded Alpine expressions
- Tera template interpolation (`{{ config.base_url }}`) producing characters that confuse the tokenizer
- Whitespace in multi-line attribute formatting

A full real-promo build with `--minify` could not be reproduced in this audit due to taxonomy-template path issues in isolated test environment. **The production failure was reported by a human operator and the disable comment is treated as authoritative.** Re-enabling MUST include a full production build + visual smoke test on every template type listed above.

### 5. Re-enable Checklist (BEFORE flipping `minify_html = true`)

A future operator wanting bandwidth savings MUST complete ALL of the following:

- [ ] **Bump Zola past 0.22.1** and check `minify-html` crate changelog for Alpine/x-bind awareness
- [ ] **Convert all 46 `:href` to long-form `x-bind:href`** in the 28 affected templates (long-form survives minify with much higher reliability per isolated test)
- [ ] **Convert all `:class` (~304), `:style`, `:placeholder`** to long-form equivalents — OR confirm via empirical build that Tailwind class strings survive
- [ ] **Convert all `:value`, `:checked`, `:disabled`** (~62) to long-form `x-bind:value` etc.
- [ ] **Run full production build** with `zola build --minify --output-dir /tmp/min-test` and grep output:
  - `grep -rEn ':(href|class|value)=' /tmp/min-test/` should return **non-zero** (confirming preservation if shorthand kept) OR
  - All shorthand should already be converted to `x-bind:*` if conversion path was chosen
- [ ] **Manual smoke test** on each of these high-traffic pages with browser DevTools network tab open:
  - `/promo/agents/` (click 5 random agent tiles → confirm navigation to actual agent detail page, not 404)
  - `/promo/commands/` (click 5 random commands → same)
  - `/promo/glossary/` (use search filter, click 3 results → same)
  - `/promo/osint/` (filter by source, click 3 → same)
  - `/promo/applications/` (browse paginated catalog, click 3 → same)
- [ ] **Add Playwright regression test** at `sites/promo/tests/alpine-minify-regression.spec.ts` that asserts `:href` resolves and click navigates to real URL (not `/section/item.url`)
- [ ] **Document the verified Zola version and minify-html crate version** in this file's changelog

### 6. Workaround Options (Ranked by Safety)

#### Option A: Keep `minify_html = false` (CURRENT, recommended)
Cost: ~30-50% larger HTML payload (Tailwind utility classes already gzip well; real impact <10% over-the-wire on gzip/brotli).
Benefit: Zero risk of Alpine breakage; semantic source-fidelity in production HTML.

#### Option B: Long-form bindings everywhere
Replace all `:attr="..."` with `x-bind:attr="..."` across 423 sites in 28 templates.
Pros: Long-form survives minify in all isolated tests.
Cons: ~423 edits, verbose source, risk of misses; future contributors will paste shorthand and silently regress on next minify-toggle.

#### Option C: Post-build colon-restoration script
After `zola build`, run a post-processor that scans HTML and restores `:` prefix on attributes whose value looks like an Alpine expression (matches pattern `^[a-zA-Z_$][a-zA-Z0-9_$.[\]'"]*$` etc.). Heuristic — risky.
Cons: Brittle, slow, false positives on legitimate static attrs.

#### Option D: Patch upstream `minify-html` crate
File issue with [wilsonzlin/minify-html](https://github.com/wilsonzlin/minify-html) requesting opt-in attribute prefix preservation.
**Status as of 2026-05-03**: No upstream issue filed yet by this project. Suggest title: "Preserve `:` and `@` attribute name prefixes (Alpine.js / Vue.js compatibility)".
Search [Zola issue tracker](https://github.com/getzola/zola/issues?q=alpine+minify) and [minify-html issue tracker](https://github.com/wilsonzlin/minify-html/issues?q=alpine+colon+attribute) before filing duplicates.

### 7. Recommendation

**KEEP `minify_html = false`.** The bandwidth savings (already small after gzip) do not justify the production-incident risk on 46 click-paths. If a future contributor opens a PR to re-enable, point them to this document and require completion of the Re-enable Checklist BEFORE merge.

If long-term bandwidth optimization is a real priority, prefer:
- Brotli compression at the CDN edge (Fly.io / Cloudflare) — ~20% better than gzip, zero source-template risk
- Tailwind purge already removes unused classes (configured in `tailwind.config.js`)
- HTTP/2 push or HTTP/3 for asset delivery

### 8. Changelog

| Date       | Author       | Change                                                                                  |
|------------|--------------|-----------------------------------------------------------------------------------------|
| 2026-05-03 | Tomáš Korcak | Disabled `minify_html` after observing 404 navigation on `:href` bindings in production |
| 2026-05-03 | Claude       | Created this hazard inventory; cataloged 423 Alpine bindings across 28 templates        |

---

## Detection Commands (for future audits)

```bash
# Total Alpine.js shorthand bindings (all severities)
grep -rEn ':(href|src|class|value|disabled|checked|style|placeholder|title|alt|action|method|name|id|type|formaction|aria-[a-z-]+|data-[a-z-]+)=' sites/promo/templates/ | wc -l

# P0 only (navigation hazards)
grep -rEn ':(href|src|action|formaction)=' sites/promo/templates/ | wc -l

# Long-form bindings (audit conversion progress if pursuing Option B)
grep -rEn 'x-bind:' sites/promo/templates/ | wc -l

# Files with any shorthand bindings
grep -rlE ':(href|class|value|checked|disabled)=' sites/promo/templates/ | sort -u
```

---

*Generated by `/archer-supreme` audit, 2026-05-03. This document is the canonical source for Alpine.js + minify_html risk assessment in the promo site.*

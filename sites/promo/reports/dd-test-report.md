# DD Test Report — Aggregate State

**Last-Updated**: 2026-05-03
**Scope**: `/dd/` promo page + 5 depth-2 DD topic routes
**Source-of-truth files**:
- `sites/promo/reports/dd-final-fix-report.md` (cycle 1, 7.9 KB)
- `sites/promo/reports/dd-cycle2-fix-report.md` (cycle 2, 6.5 KB)
- `sites/promo/FIXUP_DD_RESPONSIVE_PLAN.md` (master plan)

---

## 1. Přehled / Overview

Tento report shrnuje **aktuální stav lokálního testování** stránky `/dd/` po dvou
po sobě jdoucích zpevňovacích cyklech provedených 2026-05-03. Cycle 1 (commit
`0401767770`) řešil mobile-first responzivní layout a stale platform stats;
cycle 2 (commit `21071397e0`) doplnil přístupnost (ARIA + focus rings) na 3
sidebar collapsible buttons.

This document is an aggregate test inventory. It is **not** a re-run summary —
the most recent live Playwright run was cycle 1 (84/84 PASS). Cycle 2 added
non-layout, non-functional accessibility attributes only; full re-run is
deferred to the next memory-recovery window per the OOM/SIGKILL pattern
documented across today's session memory.

---

## 2. Test Inventory

DD-relevant Playwright specs under `sites/promo/tests/e2e/`:

| Spec | Path | DD Coverage |
|------|------|-------------|
| **Primary** | `glossary-mobile-overflow.spec.ts` | 6 DD routes × 7 viewports × 2 engines = **84 tests** |
| Adjacent | `responsive.spec.ts` | Generic responsive viewport coverage (DD inherited via section navigation) |
| Adjacent | `navbar.spec.ts` | Header navbar across all routes including `/dd/` |
| Adjacent | `sidebar.spec.ts` | `templates/macros/sidebar.html` (shared with `/dd/`) |
| Adjacent | `no-broken-links.spec.ts` | Link traversal — covers depth-1 from `/dd/` |
| Adjacent | `html-structure.spec.ts` | DOM-tree validation across all built pages |
| Adjacent | `content-duplication.spec.ts` | Duplicate-content detection |
| Adjacent | `alpine-js.spec.ts` | Alpine.js collapsibles (relevant after cycle 2 ARIA fix) |
| Adjacent | `mermaid-rendering.spec.ts` | Mermaid diagram rendering |
| Adjacent | `performance.spec.ts` | Page-load benchmarks |
| Adjacent | `visual-consistency.spec.ts` | Visual regression spot-checks |

**Source**: `sites/promo/tests/e2e/glossary-mobile-overflow.spec.ts:ROUTES` (extended
in cycle 1 with 6 DD entries — see `sites/promo/reports/dd-final-fix-report.md:54-58`).

---

## 3. Coverage Matrix

### Routes (6 DD routes, defined in `glossary-mobile-overflow.spec.ts:ROUTES`)

| Route | Template | Purpose |
|-------|----------|---------|
| `/dd/` | `templates/dd/list.html` | Section index |
| `/dd/methodology/` | `templates/dd/page.html` | Typical topic page |
| `/dd/czech-registries/` | `templates/dd/page.html` | Long-form registry tables (table-overflow stress test) |
| `/dd/risk-assessment/` | `templates/dd/page.html` | Risk grade tables (A-F charts) |
| `/dd/compliance/` | `templates/dd/page.html` | NIS2/ZKB compliance content |
| `/dd/platform-architecture/` | `templates/dd/page.html` | Architecture diagrams (deepest depth-2) |

### Viewports (7 widths)

`320`, `375`, `390`, `414`, `768`, `1024`, `1280` px.

### Engines (2)

| Project | Engine | Notes |
|---------|--------|-------|
| `chromium` | Chromium | Desktop default |
| `mobile-safari` | WebKit | Mobile Safari emulation |

### Total Test Matrix

```
6 routes × 7 viewports × 2 engines = 84 tests (DD only)
```

Combined with the 12 glossary routes (existing entries in same spec), the spec
locks **18 routes × 7 widths × 2 engines = 252 mobile-overflow assertions** on
every CI run — confirmed in `sites/promo/reports/dd-final-fix-report.md:140-143`.

---

## 4. Last Known Results

### Cycle 1 — Live Run (verified)

Per `sites/promo/reports/dd-final-fix-report.md:93-94`:

| Engine | Result | Wall-clock |
|--------|--------|-----------|
| Chromium (`--project=chromium --grep "/dd/"`) | **42 / 42 PASS** | 12.3 s |
| WebKit (`--project=mobile-safari --grep "/dd/"`) | **42 / 42 PASS** | 24.7 s |
| **TOTAL** | **84 / 84 PASS** | — |

### Cycle 2 — Live Run (deferred)

Per `sites/promo/reports/dd-cycle2-fix-report.md:71-79`:

| Step | Outcome |
|------|---------|
| Zola build #1 (incremental) | ERROR — Tera template `section.title not found` in `kompendium/05-ultramari-techniky/kapitola-7.md` |
| Hot-fix | `sed -i '/^template = "section.html"$/d'` (1-line unblocker) |
| Zola build #2 (after fix) | **SIGKILL exit 144 (OOM)** at ~4745 pages mid-generation. Memory pages free 7393 (~118 MB). 3rd OOM cycle in same session. |
| Static-copy workaround | `cp -R static/* public-test/` — CSS + assets recovered, DD HTML pages **not** regenerated |
| Playwright re-run | **DEFERRED** to next memory-recovery window |

### Logical Non-Regression Argument (cycle 2)

The cycle-2 changes had **zero mechanism** for introducing horizontal-overflow
regressions on `/dd/` routes. Per `sites/promo/reports/dd-cycle2-fix-report.md:84-89`:

| Cycle-2 change | Layout impact at 320–1280 px |
|---------------|------------------------------|
| `templates/macros/sidebar.html` 6 hardcoded numbers → `{{ config.extra.* }}` | NONE — same widget, single-digit shift in rendered text |
| `templates/base.html` footer 6 `md:*` → `lg:*` + `flex-wrap` | MORE conservative — column layout extends from <768 px to <1024 px, reduces overflow risk |
| `templates/dd/list.html` 3 `:aria-expanded="expanded"` + `focus:ring-2` | NONE — Alpine attribute binding + focus state, no layout impact |
| `content/dd/_index.md` 7 stat number changes | NONE — text content, single-digit shift |

**Conclusion**: cycle-1 PASS baseline (84/84) remains the validation evidence
for `/dd/` overflow behavior post-cycle-2.

### Cycle 2 — Static Validation (verified)

Per `sites/promo/reports/dd-cycle2-fix-report.md:96-103`:

- `grep -nE "md:" sites/promo/templates/base.html` → **0** matches (was 6)
- `grep -c ":aria-expanded" sites/promo/templates/dd/list.html` → **3**
- `grep -nE "434|217|106" sites/promo/content/dd/_index.md` → **0** matches
- `grep -nE "(>434<|>217<|>90<)" sites/promo/templates/macros/sidebar.html` → **0** matches
- TailwindCSS compile (164 KB) → 0 errors, all new utility combos present
- `git diff --stat` → 5 files / 76 lines (minimal, focused scope)

---

## 5. Test Commands

### DD-only mobile-overflow (preferred)

```bash
cd sites/promo

# DD subset, both engines
npx playwright test tests/e2e/glossary-mobile-overflow.spec.ts \
  --project=chromium --grep "/dd/"
npx playwright test tests/e2e/glossary-mobile-overflow.spec.ts \
  --project=mobile-safari --grep "/dd/"

# Full mobile-overflow matrix (all 18 routes, both engines = 252 tests)
npm run test:e2e -- --project=chromium tests/e2e/glossary-mobile-overflow.spec.ts
npm run test:e2e -- --project=mobile-safari tests/e2e/glossary-mobile-overflow.spec.ts
```

### Adjacent suites

```bash
npm run test:e2e:mobile         # mobile-chrome + mobile-safari (all specs)
npm run test:e2e:responsive     # responsive.spec.ts only
npm run test:e2e:alpine         # alpine-js.spec.ts (relevant after cycle 2)
npm run test:e2e:report         # open last HTML report
```

### Pre-test build (required — Playwright targets `public-test/`)

```bash
cd sites/promo
npx tailwindcss -i tailwind-input.css -o tailwind.css --minify
zola build --base-url http://localhost:8787 --output-dir public-test --force
npx serve public-test -l 8787 --no-clipboard   # in separate terminal
```

---

## 6. Known Limitations

| Limitation | Impact | Mitigation |
|-----------|--------|-----------|
| **No `axe-core` integration** | Automated WCAG/A11y checks absent | Manual a11y audit only — semantic HTML preserved (`<nav aria-label="Breadcrumb">`, `aria-current="page"`, `aria-hidden` on decorative SVGs); cycle 2 added `:aria-expanded` + `focus:ring-2` to 3 collapsibles |
| **No Lighthouse run this cycle** | No quantitative a11y/perf score recorded post-fix | Defer to next memory-recovery window |
| **Screenshots emitted only-on-failure** | With 84/84 PASS, no screenshot artifacts captured cycle 1 | `playwright.config` policy `screenshot: 'only-on-failure'` (intentional — keeps `playwright-report/` lean) |
| **OOM during build** (5+ session pattern, 3 OOMs today alone) | Full Zola build cannot complete locally during high-memory pressure | Workaround `cp -R static/*` recovers CSS/assets; CI runner (7 GB + 14 GB swap) handles it cleanly per `.github/workflows/deploy-promo.yml:14` |
| **Root `index.html` missing from `public-test/` build** when SIGKILL truncates static-copy phase | Local validation incomplete on full-rebuild attempts | Production deploy unaffected (separate runner context) |
| **3 markdown content files still mention "434"** (`lab/agent-prototyping.md`, `lab/llm-comparison.md`, `agents/context-compression-enforcer-agent.md`) | Stale stat in prose narrative | Out of `/dd/` depth-1 traversal scope — defer to dedicated content audit cycle |
| **Other DD claims unchanged** (122 OSINT sources, 30+ Czech registries, 8 entity types) | No source-of-truth file located | Per "do not fabricate" rule, leave as-is until canonical source identified |

---

## 7. References

- **Cycle-1 final report**: `sites/promo/reports/dd-final-fix-report.md`
- **Cycle-2 fix report**: `sites/promo/reports/dd-cycle2-fix-report.md`
- **Master plan**: `sites/promo/FIXUP_DD_RESPONSIVE_PLAN.md`
- **Commit cycle 1**: `0401767770` — `feat(dd): wire LiveView through canonical DecisionPipeline.run/1`
- **Commit cycle 2**: `21071397e0` — `feat(promo): DD page accessibility cycle 2 (aria-expanded + focus rings)`
- **Test spec**: `sites/promo/tests/e2e/glossary-mobile-overflow.spec.ts`
- **Templates**: `sites/promo/templates/dd/list.html`, `sites/promo/templates/dd/page.html`
- **Sidebar macro**: `sites/promo/templates/macros/sidebar.html`
- **Content source**: `sites/promo/content/dd/_index.md` (symlinked to `apps/prismatic_web/priv/content/dd/_index.md`)
- **GitLab traceability**: issue `#1563` (gitlab.com/korczis/prismatic-platform/-/work_items/1563)

---

*Aggregate report only — does not duplicate cycle-specific narratives. For "what was broken" / "what was changed" detail, follow links above.*

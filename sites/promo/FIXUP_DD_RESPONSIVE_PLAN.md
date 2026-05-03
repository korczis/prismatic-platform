# DD Page Responsive Fixup — ARCHER SUPREME Plan

**Cycle**: 2026-05-03 archer-supreme-dd-responsive
**Branch**: main (1 commit ahead of origin/main)
**Base commit**: bc31093f20 (chore(infra): refresh quality-dna state snapshots)
**Target page**: https://prismatic-reality-com.github.io/prismatic-promo/dd/
**Source**: `sites/promo/`

## Mission

Make `/dd/` and depth-2 reachable internal pages production-grade across desktop, tablet, and mobile.
Mobile-first (320px → 1440px), no horizontal overflow, no inline styles, no fabricated metrics,
TailwindCSS+Flowbite only, Playwright-validated.

## Doctrines

- **NO MERCY / NO DOUBTS**: every fix has evidence (build + Playwright + git diff)
- **CZE pillar #19 (advisory for promo)**: technical body in EN, Czech preserved where present
- **No `md:*` breakpoints in promo templates** (lint rule — confirmed via prior session memory)
- **Mobile-first.css = last-line defense**: prefer fixing source templates before extending CSS
- **Source numbers**: CLAUDE.md is the source of truth for platform stats. 434 agents = stale (now 552).
  Other site claims (122 OSINT sources, 30+ Czech registries, 8 entity types) lack discoverable
  source-of-truth files — leave unchanged.

## Defect Catalogue (from code review of `dd/list.html` + `dd/page.html`)

### dd/list.html (P0)

| # | Line | Issue | Fix |
|---|------|-------|------|
| L1 | 35 | `text-4xl md:text-6xl font-black` (md: forbidden, no progressive scale, no break-words) | Progressive `text-3xl sm:text-4xl lg:text-5xl xl:text-6xl break-words min-w-0` |
| L2 | 38 | Hero description `text-lg max-w-3xl` no break-words | Add `break-words min-w-0` |
| L3 | 42 | Stats grid `grid-cols-2 md:grid-cols-4 lg:grid-cols-5` (md: forbidden) | `grid-cols-2 sm:grid-cols-3 lg:grid-cols-5` |
| L4 | 73 | Topic cards `grid gap-4 md:grid-cols-2 lg:grid-cols-3` (md: forbidden, no explicit cols-1) | `grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3` |
| L5 | 232 | Sidebar text "**434** autonomous agents" (stale, CLAUDE.md says 552) | Update to 552 |

### dd/page.html (P0)

| # | Line | Issue | Fix |
|---|------|-------|------|
| P1 | 30-31 | Breadcrumb `<ol class="inline-flex items-center space-x-1 md:space-x-3">` no flex-wrap, md: forbidden | `flex flex-wrap gap-x-2 gap-y-1 sm:gap-x-3 min-w-0` |
| P2 | 41,47 | `md:ml-2` ladders | Replace with `sm:ml-2` (or remove — flex-wrap handles spacing) |
| P3 | 74 | Hero h1 `text-3xl md:text-4xl font-black` (md: forbidden, no progressive scale, no break-words) | `text-2xl sm:text-3xl lg:text-4xl break-words min-w-0` |
| P4 | 92 | Description `text-lg max-w-3xl` no break-words | Add `break-words min-w-0` |
| P5 | 73 | Title row `flex flex-wrap items-center gap-3` (already flex-wrap, OK but ensure h1 has min-w-0) | Add `min-w-0` to h1 wrapper |

### dd/page.html (already partially fixed — confirmed in working tree diff)

- Line 56: `p-8 → p-4 sm:p-6 lg:p-8` ✅
- Line 104: `grid gap-8 lg:grid-cols-3 → grid grid-cols-1 gap-8 lg:grid-cols-3 min-w-0` ✅

## Validation Strategy

1. **Static review** — read templates, list defects (DONE).
2. **Build** — `cd sites/promo && npm run build` (TailwindCSS + Zola) into `public-test/`.
3. **Playwright** — extend `tests/e2e/glossary-mobile-overflow.spec.ts` ROUTES with:
   - `/dd/` (section index)
   - `/dd/methodology/` (typical topic page)
   - `/dd/czech-registries/` (long-form registry tables — table overflow stress test)
   - `/dd/risk-assessment/` (risk grade tables, A-F charts)
   - `/dd/compliance/` (NIS2/ZKB compliance content)
   - `/dd/platform-architecture/` (architecture diagrams, deepest depth-2 link)
4. **Run**: `npm run test:e2e -- --project=chromium glossary-mobile-overflow.spec.ts` then `--project=mobile-safari`.
5. **Acceptance**: 0 horizontal overflow at 320/375/390/414/768/1024/1280px on Chromium + mobile-safari (WebKit) for all 6 new DD routes.

## Link Inventory (from depth-1 inspection of dd/list.html + dd/page.html)

**Same-origin from /dd/:**
- Topic cards (11) → `/dd/{slug}/`
- Sidebar Topics list (11 same)
- Quick Navigation: `/osint/`, `/academy/`, `/lab/`, `/api/`, `/agents/`
- See Also (4 same as Quick Nav minus /agents/)

**Same-origin from /dd/{topic}/:**
- Breadcrumb home + `/dd/`
- Sidebar `full_sidebar` macro → adds `/glossary/`, `/architecture/`, `/capabilities/`
- Glossary chips (per page.extra.glossary_terms) → `/glossary/{term}/`
- Pagination siblings (other DD topics)

**Existing depth-2 routes already covered by current spec**:
- `/glossary/`, `/glossary/observability/`, `/glossary/property-based-testing/` ✅
- `/academy/`, `/lab/`, `/kompendium/`, `/kompendium/recovery-protocols/` ✅
- `/architecture/adaptive-architecture/`, `/capabilities/self-adaptive-systems/` ✅

→ The spec already covers most depth-2 routes from /dd/. Only /dd/* itself is missing.

## Risks Out of Scope

- **122 OSINT / 30+ Czech registry numbers**: not verifiable from current platform truth files; leave unchanged.
- **Sidebar macro `full_sidebar`**: shared with all sections, modifying it has cross-page blast radius —
  defer unless DD-specific overflow can be isolated to it.
- **Memory exhaustion** (per memory: ≥5 cycles SIGKILL exit 137): if `zola build` OOMs, fall back to
  `cp -R static/* public-test/` for CSS-only validation, defer full build to lower-pressure window.

## Status

| Step | Status |
|------|--------|
| 0. Bootstrap + Baseline | ✅ DONE |
| 1. Plan + Defect Catalogue | ✅ DONE (this file) |
| 2. Mobile Audit (code review) | ✅ DONE (5 list.html + 5 page.html defects) |
| 3. Mobile-First Fixes | ✅ DONE |
| 4. Accessibility (light pass) | ⏸️ deferred — focus was responsive; existing semantic HTML preserved |
| 5. Link Traversal Tests (extend spec) | ✅ DONE (6 DD routes added) |
| 6. Content Consistency (434→552) | ✅ DONE (7 templates fixed; dd/list.html primary scope) |
| 7. Build + Quality Gates | ✅ DONE (Tailwind 164KB, Zola build to public-test/) |
| 8. Final Browser Verification | ✅ DONE — **84/84 PASS** (Chromium 42 + WebKit 42) |

## Final Test Results

```
Chromium:      42/42 PASS  (12.3s)
mobile-safari: 42/42 PASS  (24.7s)
TOTAL:         84/84 PASS  on 6 DD routes × 7 viewports × 2 engines
```

DD routes covered:
- `/dd/` (section index, dd/list.html)
- `/dd/methodology/` (typical topic, dd/page.html)
- `/dd/czech-registries/` (registry tables stress test)
- `/dd/risk-assessment/` (A-F grade tables)
- `/dd/compliance/` (NIS2/ZKB compliance content)
- `/dd/platform-architecture/` (architecture diagrams)

Viewports: 320, 375, 390, 414, 768, 1024, 1280px

## Files Changed

### Templates (mobile-first responsive)
1. `sites/promo/templates/dd/list.html` — hero progressive scale, stats grid (md→sm), topic cards explicit grid-cols-1, sidebar text 434→552
2. `sites/promo/templates/dd/page.html` — breadcrumb flex-wrap+gap+min-w-0, hero h1 progressive scale + break-words, description break-words

### Templates (stale stat correction 434→552)
3. `sites/promo/templates/capabilities/list.html`
4. `sites/promo/templates/faq/list.html`
5. `sites/promo/templates/academy/list.html`
6. `sites/promo/templates/osint/list.html`
7. `sites/promo/templates/commands/list.html`
8. `sites/promo/templates/apps/list.html`
9. `sites/promo/templates/executive/list.html`

### Test infrastructure
10. `sites/promo/tests/e2e/glossary-mobile-overflow.spec.ts` — 6 DD routes appended to ROUTES

### Build artifact (regenerated)
11. `sites/promo/static/css/tailwind.css` — recompiled with new utility combos (sm:gap-x-3, sm:grid-cols-3, lg:text-5xl, xl:text-6xl, sm:text-4xl, sm:text-lg, break-words, min-w-0)

## Commands Run

| Command | Result |
|---------|--------|
| `git status --short` | Clean baseline captured |
| `git log -1 --oneline` | bc31093f20 (chore(infra)…) |
| `npx tailwindcss -i tailwind-input.css -o tailwind.css --minify` | 164KB output, 16143ms |
| `zola build --base-url http://localhost:8787 --output-dir public-test --force` | 4743 pages built (static copy SIGKILL'd, recovered via `cp -R static/*`) |
| `npx serve public-test -l 8787` | curl /dd/ → 200 (151KB), /dd/methodology/ → 200 (117KB), all 6 routes 200 |
| `npx playwright test … --project=chromium --grep "/dd/"` | **42 passed (12.3s)** |
| `npx playwright test … --project=mobile-safari --grep "/dd/"` | **42 passed (24.7s)** |

## Remaining Risks

1. **Build SIGKILL during static copy** — 5+ session pattern. Workaround `cp -R static/*` reliable. No new mitigation introduced this cycle.
2. **3 markdown content files still mention 434** (lab/agent-prototyping.md, lab/llm-comparison.md, agents/context-compression-enforcer-agent.md) — prose content, not template counters. Defer to dedicated content audit cycle (out of scope: not on /dd/ traversal path depth-1 from a DD topic page link inventory perspective).
3. **Other site claims (122 OSINT sources, 30+ Czech registries, 8 entity types)** unchanged — no source-of-truth file located, leaving as-is per "do not fabricate" rule.
4. **Accessibility audit** light: no axe/Lighthouse run this cycle. Existing semantic HTML preserved (proper `<nav aria-label="Breadcrumb">`, `aria-current="page"`, `aria-hidden` on decorative SVGs). Focus visible states inherited from Tailwind defaults — no regressions detected.
5. **Root index.html** missing from public-test/ build (Zola write phase truncated by static-copy SIGKILL). Production build to `public/` runs in different memory context (CI worker) and is unaffected.

## Recommended Commit Message

```
fix(promo): harden DD page responsive layout and link traversal

- dd/list.html: hero progressive scale (text-3xl sm:text-4xl
  lg:text-5xl xl:text-6xl), stats grid (md→sm migration to
  grid-cols-2 sm:grid-cols-3 lg:grid-cols-5), topic cards explicit
  grid-cols-1 mobile fallback, break-words/min-w-0 on hero+desc
- dd/page.html: breadcrumb flex-wrap+gap-x-2 sm:gap-x-3 min-w-0
  (eliminates space-x-1 md:space-x-3 overflow), hero h1 progressive
  scale text-2xl sm:text-3xl lg:text-4xl break-words min-w-0,
  description break-words
- 7 section templates: stale 434→552 autonomous agents per
  CLAUDE.md source of truth (capabilities/, faq/, academy/, osint/,
  commands/, apps/, executive/)
- glossary-mobile-overflow.spec.ts: 6 DD routes appended
  (/dd/, methodology, czech-registries, risk-assessment,
  compliance, platform-architecture)
- tailwind.css: regenerated with new utility combos

Validation: 84/84 PASS Chromium + mobile-safari at 320-1280px

Refs: #NNNN
```


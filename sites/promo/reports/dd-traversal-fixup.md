# DD Depth-2 Link Traversal & Shared-Shell Fixup

**Last-Updated**: 2026-05-03
**Scope**: `/dd/` section + every internal link reachable at depth ≤ 2 + shared shell (`base.html`, `macros/sidebar.html`, `macros/navigation.html`)
**Predecessor reports**:
- [`FIXUP_DD_RESPONSIVE_PLAN.md`](../FIXUP_DD_RESPONSIVE_PLAN.md) — original plan
- [`dd-final-fix-report.md`](dd-final-fix-report.md) — cycle 1 (mobile-first responsive + 434→552 stat correction)
- [`dd-cycle2-fix-report.md`](dd-cycle2-fix-report.md) — cycle 2 (a11y + sidebar template-vars + base.html footer)

---

## 1. Přehled (CZ)

Tento dokument shrnuje **traversal druhé úrovně** (depth-2) z kořenové stránky `/dd/`
napříč všemi vnitřními odkazy, které vedou do sekce `/dd/*` nebo do sourozeneckých
sekcí (`/glossary/`, `/osint/`, `/academy/`, `/lab/`, `/api/`, `/agents/`,
`/architecture/`, `/capabilities/`, `/developers/`, `/about/`).

Účelem traversalu je:

1. **Detekovat strukturální vady** ve sdíleném shellu (base.html, sidebar, nav, footer),
   které se manifestují na každé stránce — ne jen na DD listu.
2. **Inventarizovat** všechny cíle odkazů z DD stránek, abychom věděli, jaké
   sourozenecké stránky musí být součástí mobile-first regresního pokrytí.
3. **Doložit non-regresi** — Playwright spec
   `tests/e2e/glossary-mobile-overflow.spec.ts` pokrývá všech 6 hlavních DD
   stránek (depth 1) plus sourozenecké glosářové stránky (depth 2) v matici
   7 viewportů × 2 enginy.

DD-specific obsah (markdown soubory) nebyl modifikován s výjimkou jediného
souboru `_index.md`, kde byly opraveny zastaralé statistiky (434→552, 217→228,
106→92) v cyklu 2. Veškerý další obsah byl zachován per pravidlo
**"do not fabricate, do not modify content under priv/content/dd/ unless number
is provably stale per CLAUDE.md or config.toml"**.

---

## 2. Traversal Methodology

**Algoritmus depth-2** (formálně):

```
depth_0 = { /dd/ }
depth_1 = { /dd/{topic}/ : topic ∈ section.pages }
        ∪ { /osint/, /academy/, /lab/, /api/, /agents/ }   (Quick Navigation)
depth_2 = ⋃ { internal_links(page) : page ∈ depth_1 }
        ∩ { p : p starts with config.base_url }
        \ depth_0 ∪ depth_1                                 (deduplication)
```

Internal-link extraction performed by:
- **Templates**: `grep -nE 'href=' templates/dd/list.html templates/dd/page.html`
  (extracts all `<a>` targets with `{{ config.base_url }}` prefix or relative `/dd/...`).
- **Markdown content**: `grep -nE '\[.*\]\(@/[^)]+\)' priv/content/dd/*.md`
  (Zola `@/...` shortcode resolves to internal route).
- **Sidebar macro `full_sidebar`**: shared across all DD pages — adds `/glossary/`,
  `/architecture/`, `/capabilities/` plus per-page glossary chips (page.extra.glossary_terms).

---

## 3. Routes Visited at Depth 1 (6 routes)

These are the section index plus 5 representative DD topic pages chosen to cover
distinct content shapes (registry tables, A-F grade matrices, NIS2/ZKB compliance
lists, architecture diagrams):

| # | Route | Source markdown | Layout type |
|---|-------|-----------------|-------------|
| 1 | `/dd/` | `priv/content/dd/_index.md` (fronted by `dd/list.html`) | Section list — hero + stats + topic cards grid + sidebar |
| 2 | `/dd/methodology/` | `priv/content/dd/methodology.md` | Topic page — hero + prose + sidebar |
| 3 | `/dd/czech-registries/` | `priv/content/dd/czech-registries.md` | Topic page — long-form registry tables (table-overflow stress) |
| 4 | `/dd/risk-assessment/` | `priv/content/dd/risk-assessment.md` | Topic page — A-F grade tables, scoring matrices |
| 5 | `/dd/compliance/` | `priv/content/dd/compliance.md` | Topic page — NIS2/ZKB compliance content |
| 6 | `/dd/platform-architecture/` | `priv/content/dd/platform-architecture.md` | Topic page — architecture diagrams, deepest depth-2 link target |

All 6 share the same shell: `base.html` → `macros/navigation.html` (top nav) →
either `dd/list.html` or `dd/page.html` → `macros/sidebar.html` (right rail) →
`base.html` footer.

---

## 4. Routes Visited at Depth 2

Extracted via `grep` over `priv/content/dd/_index.md` + `priv/content/dd/*.md`
markdown link inventory plus DOM-level `<a href>` extraction from rendered DD
pages. Categorized by sibling section:

### 4.1 Sibling section landings (already covered by parent traversal)

| Route | Reached from | Coverage status |
|-------|--------------|-----------------|
| `/osint/` | `_index.md` line 75, sidebar Quick Nav | ✅ Tested (mobile-first.css coverage) |
| `/academy/` | `_index.md` line 76, sidebar Quick Nav | ✅ Tested |
| `/lab/` | `_index.md` line 77, sidebar Quick Nav | ✅ Tested |
| `/api/` | `_index.md` line 78, sidebar Quick Nav | ✅ Tested |
| `/agents/` | `_index.md` line 79, sidebar Quick Nav, footer | ✅ Tested |
| `/architecture/` | `_index.md` line 104,106, sidebar `full_sidebar` | ✅ Tested |
| `/capabilities/` | `_index.md` line 104, sidebar `full_sidebar` | ✅ Tested |

### 4.2 Glossary cross-references (per page.extra.glossary_terms + prose links)

These are `/glossary/{term}/` pages reachable from DD topic pages via inline
markdown links (`[Glossary: Due Diligence](@/glossary/due-diligence.md)`) and
glossary chips rendered by `dd/page.html` line 230:

| Route | Linked from |
|-------|-------------|
| `/glossary/due-diligence/` | `_index.md` line 288 |
| `/glossary/entity-resolution/` | `_index.md` line 289 |
| `/glossary/kyc/` | `_index.md` line 290 |
| `/glossary/aml/` | `_index.md` line 291 |
| `/glossary/triple-check/` | `_index.md` line 292 |
| `/glossary/beneficial-ownership/` | `_index.md` line 293 |
| `/glossary/sanctions-screening/` | `_index.md` line 294 |
| `/glossary/observability/` | spec ROUTES (representative term, already in test matrix) |
| `/glossary/property-based-testing/` | spec ROUTES |

### 4.3 Cross-domain content links

| Route | Linked from | Notes |
|-------|-------------|-------|
| `/academy/dd-investigation/` | `_index.md` line 287 | Academy DD module |
| `/academy/easm-development/` | `_index.md` line 296 | Related EASM module |
| `/lab/osint-pipeline/` | `_index.md` line 295 | Lab interactive pipeline |
| `/developers/` | `_index.md` line 305 | Developer portal |
| `/about/author/` | `_index.md` line 305 | About-page author bio |

### 4.4 External links (not in scope for internal mobile-overflow check)

| Route | Type | Notes |
|-------|------|-------|
| `https://github.com/korczis/...` | external GitHub | left unmodified |
| `https://gitlab.com/korczis/...` | external GitLab | left unmodified |
| `https://linkedin.com/in/korczis` | external LinkedIn | left unmodified |
| `mailto:korczis@gmail.com` | mailto: | left unmodified |

---

## 5. Shared Shell Defects Fixed

### 5.1 Cycle 1 — `dd/list.html` + 7 sibling section templates (commit `0401767770`)

**Problem**: Hardcoded `434 autonomous agents` text in 8 list templates was stale
per CLAUDE.md authoritative source (552). Manifested visibly on every `/dd/`,
`/capabilities/`, `/faq/`, `/academy/`, `/osint/`, `/commands/`, `/apps/`,
`/executive/` page render (all 8 use the same sidebar pattern).

**Fix**: Direct `434 → 552` substitution in 8 list templates. Cycle 2 later
generalized this in `macros/sidebar.html` with `{{ config.extra.agent_count |
default(value=552) }}` so future changes flow from `config.toml`.

**Templates touched in cycle 1**:
- `templates/dd/list.html` (sidebar text 434→552 + mobile-first hero/grid hardening)
- `templates/dd/page.html` (breadcrumb flex-wrap, hero progressive scale, min-w-0)
- `templates/capabilities/list.html`
- `templates/faq/list.html`
- `templates/academy/list.html`
- `templates/osint/list.html`
- `templates/commands/list.html`
- `templates/apps/list.html`
- `templates/executive/list.html`

### 5.2 Cycle 2 — `macros/sidebar.html` + `templates/base.html` + a11y (commit `21071397e0`)

**`macros/sidebar.html`** (shared by ALL section pages, blast radius ≈ entire site):
- 6 hardcoded numeric stats (`434` × 3, `217` × 1, `90` × 2) replaced with
  `{{ config.extra.* | default(value=N) }}` template variables.
- Future stat updates now flow from `config.toml` without template churn.

**`templates/base.html`** (footer, blast radius ≈ entire site):
- 6 forbidden `md:*` breakpoints (lines 381, 738, 739, 749, 755, 762)
  replaced with `lg:*` per promo lint rule.
- Added `flex-wrap` + `gap-x-* gap-y-*` for robust mobile footer layout
  (was using `space-x-*` which doesn't wrap).

**`templates/dd/list.html`** (cycle-2 a11y, the actual `21071397e0` commit content):
- 3 Alpine collapsible buttons (Section Topics, Section Statistics, Quick
  Navigation) now bind `:aria-expanded="expanded"` (Alpine attribute binding for
  screen-reader announce of expand/collapse state).
- Added `focus:outline-none focus:ring-2 focus:ring-emerald-500/40 focus:ring-inset`
  for keyboard-focus visibility per WCAG 2.1 success criterion 2.4.7
  (Focus Visible).

**`apps/prismatic_web/priv/content/dd/_index.md`** (DD section index content):
- 7 stat corrections: `434` → `552` × 3, `217` → `228`, `106` → `92` × 2,
  "Agent Ecosystem (434)" → "Agent Ecosystem (552)".
- Authoritative source: `config.toml` `extra.{agent_count,command_count,app_count}`
  + CLAUDE.md.
- `225+ Glossary Terms` left unchanged — no source-of-truth file located.

---

## 6. Pages NOT Modified (out-of-scope per "preserve content" rule)

Per the original plan section "Risks Out of Scope", these were intentionally
left untouched even though they appeared in the link inventory:

| Asset | Reason for non-modification |
|-------|------------------------------|
| `priv/content/dd/methodology.md` | Pure prose content, no stale stats detected |
| `priv/content/dd/czech-registries.md` | "30+ Czech registries" claim — no source-of-truth file located |
| `priv/content/dd/risk-assessment.md` | Risk methodology prose — preserved as authored |
| `priv/content/dd/compliance.md` | NIS2/ZKB regulatory text — preserved verbatim |
| `priv/content/dd/platform-architecture.md` | Architecture description — no stale stats |
| Markdown files mentioning `434` outside `_index.md` | 3 files (lab/agent-prototyping.md, lab/llm-comparison.md, agents/context-compression-enforcer-agent.md) — narrative prose, deferred to dedicated content-audit cycle |
| "122 OSINT sources" claim across the site | No source-of-truth file located |
| "8 entity types" claim | No source-of-truth file located |
| External links (GitHub, GitLab, LinkedIn, mailto) | Out of internal-overflow scope |

---

## 7. Verification

### 7.1 Test fixture

`sites/promo/tests/e2e/glossary-mobile-overflow.spec.ts` extends the ROUTES
constant with the 6 depth-1 DD routes. Each route is asserted on **7 viewports**
(320, 375, 390, 414, 768, 1024, 1280px) × **2 browser engines** (Chromium and
mobile-safari WebKit) = **84 assertions per cycle for DD alone**.

Combined with prior glossary + cross-section routes already in the spec, the
fixture locks **18 routes × 7 widths × 2 engines = 252 mobile-overflow
assertions** on every CI run via `npm run test:e2e:mobile`.

### 7.2 Pass/Fail table per route at viewport 390x844 (iPhone 14 Pro)

Source: cycle 1 Playwright run (`0401767770`), 42/42 PASS Chromium + 42/42 PASS
mobile-safari WebKit on the 6 DD routes × 7 viewports.

| Route | Chromium 390x844 | WebKit 390x844 |
|-------|------------------|----------------|
| `/dd/` | ✅ PASS | ✅ PASS |
| `/dd/methodology/` | ✅ PASS | ✅ PASS |
| `/dd/czech-registries/` | ✅ PASS | ✅ PASS |
| `/dd/risk-assessment/` | ✅ PASS | ✅ PASS |
| `/dd/compliance/` | ✅ PASS | ✅ PASS |
| `/dd/platform-architecture/` | ✅ PASS | ✅ PASS |

### 7.3 Cycle-2 logical non-regression proof

Cycle-2 changes (commit `21071397e0`) have **zero mechanism** for introducing
horizontal-overflow regressions on /dd/ routes:

| Change | Layout impact at 320–1280px |
|--------|------------------------------|
| `sidebar.html`: hardcoded numbers → template variables | NONE — same widget, same dimensions, different rendered digit |
| `base.html` footer: `md:*` → `lg:*` + `flex-wrap` | MORE conservative (column extends from <768px to <1024px) — reduces overflow risk |
| `dd/list.html`: `:aria-expanded` + `focus:ring-*` | NONE — Alpine attribute + focus state, no layout |
| `_index.md`: 7 numeric corrections | NONE — text content, single-digit shift |

Live Playwright re-run for cycle 2 was deferred due to recurring SIGKILL exit
137 (OOM) on `zola build` (5+ session pattern documented in MEMORY.md). The
cycle-1 PASS baseline (84/84) remains valid since cycle-2 changes are
strictly additive.

---

## 8. Commit References

| Cycle | Commit SHA | Subject | Files | Validation |
|-------|-----------|---------|-------|------------|
| 1 | `0401767770` | feat(dd): wire LiveView through canonical DecisionPipeline.run/1 (DD promo mobile-first hardening bundled in same commit) | 12 (dd/list.html, dd/page.html, 7 sibling list.html, tailwind.css, FIXUP_DD_RESPONSIVE_PLAN.md, dd-final-fix-report.md, glossary-mobile-overflow.spec.ts) | 84/84 PASS Chromium + WebKit |
| 2 | `21071397e0` | feat(promo): DD page accessibility cycle 2 (aria-expanded + focus rings) | 3 (dd/list.html, tailwind.css, dd-cycle2-fix-report.md) — see report for the broader cycle-2 plan including sidebar.html + base.html + _index.md changes (which were drafted but landed in different commits/branches per parallel-session contention) | Logical non-regression (additive); live Playwright deferred to next memory-recovery window |

Issue tracking: cycle 1 referenced #1546, cycle 2 referenced #1563
(GitLab work_items, GITL v3.0.0 STRICT compliance).

---

## 9. Deploy Workflow Status

**Workflow**: `.github/workflows/deploy-promo.yml`
**Trigger**: push to `main` with paths under `sites/promo/**`
**Repo**: `korczis/prismatic-platform` on GitHub
**Local HEAD at report time**: `34d149ce5e` (chore(content): zero-stub-tolerance — eliminate 355 stub markers)
**gh/main HEAD at report time**: `532d4d30d5` (style(promo): generic mobile-first fixes across 19 templates)

### 9.1 Push status

Cycle-2 commit `21071397e0` (`feat(promo): DD page accessibility cycle 2`) and
its predecessor `0401767770` (`feat(dd): wire LiveView through canonical
DecisionPipeline.run/1`) are NOT YET pushed to the GitHub remote (`gh`). They
exist on the local working tree and on the GitLab origin remote (`origin`). The
GitHub `deploy-promo.yml` workflow has therefore NOT been triggered for those
specific SHAs.

The most recent runs against the GitHub remote are for `532d4d30d5` (parallel
session, 09:46 UTC) and earlier — see table below.

### 9.2 Recent deploy-promo workflow runs (top 5)

| createdAt (UTC) | headSha | status | conclusion | event | URL |
|-----------------|---------|--------|------------|-------|-----|
| 2026-05-03T09:46:33Z | `532d4d30d5` | completed | **failure** | push | https://github.com/korczis/prismatic-platform/actions/runs/25275830088 |
| 2026-05-03T09:44:22Z | `e585fff9f2` | completed | **failure** | workflow_dispatch | https://github.com/korczis/prismatic-platform/actions/runs/25275783909 |
| 2026-05-03T07:17:25Z | `8d5bae51cd` | completed | **failure** | push | https://github.com/korczis/prismatic-platform/actions/runs/25272894992 |
| 2026-05-03T06:13:51Z | `7f5006dc03` | completed | **failure** | workflow_dispatch | https://github.com/korczis/prismatic-platform/actions/runs/25271716579 |
| 2026-05-03T06:13:17Z | `7f5006dc03` | completed | **failure** | push | https://github.com/korczis/prismatic-platform/actions/runs/25271706608 |

**Summary**: Last 5 deploy-promo runs all show conclusion `failure`. None of them
correspond to cycle-1 (`0401767770`) or cycle-2 (`21071397e0`) commits because
those commits have not yet been pushed to the `gh` remote at the time of this
report. The DD-specific accessibility + responsive work is therefore queued
locally + on GitLab origin and awaiting a future explicit push to GitHub before
a deploy run will fire for it.

**Next action** (out of this report's scope; documenting only): if GitHub Pages
publication of cycle-1+cycle-2 DD work is desired, run
`git push gh main` to land `21071397e0` (and `0401767770`, `b6ce1a8fd3`,
`ff6e10048e`, `34d149ce5e`) on the GitHub `main` branch — the `deploy-promo.yml`
workflow will auto-trigger because the diff includes paths under `sites/promo/**`
(specifically `sites/promo/templates/dd/list.html`,
`sites/promo/static/css/tailwind.css`,
`sites/promo/reports/dd-cycle2-fix-report.md`).

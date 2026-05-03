# /dd/ — Link Inventory & Routes

**Last-Updated**: 2026-05-03
**Cycle reference**: cycle 2 a11y commit `21071397e0` (sidebar collapsibles: `:aria-expanded` + `focus:ring-2`).
**Scope**: Promo site `/dd/` section index + 5 confirmed-live topic subroutes.
**Generator**: manual review of templates + content frontmatter (no axe-core, no live crawler this cycle).

---

## Přehled / Overview

This report enumerates internal/external links rendered on the public `/dd/` promo route at `https://prismatic-reality-com.github.io/prismatic-promo/dd/`. Sources are split into two layers:

- **Template layer** — `sites/promo/templates/dd/list.html` (section index hero + sidebar) and `sites/promo/templates/dd/page.html` (per-topic page chrome). Links here render on every `/dd/...` page regardless of markdown content.
- **Content layer** — `sites/promo/content/dd/_index.md` plus the 5 confirmed-live topic markdown files. Links here are markdown-style and resolve via Zola's `@/path/file.md` shortlinks.

Every entry cites file path + line number for evidence-first traceability.

---

## Routes Under /dd/ (6 confirmed live)

| Route | Source File | HTTP | Notes |
|-------|-------------|------|-------|
| `/dd/` | `sites/promo/content/dd/_index.md:1` | 200 | Section index, weight=root |
| `/dd/methodology/` | `sites/promo/content/dd/methodology.md:1` | 200 | weight=10 |
| `/dd/czech-registries/` | `sites/promo/content/dd/czech-registries.md:1` | 200 | weight=30 |
| `/dd/risk-assessment/` | `sites/promo/content/dd/risk-assessment.md:1` | 200 | weight=60 |
| `/dd/compliance/` | `sites/promo/content/dd/compliance.md:1` | 200 | weight=70 |
| `/dd/platform-architecture/` | `sites/promo/content/dd/platform-architecture.md:1` | 200 | weight=100 |

**Note — content/template inconsistency**: `_index.md:54-66` (frontmatter `total_topics = 11` + the "DD Topics Available" table) advertises **11 topics**, but only 6 markdown files exist under `sites/promo/content/dd/` (`_index.md` + 5 subroute markdowns + `cases/` subdirectory). Topics like *Entity Management System*, *Graph Analysis*, *Case Management*, *OSINT Integration Framework*, *M&A Due Diligence Workflow*, and *Client/Loader Pipeline Architecture* are listed in the index table but have no corresponding rendered page. See **Anchor Targets** for content-layer cross-links pointing at these missing routes.

---

## Internal Link Inventory (template layer)

### `templates/dd/list.html` — Section Index Chrome

| Source line | href | Visible text | Type |
|-------------|------|--------------|------|
| 75 | `{{ page.permalink }}` (loop over `section.pages`) | `{{ page.title }}` | Topic card grid |
| 132 | `{{ page.permalink }}` (sidebar topics filter) | `{{ page.title }}` | Sidebar nav |
| 199 | `{{ config.base_url }}/osint/` | OSINT Sources | Sidebar Quick-Nav |
| 206 | `{{ config.base_url }}/academy/` | Academy | Sidebar Quick-Nav |
| 213 | `{{ config.base_url }}/lab/` | Lab | Sidebar Quick-Nav |
| 220 | `{{ config.base_url }}/api/` | API Reference | Sidebar Quick-Nav |
| 227 | `{{ config.base_url }}/agents/` | Agents | Sidebar Quick-Nav |
| 248 | `{{ config.base_url }}/osint/` | DD → OSINT Sources | "See Also" footer card |
| 252 | `{{ config.base_url }}/academy/` | DD → Academy | "See Also" footer card |
| 256 | `{{ config.base_url }}/lab/` | DD → Lab | "See Also" footer card |
| 260 | `{{ config.base_url }}/api/` | DD → API | "See Also" footer card |

### `templates/dd/page.html` — Per-Topic Page Chrome

| Source line | href | Visible text | Type |
|-------------|------|--------------|------|
| 33 | `{{ config.base_url }}` | Home | Breadcrumb |
| 40 | `{{ config.base_url }}/dd/` | Due Diligence | Breadcrumb |
| 184 | `:href="item.url"` (Alpine x-for) | `item.title` | Sidebar paginated section nav (built from JSON at L264-274; pulls `dd/_index.md` siblings) |
| 230 | `{{ gp.permalink }}` (per glossary term) | `{{ gp.title }}` | Related glossary terms (only if `page.extra.glossary_terms` defined) |
| 253 | `{{ config.base_url }}/dd/` | Back to Due Diligence | Bottom CTA |

---

## Internal Link Inventory (content layer)

All `@/path/file.md` links are Zola shortlinks resolved at build time. **An asterisk (\*) marks a link whose target markdown file does not exist** under `sites/promo/content/`.

### `content/dd/_index.md`

| Line | Target | Display |
|------|--------|---------|
| 75 | `@/osint/_index.md` | OSINT Sources |
| 76 | `@/academy/_index.md` | Academy |
| 77 | `@/lab/_index.md` | Lab |
| 78 | `@/api/_index.md` | API Reference |
| 79 | `@/agents/_index.md` | Agents |
| 104 | `@/architecture/_index.md` | architecture |
| 104 | `@/agents/_index.md` | agent ecosystem |
| 104 | `@/capabilities/_index.md` | epistemic framework |
| 106 | `@/agents/_index.md` | Agent Ecosystem (552) |
| 106 | `@/architecture/_index.md` | Architecture Overview |
| 106 | `@/capabilities/_index.md` | Platform Capabilities |
| 286 | `@/osint/_index.md` | OSINT Intelligence Sources |
| 287 | `@/academy/dd-investigation.md` | Academy: DD Investigation Techniques |
| 288-294 | `@/glossary/{due-diligence,entity-resolution,kyc,aml,triple-check,beneficial-ownership,sanctions-screening}.md` | 7 glossary refs |
| 295 | `@/lab/osint-pipeline.md` | Lab: OSINT Pipeline |
| 296 | `@/academy/easm-development.md` | Building EASM Features |
| 305 | `@/developers/_index.md`, `@/architecture/_index.md`, `@/about/author.md` | Footer block |

### `content/dd/methodology.md`

Inline links: `@/glossary/{nabla-infinity,trinity-gate,osint,ares,justice-cz,cuzk,cnb,hlidac-statu,opencorporates,securitytrails,signal-plurality,contradiction-preservation,provenance-mandatory,time-decay,confidence-scoring,elixir,otp,genserver,pubsub,nis2,lean4}.md`, `@/capabilities/{nabla-axioms,compliance,trinity-gate}.md`, `@/dd/{osint-integration,risk-assessment,entity-management}.md *` (some `dd/` cross-targets point to non-existent topic pages — flagged below).

### `content/dd/czech-registries.md`

Inline links to `@/osint/{ares,justice-cz,insolvencni-rejstrik,rzp,cuzk,registr-smluv,hlidac-statu,cnb,dph,cedr,szif,sukl,eru,ctu-cz,uohs,verejne-zakazky,open-corporates}.md`, plus `@/glossary/{confidence-scoring,behaviour}.md`, plus `@/dd/{ma-due-diligence,compliance,methodology,osint-integration,entity-management}.md *`.

### `content/dd/risk-assessment.md`

Inline links to `@/dd/{osint-integration,czech-registries,graph-analysis*,methodology,ma-due-diligence*,compliance,case-management*,entity-management*}.md`, plus `@/osint/{ares,justice-cz,cuzk,rzp,insolvencni-rejstrik,cedr,szif,registr-smluv,hlidac-statu,ofac,eu-sanctions,un-sanctions,uohs,eru,sukl,sec-edgar,open-corporates,haveibeenpwned,securitytrails,crtsh,shodan,censys,virustotal,nvd}.md`, plus `@/glossary/{confidence-scoring,nabla-infinity,security-rating,risk-score}.md`, plus `@/capabilities/easm.md`.

### `content/dd/compliance.md`

Inline links to `@/glossary/{nis2,zkb,sanctions-screening}.md`, `@/dd/{risk-assessment,methodology,entity-management*,czech-registries,graph-analysis*,case-management*,ma-due-diligence*}.md`, `@/osint/{ares,justice-cz,rzp,insolvencni-rejstrik,shodan,censys,haveibeenpwned}.md`, `@/capabilities/compliance.md`.

### `content/dd/platform-architecture.md`

Inline links to `@/glossary/{elixir,otp,beam,liveview,supervision-tree,pubsub,genserver,broadway,kuzudb,meilisearch,postgresql,umbrella,behaviour,observability,telemetry,structured-logging,encryption-at-rest,rbac,audit-trail,connection-pooling,dialyzer,credo,no-mercy-no-doubts,fly-io,hot-code-reload}.md`, `@/dd/{osint-integration*,entity-management*,graph-analysis*,case-management*}.md`, `@/capabilities/quality-gates.md`, `@/architecture/_index.md`.

---

## External Link Inventory

| Source | Line | URL | Context |
|--------|------|-----|---------|
| `_index.md` | 302, 304 | `https://github.com/korczis`, `https://github.com/korczis/prismatic-platform`, `https://gitlab.com/korczis/prismatic-platform`, `https://linkedin.com/in/korczis`, `mailto:korczis@gmail.com` | Author footer block — appears identically in all 6 content files |
| `_index.md` | 302 | `https://github.com/korczis/prismatic-platform/blob/main/LICENSE` | GHL license |
| All 5 topic .md | last 5 lines | identical author footer block | Repeated across methodology/czech-registries/risk-assessment/compliance/platform-architecture |

No tracking or third-party analytics URLs found in the dd templates or content.

---

## Anchor Targets (#fragments)

No in-page hash anchors are explicitly hand-rolled in the dd templates. Markdown headings (h2/h3) get auto-generated id-slug anchors by Zola at render time. None are referenced by other dd content files via `#fragment` form — only top-level page links are used.

---

## Známý live status / Known Live Status (per HTTP probe noted in cycle context)

| Route | Method | Status |
|-------|--------|--------|
| `/dd/` | HEAD | 200 |
| `/dd/methodology/` | HEAD | 200 |
| `/dd/czech-registries/` | HEAD | 200 |
| `/dd/risk-assessment/` | HEAD | 200 |
| `/dd/compliance/` | HEAD | 200 |
| `/dd/platform-architecture/` | HEAD | 200 |

Per cycle 1 fixes (live since 03:43 UTC 2026-05-03) all 6 routes serve full mobile-first responsive HTML; per cycle 2 commit `21071397e0` the 3 sidebar collapsibles in list.html now expose `:aria-expanded` and `focus:ring-2`.

---

## Broken / Missing Targets (depth-2 cross-links)

Content files repeatedly cross-reference 5 dd-internal topics that have **no markdown file** under `sites/promo/content/dd/`:

| Missing target | Referenced from | Count |
|----------------|------------------|-------|
| `@/dd/entity-management.md` | methodology, czech-registries, risk-assessment, compliance, platform-architecture | 8+ |
| `@/dd/osint-integration.md` | methodology, czech-registries, risk-assessment, compliance, platform-architecture | 6+ |
| `@/dd/graph-analysis.md` | risk-assessment, compliance, platform-architecture | 5+ |
| `@/dd/case-management.md` | risk-assessment, compliance, platform-architecture | 4 |
| `@/dd/ma-due-diligence.md` | czech-registries, risk-assessment, compliance | 3 |

These produce Zola `link_check` warnings (or build errors if `link_checker.internal_level = "error"`). Either (a) create stub markdown files matching `_index.md` table promises, or (b) prune the table in `_index.md:54-66` to the 5 actual topics.

---

## Generator Metadata

- Tool: manual review (no axe-core / no Playwright crawl this cycle)
- Coverage: 2 templates (list.html L1-282, page.html L1-296) + 6 content markdown files
- Verified-live routes: 6
- Internal-template links: 16 distinct hrefs
- Internal-content links: ~80 unique `@/...md` shortlinks
- External links: 6 unique URLs (all on author footer)
- Broken depth-2 targets: 5 (all under `@/dd/`)

**Last-Updated**: 2026-05-03

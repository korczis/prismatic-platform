# Prismatic Design System

**Version**: 1.0.0 (Genesis — 2026-05-05)
**Status**: Active
**Authority**: ARCHER SUPREME unification mission (Refs #1629)
**Doctrine pillars**: HYGIENE, FLLM (Flowbite LLM CSS Hygiene), CZE (bilingual governance), CDUP (Component Duplication Prevention)

---

## 🇨🇿 Manažerské shrnutí

Tento dokument je **kanonickým zdrojem pravdy** pro vizuální gramatiku Prismatic Platform. Sjednocuje dva dosud divergující světy: **Phoenix LiveView aplikaci** (`apps/prismatic_web`, ~565 živých rout + ~427 controllerových rout) a **statický promo web** (`sites/promo` postavený nad Zola + Tailwind + Flowbite).

**Hlavní princip**: jeden produkt, jedna grammatika. Návštěvník promo webu, který přejde na autentizovanou hub aplikaci, NESMÍ pocítit změnu identity — pouze přechod z marketingového kontextu do nástroje.

**Strategické rozhodnutí (Option C — Phoenix-canonical s aliasovanou promo cestou)**: Phoenix `apps/prismatic_web/assets/tailwind.config.js` je **kanonický zdroj** pro design tokens (paleta, typografie, animace, breakpointy). Promo `sites/promo/tailwind.config.js` se **aliasuje** k Phoenix tokenům, dokud nezavedeme samostatný `packages/design-tokens/` balíček (cíl pro v2.0).

**Proč ne shared package teď**: Promo build pipeline (Zola + Tailwind CLI) je nezávislý na Phoenix mix tooling chain; vytvoření npm package by vyžadovalo nový publish krok a verzování. Krátkodobě stačí synchronizace konfigurace (manuální diff-gate).

---

## 1. Layout Grammar (English — technical body)

### 1.1 Five Container Variants

Every page renders inside exactly one container variant. The container is the **outermost wrapper** of page content (inside the layout's `{@inner_content}` slot).

| Variant | Max-Width | Padding | Use Case | Sidebar |
|---------|-----------|---------|----------|---------|
| `:marketing_full` | none (`max-w-none`) | none | Landing pages, hero-driven marketing | none |
| `:content` | `max-w-screen-xl` (1280px) | `px-4 sm:px-6 lg:px-8` | Articles, glossary terms, docs prose | optional right TOC |
| `:app` | `max-w-screen-2xl` (1536px) | `p-4` | Authenticated hub pages (default) | left sidebar via `app.html.heex` |
| `:dashboard` | `max-w-none` | `p-4` | Wide-screen analytics with grid layouts | left sidebar |
| `:case_detail` | `max-w-screen-xl` | `px-4 sm:px-6 lg:px-8` | DD case views, OSINT investigation reports | left sidebar + optional right metadata sidebar |
| `:docs_article` | `max-w-3xl` (768px) | `px-4 sm:px-6` | Long-form prose, blog posts, ADRs | optional right TOC |

**Implementation**: `PrismaticWeb.Components.PrismaticLayout.inner_container/1` (added 2026-05-05).

```heex
<.inner_container variant={:case_detail}>
  <.page_header title="Acme Corp Due Diligence" breadcrumb_items={...} />
  <!-- page body -->
</.inner_container>
```

### 1.2 Page Shell Hierarchy

```
<root.html.heex>           ← <!DOCTYPE><html><body> + meta + LiveSocket
  <app.html.heex>          ← left sidebar + main wrapper + footer
    <inner_container>      ← variant-aware width/padding
      <page_header>        ← title + subtitle + breadcrumbs + actions
      <hero_section>       ← optional (primary or compact variant)
      <tab_nav_links>      ← optional URL-based tabs
      <section>            ← content blocks
        <card>             ← grouped content with eyebrow/title/meta
      </section>
      <metadata_bar>       ← optional timestamps/tags/author
      <cta_group>          ← optional terminal CTA cluster
    </inner_container>
  </app.html.heex>
</root.html.heex>
```

**Layouts (5 total)** at `apps/prismatic_web/lib/prismatic_web/components/layouts/`:
- `root.html.heex` — full HTML doc (always wraps)
- `app.html.heex` — left sidebar + main + footer (default `:live_view`)
- `app_fullwidth.html.heex` — no sidebar, full width
- `landing.html.heex` — full doc replacement for landing pages (set per `live_session` in router)
- `auth.html.heex` — login/signup minimal chrome

**Macro bindings** (`apps/prismatic_web/lib/prismatic_web.ex`):
- `:live_view` → `layout: {Layouts, :app}`
- `:public_live_view` → `layout: false` (root_layout from router supplies the doc)

---

## 2. Component Grammar (Reusable Primitives)

### 2.1 Core Primitives — Already Built

| Component | Module | Purpose |
|-----------|--------|---------|
| `<.main_navbar>` | `Components.Navigation` | Top navbar (sticky, dark, dropdowns) |
| `<.platform_footer>` | `Components.Footer` | Footer with brand + nav links |
| `<.hero_section>` | `Components.HeroSection` | Hero (primary or compact variants, slots: badge, cta, stat, visual) |
| `<.page_header>` | `Components.PageHeader` | Page header (title, subtitle, breadcrumb_items slot, actions slot) |
| `<.tab_nav>` | `Components.Tabs` | In-page tab switcher (phx-click) |
| `<.tab_nav_links>` | `Components.Tabs` | URL-based tab switcher (SEO-friendly) |
| `<.unified_sidebar_layout>` | `Components.UnifiedTable` | Right-sidebar 4/3-col grid wrapper |
| `<.unified_page_header>` | `Components.UnifiedTable` | Toolbar + page header combined |
| `<.unified_seo>` | `Components.UnifiedTable` | Per-route SEO assigns (page_title + og_*) |
| `<.icon>` | `CoreComponents` | Heroicon wrapper |
| `<.flash>` / `<.flash_group>` | `Layouts` | Flash message rendering |

### 2.2 Core Primitives — Added by This Mission (2026-05-05)

| Component | Module | Purpose |
|-----------|--------|---------|
| `<.inner_container>` | `Components.PrismaticLayout` | Variant-aware page-content wrapper |
| `<.section>` | `Components.PrismaticLayout` | Content section with optional eyebrow/border/bg |
| `<.metadata_bar>` | `Components.PrismaticLayout` | Strip of timestamps/tags/author/status |
| `<.cta_group>` | `Components.PrismaticLayout` | CTA button cluster (primary + secondary slots) |
| `<.card>` | `Components.PrismaticLayout` | Generic dark card with eyebrow + title + meta + actions |

### 2.3 Density Presets (existing — `Components.Density`)

Three density levels balance information-density against tap-target ergonomics:
- `:comfortable` — landing/onboarding, prose-heavy
- `:default` — most authenticated hub routes (DEFAULT)
- `:compact` — high-density operations (analytics, pipelines, system metrics)

```elixir
density = PrismaticWeb.Components.Density.classes(:default)
# => %{section: "p-3 sm:p-4 space-y-3 sm:space-y-4", card: "p-3 sm:p-4 space-y-2 sm:space-y-3", ...}
```

**Rule**: `Map.fetch!/2` raises `KeyError` for unknown levels (NMND — silent fallback would mask config mistakes).

---

## 3. CSS / Tailwind Single Source of Truth

### 3.1 Phoenix is Canonical

| Concern | Owner | Path |
|---------|-------|------|
| Tailwind theme tokens (colors, fontFamily, animation) | **Phoenix** | `apps/prismatic_web/assets/tailwind.config.js` |
| Flowbite version | **Phoenix** | `apps/prismatic_web/assets/package.json` (currently `^2.5.1`) |
| Heroicons plugin | **Phoenix** | `apps/prismatic_web/assets/vendor/heroicons.js` |
| Custom utility CSS layers | **Phoenix** | `apps/prismatic_web/assets/css/*.css` |

Promo MUST track Phoenix Flowbite/Tailwind majors. Drift is enforced by `mix doctrine.cdup` and a planned `scripts/check-tailwind-drift.sh` (TODO Refs #1629).

### 3.2 Color Palette — Promo-Aligned Indigo

Phoenix maps Tailwind's default indigo palette to `primary.*`:
```js
primary: { 50: '#eef2ff', 100: '#e0e7ff', ..., 500: '#6366f1', ..., 950: '#1e1b4b' }
```

Flowbite buttons/badges/alerts inherit `primary.*` automatically. Promo manually patches via `flowbite-indigo-theme.css` (legacy workaround — to be deleted in v2.0 once promo consumes Phoenix config).

### 3.3 Banned Practices (FLLM Pillar)

- ❌ `<style>` blocks in HEEx templates (use Tailwind utility classes)
- ❌ `style="..."` inline (only allowed for SVG animations + dynamic dimensions, must be commented)
- ❌ DaisyUI for new work (Flowbite-only doctrine)
- ❌ Page-specific custom CSS files (consolidate into `apps/prismatic_web/assets/css/<feature>.css` only when truly unique)
- ❌ Vendor CSS bundles loaded globally (page-specific `data-*` lazy load only)
- ❌ Animation naming drift between Phoenix and promo (canonical: kebab-case `animate-fade-in-down`)

### 3.4 CSS Duplication Status

These CSS files exist byte-for-byte in BOTH `apps/prismatic_web/assets/css/` AND `sites/promo/static/css/`:

- `prismatic-ui-components.css` (9.3 KB) — **DUPLICATED** (consolidation TODO)
- `prismatic-code-themes.css` (7.5 KB) — **DUPLICATED** (consolidation TODO)

Resolution path (planned): symlink the promo copy to the Phoenix copy via `sites/promo/static/css/prismatic-ui-components.css → ../../../apps/prismatic_web/assets/css/prismatic-ui-components.css`. Tracked in this mission Refs #1629.

---

## 4. Route Migration Rules

The full **route migration matrix** lives at [`apps/prismatic_web/UNIFIED_ROUTE_MIGRATION_PLAN.md`](../../apps/prismatic_web/UNIFIED_ROUTE_MIGRATION_PLAN.md) — that document classifies all 565 live routes into P0/P1/P2/P3 tiers with per-route DoD.

**Rules of thumb** (do not duplicate the matrix here):

1. **Public marketing/landing routes** (`:landing` live_session): variant `:marketing_full`, hero_section primary variant, no left sidebar, SEO via `SocialMeta.@simple_routes` map.
2. **Authenticated hub routes** (`:hub` live_session): variant `:app` or `:dashboard`, app.html.heex layout (left sidebar), page_header at top.
3. **DD case detail** (`:hub/dd/cases/:id`): variant `:case_detail`, optional right sidebar via `unified_sidebar_layout`, density `:default`.
4. **Analytics/observability** (`:hub/observability/*`, `:hub/analytics/*`): variant `:dashboard`, density `:compact`.
5. **Glossary/articles** (`:hub/glossary`, `:hub/academy/*`): variant `:docs_article`, density `:comfortable`.
6. **Dev tools** (`:dev_tools` live_session): variant `:app`, no SEO requirements.

---

## 5. SEO & Accessibility

### 5.1 SEO via SocialMetaHook (`apps/prismatic_web/lib/prismatic_web/live/social_meta_hook.ex`)

The `SocialMetaHook` attaches in `:handle_params` lifecycle on these live_sessions: `:landing`, `:hub`, `:platform_pages`, `:cer_public`, `:public_tools`, `:osint_public`, `:monitoring`. It uses `assign/2` (not `assign_new`), so **mount-level SEO assigns are overridden at runtime** on hooked sessions.

**Migration rule**: For static routes, update `PrismaticWeb.SocialMeta.@simple_routes` map entry (centralized). For dynamic per-data SEO (e.g., case detail with case name), use `unified_seo/1` from `apply_action/3` AFTER hook fires (or detach hook for that session).

### 5.2 Accessibility Requirements

- One `<h1>` per page (page_header enforces this)
- All tabs have `role="tab"` + `aria-selected` + `aria-controls`
- Breadcrumbs use `aria-label="breadcrumb"` + `aria-current="page"` on last item
- All actionable buttons have visible focus ring (Tailwind `focus:ring-*`)
- Heroicons rendered with `aria-hidden="true"` unless they're the only label content
- Mobile-first layouts: no horizontal overflow at 320px width
- Color contrast: minimum WCAG AA (4.5:1 normal text, 3:1 large text)

---

## 6. Test Strategy

### 6.1 Component-Level Tests (ExUnit + Phoenix.LiveViewTest)

Located at `apps/prismatic_web/test/prismatic_web/components/`:
- `density_test.exs` — verify all 3 levels + KeyError on unknown
- `page_header_test.exs` — verify breadcrumb rendering + slot rendering
- `prismatic_layout_test.exs` — verify all 6 inner_container variants render correct widths
- `tabs_test.exs` — verify aria-selected toggling

### 6.2 Route-Level Tests

`apps/prismatic_web/test/prismatic_web/live/route_unified_test.exs` (planned) — for each P0 route:
- Mount succeeds (no 500)
- One `<h1>` rendered
- Page title set (not "PrismaticWeb")
- Canonical link emitted
- Variant-appropriate container class present

### 6.3 E2E / CDP

Reusable Playwright harness at `/tmp/archer-cdp-test/sidebar-route-harness.mjs` (33-route smoke test). Validates:
- HTTP 200 response
- No console errors (filtered for headless WebGL artifacts)
- Body bg = `rgb(3,7,18)` (gray-950) on every route
- Disconnect overlay positioned correctly
- LiveSocket connects (no long-poll fallback)

Run: `cd /tmp/archer-cdp-test && BASE_URL=http://127.0.0.1:4000 HEADLESS=1 timeout 600 node sidebar-route-harness.mjs`

---

## 7. Cross-References

| Resource | Purpose |
|----------|---------|
| [`apps/prismatic_web/UNIFIED_ROUTE_MIGRATION_PLAN.md`](../../apps/prismatic_web/UNIFIED_ROUTE_MIGRATION_PLAN.md) | Full 565-route migration matrix |
| [`docs/development/UI_DESIGN_GUIDELINES.md`](../development/UI_DESIGN_GUIDELINES.md) | Mandatory Flowbite LLM 6-step workflow |
| [`docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md`](../development/ULTIMATE_BEST_PRACTICES_GUIDE.md) | Rock-solid Elixir/Phoenix/LiveView guide |
| [`apps/prismatic_web/lib/prismatic_web.ex`](../../apps/prismatic_web/lib/prismatic_web.ex) | Macros + html_helpers/0 (component imports) |
| [`apps/prismatic_web/lib/prismatic_web/components/layouts.ex`](../../apps/prismatic_web/lib/prismatic_web/components/layouts.ex) | Layout module + flash_group + theme_toggle |
| [`sites/promo/templates/base.html`](../../sites/promo/templates/base.html) | Promo Zola base template |
| [`sites/promo/templates/macros/navigation.html`](../../sites/promo/templates/macros/navigation.html) | Promo sidebar Jinja2 macro |
| [`apps/prismatic_web/assets/tailwind.config.js`](../../apps/prismatic_web/assets/tailwind.config.js) | Canonical Tailwind config |
| [`sites/promo/tailwind.config.js`](../../sites/promo/tailwind.config.js) | Promo Tailwind (aliases Phoenix tokens — TODO) |
| [`.aiad/policies/cdup-component-duplication-prevention.policy.md`](../../.aiad/policies/cdup-component-duplication-prevention.policy.md) | CDUP doctrine (component duplication prevention) |
| [`.aiad/policies/burl-base-url-hygiene.policy.md`](../../.aiad/policies/burl-base-url-hygiene.policy.md) | BURL doctrine (base URL hygiene) |

---

## 🇨🇿 Závěr

Tento design system je **živý dokument**. Když přidáváte nový primitive nebo měníte container variantu, aktualizujte tento soubor a přidejte odkaz do AIAD policy `cdup-component-duplication-prevention.policy.md`.

Při auditech CDUP/HYGIENE před commitem zkontrolujte:
1. Nezavádím duplikát existujícího primitivu? (CDUP)
2. Není nový soubor `*backup*`/`*deprecated*`/`*.disabled`? (HYGIENE)
3. Mam test pokrývající nový primitive? (TACH)
4. Aktualizoval jsem tento doc? (DOCS)

**Authority**: ARCHER SUPREME COSMIC CLEARANCE | Refs #1629 | 2026-05-05

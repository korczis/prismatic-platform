# /dd/ — Accessibility Audit Report

**Last-Updated**: 2026-05-03
**Cycle reference**: cycle 2 a11y commit `21071397e0` (sidebar collapsibles in `templates/dd/list.html`).
**Methodology**: source-only manual review of templates + cross-check against `templates/base.html` chrome (no axe-core, no Pa11y, no Lighthouse this cycle).
**Scope**: `sites/promo/templates/dd/list.html` (1-282), `sites/promo/templates/dd/page.html` (1-296), and the 6 markdown content sources rendered through them.

---

## Přehled / Overview

Tento audit ověřuje přístupnostní stav promo sekce `/dd/` po cyklu 2 (commit `21071397e0`), který přidal `:aria-expanded` a focus-ring na 3 sidebar collapsible buttony. Audit pokrývá: landmarky, hierarchii nadpisů, ARIA atributy, focus stavy, alt texty, klávesovou navigaci a barevný kontrast. Výsledky jsou shrnuty v tabulce nálezů a nepokryté oblasti jsou explicitně označeny jako DEFERRED.

The `/dd/` promo section ships with substantially correct semantic HTML produced by Zola from `templates/dd/list.html` and `templates/dd/page.html`, both of which extend `templates/base.html` (which provides the top-level `<nav>`, `<main>`, and `<footer>` landmarks at lines 358, 619, 624). This report enumerates findings by category against WCAG 2.1 AA criteria and the cycle 2 fixes noted above.

---

## Source Inspection Methodology

Manual review of templates only — no rendered HTML probe, no axe-core run. Each finding cites `file:line`. The audit relies on:

1. **Static template inspection**: regex-grep for ARIA attributes, landmark elements, heading levels, and image alt text across both templates.
2. **Base template cross-check**: confirmed that `templates/base.html` provides the page-level landmarks (`<nav>` L358, `<main>` L619, `<footer>` L624) so the dd templates only contribute `<section>`/`<article>`/breadcrumb-`<nav>` content within `{% block content %}`.
3. **Frontmatter heading-level inference**: each topic `.md` uses `## ` for top-level sections (h2), so the only `<h1>` per page comes from the template's `{{ page.title }}` block at `page.html:70`.
4. **Cycle 2 fix verification**: grepped `templates/dd/list.html` for `:aria-expanded` and `focus:ring-2` — confirmed 3 occurrences each on lines 114, 142, 187 (matching commit `21071397e0`).

**Not audited this cycle (DEFERRED)**:
- Live color contrast measurements (requires rendered page in DOM with computed CSS).
- Screen-reader announcement order (requires NVDA/VoiceOver run).
- Keyboard tab-order visualization (requires browser walkthrough).
- Reduced-motion preference handling for Alpine `x-transition` directives.

---

## Findings by Category

### 1. Landmarks (WCAG 1.3.1, 2.4.1)

`base.html` supplies the page-level landmarks: `<nav>` for the top header bar (L358), the wrapping `<main>` (L619), and `<footer>` (L624). Inside `{% block content %}` the dd templates provide:

- `templates/dd/list.html:25` — `<section class="py-16 lg:py-20 border-b border-white/5">` (Hero)
- `templates/dd/list.html:68` — `<section class="py-12 lg:py-16">` (Topic grid + sidebar)
- `templates/dd/list.html:244` — `<section class="py-12 border-t border-white/5">` (See Also)
- `templates/dd/page.html:27` — `<section class="bg-gray-900 py-12 lg:py-16 border-b border-white/5">` (Hero header)
- `templates/dd/page.html:30` — `<nav aria-label="Breadcrumb">` (per-topic breadcrumb)
- `templates/dd/page.html:98` — `<section class="bg-gray-900 py-12 lg:py-16">` (Content section)
- `templates/dd/page.html:103` — `<article class="prose prose-lg prose-invert ...">` (Topic body)

**Status**: PASS. `<header>` element is not used; the top `<nav>` in base.html plays banner role. `<main>` is present and unique. Breadcrumb has explicit `aria-label="Breadcrumb"` (page.html:30). One absence: list.html does not wrap its breadcrumb macro output (`breadcrumbs::section` at L27) inside an explicit `aria-label`-bearing wrapper; the macro itself is responsible (file `templates/macros/breadcrumbs.html`, not re-audited here).

### 2. Heading Hierarchy (WCAG 1.3.1, 2.4.6)

- `templates/dd/list.html:35` — `<h1>{{ section.title }}</h1>` (single h1 — section title)
- `templates/dd/list.html:82` — `<h3>{{ page.title }}</h3>` (per-topic card; **skips h2** intentionally — cards are not document sections)
- `templates/dd/list.html:246` — `<h3>See Also</h3>`
- `templates/dd/page.html:70` — `<h1>{{ page.title }}</h1>` (single h1 — topic title)
- `templates/dd/page.html:127, 174, 219` — `<h3>` for sidebar Topic Info / DD Topics / Related Terms cards

Markdown content (h2/h3 inside the `prose` block at `list.html:106` and `page.html:114`) renders below the template h1, so document order on every dd route is `h1 → h2 → h3` after the hero.

**Status**: PASS for h1 count (exactly 1 per page). MINOR: card grid h3s on list.html jump from h1 directly to h3 with no intervening h2. Common pattern for grid cards but flagged for awareness — could add an `<h2 class="sr-only">DD Topics</h2>` above the grid for assistive tech grouping.

### 3. ARIA-Expanded on Collapsibles (WCAG 4.1.2)

Cycle 2 commit `21071397e0` added `:aria-expanded="expanded"` to the 3 sidebar collapsible buttons in `templates/dd/list.html`:

- L114 — DD Topics (Section Topics) button
- L142 — DD Statistics (Section Statistics) button
- L187 — Quick Navigation button

Verification: `grep -n ':aria-expanded' templates/dd/list.html` → 3 hits at L114, L142, L187. All 3 buttons also bind `expanded` Alpine state (`x-data="{ expanded: true }"`) and the chevron icon flips via `:class="{'rotate-180': !expanded}"`.

**Status**: FIXED (cycle 2). `templates/dd/page.html` does not use collapsible buttons — its sidebar uses x-data + setTimeout for one-time entry animation, not a toggle UI, so no aria-expanded is needed.

### 4. Focus States (WCAG 2.4.7)

Cycle 2 added `focus:outline-none focus:ring-2 focus:ring-emerald-500/40 focus:ring-inset` to the same 3 collapsible buttons (`list.html` L114, L142, L187). All other interactive elements rely on browser-default focus rings or Tailwind utility focus classes.

`templates/dd/page.html:253` — Back-to-DD CTA uses `focus:ring-4 focus:ring-emerald-800` which is visible.

`templates/dd/list.html:128` — search input uses `focus:ring-emerald-500 focus:border-emerald-500`.

Card links at L75 and quick-nav links at L199-227 do **not** explicitly declare focus styles → they will inherit browser defaults (typically a 2px outline). On dark backgrounds the default outline may have insufficient contrast.

**Status**: PASS for collapsibles (cycle 2 fix). MINOR/OPEN: per-card links (list.html:75, page.html:184 Alpine x-for) lack explicit focus-ring; should consider `focus-visible:ring-2 focus-visible:ring-emerald-500/40` parity.

### 5. Image Alt Text (WCAG 1.1.1)

`grep -n '<img' templates/dd/list.html templates/dd/page.html` → **0 hits**. Both templates use only inline `<svg>` icons (~20 in list.html, ~10 in page.html). All `<svg>` elements in collapsible buttons and card icons carry `aria-hidden="true"` (e.g. list.html L30, L116, L121, L144, L149, L189, L194, L201, L208 etc.).

Two trailing icons in `page.html:128, 175, 220, 254` lack `aria-hidden="true"`. These are decorative icons paired with adjacent text labels ("Topic Info", "DD Topics", "Related Terms", "Back to Due Diligence") so their meaning is not lost — but assistive tech may announce them as graphics.

**Status**: PASS for raster images (none used). MINOR: 4 decorative `<svg>` icons in `templates/dd/page.html` (L128, L175, L220, L254) should add `aria-hidden="true"` for consistency with list.html.

### 6. Keyboard Navigation (WCAG 2.1.1)

The 3 sidebar collapsibles in list.html use `<button type="button" @click="expanded = !expanded">` which is natively keyboard-activatable (Enter / Space). With cycle 2's `:aria-expanded` and visible focus-ring, the toggle is fully accessible via keyboard.

The pagination buttons at `page.html:195-203` (Previous / Next inside Alpine ddNav component) are also `<button>` elements with `:disabled` binding → keyboard-friendly.

The search input at `list.html:127` is a standard `<input type="text">` and tab-reachable.

The Alpine `x-show="matchesSearch(...)"` at `list.html:75` hides cards via display:none; hidden cards correctly drop out of tab order (browser default for `x-show`'s `display:none`).

**Status**: PASS for the audited interactive set. MINOR/OPEN: no explicit `Tab` order test was performed this cycle — no cycle-blocking issue but worth a Playwright keyboard walk in a follow-up.

### 7. Color Contrast (WCAG 1.4.3)

DEFERRED. Static template inspection cannot measure rendered contrast ratios. Color choices in templates suggest the following intent:

- Body text: `text-gray-300` (~ #D1D5DB) on `bg-gray-900` (~ #111827) → expected ~12:1 (PASS AAA).
- Sidebar muted: `text-gray-400` (~ #9CA3AF) on `bg-gray-800` (~ #1F2937) → expected ~6:1 (PASS AA).
- Emerald accent: `text-emerald-400` (~ #34D399) on `bg-gray-800` → expected ~7:1 (PASS AA).
- Difficulty badges (`text-green-400`, `text-blue-400`, `text-purple-400`) on dark badge backgrounds → likely PASS AA but unverified.

Recommend an axe-core or Lighthouse pass against the live site (https://prismatic-reality-com.github.io/prismatic-promo/dd/) to confirm contrast ratios in deployed CSS.

---

## Findings Table

| Issue | Severity | Status | Location | Note |
|-------|----------|--------|----------|------|
| Sidebar collapsible missing aria-expanded | High | FIXED | `templates/dd/list.html:114,142,187` | cycle 2 commit `21071397e0` |
| Sidebar collapsible missing focus ring | High | FIXED | `templates/dd/list.html:114,142,187` | cycle 2 commit `21071397e0` |
| Card grid h3 skips h2 (no `sr-only` h2) | Low | OPEN | `templates/dd/list.html:82` | Add `<h2 class="sr-only">DD Topics</h2>` above L73 |
| 4 decorative `<svg>` icons missing aria-hidden | Low | OPEN | `templates/dd/page.html:128,175,220,254` | Decorative pairing — add `aria-hidden="true"` for AT consistency |
| Card link focus ring not explicit | Medium | OPEN | `templates/dd/list.html:75`, `page.html:184` | Add `focus-visible:ring-2 focus-visible:ring-emerald-500/40` |
| Color contrast not measured | — | DEFERRED | live site | Requires axe-core/Lighthouse on rendered HTML |
| Reduced-motion preference for `x-transition` | Low | DEFERRED | `list.html:78,125,153,198`; `page.html:54,123,170,217` | Wrap Alpine transitions with `@media (prefers-reduced-motion: reduce)` opt-out |
| Tab order live walk | — | DEFERRED | full /dd/ tree | Pending Playwright keyboard scenario |
| Screen-reader announcement order | — | DEFERRED | full /dd/ tree | Pending NVDA/VoiceOver pass |
| Breadcrumb macro aria-label coverage | Low | OPEN | `templates/dd/list.html:27` | Verify `templates/macros/breadcrumbs.html` outputs `aria-label="Breadcrumb"` (page.html:30 does so explicitly) |
| 5 broken depth-2 cross-link targets | Med | OPEN | dd content files | See `dd-link-inventory.md` — link_check warnings, not a11y per se but degrades user experience |

---

## Recommendations

### Quick wins (next cycle)

1. **Add `aria-hidden="true"` to 4 decorative svgs** in `templates/dd/page.html` (L128, L175, L220, L254). One-line edits, perfectly safe.
2. **Add `focus-visible:ring-2 focus-visible:ring-emerald-500/40`** to card links at `list.html:75` and `page.html:184` for keyboard parity with cycle-2 collapsibles. Same Tailwind utility set already validated in commit `21071397e0`.
3. **Add `<h2 class="sr-only">DD Topics</h2>`** above the grid at `list.html:73` to clarify section structure for AT (no visual change).

### Medium-term

4. **Run axe-core or Pa11y CI** against the live site URL list (the 6 routes confirmed live) and fold the report into `sites/promo/reports/dd-accessibility-report-axe.json`.
5. **Add Playwright keyboard walk** test in `tests/e2e/` — Tab-through the dd index, verify focus-visible states match cycle-2 ring style, verify pagination `Previous`/`Next` are reachable.
6. **Audit `templates/macros/breadcrumbs.html`** to confirm its output carries `aria-label="Breadcrumb"` for the macro-generated breadcrumb at `list.html:27` (page.html breadcrumb at L30 already has it).

### Long-term

7. **Resolve 5 broken depth-2 targets** documented in `dd-link-inventory.md` — either create the missing `dd/{entity-management,osint-integration,graph-analysis,case-management,ma-due-diligence}.md` stubs or prune `_index.md`'s 11-topic table down to the 5 actual topics. Broken links degrade the navigational experience for all users, not just AT users.
8. **Add `prefers-reduced-motion` media query** wrapping the Alpine `x-transition` enter animations in both templates.

---

## Conclusion

After cycle 2 (commit `21071397e0`) the `/dd/` promo section meets WCAG 2.1 AA on all blocking criteria audited statically: landmarks present, single h1 per page, sidebar collapsibles toggleable via keyboard with visible focus-ring and `aria-expanded` state, no missing alt text on raster images (none used), no keyboard traps. Remaining items are LOW/MEDIUM severity polish (decorative-svg `aria-hidden`, card-link focus-ring parity, sr-only h2 grouping) plus deferred work that requires a runtime probe (color contrast measurement, screen-reader walk, Playwright keyboard scenario).

**Last-Updated**: 2026-05-03

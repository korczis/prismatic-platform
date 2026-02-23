---
policy-spec: "1.0"
name: "flowbite-sidebar-layout"
version: "1.1.0"
description: "Enforces Flowbite-compliant responsive sidebar patterns in promo site templates"
enforcement: mandatory
scope: "sites/promo/templates/**/*.html"
created: "2026-02-18"
updated: "2026-02-23"
doctrine: "no-mercy-no-doubts"
compliance: mandatory
---

# Flowbite Sidebar Layout Policy

## Purpose

Enforce consistent, non-overlapping responsive sidebar layouts across all promo site templates.
Prevents sidebar content from overlapping main content on mobile/tablet viewports.

## Reference

- Flowbite Sidebar: https://flowbite.com/docs/components/sidebar/
- Flowbite Drawer: https://flowbite.com/docs/components/drawer/
- Project Reference: `sites/promo/FLOWBITE-REFERENCE.md`

## Rules

### R1: Sidebar Container MUST Have `hidden lg:block` (MANDATORY)

Every sidebar `<div>` in a grid layout MUST include `hidden lg:block` classes.

**Correct**:
```html
<div class="hidden lg:block space-y-6">
```

**Incorrect** (causes overlap on mobile):
```html
<div class="space-y-6">
```

**Rationale**: Without `hidden lg:block`, the sidebar renders inline below the main content
on mobile but overlaps on tablet-sized screens where grid columns aren't active.

### R2: Grid Container MUST Use `lg:` Breakpoint (MANDATORY)

Grid layouts with sidebars MUST use `lg:grid-cols-*`, NOT `md:grid-cols-*`.

**Correct**:
```html
<div class="grid gap-8 lg:grid-cols-4">
```

**Incorrect**:
```html
<div class="grid gap-8 md:grid-cols-4">
```

### R3: Main Content MUST Use Matching `lg:col-span-*` (MANDATORY)

```html
<!-- 3/4 + 1/4 layout -->
<div class="lg:col-span-3"><!-- main --></div>
<div class="hidden lg:block space-y-6"><!-- sidebar --></div>

<!-- 2/3 + 1/3 layout -->
<div class="lg:col-span-2"><!-- main --></div>
<div class="hidden lg:block space-y-6"><!-- sidebar --></div>
```

### R4: No Fixed Sidebar Without Mobile Toggle (MANDATORY)

If using Flowbite's fixed sidebar pattern (`fixed top-0 left-0 z-40 w-64`),
a mobile toggle button with `sm:hidden` MUST be present.

### R5: Prose Content Wrapper (MANDATORY)

Section content (`{{ section.content | safe }}`) MUST be wrapped in a
`<div class="prose prose-invert prose-lg ...">` container, NEVER `<p>` tags.

### R6: Dark Mode Direct Classes Only (MANDATORY)

Use `bg-gray-900`, `text-white`, `border-gray-700` directly.
Do NOT use `dark:` prefix conditionals - the site is always dark.

### R7: Section Content MUST Be Inline Within Main Column (MANDATORY)

`{{ section.content | safe }}` MUST render inside the `lg:col-span-3` main content column,
after cards/tiles and pagination. It MUST NOT be placed in a standalone full-width `<section>`
outside the grid layout.

**Correct** (inline after pagination, inside main column):
```html
<div class="lg:col-span-3">
    <!-- cards, pagination, etc. -->
    <div class="mt-10 prose prose-invert prose-lg max-w-none text-gray-300 leading-relaxed">
        {{ section.content | safe }}
    </div>
</div>
```

**Incorrect** (standalone section outside grid):
```html
</section> <!-- grid section ends -->
<section class="bg-gray-900 py-12 border-t border-white/5">
    <div class="max-w-screen-xl px-4 mx-auto">
        <div class="prose prose-invert prose-lg max-w-none">
            {{ section.content | safe }}
        </div>
    </div>
</section>
```

**Rationale**: Placing content in a separate full-width section creates a visual disconnect
from the sidebar grid layout and breaks the page's content hierarchy.

## Template Patterns

### Section List Template (3/4 + 1/4)

Templates: `*/list.html`

```html
<section class="bg-gray-900 py-12 lg:py-16">
    <div class="max-w-screen-xl px-4 mx-auto">
        <div class="grid gap-8 lg:grid-cols-4">
            <div class="lg:col-span-3">
                <!-- Section content -->
            </div>
            <div class="hidden lg:block space-y-6">
                <!-- Sidebar widgets -->
                {{ sidebar::full_sidebar(current_path=current_path) }}
            </div>
        </div>
    </div>
</section>
```

### Page/Detail Template (2/3 + 1/3)

Templates: `*/page.html`, `*/detail.html`

```html
<section class="bg-gray-900 py-12 lg:py-16">
    <div class="max-w-screen-xl px-4 mx-auto">
        <div class="grid gap-8 lg:grid-cols-3">
            <div class="lg:col-span-2">
                <div class="prose prose-invert prose-lg max-w-none">
                    {{ page.content | safe }}
                </div>
            </div>
            <div class="hidden lg:block space-y-6">
                <!-- Sidebar widgets -->
            </div>
        </div>
    </div>
</section>
```

## Validation

Automated validation via `scripts/validate-flowbite-sidebar.sh`.

### Checks

1. All sidebar `<div>` elements in grid layouts have `hidden lg:block`
2. No `<p>` tags wrapping `{{ section.content | safe }}`
3. Grid containers use `lg:grid-cols-*` (not `md:grid-cols-*`)
4. No `dark:` prefixed classes (direct dark classes only)

## Violations

| Level | Description | Action |
|-------|-------------|--------|
| V1 | Missing `hidden lg:block` on sidebar | BLOCK COMMIT |
| V2 | `<p>` wrapping section.content | BLOCK COMMIT |
| V3 | Wrong breakpoint on grid | WARNING |
| V4 | `dark:` prefix usage | WARNING |
| V5 | `section.content` outside main grid column | BLOCK COMMIT |

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  pre-commit: scripts/validate-flowbite-sidebar.sh
```

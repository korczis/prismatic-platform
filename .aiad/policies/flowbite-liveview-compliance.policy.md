---
policy-spec: "1.0"
name: "flowbite-liveview-compliance"
version: "1.1.0"
description: "Enforces Flowbite LLM best practices across all Phoenix LiveView templates"
enforcement: mandatory
scope: "apps/prismatic_web/lib/prismatic_web/live/**/*.heex"
created: "2026-03-12"
updated: "2026-03-12"
doctrine: "no-mercy-no-doubts"
compliance: mandatory
---

# FLLM-LV — Soulad LiveView šablon s Flowbite (Flowbite LiveView Compliance Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika **specializuje obecnou FLLM doktrínu pro Phoenix LiveView prostředí** — tedy pro `.heex` šablony pod `apps/prismatic_web/lib/prismatic_web/live/`. Zatímco kořenová FLLM politika definuje principy CSS hygieny napříč celou platformou, tento dokument popisuje **konkrétní HEEx patterny**, které musí každý LiveView template následovat. Důvod existence: LiveView šablony mají specifické konstrukty (`phx-submit`, `phx-click`, `:if=`, slots), které se kombinují s Tailwind utility třídami — bez explicitních patternů by každý vývojář vytvářel vlastní styl a konzistence by se rozpadla.

Politika definuje **10 povinných pravidel (R1-R10)**: R1 page container struktura (`p-4 sm:p-6 space-y-6` wrapper s header + content), R2 grid layouts (`grid gap-4 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4` pro karty, `lg:grid-cols-4` s `lg:col-span-3` + `lg:col-span-1` pro dashboard se sidebarem), R3 card komponenty (`bg-white/[0.03] rounded-lg border border-white/5` jako default, stats cards s ikonou v `bg-indigo-500/20`), R4 button patterny (primary indigo, secondary `bg-white/5`, success emerald, danger red — všechny s `focus:ring-4` pro accessibility), R5 form komponenty (`bg-gray-800` inputs s `border-gray-600`, label nahoře, helper text dole), R6 tabulky (`overflow-x-auto` wrapper, `bg-gray-800` thead, `hover:bg-white/5` rows, empty state s SVG ikonou), R7 modaly (Alpine.js `x-show` + `x-transition` patterns), R8 dark mode (přímé třídy `bg-gray-950`/`bg-white/[0.03]` — žádný `dark:` prefix), R9 responsive design (mobile-first, `sm:` breakpoint pro tablet, `lg:` pro desktop), R10 Alpine.js integrace (dropdowns s `@click.outside`, tabs s `:class` conditionals, vše s `x-transition`).

Politika **prioritizuje compliance areas P1-P3**: P1 critical user-facing pages (`/hub/dashboard`, `/labs/*`, `/hub/osint/*`, `/hub/dd/*`, `/hub/perimeter/*`), P2 feature pages (investigation dashboards, analytics, admin), P3 internal tools (debug pages, dev tools). Implementační strategie probíhá ve 4 fázích: template standards (tento dokument), priority page updates, systematic rollout, validation automation. Vynucování je aktuálně manuální (manual review), automatizovaný `scripts/validate-flowbite-liveview.sh` je plánovaná položka. Hlavní benefit je sjednocený UX napříč 1 191+ routami, mobile-first responsive design, konzistentní dark theme bez `dark:` šumu, hladké Alpine.js interakce a WCAG-compliant accessibility patterny.

## Original English specification

## Purpose

Enforce consistent Flowbite LLM best practices across all Phoenix LiveView templates to ensure:
- Modern, responsive UI design
- Consistent dark theme implementation
- Proper Alpine.js component integration
- Mobile-first responsive design patterns
- Accessibility compliance

## Reference

- **Flowbite LLM Documentation**: https://flowbite.com/docs/getting-started/llm/
- **Project Reference**: `sites/promo/FLOWBITE-REFERENCE.md`
- **Promo Site Policy**: `.aiad/policies/flowbite-sidebar-layout.policy.md`

## Core Rules

### R1: Page Container Structure (MANDATORY)

All LiveView templates MUST use proper Flowbite page container structure:

```heex
<div class="p-4 sm:p-6 space-y-6">
  <!-- Page Header -->
  <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
    <div>
      <h1 class="text-2xl sm:text-3xl font-bold text-white">Page Title</h1>
      <p class="mt-1 text-sm text-gray-400">Page description</p>
    </div>
    <!-- Actions -->
    <div class="flex flex-wrap gap-2">
      <!-- Action buttons -->
    </div>
  </div>

  <!-- Page Content -->
  <div class="space-y-6">
    <!-- Content sections -->
  </div>
</div>
```

### R2: Grid Layouts (MANDATORY)

Use responsive grid patterns with proper breakpoints:

```heex
<!-- Cards Grid -->
<div class="grid gap-4 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
  <!-- Cards -->
</div>

<!-- Metrics Grid -->
<div class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
  <!-- Metric cards -->
</div>

<!-- Dashboard Layout -->
<div class="grid gap-6 lg:grid-cols-4">
  <div class="lg:col-span-3">
    <!-- Main content -->
  </div>
  <div class="lg:col-span-1">
    <!-- Sidebar content -->
  </div>
</div>
```

### R3: Card Components (MANDATORY)

Use Flowbite card patterns for all content containers:

```heex
<!-- Standard Card -->
<div class="p-4 bg-white/[0.03] rounded-lg border border-white/5">
  <!-- Card content -->
</div>

<!-- Stats Card -->
<div class="p-6 bg-white/[0.03] rounded-xl border border-white/10">
  <div class="flex items-center justify-between">
    <div>
      <p class="text-sm font-medium text-gray-400">Metric Name</p>
      <p class="text-2xl font-bold text-white">{{ value }}</p>
    </div>
    <div class="p-3 bg-indigo-500/20 rounded-xl">
      <!-- Icon -->
    </div>
  </div>
</div>

<!-- Interactive Card with Alpine.js -->
<div
  x-data="{ expanded: false }"
  class="p-4 bg-white/[0.03] rounded-lg border border-white/5 hover:border-white/10 transition-colors"
>
  <button
    @click="expanded = !expanded"
    class="w-full flex items-center justify-between"
  >
    <span class="text-lg font-semibold text-white">Card Title</span>
    <svg
      class="w-5 h-5 text-gray-400 transition-transform"
      :class="{ 'rotate-180': expanded }"
      fill="none" stroke="currentColor" viewBox="0 0 24 24"
    >
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
    </svg>
  </button>

  <div x-show="expanded" x-collapse class="mt-4 pt-4 border-t border-white/5">
    <!-- Expandable content -->
  </div>
</div>
```

### R4: Button Patterns (MANDATORY)

Use consistent Flowbite button styles:

```heex
<!-- Primary Button -->
<button class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-indigo-300/50">
  Primary Action
</button>

<!-- Secondary Button -->
<button class="px-4 py-2 text-sm font-medium text-gray-300 bg-white/5 border border-white/10 rounded-lg hover:bg-white/10 focus:outline-none focus:ring-4 focus:ring-white/20">
  Secondary Action
</button>

<!-- Success Button -->
<button class="px-4 py-2 text-sm font-medium text-white bg-emerald-600 rounded-lg hover:bg-emerald-700 focus:outline-none focus:ring-4 focus:ring-emerald-300/50">
  Success Action
</button>

<!-- Danger Button -->
<button class="px-4 py-2 text-sm font-medium text-white bg-red-600 rounded-lg hover:bg-red-700 focus:outline-none focus:ring-4 focus:ring-red-300/50">
  Danger Action
</button>

<!-- Icon Button -->
<button class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700">
  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
    <!-- Icon path -->
  </svg>
  Button Text
</button>
```

### R5: Form Components (MANDATORY)

Use Flowbite form patterns for inputs and form elements:

```heex
<!-- Form Container -->
<form class="space-y-6" phx-submit="submit_form">
  <!-- Input Group -->
  <div>
    <label class="block mb-2 text-sm font-medium text-gray-300">
      Field Label
    </label>
    <input
      type="text"
      name="field_name"
      class="block w-full p-2.5 bg-gray-800 border border-gray-600 placeholder-gray-400 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
      placeholder="Placeholder text"
    >
    <p class="mt-2 text-xs text-gray-400">Helper text here.</p>
  </div>

  <!-- Select Dropdown -->
  <div>
    <label class="block mb-2 text-sm font-medium text-gray-300">
      Select Option
    </label>
    <select class="block w-full p-2.5 bg-gray-800 border border-gray-600 placeholder-gray-400 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500">
      <option value="">Choose an option</option>
      <!-- Options -->
    </select>
  </div>

  <!-- Form Actions -->
  <div class="flex flex-col sm:flex-row gap-3">
    <button
      type="submit"
      class="w-full sm:w-auto px-5 py-2.5 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-indigo-300/50"
    >
      Submit
    </button>
    <button
      type="button"
      class="w-full sm:w-auto px-5 py-2.5 text-sm font-medium text-gray-300 bg-white/5 border border-white/10 rounded-lg hover:bg-white/10"
    >
      Cancel
    </button>
  </div>
</form>
```

### R6: Table Components (MANDATORY)

Use Flowbite table patterns for data display:

```heex
<!-- Responsive Table Container -->
<div class="relative overflow-x-auto bg-white/[0.03] rounded-lg border border-white/10">
  <table class="w-full text-sm text-left text-gray-400">
    <thead class="text-xs text-gray-400 uppercase bg-gray-800 border-b border-white/10">
      <tr>
        <th scope="col" class="px-6 py-3">Column 1</th>
        <th scope="col" class="px-6 py-3">Column 2</th>
        <th scope="col" class="px-6 py-3">Actions</th>
      </tr>
    </thead>
    <tbody>
      <tr class="border-b border-white/5 hover:bg-white/5">
        <td class="px-6 py-4 font-medium text-white">Data 1</td>
        <td class="px-6 py-4">Data 2</td>
        <td class="px-6 py-4">
          <button class="text-indigo-400 hover:text-indigo-300">Edit</button>
        </td>
      </tr>
    </tbody>
  </table>
</div>

<!-- Empty State -->
<div class="flex flex-col items-center justify-center py-12 text-center">
  <svg class="w-12 h-12 text-gray-600 mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
    <!-- Empty state icon -->
  </svg>
  <h3 class="text-lg font-medium text-gray-300 mb-2">No data available</h3>
  <p class="text-sm text-gray-500">Get started by adding your first item.</p>
</div>
```

### R7: Modal Components (MANDATORY)

Use Flowbite modal patterns for overlays:

```heex
<!-- Modal Background -->
<div
  x-show="showModal"
  x-transition:enter="transition ease-out duration-300"
  x-transition:enter-start="opacity-0"
  x-transition:enter-end="opacity-100"
  x-transition:leave="transition ease-in duration-200"
  x-transition:leave-start="opacity-100"
  x-transition:leave-end="opacity-0"
  class="fixed inset-0 z-50 overflow-y-auto"
  style="display: none;"
>
  <!-- Backdrop -->
  <div class="fixed inset-0 bg-black/50" @click="showModal = false"></div>

  <!-- Modal -->
  <div class="flex min-h-full items-end justify-center p-4 text-center sm:items-center sm:p-0">
    <div
      x-transition:enter="transition ease-out duration-300"
      x-transition:enter-start="opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"
      x-transition:enter-end="opacity-100 translate-y-0 sm:scale-100"
      x-transition:leave="transition ease-in duration-200"
      x-transition:leave-start="opacity-100 translate-y-0 sm:scale-100"
      x-transition:leave-end="opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"
      class="relative transform overflow-hidden rounded-lg bg-gray-900 border border-white/10 text-left shadow-xl transition-all sm:my-8 sm:w-full sm:max-w-lg"
    >
      <!-- Modal Header -->
      <div class="px-6 py-4 border-b border-white/10">
        <h3 class="text-lg font-medium leading-6 text-white">Modal Title</h3>
      </div>

      <!-- Modal Body -->
      <div class="px-6 py-4">
        <p class="text-sm text-gray-400">Modal content goes here.</p>
      </div>

      <!-- Modal Footer -->
      <div class="px-6 py-4 bg-gray-800/50 flex flex-col sm:flex-row gap-3 sm:gap-2 sm:justify-end">
        <button
          @click="showModal = false"
          class="w-full sm:w-auto px-4 py-2 text-sm font-medium text-gray-300 bg-white/5 border border-white/10 rounded-lg hover:bg-white/10"
        >
          Cancel
        </button>
        <button class="w-full sm:w-auto px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700">
          Confirm
        </button>
      </div>
    </div>
  </div>
</div>
```

### R8: Dark Mode Classes (MANDATORY)

Use direct dark classes consistently (NO `dark:` conditionals):

| Component | Background | Text | Border |
|-----------|------------|------|--------|
| **Page** | `bg-gray-950` | `text-white` | - |
| **Cards** | `bg-white/[0.03]` | `text-white` | `border-white/5` |
| **Forms** | `bg-gray-800` | `text-white` | `border-gray-600` |
| **Tables** | `bg-white/[0.03]` | `text-gray-400` | `border-white/10` |
| **Buttons** | `bg-indigo-600` | `text-white` | - |

### R9: Responsive Design (MANDATORY)

Use mobile-first responsive patterns:

```heex
<!-- Responsive Spacing -->
<div class="p-4 sm:p-6">

<!-- Responsive Typography -->
<h1 class="text-xl sm:text-2xl lg:text-3xl font-bold text-white">

<!-- Responsive Grid -->
<div class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">

<!-- Responsive Flex -->
<div class="flex flex-col sm:flex-row sm:items-center gap-4">

<!-- Responsive Visibility -->
<div class="hidden sm:block">Desktop only</div>
<div class="block sm:hidden">Mobile only</div>
```

### R10: Alpine.js Integration (MANDATORY)

Use Alpine.js for interactive components:

```heex
<!-- Dropdown Component -->
<div x-data="{ open: false }" class="relative">
  <button
    @click="open = !open"
    @click.outside="open = false"
    class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg"
  >
    Dropdown
    <svg class="w-4 h-4 ml-2 transition-transform" :class="{ 'rotate-180': open }">
      <!-- Chevron icon -->
    </svg>
  </button>

  <div
    x-show="open"
    x-transition:enter="transition ease-out duration-100"
    x-transition:enter-start="opacity-0 scale-95"
    x-transition:enter-end="opacity-100 scale-100"
    class="absolute right-0 mt-2 w-48 bg-gray-900 rounded-lg shadow-xl border border-white/10 py-1 z-10"
  >
    <!-- Dropdown items -->
  </div>
</div>

<!-- Tabs Component -->
<div x-data="{ activeTab: 'tab1' }">
  <div class="flex space-x-1 bg-gray-800/50 p-1 rounded-lg">
    <button
      @click="activeTab = 'tab1'"
      :class="activeTab === 'tab1' ? 'bg-indigo-600 text-white' : 'text-gray-400 hover:text-white'"
      class="px-3 py-2 text-sm font-medium rounded-md transition-colors"
    >
      Tab 1
    </button>
    <button
      @click="activeTab = 'tab2'"
      :class="activeTab === 'tab2' ? 'bg-indigo-600 text-white' : 'text-gray-400 hover:text-white'"
      class="px-3 py-2 text-sm font-medium rounded-md transition-colors"
    >
      Tab 2
    </button>
  </div>

  <div class="mt-4">
    <div x-show="activeTab === 'tab1'" x-transition>Tab 1 content</div>
    <div x-show="activeTab === 'tab2'" x-transition>Tab 2 content</div>
  </div>
</div>
```

## Validation

### Manual Checks

1. **Container Structure**: Page uses proper container and spacing
2. **Responsive Design**: Works on mobile, tablet, desktop
3. **Dark Theme**: Consistent dark theme implementation
4. **Interactive Elements**: Alpine.js components work properly
5. **Accessibility**: Proper ARIA labels and keyboard navigation

### Automated Validation (Future)

```bash
# Create validation script
scripts/validate-flowbite-liveview.sh

# Check patterns:
# - Proper container structure
# - Responsive classes usage
# - Dark theme consistency
# - Alpine.js patterns
# - Button/form/card compliance
```

## Priority Compliance Areas

### P1: Critical Pages (User-Facing)
- `/hub/dashboard` - Main dashboard
- `/labs/*` - Interactive labs
- `/hub/osint/*` - OSINT tools
- `/hub/dd/*` - Due Diligence
- `/hub/perimeter/*` - EASM

### P2: Feature Pages
- Investigation dashboards
- Analytics pages
- Admin interfaces
- Monitoring dashboards

### P3: Internal Tools
- Debug pages
- Development tools
- System diagnostics

## Implementation Strategy

### Phase 1: Template Standards (This Policy)
Create consistent Flowbite patterns for all component types

### Phase 2: Priority Page Updates
Update P1 critical pages to follow standards

### Phase 3: Systematic Rollout
Update remaining pages in priority order

### Phase 4: Validation Automation
Create automated compliance checking

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "1.0.0"
  compliance: mandatory
  scope: "apps/prismatic_web/lib/prismatic_web/live/**/*.heex"
  validation: manual_review
```

## Benefits

- **Consistent UX**: Unified design language across platform
- **Responsive Design**: Mobile-first approach with proper breakpoints
- **Dark Theme**: Consistent dark mode implementation
- **Interactive Components**: Smooth Alpine.js interactions
- **Developer Experience**: Clear patterns and reusable components
- **Accessibility**: WCAG compliant components
- **Maintenance**: Easier to maintain and update UI components
+++
title = "Flowbite"
weight = 9
[extra]
category = "architecture"
description = "TailwindCSS component library used across all platform dashboards"
related_terms = ["tailwindcss", "phoenix-liveview", "liveview", "phoenix", "easm", "clean-run"]
+++

## Definition

Flowbite is an open-source UI component library built entirely on [TailwindCSS](@/glossary/tailwindcss.md) utility classes, providing a comprehensive collection of pre-designed, accessible, and interactive components for building modern web interfaces. Unlike monolithic CSS frameworks that ship their own styling system, Flowbite components are composed exclusively from TailwindCSS utilities, meaning they inherit the framework's utility-first philosophy, JIT compilation benefits, and design token consistency without introducing any custom CSS or additional styling abstraction layers.

The library provides over 50 component categories---from basic elements like buttons, badges, and alerts to complex interactive components like dropdowns, modals, datepickers, and data tables---each implementing WAI-ARIA accessibility guidelines, keyboard navigation, and screen reader support out of the box. Interactive behaviors (opening modals, toggling dropdowns, managing accordion state) are powered by lightweight vanilla JavaScript or Alpine.js integration, avoiding heavy framework dependencies while maintaining framework agnosticism across React, Vue, Svelte, Angular, and server-rendered environments like [Phoenix LiveView](@/glossary/liveview.md).

Flowbite's design philosophy centers on providing production-ready components that require zero custom CSS while remaining fully customizable through TailwindCSS's existing configuration and utility override mechanisms. Every component is designed with full dark mode support through TailwindCSS's `dark:` variant system, consistent spacing using the default spacing scale, and responsive layouts through breakpoint prefixes. This makes Flowbite a natural extension of TailwindCSS rather than a competing styling system.

## Component Catalog

Flowbite organizes its components into functional categories, each addressing a specific UI pattern:

| Category | Components | Description |
|----------|-----------|-------------|
| **Layout** | Container, Grid, Spacing | Page structure and responsive layouts |
| **Navigation** | Navbar, Sidebar, Breadcrumb, Tabs, Pagination | User navigation patterns |
| **Data Display** | Table, List, Card, Timeline, Badge | Presenting structured information |
| **Forms** | Input, Select, Checkbox, Radio, Toggle, File Upload | User input collection |
| **Feedback** | Alert, Toast, Modal, Drawer, Popover, Tooltip | User notifications and dialogs |
| **Overlay** | Dropdown, Modal, Drawer, Popover | Content layered above the page |
| **Progress** | Progress Bar, Spinner, Skeleton | Loading and status indicators |
| **Typography** | Heading, Paragraph, Link, Blockquote | Text presentation |

## Alpine.js Integration

Flowbite's interactive components use Alpine.js for client-side behavior management. Alpine.js provides a declarative, HTML-attribute-based approach to adding interactivity that aligns perfectly with TailwindCSS's markup-centric philosophy:

```html
<!-- Flowbite dropdown with Alpine.js -->
<div x-data="{ open: false }" class="relative">
  <button @click="open = !open"
    class="text-white bg-blue-700 hover:bg-blue-800 rounded-lg px-5 py-2.5
           text-sm font-medium inline-flex items-center">
    Filter Assets
    <svg class="w-2.5 h-2.5 ml-2.5" fill="none" viewBox="0 0 10 6">
      <path stroke="currentColor" stroke-linecap="round"
            stroke-linejoin="round" stroke-width="2" d="m1 1 4 4 4-4"/>
    </svg>
  </button>

  <div x-show="open" @click.away="open = false"
    x-transition:enter="transition ease-out duration-100"
    x-transition:enter-start="opacity-0 scale-95"
    x-transition:enter-end="opacity-100 scale-100"
    x-transition:leave="transition ease-in duration-75"
    x-transition:leave-start="opacity-100 scale-100"
    x-transition:leave-end="opacity-0 scale-95"
    class="absolute z-10 mt-2 w-56 rounded-lg bg-gray-800 shadow-lg ring-1
           ring-black ring-opacity-5 divide-y divide-gray-700">
    <div class="p-3">
      <label class="flex items-center p-2 rounded hover:bg-gray-700">
        <input type="checkbox" class="w-4 h-4 text-blue-600 rounded
               bg-gray-600 border-gray-500">
        <span class="ml-2 text-sm text-gray-300">Critical Assets</span>
      </label>
    </div>
  </div>
</div>
```

The Alpine.js integration enables component behaviors like:

- **Dropdowns**: Toggle visibility with click-away dismissal and keyboard navigation
- **Modals**: Overlay management with focus trapping, ESC key dismissal, and scroll locking
- **Accordions**: Collapsible content sections with exclusive or multi-open modes
- **Tabs**: Content switching with URL hash synchronization
- **Toasts**: Auto-dismissing notifications with progress indicators

## Accessibility Features

Flowbite components implement WAI-ARIA (Web Accessibility Initiative - Accessible Rich Internet Applications) guidelines:

| Feature | Implementation | Standard |
|---------|---------------|----------|
| **ARIA Roles** | `role="dialog"`, `role="menu"`, `role="alert"` | WAI-ARIA 1.2 |
| **Keyboard Navigation** | Tab, Enter, Space, Escape, Arrow keys | WCAG 2.1 |
| **Focus Management** | Focus trapping in modals, focus restoration | WCAG 2.1 Level AA |
| **Screen Readers** | `aria-label`, `aria-describedby`, `aria-expanded` | WAI-ARIA 1.2 |
| **Color Contrast** | Minimum 4.5:1 ratio for text | WCAG 2.1 Level AA |
| **Reduced Motion** | Respects `prefers-reduced-motion` | WCAG 2.1 Level AAA |

## Data Table Component

Data tables are one of the most heavily used Flowbite components in the Prismatic Platform, powering asset inventories, compliance reports, and security rating displays:

```html
<!-- Flowbite data table for asset inventory -->
<div class="relative overflow-x-auto shadow-md rounded-lg">
  <table class="w-full text-sm text-left text-gray-400">
    <thead class="text-xs uppercase bg-gray-700 text-gray-400">
      <tr>
        <th scope="col" class="px-6 py-3">Domain</th>
        <th scope="col" class="px-6 py-3">Type</th>
        <th scope="col" class="px-6 py-3">Grade</th>
        <th scope="col" class="px-6 py-3">Score</th>
        <th scope="col" class="px-6 py-3">Last Seen</th>
      </tr>
    </thead>
    <tbody>
      <tr class="bg-gray-800 border-b border-gray-700 hover:bg-gray-600">
        <td class="px-6 py-4 font-medium text-white whitespace-nowrap">
          example.com
        </td>
        <td class="px-6 py-4">Domain</td>
        <td class="px-6 py-4">
          <span class="bg-green-900 text-green-300 text-xs font-medium px-2.5
                 py-0.5 rounded">A</span>
        </td>
        <td class="px-6 py-4">850</td>
        <td class="px-6 py-4">2026-02-14</td>
      </tr>
    </tbody>
  </table>
</div>
```

Table features include sortable columns, row selection with checkboxes, pagination controls, search/filter inputs, and responsive horizontal scrolling for mobile viewports.

## Modal and Dialog Components

Modals provide focused interaction surfaces for confirmations, detail views, and form inputs:

```html
<!-- Flowbite modal for compliance details -->
<div x-data="{ showModal: false }">
  <button @click="showModal = true"
    class="text-blue-500 hover:underline text-sm">
    View Details
  </button>

  <div x-show="showModal" x-cloak
    class="fixed inset-0 z-50 flex items-center justify-center p-4
           bg-gray-900 bg-opacity-75"
    @keydown.escape.window="showModal = false">
    <div class="relative w-full max-w-2xl bg-gray-800 rounded-lg shadow-xl"
      @click.away="showModal = false">
      <div class="flex items-center justify-between p-4 border-b border-gray-700">
        <h3 class="text-xl font-semibold text-white">NIS2 Compliance Details</h3>
        <button @click="showModal = false"
          class="text-gray-400 hover:text-white rounded-lg text-sm p-1.5">
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10
              8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293
              4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0
              01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"/>
          </svg>
        </button>
      </div>
      <div class="p-6 space-y-4">
        <!-- Compliance assessment content -->
      </div>
    </div>
  </div>
</div>
```

## Context in Prismatic

The Prismatic Platform uses Flowbite 2.3 as its standard component library for all [LiveView](@/glossary/liveview.md) dashboards and web interfaces across 89 umbrella applications. The library is a core part of the platform's UI stack alongside [TailwindCSS](@/glossary/tailwindcss.md) 3.4 and Alpine.js 3.13.5.

**Dashboard Components**: The [Perimeter EASM](@/glossary/easm.md) dashboard at `/perimeter` uses Flowbite data tables for asset inventory display, badge components for security grade visualization (color-coded A-F grades), progress bars for compliance scores, and card layouts for metric summaries.

**Navigation Protection**: Platform development rules specifically mandate that `phx-click` handlers on Flowbite dropdowns must never be broken during code changes. This navigation protection rule exists because dropdown menus in the LiveView dashboards combine Flowbite's JavaScript toggle behavior with Phoenix's server-side event handling, and breaking either layer renders navigation unusable.

**Promo Site Integration**: The public promo site at `sites/promo/` uses Flowbite 2.3 integrated with Alpine.js 3.13.5 for interactive features including agent registry filtering, glossary search, capability browsing, and section navigation. The Flowbite plugin is loaded in the TailwindCSS configuration to ensure all component utility classes are included in the generated CSS.

**Installation and Configuration**:

```javascript
// In tailwind.config.js
module.exports = {
  content: [
    // ... template paths
    "../deps/flowbite/**/*.js",   // Include Flowbite JS for class scanning
    "./node_modules/flowbite/**/*.js"  // NPM-installed Flowbite
  ],
  plugins: [
    require('flowbite/plugin')     // Register Flowbite's TailwindCSS plugin
  ]
}
```

**Component Usage Patterns**:

| Component | Platform Usage | Route |
|-----------|---------------|-------|
| **Data Table** | Asset inventory, agent registry, compliance reports | `/perimeter/assets` |
| **Dropdown** | Filter menus, action menus, navigation | All dashboards |
| **Modal** | Detail views, confirmations, compliance deep-dives | `/perimeter/compliance` |
| **Badge** | Security grades, status indicators, priority labels | `/perimeter` |
| **Card** | Metric summaries, feature highlights, overview panels | `/perimeter`, promo site |
| **Alert** | Security warnings, system notifications, validation errors | All dashboards |
| **Sidebar** | Main navigation, section navigation | `/perimeter/*` |
| **Tabs** | Content organization, view switching | `/perimeter/easm` |

## Flowbite vs Other Component Libraries

| Library | CSS Framework | Bundle Size | Dark Mode | Accessibility |
|---------|--------------|-------------|-----------|---------------|
| **Flowbite** | TailwindCSS | ~15KB JS | Full support | WAI-ARIA |
| **DaisyUI** | TailwindCSS | CSS only | Full support | Partial |
| **Headless UI** | Any | ~10KB JS | Manual | Full WAI-ARIA |
| **Radix UI** | Any | Per-component | Manual | Full WAI-ARIA |
| **Bootstrap** | Own CSS | ~60KB CSS + JS | v5.3+ | WAI-ARIA |
| **Material UI** | Own CSS-in-JS | ~300KB | Full support | WAI-ARIA |

Flowbite was chosen for the Prismatic Platform because it provides the best balance of TailwindCSS integration (zero custom CSS), interactive components (Alpine.js-powered), accessibility compliance, and dark mode support within the constraint of the platform's TailwindCSS-first mandate.

## Related Terms

- [TailwindCSS](@/glossary/tailwindcss.md) - The underlying CSS framework that Flowbite extends with components
- [LiveView](@/glossary/liveview.md) - Server-side rendering framework consuming Flowbite components
- [Phoenix](@/glossary/phoenix.md) - Web framework providing the application layer
- [EASM](@/glossary/easm.md) - Dashboard using Flowbite components for asset inventory and compliance views
- [Clean Run](@/glossary/clean-run.md) - Quality standard extending to UI code consistency
- [Channel](@/glossary/channel.md) - Real-time communication backing live dashboard updates
- [WebSocket](@/glossary/websocket.md) - Transport protocol enabling real-time Flowbite component updates
- [PubSub](@/glossary/pubsub.md) - Event system triggering dashboard component refreshes
- [Observability](@/glossary/observability.md) - Monitoring dashboards built with Flowbite components
- [Docker](@/glossary/docker.md) - Container builds including Flowbite dependency installation

## See Also

- [Architecture](@/architecture/_index.md) - Platform UI architecture and component strategy
- [Technologies](@/technologies/_index.md) - Technology stack details
- [Apps](@/apps/_index.md) - Applications using Flowbite components

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
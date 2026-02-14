+++
title = "Alpine.js"
weight = 22
[extra]
category = "frontend"
description = "Lightweight reactive JavaScript framework for composing behavior directly in HTML markup"
url = "https://alpinejs.dev"
version = "3.13+"
icon = "alpine"
color = "cyan"
+++

## Overview

Alpine.js is the client-side reactive framework used in the Prismatic Platform for interactive UI behaviors that complement [Phoenix LiveView](@/glossary/phoenix-liveview.md)'s server-rendered approach. At just ~15KB, Alpine provides reactive data binding, event handling, and DOM manipulation through declarative HTML attributes -- no build step required.

The Prismatic Platform uses Alpine.js for client-side-only interactions: search filtering, tab switching, dropdown menus, modal dialogs, and data table sorting. These interactions benefit from instant client-side response without a server round-trip, improving perceived performance for common UI operations. On the promotional site built with [Zola](@/technologies/zola.md), Alpine handles the entire [registry](@/glossary/registry-otp.md) filtering system, allowing visitors to search and filter through 404 agents, 211 commands, and 45 technologies entirely in the browser without any backend calls.

Alpine's `x-data`, `x-bind`, and `x-on` directives integrate cleanly with Zola's static site generation for the platform's documentation and promotional sites, while also working alongside LiveView in the main application. This dual-context usage means Alpine components are authored once and deployed across both static and dynamic contexts without modification.

## Key Features

- **Declarative Syntax**: `x-data`, `x-show`, `x-bind`, `x-on` directives embedded directly in HTML markup
- **Reactive Data**: Automatic DOM updates when underlying data properties change, with no manual re-rendering
- **Transitions**: Built-in CSS transition support with `x-transition` for smooth show/hide animations
- **No Build Step**: Script tag inclusion only -- no webpack, no bundler, no compilation required
- **Small Footprint**: ~15KB minified and gzipped, contributing minimal overhead to page load
- **Component Pattern**: Reusable behaviors registered via `Alpine.data()` for structured, testable components
- **LiveView Compatibility**: Works alongside [Phoenix LiveView](@/technologies/phoenix-liveview.md) without DOM conflicts

## Platform Integration

Alpine.js powers client-side filtering and interactions across all list views on the promo site, including the [agent registry](@/glossary/agent-registry.md), command catalog, and technology explorer pages.

```html
<!-- Alpine.js powered search and filter for technology registry -->
<div x-data="techTable()">
    <input type="text"
           x-model="searchQuery"
           @input="filterTech()"
           class="bg-gray-800 text-white border-gray-700 rounded-lg px-4 py-2 w-full"
           placeholder="Search technologies...">

    <div class="flex gap-2 mt-3">
        <template x-for="cat in categories" :key="cat">
            <button @click="toggleCategory(cat)"
                    :class="activeCategory === cat ? 'bg-blue-600' : 'bg-gray-700'"
                    class="px-3 py-1 rounded-full text-sm text-white"
                    x-text="cat"></button>
        </template>
    </div>

    <template x-for="tech in paginatedTech" :key="tech.id">
        <div class="p-4 rounded-xl border border-gray-700 hover:border-blue-500 transition"
             @click="window.location.href = tech.url">
            <h3 x-text="tech.name" class="text-white font-semibold"></h3>
            <p x-text="tech.description" class="text-gray-400 text-sm mt-1"></p>
        </div>
    </template>

    <div class="mt-4 text-gray-400 text-sm">
        Showing <span x-text="paginatedTech.length"></span>
        of <span x-text="filteredTech.length"></span> technologies
    </div>
</div>
```

In the main [prismatic_web](@/apps/prismatic-web.md) application, Alpine handles lightweight interactions that do not require server state -- collapsible sidebar sections, clipboard copy buttons, and local preference toggles such as table density settings.

## Configuration

Alpine.js is loaded via CDN with the `defer` attribute to avoid blocking page rendering. No additional build tooling is required.

```html
<!-- Alpine.js loaded via CDN with defer in base.html -->
<script defer src="https://cdn.jsdelivr.net/npm/alpinejs@3.13.5/dist/cdn.min.js"></script>
```

For the promo site, Alpine component definitions are placed in inline `<script>` blocks within Zola templates, keeping behavior co-located with the markup it controls. In the main application, Alpine components are defined in the Phoenix asset pipeline alongside [LiveView hooks](@/technologies/phoenix-liveview.md).

## Best Practices

The platform follows several conventions for Alpine.js usage to maintain consistency and prevent conflicts with LiveView:

- **Use `x-data` for local state only** -- server-managed state belongs in LiveView assigns, not Alpine
- **Prefer `Alpine.data()` registration** over inline `x-data` objects for any component exceeding five lines
- **Avoid DOM manipulation** that conflicts with LiveView's DOM patching -- Alpine controls visibility and class toggling, LiveView controls content
- **Keep Alpine logic minimal** -- if an interaction requires server data, it should be a LiveView event, not an Alpine fetch

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-side real-time UI, complementary to Alpine's client-side role
- [TailwindCSS](@/technologies/tailwindcss.md) - Utility-first CSS framework styled alongside Alpine directives
- [Flowbite](@/technologies/flowbite.md) - Component library that uses Alpine-compatible JavaScript patterns
- [Zola](@/technologies/zola.md) - Static site generator where Alpine provides all interactivity

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Client-side Alpine interactions in LiveView dashboards
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Alpine-powered filter controls on the [EASM](@/glossary/easm.md) dashboard

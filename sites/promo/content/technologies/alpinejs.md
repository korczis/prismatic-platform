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

Alpine.js is the client-side reactive framework used in the Prismatic Platform for interactive UI behaviors that complement Phoenix LiveView's server-rendered approach. At just ~15KB, Alpine provides reactive data binding, event handling, and DOM manipulation through declarative HTML attributes -- no build step required.

The Prismatic Platform uses Alpine.js for client-side-only interactions: search filtering, tab switching, dropdown menus, modal dialogs, and data table sorting. These interactions benefit from instant client-side response without a server round-trip, improving perceived performance for common UI operations.

Alpine's `x-data`, `x-bind`, and `x-on` directives integrate cleanly with Zola's static site generation for the platform's documentation and promotional sites, while also working alongside LiveView in the main application.

## Key Features

- **Declarative Syntax**: `x-data`, `x-show`, `x-bind`, `x-on` directives in HTML
- **Reactive Data**: Automatic DOM updates when data changes
- **Transitions**: Built-in CSS transition support with `x-transition`
- **No Build Step**: Script tag inclusion, no compilation required
- **Small Footprint**: ~15KB minified, minimal performance impact
- **Component Pattern**: Reusable behaviors via `Alpine.data()`

## Platform Integration

Alpine.js powers client-side filtering and interactions across all list views.

```html
<!-- Alpine.js powered search and filter -->
<div x-data="techTable()">
    <input type="text"
           x-model="searchQuery"
           @input="filterTech()"
           placeholder="Search technologies...">

    <template x-for="tech in paginatedTech" :key="tech.id">
        <div class="p-4 rounded-xl border"
             @click="window.location.href = tech.url">
            <h3 x-text="tech.name"></h3>
            <p x-text="tech.description"></p>
        </div>
    </template>
</div>
```

## Configuration

```html
<!-- Alpine.js loaded via CDN with defer -->
<script defer src="https://cdn.jsdelivr.net/npm/alpinejs@3.13.5/dist/cdn.min.js">
</script>
```

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-side real-time UI
- [TailwindCSS](@/technologies/tailwindcss.md) - Styling framework
- [Flowbite](@/technologies/flowbite.md) - Component library

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Client-side Alpine interactions

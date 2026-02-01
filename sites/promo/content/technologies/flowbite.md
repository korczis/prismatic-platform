+++
title = "Flowbite"
weight = 21
[extra]
category = "frontend"
description = "Open-source UI component library built on TailwindCSS with interactive elements and dark mode support"
url = "https://flowbite.com"
version = "2.3+"
icon = "flowbite"
color = "blue"
+++

## Overview

Flowbite is the UI component library that provides pre-built, accessible components for the Prismatic Platform's interfaces. Built on TailwindCSS, Flowbite offers dropdowns, modals, navigation bars, tables, forms, and data display components that maintain visual consistency across the platform's extensive dashboard ecosystem.

The Prismatic Platform mandates Flowbite as the primary component library, ensuring that all UI elements follow a consistent interaction pattern and visual design language. Flowbite's JavaScript-powered components (dropdowns, modals, tooltips, collapse) work seamlessly with Phoenix LiveView's server-rendered approach.

Flowbite's dark mode support is critical for the platform, which defaults to a dark theme optimized for extended monitoring sessions typical in security operations centers.

## Key Features

- **Pre-built Components**: Tables, forms, navigation, modals, alerts, badges, and more
- **Dark Mode**: Full dark mode support matching TailwindCSS dark variant
- **Accessibility**: ARIA attributes and keyboard navigation
- **JavaScript Interactions**: Dropdowns, collapse, tooltips, popovers
- **Data Display**: Cards, tables, list groups, timeline components
- **Form Components**: Inputs, selects, toggles, file uploads, range sliders

## Platform Integration

Flowbite components are used throughout the platform's dashboards.

```html
<!-- Flowbite data table in Prismatic -->
<div class="relative overflow-x-auto shadow-md sm:rounded-lg">
    <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
        <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700
                      dark:text-gray-400">
            <tr>
                <th scope="col" class="px-6 py-3">Agent</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Domain</th>
            </tr>
        </thead>
    </table>
</div>
```

## Configuration

```html
<!-- Flowbite loaded in base.html -->
<link href="https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.3.0/flowbite.min.css"
      rel="stylesheet" />
<script src="https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.3.0/flowbite.min.js">
</script>
```

## Related Technologies

- [TailwindCSS](@/technologies/tailwindcss.md) - The underlying CSS framework
- [Alpine.js](@/technologies/alpinejs.md) - Client-side reactivity
- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-side rendering

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - All Flowbite-powered interfaces

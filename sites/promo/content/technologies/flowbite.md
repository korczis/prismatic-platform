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

Flowbite is the UI component library that provides pre-built, accessible components for the Prismatic Platform's interfaces. Built on [TailwindCSS](@/technologies/tailwindcss.md), Flowbite offers dropdowns, modals, navigation bars, tables, forms, and data display components that maintain visual consistency across the platform's extensive dashboard ecosystem.

The Prismatic Platform mandates Flowbite as the primary component library, ensuring that all UI elements follow a consistent interaction pattern and visual design language. This mandate is enforced at the code review level -- custom CSS and inline styles are forbidden in favor of Flowbite's utility-class-based components. Flowbite's JavaScript-powered components (dropdowns, modals, tooltips, collapse) work seamlessly with [Phoenix LiveView](@/technologies/phoenix-liveview.md)'s server-rendered approach, where the DOM is patched by the server while Flowbite handles client-side animation and positioning.

Flowbite's dark mode support is critical for the platform, which defaults to a dark theme optimized for extended monitoring sessions typical in security operations centers. The platform forces dark mode via the `dark` class on the root `<html>` element, and all Flowbite components render in their dark variant automatically.

## Key Features

- **Pre-built Components**: Tables, forms, navigation bars, modals, alerts, badges, breadcrumbs, and 50+ additional components
- **Dark Mode**: Full dark mode support matching TailwindCSS `dark:` variant, active by default in Prismatic
- **Accessibility**: ARIA attributes, keyboard navigation, and focus management built into every component
- **JavaScript Interactions**: Dropdowns, collapse toggles, tooltips, popovers, and dismissable alerts with smooth transitions
- **Data Display**: Cards, tables with sorting, list groups, timeline components, and statistics widgets
- **Form Components**: Inputs, selects, toggles, file uploads, range sliders, and datepickers with validation states
- **Navigation Protection**: Dropdown components use `phx-click` compatible event handling that does not conflict with LiveView

## Platform Integration

Flowbite components are used throughout the platform's dashboards, including the [Perimeter EASM](@/apps/prismatic-perimeter.md) security dashboard, the [agent coordination](@/apps/prismatic-agents.md) console, and the visitor intelligence panels.

```html
<!-- Flowbite data table in Prismatic agent dashboard -->
<div class="relative overflow-x-auto shadow-md sm:rounded-lg">
    <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
        <thead class="text-xs text-gray-700 uppercase bg-gray-50
                      dark:bg-gray-700 dark:text-gray-400">
            <tr>
                <th scope="col" class="px-6 py-3">Agent</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Domain</th>
                <th scope="col" class="px-6 py-3">Last Activity</th>
            </tr>
        </thead>
        <tbody>
            <%= for agent <- @agents do %>
            <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700
                       hover:bg-gray-50 dark:hover:bg-gray-600">
                <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    <%= agent.name %>
                </td>
                <td class="px-6 py-4">
                    <span class="px-2.5 py-0.5 rounded-full text-xs font-medium
                                 bg-green-100 text-green-800 dark:bg-green-900
                                 dark:text-green-300">
                        <%= agent.status %>
                    </span>
                </td>
                <td class="px-6 py-4"><%= agent.domain %></td>
                <td class="px-6 py-4"><%= agent.last_activity %></td>
            </tr>
            <% end %>
        </tbody>
    </table>
</div>
```

Flowbite's modal component is used for confirmation dialogs, agent detail views, and security finding drill-downs. The tooltip component displays contextual help throughout the EASM dashboard.

## Configuration

Flowbite is loaded via CDN in the base template. The CSS is included before the closing `</head>` tag, and the JavaScript is loaded before `</body>` to ensure components initialize after DOM rendering.

```html
<!-- Flowbite loaded in base.html -->
<link href="https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.3.0/flowbite.min.css"
      rel="stylesheet" />
<script src="https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.3.0/flowbite.min.js"></script>
```

For LiveView compatibility, Flowbite components are re-initialized after LiveView DOM patches using a hook that calls `initFlowbite()` on the `updated` callback.

## Best Practices

- **Always use Flowbite components** over custom implementations -- consistency is enforced platform-wide
- **Never use inline styles** -- all styling must go through TailwindCSS utility classes and Flowbite patterns
- **Protect navigation dropdowns** -- ensure `phx-click` events on dropdown items do not conflict with Flowbite's toggle handlers
- **Re-initialize after LiveView patches** -- Flowbite JavaScript needs re-initialization when LiveView replaces DOM elements
- **Use dark variant classes directly** -- since Prismatic forces dark mode, prefer `dark:bg-gray-800` patterns consistently

## Related Technologies

- [TailwindCSS](@/technologies/tailwindcss.md) - The underlying utility-first CSS framework
- [Alpine.js](@/technologies/alpinejs.md) - Client-side reactivity for custom interactions beyond Flowbite
- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-side rendering that Flowbite components complement

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - All Flowbite-powered dashboard interfaces
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - EASM dashboard using Flowbite tables, badges, and modals

+++
title = "Flowbite"
weight = 9
[extra]
category = "architecture"
description = "TailwindCSS component library used across all platform dashboards"
related_terms = ["tailwindcss", "phoenix-liveview", "liveview", "phoenix", "easm", "clean-run"]
+++

## Definition

Flowbite is an open-source UI component library built on TailwindCSS that provides pre-designed, accessible components such as modals, dropdowns, navigation bars, tables, and form elements. It extends TailwindCSS with interactive JavaScript components while maintaining the utility-first approach. Flowbite components are framework-agnostic, integrating seamlessly with Phoenix LiveView through standard HTML attributes and Alpine.js-compatible event handling. The library eliminates the need for custom CSS while ensuring consistent, accessible interfaces across all platform dashboards.

## Context in Prismatic

The Prismatic Platform uses Flowbite 2.3 as its standard component library for all LiveView dashboards and web interfaces across 89 umbrella applications. Components like data tables for asset inventory, dropdown menus for filtering, and modal dialogs for compliance details are implemented using Flowbite. Navigation protection rules specifically mandate that `phx-click` handlers on Flowbite dropdowns must never be broken during development. The promo site at `sites/promo/` also uses Flowbite 2.3 integrated with Alpine.js 3.13.5 for interactive filtering, agent registry browsing, and search functionality.

## Key Characteristics

- **TailwindCSS Native**: All components are built entirely with TailwindCSS utility classes, requiring no custom CSS files or inline styles
- **Accessibility First**: Components include ARIA attributes, keyboard navigation, and screen reader support out of the box
- **LiveView Compatible**: Works with Phoenix LiveView's server-rendered approach through standard HTML attributes and phx-click handlers
- **Dark Mode Support**: Full dark mode variant support, used in the platform's forced-dark theme across all interfaces

## Related Terms

- [TailwindCSS](@/glossary/tailwindcss.md) - The underlying CSS framework that Flowbite extends
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Server-side rendering framework consuming Flowbite components
- [EASM](@/glossary/easm.md) - Dashboard using Flowbite components for asset inventory and compliance views
- [Phoenix](@/glossary/phoenix.md) - Web framework providing the application layer
- [Clean Run](@/glossary/clean-run.md) - Quality standard extending to UI code consistency

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

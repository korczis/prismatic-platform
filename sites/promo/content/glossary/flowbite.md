+++
title = "Flowbite"
weight = 9
[extra]
description = "TailwindCSS component library used across all platform dashboards"
category = "architecture"
related_terms = ["tailwindcss", "phoenix-liveview", "liveview", "phoenix"]
+++

## Definition

Flowbite is an open-source UI component library built on TailwindCSS that provides pre-designed, accessible components such as modals, dropdowns, navigation bars, tables, and form elements. It extends TailwindCSS with interactive JavaScript components while maintaining the utility-first approach.

## Context

The Prismatic Platform uses Flowbite as its standard component library for all LiveView dashboards and web interfaces. Components like data tables for asset inventory, dropdown menus for filtering, and modal dialogs for compliance details are implemented using Flowbite. Navigation protection rules specifically mandate that `phx-click` handlers on Flowbite dropdowns must never be broken during development.

## See Also

- [TailwindCSS](/glossary/tailwindcss/) - The underlying CSS framework
- [Phoenix LiveView](/glossary/phoenix-liveview/) - Server-side rendering framework
- [EASM](/glossary/easm/) - Dashboard using Flowbite components

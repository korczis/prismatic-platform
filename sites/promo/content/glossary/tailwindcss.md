+++
title = "TailwindCSS"
weight = 8
[extra]
description = "Utility-first CSS framework, mandatory for all platform UI components"
category = "architecture"
related_terms = ["flowbite", "phoenix-liveview"]
+++

## Definition

TailwindCSS is a utility-first CSS framework that provides low-level utility classes for building custom designs directly in markup. Instead of pre-built components, it offers composable utilities like `flex`, `pt-4`, `text-center`, and `bg-blue-500` that are combined to create any design without writing custom CSS.

## Context

Within the Prismatic Platform, TailwindCSS is the mandatory and exclusive styling approach. Inline styles and custom CSS files are explicitly forbidden by platform policy. All UI across LiveView dashboards, the Perimeter EASM interface, and administrative panels must use TailwindCSS utilities combined with Flowbite components. This ensures visual consistency across 90 applications and eliminates CSS specificity conflicts.

## See Also

- [Flowbite](/glossary/flowbite/) - TailwindCSS component library
- [Phoenix LiveView](/glossary/phoenix-liveview/) - Framework consuming TailwindCSS
- [Clean Run](/glossary/clean-run/) - Quality standard extending to UI code

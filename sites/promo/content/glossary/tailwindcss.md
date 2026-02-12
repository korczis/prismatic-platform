+++
title = "TailwindCSS"
weight = 8
[extra]
category = "architecture"
description = "Utility-first CSS framework, mandatory for all platform UI components"
related_terms = ["flowbite", "phoenix-liveview", "liveview", "phoenix", "clean-run", "docker"]
+++

## Definition

TailwindCSS is a utility-first CSS framework that provides low-level utility classes for building custom designs directly in markup. Instead of pre-built components, it offers composable utilities like `flex`, `pt-4`, `text-center`, and `bg-blue-500` that are combined to create any design without writing custom CSS. TailwindCSS uses a JIT (Just-In-Time) compiler that scans template files and generates only the CSS classes actually used, resulting in minimal production bundles. Version 3.4 is the platform standard.

## Context in Prismatic

Within the Prismatic Platform, TailwindCSS is the mandatory and exclusive styling approach enforced by platform policy. Inline styles and custom CSS files are explicitly forbidden. All UI across LiveView dashboards, the Perimeter EASM interface, and administrative panels must use TailwindCSS utilities combined with Flowbite 2.3 components. This ensures visual consistency across 89 applications and eliminates CSS specificity conflicts. The promo site requires TailwindCSS rebuilds after any template changes via `npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify` to prevent invisible text from stale CSS.

## Key Characteristics

- **Utility-First**: Composable single-purpose classes eliminate the need for custom CSS files or naming conventions like BEM
- **JIT Compilation**: On-demand class generation ensures only used utilities are included in the final CSS bundle
- **Dark Mode**: Built-in dark mode support via `dark:` prefix variants, with the platform using forced dark mode
- **Responsive Design**: Mobile-first responsive utilities via breakpoint prefixes (`sm:`, `md:`, `lg:`, `xl:`)

## Related Terms

- [Flowbite](@/glossary/flowbite.md) - TailwindCSS component library providing pre-built UI elements
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Framework consuming TailwindCSS for server-rendered UI
- [Clean Run](@/glossary/clean-run.md) - Quality standard extending to UI code consistency
- [Phoenix](@/glossary/phoenix.md) - Web framework integrating TailwindCSS via asset pipeline
- [Docker](@/glossary/docker.md) - Container builds that include TailwindCSS compilation step

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

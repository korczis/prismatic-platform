+++
title = "TailwindCSS"
weight = 20
[extra]
category = "frontend"
description = "Utility-first CSS framework for rapidly building custom user interfaces without leaving HTML"
url = "https://tailwindcss.com"
version = "3.4+"
icon = "tailwind"
color = "cyan"
+++

## Overview

TailwindCSS is the mandatory styling framework for all Prismatic Platform user interfaces. It provides a comprehensive set of utility classes that enable rapid UI development directly in HTML templates without writing custom CSS. The platform enforces a strict TailwindCSS-first policy -- custom CSS and inline styles are forbidden.

The Prismatic Platform's dark-mode-first design, responsive layouts, and consistent visual language are all built entirely with Tailwind utilities. Combined with [Flowbite](@/glossary/flowbite.md) components, Tailwind enables the platform to maintain a cohesive design system across its numerous dashboards, forms, and data visualization interfaces.

Tailwind's JIT (Just-In-Time) compiler generates only the CSS classes actually used, keeping bundle sizes minimal even with the platform's extensive UI surface area. The framework's design token system (colors, spacing, typography) ensures visual consistency across all 90 applications.

## Key Features

- **Utility-First**: Compose designs with small, single-purpose classes
- **JIT Compiler**: On-demand CSS generation for minimal bundle size
- **Responsive Design**: Mobile-first breakpoint system (sm, md, lg, xl, 2xl)
- **Dark Mode**: Built-in dark mode support with `dark:` variant
- **Design Tokens**: Configurable color palette, spacing scale, and typography
- **Arbitrary Values**: Escape hatch with bracket notation for one-off values

## Platform Integration

TailwindCSS is loaded via CDN and configured for the platform's design system.

```html
<!-- Prismatic Platform TailwindCSS usage pattern -->
<div class="bg-white dark:bg-gray-900 rounded-2xl border border-gray-200
            dark:border-gray-700 p-6 hover:shadow-xl transition-all duration-300">
    <h3 class="text-lg font-bold text-gray-900 dark:text-white mb-2">
        Security Rating
    </h3>
    <span class="text-4xl font-black text-transparent bg-clip-text
                 bg-gradient-to-r from-teal-400 to-cyan-400">
        A+
    </span>
</div>
```

## Configuration

```javascript
// tailwind.config.js
tailwind.config = {
    darkMode: 'class',
    theme: {
        extend: {
            fontFamily: {
                sans: ['Inter', 'sans-serif'],
                mono: ['JetBrains Mono', 'Fira Code', 'monospace'],
            },
        }
    }
}
```

## Related Technologies

- [Flowbite](@/technologies/flowbite.md) - Component library built on Tailwind
- [Alpine.js](@/technologies/alpinejs.md) - Reactive JavaScript companion
- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-rendered UI framework

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - All browser-facing interfaces
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - [EASM](@/glossary/easm.md) dashboards

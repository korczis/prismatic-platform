+++
title = "Zola"
weight = 90
[extra]
category = "tools"
description = "Fast static site generator written in Rust with built-in Sass compilation and search index generation"
url = "https://www.getzola.org"
version = "0.19+"
icon = "zola"
color = "teal"
+++

## Overview

Zola is the static site generator that powers the Prismatic Platform's promotional website and documentation site. Written in Rust, Zola compiles Markdown content with TOML frontmatter into a complete static website in milliseconds, supporting custom templates, Sass compilation, syntax highlighting, and search index generation.

The Prismatic Platform's promotional site uses Zola with a custom template system built on [TailwindCSS](@/glossary/tailwindcss.md), [Flowbite](@/glossary/flowbite.md), and Alpine.js. Zola's section/page model maps naturally to the platform's content organization -- each technology, agent, command, and [OSINT](@/glossary/osint.md) source has its own Markdown page with structured frontmatter metadata.

Zola's single-binary architecture and zero runtime dependencies make it ideal for CI/CD pipelines -- the [GitLab CI](@/glossary/gitlab-ci.md) pipeline builds and deploys the promotional site in seconds without managing Node.js, Ruby, or other runtime dependencies.

## Key Features

- **Rust Performance**: Sub-second full site builds for hundreds of pages
- **Single Binary**: No runtime dependencies, simple CI/CD integration
- **Tera Templates**: Jinja2-like template engine with inheritance
- **TOML Frontmatter**: Structured metadata for content pages
- **Taxonomies**: Built-in category and tag system
- **Shortcodes**: Custom content macros for reusable elements
- **Syntax Highlighting**: Built-in code highlighting with 100+ languages

## Platform Integration

Zola generates the platform's promotional and documentation sites.

```toml
# config.toml - Prismatic promo site
base_url = "https://prismatic-reality.com"
title = "Prismatic Platform"
description = "Enterprise-Grade AI-Orchestrated Development & Intelligence Platform"

[extra]
flowbite_version = "2.3.0"
alpine_js_version = "3.13.5"
```

```markdown
<!-- Content page with frontmatter -->
+++
title = "Elixir"
weight = 1
[extra]
category = "language"
description = "Dynamic, functional language for scalable applications"
url = "https://elixir-lang.org"
version = "1.19+"
+++

## Overview
Content here...
```

## Configuration

```bash
# Zola development workflow
zola serve          # Dev server with live reload
zola build          # Production build to public/
zola check          # Validate links and content
```

## Related Technologies

- [TailwindCSS](@/technologies/tailwindcss.md) - Site styling
- [Alpine.js](@/technologies/alpinejs.md) - Client-side interactivity
- [Flowbite](@/technologies/flowbite.md) - UI components
- [GitLab CI/CD](@/technologies/gitlab-ci.md) - Build pipeline

## Related Apps

- This promotional site is built with Zola

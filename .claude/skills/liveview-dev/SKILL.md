---
name: liveview-dev
description: LiveView development - scaffold pages, components, routes, real-time features with TailwindCSS/Flowbite
argument-hint: <page-name> [--type=page|component|form] [--route=/path] [--layout=sidebar|full]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: platform-ops
---

## LiveView Development for Prismatic Platform

Scaffolds LiveView pages and components matching existing platform patterns (TailwindCSS + Flowbite, no inline styles).

## Core Operations

### Scaffold LiveView Page
```bash
# New dashboard page
/liveview-dev monitoring --route=/monitoring --layout=sidebar

# New form page
/liveview-dev user_settings --type=form --route=/settings

# New component
/liveview-dev status_badge --type=component
```

### Generated Files

**Page** (`/liveview-dev dashboard --route=/dashboard`):
```
apps/prismatic_web/lib/prismatic_web/live/
  dashboard_live.ex          # LiveView module with mount/handle_event
  dashboard_live.html.heex   # HEEx template with TailwindCSS
```

**Component** (`/liveview-dev status_badge --type=component`):
```
apps/prismatic_web/lib/prismatic_web/components/
  status_badge.ex            # Function component
```

### Route Registration
Automatically adds route to `apps/prismatic_web/lib/prismatic_web/router.ex`:
```elixir
live "/dashboard", DashboardLive, :index
```

### Template Standards (MANDATORY)

- TailwindCSS utilities only (no inline styles)
- Flowbite components for UI elements
- Dark mode: `bg-gray-950`, `text-white`, `text-gray-400`
- Responsive: mobile-first with `lg:` breakpoints
- Navigation: never break `phx-click` dropdowns

### Performance Requirements (P0)

| Metric | Hard Limit |
|--------|-----------|
| Total page load | < 250ms |
| Server-side render | < 100ms |
| LiveView mount | < 150ms |
| handle_event | < 50ms |

## Key Paths

- **LiveView pages**: `apps/prismatic_web/lib/prismatic_web/live/`
- **Components**: `apps/prismatic_web/lib/prismatic_web/components/`
- **Router**: `apps/prismatic_web/lib/prismatic_web/router.ex`
- **Layouts**: `apps/prismatic_web/lib/prismatic_web/components/layouts/`
- **Templates**: `apps/prismatic_web/lib/prismatic_web/live/**/*.html.heex`

## Existing Pages Reference

- `/perimeter` - EASM dashboard (security ratings, assets, compliance)
- `/perimeter/assets` - Asset inventory
- `/perimeter/compliance` - NIS2/ZKB compliance
- `/perimeter/easm` - Advanced EASM
- `/dd/cases` - Due diligence cases

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

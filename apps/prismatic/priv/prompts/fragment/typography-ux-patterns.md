+++
title = "Typography UX Design System Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/typography-ux-patterns.md"
provider = "any"
variables = ["compliance_standard", "customization_notes", "integration_target", "ip_address"]
complexity = "intermediate"
stability = "stable"
token_estimate = 2294
use_cases = ["Code snippet integration", "Reusable component", "Compliance verification"]
related_prompts = ["development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "cross-pollination-matrix", "testing-integration-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Flowbite Typography Hierarchy

### Heading Scale System

```elixir
# Standard heading components with consistent typography
def heading_h1(assigns) do
  ~H"""
  <h1 class="mb-4 text-4xl font-extrabold tracking-tight leading-none text-gray-900 md:text-5xl lg:text-6xl dark:text-white">
    <%= render_slot(@inner_block) %>
  </h1>
  """
end

def heading_h2(assigns) do
  ~H"""
  <h2 class="mb-4 text-3xl font-bold tracking-tight text-gray-900 md:text-4xl dark:text-white">
    <%= render_slot(@inner_block) %>
  </h2>
  """
end

def heading_h3(assigns) do
  ~H"""
  <h3 class="mb-3 text-2xl font-semibold text-gray-900 md:text-3xl dark:text-white">
    <%= render_slot(@inner_block) %>
  </h3>
  """
end
```

### Body Text Standards

```elixir
def body_large(assigns) do
  ~H"""
  <p class="mb-6 text-lg font-normal text-gray-500 lg:text-xl dark:text-gray-400">
    <%= render_slot(@inner_block) %>
  </p>
  """
end

def body_regular(assigns) do
  ~H"""
  <p class="mb-4 text-base font-normal text-gray-500 dark:text-gray-400">
    <%= render_slot(@inner_block) %>
  </p>
  """
end

def body_small(assigns) do
  ~H"""
  <p class="mb-2 text-sm font-normal text-gray-500 dark:text-gray-400">
    <%= render_slot(@inner_block) %>
  </p>
  """
end
```

## Flowbite Component Patterns

### Button System

```elixir
def primary_button(assigns) do
  ~H"""
  <button class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 me-2 mb-2 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800">
    <%= render_slot(@inner_block) %>
  </button>
  """
end

def secondary_button(assigns) do
  ~H"""
  <button class="py-2.5 px-5 me-2 mb-2 text-sm font-medium text-gray-900 focus:outline-none bg-white rounded-lg border border-gray-200 hover:bg-gray-100 hover:text-blue-700 focus:z-10 focus:ring-4 focus:ring-gray-100 dark:focus:ring-gray-700 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:text-white dark:hover:bg-gray-700">
    <%= render_slot(@inner_block) %>
  </button>
  """
end
```

### Card Component System

```elixir
def feature_card(assigns) do
  ~H"""
  <div class="max-w-sm bg-white border border-gray-200 rounded-lg shadow dark:bg-gray-800 dark:border-gray-700">
    <div class="p-5">
      <h5 class="mb-2 text-2xl font-bold tracking-tight text-gray-900 dark:text-white">
        <%= @title %>
      </h5>
      <p class="mb-3 font-normal text-gray-700 dark:text-gray-400">
        <%= @description %>
      </p>
      <%= render_slot(@inner_block) %>
    </div>
  </div>
  """
end
```

## Color System Standards

### Primary Color Palette

```css
/* Blue - Primary Brand Color */
blue-50: #eff6ff
blue-100: #dbeafe
blue-200: #bfdbfe
blue-300: #93c5fd
blue-400: #60a5fa
blue-500: #3b82f6
blue-600: #2563eb
blue-700: #1d4ed8  /* Primary */
blue-800: #1e40af  /* Primary Hover */
blue-900: #1e3a8a

/* Gray - Neutral Colors */
gray-50: #f9fafb
gray-100: #f3f4f6
gray-200: #e5e7eb
gray-300: #d1d5db
gray-400: #9ca3af
gray-500: #6b7280
gray-600: #4b5563
gray-700: #374151
gray-800: #1f2937
gray-900: #111827
```

### Semantic Color Usage

```elixir
# Success states
def success_text, do: "text-green-800 dark:text-green-400"
def success_bg, do: "bg-green-100 dark:bg-green-900"
def success_border, do: "border-green-300 dark:border-green-700"

# Warning states
def warning_text, do: "text-yellow-800 dark:text-yellow-300"
def warning_bg, do: "bg-yellow-100 dark:bg-yellow-900"
def warning_border, do: "border-yellow-300 dark:border-yellow-700"

# Error states
def error_text, do: "text-red-800 dark:text-red-400"
def error_bg, do: "bg-red-100 dark:bg-red-900"
def error_border, do: "border-red-300 dark:border-red-700"
```

## Spacing System (8px Grid)

### Standard Spacing Classes

```css
/* Margin Classes */
.m-1  { margin: 4px; }   /* 4px */
.m-2  { margin: 8px; }   /* 8px - Base unit */
.m-3  { margin: 12px; }  /* 12px */
.m-4  { margin: 16px; }  /* 16px */
.m-5  { margin: 20px; }  /* 20px */
.m-6  { margin: 24px; }  /* 24px */
.m-8  { margin: 32px; }  /* 32px */
.m-10 { margin: 40px; }  /* 40px */
.m-12 { margin: 48px; }  /* 48px */

/* Padding Classes */
.p-1  { padding: 4px; }   /* 4px */
.p-2  { padding: 8px; }   /* 8px - Base unit */
.p-3  { padding: 12px; }  /* 12px */
.p-4  { padding: 16px; }  /* 16px */
.p-5  { padding: 20px; }  /* 20px */
.p-6  { padding: 24px; }  /* 24px */
.p-8  { padding: 32px; }  /* 32px */
.p-10 { padding: 40px; }  /* 40px */
.p-12 { padding: 48px; }  /* 48px */
```

### Gap System for Grids

```css
.gap-1  { gap: 4px; }   /* 4px */
.gap-2  { gap: 8px; }   /* 8px */
.gap-3  { gap: 12px; }  /* 12px */
.gap-4  { gap: 16px; }  /* 16px */
.gap-6  { gap: 24px; }  /* 24px - Most common */
.gap-8  { gap: 32px; }  /* 32px */
.gap-10 { gap: 40px; }  /* 40px */
.gap-12 { gap: 48px; }  /* 48px */
```

## Border Radius Standards

### Standard Radius Classes

```css
.rounded-none { border-radius: 0px; }
.rounded-sm   { border-radius: 2px; }
.rounded      { border-radius: 4px; }
.rounded-md   { border-radius: 6px; }
.rounded-lg   { border-radius: 8px; }   /* Standard for cards */
.rounded-xl   { border-radius: 12px; }  /* Large components */
.rounded-2xl  { border-radius: 16px; }  /* Hero sections */
.rounded-full { border-radius: 9999px; } /* Buttons, avatars */
```

## Responsive Design Patterns

### Breakpoint System

```css
/* Mobile First Approach */
/* Default: 0px and up */

/* sm: 640px and up */
@media (min-width: 640px) { ... }

/* md: 768px and up */
@media (min-width: 768px) { ... }

/* lg: 1024px and up */
@media (min-width: 1024px) { ... }

/* xl: 1280px and up */
@media (min-width: 1280px) { ... }

/* 2xl: 1536px and up */
@media (min-width: 1536px) { ... }
```

### Responsive Typography

```elixir
def responsive_heading_h1(assigns) do
  ~H"""
  <h1 class="text-3xl sm:text-4xl md:text-5xl lg:text-6xl font-extrabold">
    <%= render_slot(@inner_block) %>
  </h1>
  """
end

def responsive_body_text(assigns) do
  ~H"""
  <p class="text-sm sm:text-base md:text-lg">
    <%= render_slot(@inner_block) %>
  </p>
  """
end
```

## Accessibility Standards

### WCAG 2.1 AA Compliance

```elixir
# Color contrast ratios (minimum 4.5:1)
def accessible_text_on_white, do: "text-gray-900"  # 21:1 ratio
def accessible_text_on_blue, do: "text-white"     # 4.5:1+ ratio
def accessible_link_color, do: "text-blue-700 hover:text-blue-800"

# Focus states (required)
def focus_ring_blue, do: "focus:ring-4 focus:ring-blue-300 focus:outline-none"
def focus_ring_gray, do: "focus:ring-4 focus:ring-gray-100 focus:outline-none"
```

### Semantic HTML Patterns

```elixir
def accessible_button(assigns) do
  ~H"""
  <button
    type="button"
    class="focus:ring-4 focus:ring-blue-300 focus:outline-none"
    aria-label={@aria_label}
  >
    <%= render_slot(@inner_block) %>
  </button>
  """
end

def accessible_link(assigns) do
  ~H"""
  <a
    href={@href}
    class="focus:ring-4 focus:ring-blue-300 focus:outline-none"
    aria-label={@aria_label}
  >
    <%= render_slot(@inner_block) %>
  </a>
  """
end
```

## Component Composition Patterns

### Section Layout Pattern

```elixir
def standard_section(assigns) do
  ~H"""
  <section class="py-8 px-4 mx-auto max-w-screen-xl lg:py-16">
    <div class="mx-auto max-w-screen-sm text-center mb-8 lg:mb-16">
      <h2 class="mb-4 text-4xl tracking-tight font-extrabold text-gray-900 dark:text-white">
        <%= @title %>
      </h2>
      <%= if assigns[:subtitle] do %>
        <p class="font-light text-gray-500 lg:mb-16 sm:text-xl dark:text-gray-400">
          <%= @subtitle %>
        </p>
      <% end %>
    </div>
    <%= render_slot(@inner_block) %>
  </section>
  """
end
```

### Grid Layout Patterns

```elixir
def responsive_grid(assigns) do
  ~H"""
  <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
    <%= render_slot(@inner_block) %>
  </div>
  """
end
```

## Performance Optimization

### CSS Loading Strategy

```elixir
# Critical CSS inline, non-critical CSS async
def critical_css, do: """
  /* Typography, layout, above-the-fold styles */
  .text-4xl { font-size: 2.25rem; line-height: 2.5rem; }
  .font-extrabold { font-weight: 800; }
  .tracking-tight { letter-spacing: -0.025em; }
"""

def async_css_link, do: """
  <link rel="preload" href="/css/app.css" as="style" onload="this.onload=null;this.rel='stylesheet'">
"""
```

### Component Lazy Loading

```elixir
def lazy_component(assigns) do
  ~H"""
  <div class="min-h-[200px] flex items-center justify-center" phx-hook="LazyLoad" data-component={@component}>
    <div class="animate-pulse bg-gray-200 rounded-lg w-full h-48"></div>
  </div>
  """
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

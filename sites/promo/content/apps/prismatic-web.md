+++
title = "Prismatic Web"
weight = 7
[extra]
icon = "monitor"
color = "indigo"
description = "LiveView dashboards with TailwindCSS and Flowbite components"
category = "Frontend"
files = "567"
status = "Production"
port = "4000"
+++

## Overview

Prismatic Web provides the main LiveView dashboard interface for the platform. Built with Phoenix LiveView, TailwindCSS, and Flowbite components for responsive, real-time web applications.

## Key Features

### LiveView Dashboards
- Real-time data updates without JavaScript
- Server-rendered reactive interfaces
- Automatic state synchronization
- WebSocket-based communication

### Design System
- **TailwindCSS**: Utility-first CSS framework
- **Flowbite**: Professional component library
- **JetBrains Mono**: Code and data display font
- **Dark/Light Mode**: Automatic theme switching

### Dashboard Modules
- **HAWKEYE**: Visitor intelligence monitoring
- **Perimeter**: EASM security dashboard
- **Quality**: Platform health monitoring
- **Agents**: AI agent management interface

## Architecture

```
Phoenix LiveView → Component Tree → TailwindCSS → Real-time Updates
```

### Component Structure
```elixir
# Reusable dashboard components
<.dashboard_card title="Metrics" icon="chart">
  <.metric_display value={@count} label="Active Sessions" />
</.dashboard_card>

# Real-time data tables
<.data_table rows={@visitors} columns={@columns} live_update />
```

## Styling Standards

### TailwindCSS-First
- **✅ REQUIRED**: TailwindCSS utilities only
- **❌ FORBIDDEN**: Inline styles, custom CSS
- **Design System**: Consistent color palette, spacing, typography

### Responsive Design
- Mobile-first approach
- Breakpoint-based layouts
- Touch-friendly interfaces
- Performance optimization

### Component Examples
```html
<!-- Dashboard hero section -->
<section class="bg-gradient-to-r from-blue-600 to-purple-600 dark:from-blue-800 dark:to-purple-800">
  <div class="max-w-screen-xl px-4 py-16 mx-auto">
    <!-- Content -->
  </div>
</section>

<!-- Data display card -->
<div class="p-6 bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700">
  <!-- Card content -->
</div>
```

## Real-Time Features

### Live Updates
- Automatic data refresh
- Event-driven state changes
- Optimistic UI updates
- Conflict resolution

### Interactive Components
- Live search and filtering
- Dynamic form validation
- Real-time charts and metrics
- WebSocket notifications

## Route Structure

| Route | Component | Purpose |
|-------|-----------|---------|
| `/` | Dashboard | Main platform overview |
| `/perimeter` | PerimeterLive | EASM monitoring |
| `/hawkeye` | HawkeyeLive | Visitor intelligence |
| `/agents` | AgentsLive | Agent management |
| `/quality` | QualityLive | Platform health |

## Development

### Hot Code Reloading
- Automatic browser refresh
- CSS/template hot reloading
- LiveView mount state preservation
- Development-friendly error pages

### Testing
```elixir
# LiveView testing
import Phoenix.LiveViewTest

test "dashboard loads with metrics" do
  {:ok, view, _html} = live(conn, "/dashboard")
  assert has_element?(view, "[data-testid=metrics-card]")
end
```

## Performance

### Optimization
- Component memoization
- Minimal DOM updates
- Efficient state management
- CDN asset delivery

### Monitoring
- Page load metrics
- LiveView mount times
- WebSocket latency
- User interaction tracking

## Production Status

**Status**: Production Active
**Performance**: <100ms initial load, <10ms LiveView updates
**Responsive**: Mobile, tablet, desktop optimized
**Accessibility**: WCAG 2.1 AA compliant
+++
title = "Prismatic Perimeter Web"
weight = 44
[extra]
icon = "presentation-chart-bar"
color = "rose"
description = "LiveView dashboard for EASM - security ratings, asset inventory, and compliance views"
category = "Security"
files = "280"
status = "Production"
+++

## Overview

[Prismatic Perimeter](@/glossary/prismatic-perimeter.md) Web provides the [LiveView](@/glossary/liveview.md)-based dashboard for [External Attack Surface Management](@/glossary/easm.md). It presents [security rating](@/glossary/security-rating.md)s, asset inventories, compliance assessments, and risk trend visualizations through real-time interactive interfaces that update automatically as new intelligence is collected. The dashboard enables security teams to monitor their organization's external attack surface without manual refresh cycles.

The interface is structured around four primary views: the overview dashboard with summary [metrics](@/glossary/metrics.md) and grade displays, the asset inventory with filtering, sorting, and drill-down capabilities, the compliance assessment view with framework-level and article-level detail, and the advanced EASM view for power users requiring full analytical access. Each view renders server-side through [Phoenix LiveView](@/glossary/phoenix-liveview.md), delivering a rich interactive experience without the complexity of a client-side JavaScript framework.

All visualization components are built with [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md), following the platform's design system for consistent styling across dashboard applications. Security rating gauges, asset topology maps, compliance heatmaps, and risk trend charts are server-rendered with minimal JavaScript, ensuring fast load times and accessibility compliance.

## Architecture

```
Prismatic Perimeter Core (Business Logic)
        ↓ PubSub Events
Perimeter Web LiveView Processes
        ↓ WebSocket Push
Browser Dashboard (Server-Rendered HTML)
        ↓
TailwindCSS + Flowbite Components + Chart.js
```

Each dashboard session runs as an independent LiveView process under [OTP](@/glossary/otp.md) supervision. Real-time updates flow through [PubSub](@/glossary/pubsub.md) subscriptions, so security rating changes, new asset discoveries, and compliance status updates appear instantly across all connected operator sessions.

## Key Features

### Dashboard Views
- Overview dashboard with security grade gauge and key metrics summary
- Asset inventory with multi-criteria filtering, sorting, and bulk operations
- Compliance assessment detail views with article-level gap analysis
- Security rating history with trend lines and trajectory projections

### Real-Time Updates
- LiveView [WebSocket](@/glossary/websocket.md) connections for sub-second update delivery
- Real-time asset discovery notifications as scanners complete
- Live security rating changes reflected immediately on grade gauge
- Compliance status change alerts with severity indicators

### Visualization Components
- Security rating gauge with animated grade transitions
- Asset topology map showing infrastructure relationships
- [Compliance framework](@/glossary/compliance-framework.md) coverage heatmap with drill-down
- Risk trend charts with configurable time windows and overlays

## Routes

| Route | View |
|-------|------|
| `/perimeter` | Main dashboard overview with grade and summary metrics |
| `/perimeter/assets` | Asset inventory with filtering and detail panels |
| `/perimeter/compliance` | Compliance assessment with [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md) detail |
| `/perimeter/easm` | Advanced EASM view with full analytical controls |

## Usage

```elixir
# LiveView mount subscribes to real-time events
def mount(_params, session, socket) do
  if connected?(socket) do
    PrismaticPerimeter.subscribe(:rating_updates)
    PrismaticPerimeter.subscribe(:asset_discoveries)
    PrismaticPerimeter.subscribe(:compliance_changes)
  end

  {:ok, assign(socket,
    rating: load_current_rating(),
    assets: load_asset_summary(),
    compliance: load_compliance_status()
  )}
end
```

## Integration Points

- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Business logic for rating computation and compliance assessment
- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Orchestration layer for discovery and scanning workflows
- **[Prismatic Web](@/apps/prismatic-web.md)** -- Host Phoenix application providing layout and authentication
- **[Prismatic Auth](@/apps/prismatic-auth.md)** -- Authentication and [RBAC](@/glossary/rbac.md) enforcement for dashboard access

## Related Components

- [Prismatic Hawkeye Web](@/apps/prismatic-hawkeye-web.md) -- Sibling dashboard for visitor intelligence, sharing design patterns
- [Prismatic IR PVM Web](@/apps/prismatic-ir-pvm-web.md) -- [Incident response](@/glossary/incident-response.md) dashboard with similar architecture
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Dashboard performance metrics and monitoring

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Designs the OTP process topology for LiveView dashboard sessions and PubSub event handling
- [API Design Specialist Agent](@/agents/api-design-specialist-agent.md) -- Ensures dashboard data interfaces follow consistent API patterns for security rating and compliance views
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages real-time alert notification delivery to connected dashboard sessions

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- LiveView WebSocket connections delivering sub-second security rating and asset discovery updates
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Dashboard performance metrics including mount time, WebSocket latency, and DOM diff size
- [Quality Gates](@/capabilities/quality-gates.md) -- TailwindCSS-first design system enforcement and component accessibility compliance

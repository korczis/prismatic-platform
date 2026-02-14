+++
title = "AI Drift Web"
weight = 22
[extra]
category = "Web"
files = 24
description = "LiveView dashboard for AI drift monitoring and visualization"
status = "Active"
+++

## Overview

AI Drift Web provides the real-time [LiveView](@/glossary/liveview.md) dashboard for monitoring AI decision drift across all tracked models within the Prismatic Platform. It renders drift scores, trend charts, alert histories, and model health indicators through [Phoenix LiveView](@/glossary/phoenix-liveview.md) server-rendered updates, eliminating the need for client-side JavaScript frameworks. The dashboard uses [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md) components following the platform's unified UI standards.

The application serves as the visual counterpart to the [AI Drift](@/apps/ai-drift.md) core engine. While the core engine performs statistical drift detection and threshold evaluation, AI Drift Web transforms those results into actionable visual intelligence. Every drift event, baseline deviation, and alert is rendered in real time over [WebSocket](@/glossary/websocket.md) connections managed by the [BEAM](@/glossary/beam.md) runtime, ensuring sub-second update latency even under high model monitoring loads.

AI Drift Web follows the platform's strict separation between computation and presentation. All drift calculations, [confidence scoring](@/glossary/confidence-scoring.md), and alert logic reside in the core engine. The web layer consumes structured data through [PubSub](@/glossary/pubsub.md) broadcasts and [GenServer](@/glossary/genserver.md) queries, rendering interactive components that support filtering, drill-down, and comparative analysis without duplicating business logic.

## Architecture

```
AI Drift Engine ──[PubSub]──> LiveView Channels ──> Browser (WebSocket)
      │                            │
      ├─ Drift Scores              ├─ Dashboard Layout
      ├─ Alert Events              ├─ Trend Charts
      ├─ Baseline Data             ├─ Alert Console
      └─ Model Metadata            └─ Comparison Views
                                        │
Prismatic Auth ──[RBAC]──> Access Control Layer
                                        │
Prismatic Web ──[Components]──> Shared UI Templates
```

All rendering follows functional programming principles with [pure function](@/glossary/pure-function.md)s computing view state from drift data. Side effects (user interactions, navigation) are handled through LiveView event callbacks under [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) management.

## Key Features

### Real-Time Drift Dashboard
- Server-rendered UI with WebSocket-based updates showing drift scores, model health, and alert status without page reloads
- Configurable refresh intervals and auto-pause on user interaction to prevent data loss during investigation
- Role-based view customization through [RBAC](@/glossary/rbac.md) integration with Prismatic Auth

### Drift Visualization
- Time-series charts displaying drift magnitude over configurable time windows with baseline comparison overlays
- Statistical distribution plots showing output deviation patterns with percentile markers
- Heatmap views correlating drift intensity across multiple models and input dimensions

### Alert Management Console
- Interactive alert console for acknowledging, investigating, and resolving drift alerts with full [audit trail](@/glossary/audit-trail.md)
- Alert severity classification with color-coded indicators and configurable notification thresholds
- One-click escalation to [incident response](@/glossary/incident-response.md) workflows with evidence attachment

### Model Comparison
- Side-by-side model performance comparison with drift differential analysis and statistical summaries
- Temporal alignment of drift events across model versions to identify regression patterns
- Export capability for compliance reporting and [structured logging](@/glossary/structured-logging.md) integration

## Usage

```elixir
# Mount the drift dashboard in your Phoenix router
scope "/drift", AiDriftWeb do
  live "/", DashboardLive, :index
  live "/models/:id", ModelDetailLive, :show
  live "/alerts", AlertConsoleLive, :index
  live "/compare", ComparisonLive, :index
end

# Subscribe to real-time drift updates in a LiveView
def mount(_params, _session, socket) do
  AiDrift.subscribe_drift_events()
  {:ok, assign(socket, models: AiDrift.list_monitored_models())}
end
```

## Integration Points

- **[AI Drift](@/apps/ai-drift.md)** -- Core drift detection engine providing real-time drift scores and alert data via PubSub
- **[Prismatic Web](@/apps/prismatic-web.md)** -- Shared LiveView components, layout templates, and navigation infrastructure
- **[Prismatic Auth](@/apps/prismatic-auth.md)** -- Authentication and [RBAC](@/glossary/rbac.md) for dashboard access control
- **[Prismatic Telemetry](@/apps/prismatic-telemetry.md)** -- Dashboard performance [metrics](@/glossary/metrics.md) and render latency tracking

## Related Components

- [Prismatic API](@/apps/prismatic-api.md) -- [REST API](@/glossary/rest-api.md) gateway exposing drift data programmatically
- [Prismatic Storage](@/apps/prismatic-storage.md) -- Persistence layer for historical drift data and alert archives
- [Prismatic Hawkeye Web](@/apps/prismatic-hawkeye-web.md) -- Visitor intelligence dashboard following the same LiveView patterns

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Coordinates alert lifecycle management across drift monitoring
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Validates LiveView component architecture compliance

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Foundation for live drift data streaming and visualization
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Dashboard performance observability and render metrics

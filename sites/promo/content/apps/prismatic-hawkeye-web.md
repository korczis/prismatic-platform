+++
title = "Prismatic Hawkeye Web"
weight = 68
[extra]
icon = "eye"
color = "emerald"
description = "Visitor intelligence dashboard with real-time analytics and behavioral tracking"
category = "Intelligence"
files = "210"
status = "Production"
+++

## Overview

Prismatic [Hawkeye](@/glossary/hawkeye.md) Web provides the [LiveView](@/glossary/liveview.md)-based dashboard for the HAWKEYE visitor intelligence system. It renders real-time visitor analytics, behavioral pattern visualizations, threat indicator alerts, and entity intelligence gathered from web traffic analysis -- all delivered through server-rendered HTML with [WebSocket](@/glossary/websocket.md)-driven live updates that require zero client-side JavaScript frameworks.

The dashboard transforms raw visitor data from [Prismatic Hawkeye](@/apps/prismatic-hawkeye.md) into actionable intelligence views. Operators can drill down from aggregate traffic patterns to individual visitor sessions, examining technology fingerprints, geographic origins, and behavioral classifications. The threat view surfaces bot activity, credential stuffing attempts, and reconnaissance patterns in real time, enabling immediate response to active threats.

Built entirely with [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md) components, the interface follows the platform's design standards for consistency across all dashboard applications. Every component leverages [Phoenix LiveView](@/glossary/phoenix-liveview.md)'s efficient DOM diffing to minimize bandwidth usage while maintaining sub-second update latency.

## Architecture

```
Prismatic Hawkeye (Backend)
        ↓ PubSub Events
Hawkeye Web LiveView Processes
        ↓ WebSocket Push
Browser Dashboard (Server-Rendered HTML)
        ↓
TailwindCSS + Flowbite Components
```

Each connected dashboard session runs as an independent LiveView process supervised under [OTP](@/glossary/otp.md). The [PubSub](@/glossary/pubsub.md) system broadcasts visitor events to all connected sessions, ensuring every operator sees identical real-time data without polling overhead.

## Key Features

### Real-Time Dashboard
- Live visitor count with geographic distribution maps
- Behavioral pattern visualization with clustering overlays
- Threat indicator alerts with severity-based color coding
- Technology stack fingerprinting display (OS, browser, libraries)

### Analytics Views
- Visitor segmentation by behavior patterns and risk profile
- Geographic heatmap of access origins with drill-down by region
- Temporal access pattern analysis with hourly and daily aggregations
- Bot vs. human traffic classification with confidence scores

### Intelligence Reports
- Entity-specific intelligence summaries with threat timeline
- Automated threat briefings generated from detection rules
- Periodic analytics reports with configurable delivery schedules
- Custom dashboard configurations saved per operator

## Routes

| Route | View |
|-------|------|
| `/hawkeye` | Main intelligence dashboard with summary [metrics](@/glossary/metrics.md) |
| `/hawkeye/visitors` | Visitor details, session history, and fingerprints |
| `/hawkeye/threats` | Active threat indicators and bot detection |
| `/hawkeye/analytics` | Analytics, reporting, and trend analysis |

## Usage

The web interface is served via Phoenix LiveView with real-time [WebSocket](@/glossary/websocket.md) updates. Access is controlled through the platform's authentication and [RBAC](@/glossary/rbac.md) system.

```elixir
# LiveView mount with real-time subscription
def mount(_params, session, socket) do
  if connected?(socket) do
    PrismaticHawkeye.subscribe(:visitor_events)
    PrismaticHawkeye.subscribe(:threat_alerts)
  end

  {:ok, assign(socket, visitors: [], threats: [], stats: load_stats())}
end
```

## Integration Points

- **[Prismatic Hawkeye](@/apps/prismatic-hawkeye.md)** -- Backend intelligence engine providing all visitor data
- **[Prismatic Web](@/apps/prismatic-web.md)** -- Host Phoenix application and shared layout components
- **[Prismatic Visitor Intelligence](@/apps/prismatic-visitor-intelligence.md)** -- Deep visitor analysis and classification
- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Rule-based threat detection driving alert views

## Related Components

- [Prismatic Perimeter Web](@/apps/prismatic-perimeter-web.md) -- Sibling dashboard for [EASM](@/glossary/easm.md), sharing design patterns
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Metrics collection powering dashboard performance monitoring

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures LiveView processes follow OTP supervision patterns and Phoenix best practices for real-time dashboard reliability
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Configures threat indicator alerting, severity-based routing, and real-time notification delivery for dashboard operators
- [API Design Specialist Agent](@/agents/api-design-specialist-agent.md) -- Reviews the PubSub event interface between Hawkeye backend and web dashboard for clean data contract design

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Powers live visitor analytics, threat indicator alerts, and behavioral pattern visualizations with sub-second update latency
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Tracks dashboard performance metrics including WebSocket connection health, DOM diff efficiency, and event processing latency
- [Quality Gates](@/capabilities/quality-gates.md) -- Validates LiveView component rendering, PubSub subscription reliability, and TailwindCSS/Flowbite design consistency

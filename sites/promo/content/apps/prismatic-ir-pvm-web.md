+++
title = "Prismatic IR PVM Web"
weight = 46
[extra]
category = "Web"
files = 17
description = "LiveView interface for IR/PVM investigation dashboards"
status = "Active"
+++

## Overview

Prismatic IR [PVM](@/glossary/pvm.md) Web provides the [LiveView](@/glossary/liveview.md) interface for the Investigation and Risk Process Virtual Machine, delivering interactive dashboards for case management, evidence review, and risk assessment visualization. Built with [Phoenix LiveView](@/glossary/phoenix-liveview.md) for real-time server-rendered updates, it enables investigators to manage complex due diligence cases, review multi-source evidence chains, and track risk assessment workflows without page reloads or client-side rendering frameworks.

The application serves as the presentation layer for the [Prismatic IR PVM](@/apps/prismatic-ir-pvm.md) core engine. While the core engine orchestrates investigation workflows, executes risk scoring models, and manages case state machines, the web layer renders those states into actionable visual interfaces. Every case transition, evidence attachment, and risk score update propagates in real time through [PubSub](@/glossary/pubsub.md) broadcasts over [WebSocket](@/glossary/websocket.md) connections, ensuring all connected investigators see synchronized case state without manual refreshing.

The dashboard integrates with the platform's [RBAC](@/glossary/rbac.md) authorization system to enforce role-based access to investigation data. Analyst, reviewer, and manager roles see different dashboard views with appropriate data scope restrictions, ensuring that sensitive investigation materials are only visible to authorized personnel. All user interactions generate [audit trail](@/glossary/audit-trail.md) entries for regulatory compliance with [GDPR](@/glossary/gdpr.md) and internal governance requirements.

## Architecture

```
IR PVM Engine ──[PubSub]──> LiveView Channels ──> Browser (WebSocket)
      │                            │
      ├─ Case State Events         ├─ Case Dashboard
      ├─ Evidence Updates          ├─ Evidence Viewer
      ├─ Risk Score Changes        ├─ Risk Heatmaps
      └─ Workflow Transitions      └─ Workflow Console
                                        │
Prismatic Auth ──[RBAC]──> Role-Based View Filtering
                                        │
Prismatic Web ──[Components]──> Shared Layout + Navigation
```

All view logic follows [pure function](@/glossary/pure-function.md) principles, computing display state from case data without side effects. User interactions dispatch events through LiveView handles, which delegate to the core engine's [GenServer](@/glossary/genserver.md) API for state transitions under [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) management.

## Key Features

### Case Management Dashboard
- Interactive case management interface with filtering, sorting, and status tracking across investigation portfolios
- Case timeline visualization showing investigation progression, milestone completion, and SLA adherence
- Bulk operations for case assignment, priority adjustment, and status transitions with confirmation dialogs

### Evidence Viewer
- Rich evidence review interface with document preview, annotation capabilities, and evidence chain visualization
- Multi-format support for documents, images, structured data, and [OSINT](@/glossary/osint.md) intelligence reports
- Evidence provenance tracking showing source, collection timestamp, and [confidence scoring](@/glossary/confidence-scoring.md) for each item

### Risk Visualization
- Dynamic risk heat maps displaying assessment results across entity portfolios with drill-down capability
- Trend charts correlating [risk score](@/glossary/risk-score.md) evolution with investigation events and evidence collection milestones
- Comparative risk views enabling side-by-side entity assessment for related-party investigations

### Workflow Console
- Visual workflow status tracking with state machine diagrams, milestone indicators, and SLA countdown displays
- One-click workflow actions for common transitions (approve, escalate, request information, close)
- Configurable notification preferences for workflow events with [telemetry](@/glossary/telemetry.md) integration

## Usage

```elixir
# Mount the IR PVM dashboard in your Phoenix router
scope "/investigations", PrismaticIrPvmWeb do
  live "/", CaseDashboardLive, :index
  live "/cases/:id", CaseDetailLive, :show
  live "/cases/:id/evidence", EvidenceViewerLive, :index
  live "/risk", RiskDashboardLive, :index
end

# Subscribe to case updates in a LiveView
def mount(%{"id" => case_id}, _session, socket) do
  PrismaticIrPvm.subscribe_case(case_id)
  {:ok, assign(socket, case: PrismaticIrPvm.get_case!(case_id))}
end
```

## Integration Points

- **[Prismatic IR PVM](@/apps/prismatic-ir-pvm.md)** -- Core investigation engine providing case data, workflow state, and risk assessments
- **[Prismatic Web](@/apps/prismatic-web.md)** -- Shared LiveView components, layout templates, and navigation infrastructure
- **[Prismatic Auth](@/apps/prismatic-auth.md)** -- Authentication and RBAC for investigation view access control
- **[Prismatic DD](@/apps/prismatic-dd.md)** -- Due diligence case data feeding investigation workflows

## Related Components

- [Prismatic API](@/apps/prismatic-api.md) -- [REST API](@/glossary/rest-api.md) gateway exposing investigation data programmatically
- [Prismatic Storage](@/apps/prismatic-storage.md) -- Persistence layer for case data, evidence, and workflow history
- [Prismatic Hawkeye Web](@/apps/prismatic-hawkeye-web.md) -- Visitor intelligence dashboard following similar LiveView patterns

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures evidence chain integrity and provenance compliance
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Validates LiveView component architecture standards

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Foundation for live case state streaming and investigation tracking
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source evidence fusion displayed through the viewer
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Dashboard performance observability and user interaction metrics

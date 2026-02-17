# CLAUDE.md - AI Drift Web

## Overview

**AI Drift Web** is the Phoenix LiveView dashboard for the Prismatic AI Drift platform, providing real-time visualization of model behavior, risk assessments, and governance events.

---

## Technical Specifications

- **Framework**: Phoenix 1.7+
- **Interactivity**: Phoenix LiveView 0.20+
- **Backend Service**: `app_ai_drift` (Umbrella dependency)
- **Real-time Communication**: Phoenix.PubSub

## Core Views

| View | Purpose | Data Source |
|------|---------|-------------|
| `DashboardLive` | High-level fleet overview | `AiDrift.Detection.DriftDetector` |
| `DriftLive` | Per-algorithm statistical plots | `AiDrift.Detection.DriftAlgorithms` |
| `RiskLive` | Weighted risk component analysis | `AiDrift.Risk.RiskScorer` |
| `GovernanceLive` | Narrative reports and audit trails | `AiDrift.Governance.NarrativeGenerator` |

## Navigation & Controls

| Link | Destination |
|------|-------------|
| `/ai-drift` | Main Dashboard |
| `/ai-drift/systems/:id` | System-specific drill down |
| `/ai-drift/alerts` | Alert management |
| `/ai-drift/reports` | Governance report export |

## Development Commands

```bash
# Start server with IEx
iex -S mix phx.server

# Run tests
mix test --app ai_drift_web

# Style checks
mix format --check-formatted
mix credo --strict
```

## Related Modules

- **[AI Drift Core](../app_ai_drift/CLAUDE.md)** - Backend detection logic
- **[Prismatic Web](../prismatic_web/CLAUDE.md)** - Platform-wide web patterns
- **[Prismatic Core](../prismatic_core/CLAUDE.md)** - Shared traits

---

*AI Drift Web v0.1.0 | Real-time AI Governance Observability*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)

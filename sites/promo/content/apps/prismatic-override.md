+++
title = "Prismatic Override"
weight = 62
[extra]
icon = "key"
color = "red"
description = "Emergency override system for critical interventions and kill switches"
category = "Operations"
files = "80"
status = "Production"
+++

## Overview

Prismatic Override provides emergency intervention capabilities for critical situations across the platform. It implements kill switches, emergency shutdowns, and override mechanisms that allow operators to immediately halt or modify platform behavior when automated systems behave unexpectedly or during security incidents. In a platform running hundreds of autonomous [AIAD](@/glossary/aiad.md) agents and processing continuous [OSINT](@/glossary/osint.md) data streams, the ability to instantly and safely stop specific subsystems is not optional -- it is a fundamental safety requirement. Override embodies the [NO MERCY NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine applied to operational safety: zero tolerance for uncontrolled failure states.

Override operates on the principle of minimal blast radius. Rather than requiring full platform shutdown for any incident, it provides granular controls at the service, feature, and endpoint level. An operator can halt OSINT collection from a specific source without affecting other collection pipelines, disable a single [REST API](@/glossary/rest-api.md) endpoint without taking down the entire gateway, or suspend a specific agent's execution without impacting the broader agent framework. This granularity is possible because the [Elixir](@/glossary/elixir.md) [OTP](@/glossary/otp.md) architecture provides natural [process isolation](@/glossary/process-isolation.md) boundaries that Override leverages for targeted intervention.

Every override action is immutably logged with the operator identity, reason, timestamp, and expiry. Temporary overrides automatically expire after their configured duration, preventing the common operational failure mode where "temporary" emergency changes become permanent. Permanent overrides require a separate approval workflow and periodic review -- this governance structure ensures that Override remains an emergency tool rather than a bypass mechanism for normal operational procedures.

## Architecture

```
Operator/Trigger → Override Controller → Registry (ETS) → Module Checks
       ↓                  ↓                    ↓                ↓
  LiveView Dashboard  Validation           Active Set       Per-Request
  API Endpoint        Authorization        Sub-ms Lookup    Kill Switch
  Sensor Trigger      Expiry Config        Override Match   Rate Limit
  Quality Guardian    Audit Write (PG)     PubSub Notify    Feature Flag
```

Override is implemented as a [GenServer](@/glossary/genserver.md) backed by both [ETS](@/glossary/ets.md) (for sub-millisecond lookup during request processing) and [PostgreSQL](@/glossary/postgresql.md) (for durable [audit trail](@/glossary/audit-trail.md)). The **Override [Registry](@/glossary/registry-otp.md)** maintains the active set of overrides in an ETS table that other modules query on every operation. The **Audit Logger** writes every override action to an append-only PostgreSQL table with tamper-detection checksums. The **Expiry Monitor** is a periodic Task that sweeps expired overrides and emits [telemetry](@/glossary/telemetry.md) events for [observability](@/glossary/observability.md).

The module exposes a [Phoenix LiveView](@/glossary/phoenix-liveview.md) dashboard at `/admin/overrides` showing all active overrides, recent actions, and one-click activation for pre-defined emergency scenarios. All dashboard actions go through the same authorization and [audit trail](@/glossary/audit-trail.md) pipeline as programmatic API calls.

## Key Features

### Kill Switches
- Per-service emergency shutdown with graceful drain of in-flight operations
- OSINT source collection halt targeting specific providers or all collection
- API endpoint deactivation with configurable error response for callers
- Background job suspension with automatic resume on override expiry

### Emergency Overrides
- Configuration hot-patching without deployment for [rate limiting](@/glossary/rate-limiting.md), thresholds, and [feature flag](@/glossary/feature-flag.md)s
- Rate limit emergency adjustment to mitigate DDoS or runaway client behavior
- Alert threshold override to temporarily silence non-critical alerts during [incident response](@/glossary/incident-response.md)
- Feature flag emergency toggle for instant rollback of problematic features

### Audit and Governance
- All overrides logged with operator identity, reason, and full context in [structured logging](@/glossary/structured-logging.md) format
- Automatic expiry enforcement for temporary overrides with configurable durations
- Review workflow requirement for permanent override requests with [RBAC](@/glossary/rbac.md) authorization
- Real-time notification to platform administrators via [PubSub](@/glossary/pubsub.md) and email

### Scenario Management
- Pre-defined emergency scenario playbooks for common [incident response](@/glossary/incident-response.md) situations
- Cascading override chains that activate dependent kill switches in sequence
- Scenario testing mode for validating emergency procedures without production impact
- Automatic scenario deactivation with post-incident review workflow

## Usage

```elixir
# Emergency halt of all OSINT collection
PrismaticOverride.kill_switch(:osint_collection,
  reason: "Rate limit violation detected on multiple sources",
  operator: "ops@prismatic.io")

# Targeted override with automatic expiry
PrismaticOverride.override(:api_rate_limit,
  scope: :per_client,
  value: 10,
  expires: :timer.hours(1),
  reason: "DDoS mitigation - reducing per-client rate limit")

# Pre-defined emergency scenario activation
PrismaticOverride.activate_scenario(:security_incident,
  level: :high,
  reason: "Potential data exfiltration detected")

# List all active overrides with metadata
{:ok, overrides} = PrismaticOverride.active()
# => [%Override{type: :kill_switch, target: :osint_collection, expires_at: ~U[...], ...}]

# Revoke an override early
PrismaticOverride.revoke(override_id, reason: "Incident resolved")
```

## Integration Points

- **[Prismatic Agents](@/apps/prismatic-agents.md)** -- Checks for agent-level kill switches before executing tasks in the [AIAD](@/glossary/aiad.md) framework
- **[Prismatic API](@/apps/prismatic-api.md)** -- Gateway checks endpoint overrides on every request with sub-millisecond [ETS](@/glossary/ets.md) lookup
- **[Prismatic Embodiment](@/apps/prismatic-embodiment.md)** -- Physical sensor anomalies trigger automatic override activation through pre-configured scenarios
- **[Prismatic Safety](@/apps/prismatic-safety.md)** -- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) can trigger overrides on quality regression detection

## Related Components

- [Prismatic Safety](@/apps/prismatic-safety.md) -- Quality Floor Guardian can trigger overrides on quality regression
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Alert suppression during active override scenarios
- [Prismatic CER](@/apps/prismatic-cer.md) -- Override audit logs stored as [compliance framework](@/glossary/compliance-framework.md) evidence
- [Prismatic Embodiment](@/apps/prismatic-embodiment.md) -- Physical anomalies trigger emergency override scenarios

## Related Agents

- [Deployment Commander](@/agents/deployment-commander-agent.md) -- Coordinates override activation during deployment rollback scenarios
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Routes override notifications and manages escalation chains
- [Elixir Architect](@/agents/elixir-architect.md) -- Reviews override GenServer and ETS architecture for [fault tolerance](@/glossary/fault-tolerance.md)

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Override dashboard provides real-time visibility into active emergency states
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Override as the manual intervention layer when autonomous healing is insufficient
- [Quality Gates](@/capabilities/quality-gates.md) -- Quality regression triggers can automatically activate protective overrides

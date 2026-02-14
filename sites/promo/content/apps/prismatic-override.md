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

Prismatic Override provides emergency intervention capabilities for critical situations across the platform. It implements kill switches, emergency shutdowns, and override mechanisms that allow operators to immediately halt or modify platform behavior when automated systems behave unexpectedly or during security incidents. In a platform running hundreds of autonomous [AIAD](@/glossary/aiad.md) agents and processing continuous [OSINT](@/glossary/osint.md) data streams, the ability to instantly and safely stop specific subsystems is not optional -- it is a fundamental safety requirement.

Override operates on the principle of minimal blast radius. Rather than requiring full platform shutdown for any incident, it provides granular controls at the service, feature, and endpoint level. An operator can halt OSINT collection from a specific source without affecting other collection pipelines, disable a single API endpoint without taking down the entire REST gateway, or suspend a specific agent's execution without impacting the broader agent framework.

Every override action is immutably logged with the operator identity, reason, timestamp, and expiry. Temporary overrides automatically expire after their configured duration, preventing the common operational failure mode where "temporary" emergency changes become permanent. Permanent overrides require a separate approval workflow and periodic review.

## Architecture

Override is implemented as a [GenServer](@/glossary/genserver.md) backed by both [ETS](@/glossary/ets.md) (for sub-millisecond lookup during request processing) and [PostgreSQL](@/glossary/postgresql.md) (for durable [audit trail](@/glossary/audit-trail.md)). The **Override [Registry](@/glossary/registry-otp.md)** maintains the active set of overrides in an ETS table that other modules query on every operation. The **Audit Logger** writes every override action to an append-only PostgreSQL table with tamper-detection checksums. The **Expiry Monitor** is a periodic Task that sweeps expired overrides and emits [telemetry](@/glossary/telemetry.md) events for [observability](@/glossary/observability.md).

The module exposes a [Phoenix LiveView](@/glossary/phoenix-liveview.md) dashboard at `/admin/overrides` showing all active overrides, recent actions, and one-click activation for pre-defined emergency scenarios.

## Key Features

### Kill Switches
- Per-service emergency shutdown with graceful drain of in-flight operations
- OSINT source collection halt targeting specific providers or all collection
- API endpoint deactivation with configurable error response for callers
- Background job suspension with automatic resume on override expiry

### Emergency Overrides
- Configuration hot-patching without deployment for rate limits, thresholds, and [feature flag](@/glossary/feature-flag.md)s
- Rate limit emergency adjustment to mitigate DDoS or runaway client behavior
- Alert threshold override to temporarily silence non-critical alerts during incidents
- Feature flag emergency toggle for instant rollback of problematic features

### Audit Trail
- All overrides logged with operator identity, reason, and full context
- Automatic expiry enforcement for temporary overrides with configurable durations
- Review workflow requirement for permanent override requests
- Real-time notification to platform administrators via [PubSub](@/glossary/pubsub.md) and email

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

Override is queried by virtually every platform module on critical paths. [Prismatic Agents](@/apps/prismatic-agents.md) checks for agent-level kill switches before executing tasks. The [Prismatic API](@/apps/prismatic-api.md) gateway checks endpoint overrides on every request. [Prismatic Embodiment](@/apps/prismatic-embodiment.md) physical sensor anomalies can trigger automatic override activation through pre-configured scenarios.

## Related Components

- [Prismatic Safety](@/apps/prismatic-safety.md) -- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) can trigger overrides on quality regression
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Alert suppression during active override scenarios
- [Prismatic CER](@/apps/prismatic-cer.md) -- Override audit logs stored as compliance evidence
- [Prismatic Embodiment](@/apps/prismatic-embodiment.md) -- Physical anomalies trigger emergency override scenarios

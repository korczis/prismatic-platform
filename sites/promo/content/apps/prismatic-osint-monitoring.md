+++
title = "Prismatic OSINT Monitoring"
weight = 35
[extra]
icon = "eye"
color = "indigo"
description = "Continuous OSINT monitoring with change detection and alerting"
category = "OSINT"
files = "170"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Monitoring provides continuous surveillance of [OSINT](@/glossary/osint.md) sources for changes relevant to monitored entities. It schedules periodic intelligence checks across configured sources, detects meaningful changes between collection cycles, and generates alerts when new or modified intelligence is discovered. The monitoring engine supports configurable check frequencies, significance thresholds, and multi-[channel](@/glossary/channel.md) notification delivery.

Unlike one-time OSINT collection, monitoring operates as a persistent watchdog process. Entities under monitoring are checked on configurable schedules -- critical assets every hour, standard targets daily -- with the system automatically adjusting collection cadence based on observed change velocity. When an entity's external footprint changes rapidly, monitoring frequency increases automatically to capture transient exposures before they are remediated.

The change detection algorithm goes beyond simple diff comparison. It scores the semantic significance of observed changes, distinguishing between routine DNS updates and security-relevant events like newly exposed services, expired certificates, or reputation score drops. This significance scoring prevents alert fatigue by suppressing notifications for benign changes while ensuring critical changes surface immediately.

## Architecture

```
Entity Watchlist → Scheduler → Source Collectors → Change Detector → Alert Engine
       ↓               ↓              ↓                  ↓               ↓
  Priority Queue   Frequency      Rate Limits      Diff Analysis    Notification
  Config Rules     Backoff        API Adapters     Significance     Channels
  Auto-Adjust      Resource Mgmt  Result Cache     Scoring          Escalation
```

Scheduling runs as a supervised [OTP](@/glossary/otp.md) process using priority queues with [rate limiting](@/glossary/rate-limiting.md) per source to ensure API quota compliance. Each source adapter implements the platform's adapter [protocol](@/glossary/protocol.md) for consistent error handling and retry behavior.

## Key Features

### Change Detection
- Differential analysis between consecutive collection cycles
- Semantic change significance scoring to suppress noise
- New entity and relationship detection across data sources
- Historical state comparison with configurable lookback windows

### Alert Management
- Severity-based alert classification (info, low, medium, high, critical)
- Alert deduplication and cross-source correlation
- Configurable notification channels (email, webhook, [PubSub](@/glossary/pubsub.md), Slack)
- Alert acknowledgment workflows with escalation timers

### Scheduling
- Per-source configurable check intervals with priority weighting
- Adaptive frequency adjustment based on change velocity
- Rate limit compliance across all source APIs
- Exponential backoff on source failures with circuit breaking

## Usage

```elixir
# Set up continuous monitoring for an entity
{:ok, monitor} = PrismaticOsintMonitoring.watch(%{
  entity: "example.com",
  sources: [:shodan, :censys, :crtsh, :virustotal],
  frequency: :hourly,
  alert_threshold: :medium
})

# Check monitoring status for an entity
{:ok, status} = PrismaticOsintMonitoring.status("example.com")
# => %{checks_24h: 96, changes_detected: 3, next_check: ~U[...]}

# Review recent unacknowledged alerts
{:ok, alerts} = PrismaticOsintMonitoring.alerts(
  entity: "example.com",
  severity: [:high, :critical],
  unacknowledged: true
)

# Acknowledge and close an alert
:ok = PrismaticOsintMonitoring.acknowledge(alert_id, note: "Verified, patched")
```

## Integration Points

- **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** -- Core OSINT collection framework invoked by monitoring schedules
- **[Prismatic OSINT Network](@/apps/prismatic-osint-network.md)** -- Network intelligence source adapters
- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Change events feed into threat detection rules
- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Alerts emitted as signals for platform-wide consumption

## Related Components

- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- [EASM](@/glossary/easm.md) uses monitoring for continuous [attack surface](@/glossary/attack-surface.md) tracking
- [Prismatic Crawler Core](@/apps/prismatic-crawler-core.md) -- Web crawling infrastructure shared with monitoring collectors
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Monitoring health [metrics](@/glossary/metrics.md) and collection statistics

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alert severity classification, deduplication, and multi-channel notification delivery for monitoring events
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages continuous monitoring data to track competitive entity changes and intelligence shifts
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes change velocity patterns to optimize monitoring frequency and significance thresholds

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous surveillance scheduling with adaptive frequency adjustment based on change velocity
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Semantic change significance scoring and cross-source alert correlation
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Collection health metrics, scheduling statistics, and source performance monitoring

+++
title = "health-monitoring-specialist"
weight = 206
[extra]
domain = "infrastructure"
level = "L3"
description = "Comprehensive system health monitoring with proactive alerting"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The Health Monitoring Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent provides comprehensive system health monitoring with proactive alerting capabilities, continuously tracking the operational status of all platform components from [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s through database connections to external service dependencies. Its primary mission is to detect health degradation before it impacts users and trigger automated remediation or escalation responses.

In a [BEAM](@/glossary/beam.md)-based platform, health monitoring extends beyond simple uptime checks. The Health Monitoring Specialist tracks [GenServer](@/glossary/genserver.md) message queue depths, process memory consumption, [ETS](@/glossary/ets.md) table sizes, supervision tree restart frequencies, and inter-application communication latencies. These OTP-native health signals provide deep visibility into platform behavior that traditional HTTP health checks would miss, enabling detection of subtle degradation patterns that precede hard failures.

## Operational Domain

The agent operates across all platform infrastructure layers, from BEAM VM [metrics](@/glossary/metrics.md) through application-level health indicators to external dependency availability. It maintains a hierarchical health model where component health contributes to subsystem health, which rolls up to overall platform health. The specialist interfaces with the alert management system to trigger notifications and with the [incident response](@/glossary/incident-response.md) system to initiate response procedures when health thresholds are breached.

## Key Capabilities

- **OTP-native health monitoring** tracking supervision tree stability, GenServer message queue depths, process counts, and restart frequencies as primary health indicators
- **Proactive degradation detection** using trend analysis and anomaly detection to identify health degradation patterns before they cross critical thresholds
- **Multi-layer health assessment** evaluating health across BEAM VM, application, database, network, and external dependency layers for comprehensive situational awareness
- **Automated remediation triggering** initiating [self-healing](@/glossary/self-healing.md) procedures such as process restarts, cache invalidation, or connection pool recycling when specific health conditions are detected
- **Health dashboard integration** providing real-time health data to [LiveView](@/glossary/liveview.md) dashboards for operational visibility and historical trend analysis
- **Capacity planning support** tracking resource utilization trends over time to inform infrastructure scaling decisions before capacity limits are reached

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to trigger automated remediation actions, escalate health alerts, and recommend infrastructure scaling decisions.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Routes health alert signals for notification and escalation processing | Infrastructure |
| [incident-response-specialist](@/agents/incident-response-specialist.md) | Provides health data during incident investigation and resolution verification | Infrastructure |
| [deployment-health-monitor](@/agents/deployment-health-monitor.md) | Coordinates deployment-specific health monitoring during [release](@/glossary/release.md) windows | Infrastructure |

## Enforcement

The Health Monitoring Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Health claims must be backed by measurable [telemetry](@/glossary/telemetry.md) data from independent sources. No component is considered healthy without active verification. Monitoring gaps are treated as L2 violations requiring immediate coverage expansion. Health alert suppression without documented justification is forbidden.

+++
title = "incident-response-specialist"
weight = 209
[extra]
domain = "infrastructure"
level = "L3"
description = "Incident detection, coordination, and post-mortem analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 420
quality_score = 62
+++

## Overview

The [Incident Response](@/glossary/incident-response.md) Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent manages the complete incident lifecycle from detection through resolution to post-mortem analysis, ensuring that production incidents are handled with speed, precision, and thoroughness. When a service degradation, outage, or security event occurs, the Incident Response Specialist coordinates the response effort, assigns investigation tasks, and tracks resolution progress in real time.

Production incidents in a 90-app umbrella architecture require systematic coordination. A failure in one application can cascade through dependent services if not contained quickly. The Incident Response Specialist maintains runbooks for common failure scenarios, implements automated detection through health check monitoring, and coordinates human and agent responders to minimize mean time to resolution (MTTR). Every incident produces a blameless post-mortem that identifies root causes, documents timeline, and generates actionable improvement items to prevent recurrence.

## Operational Domain

The agent operates across all platform infrastructure components, monitoring [PostgreSQL](@/glossary/postgresql.md) database health, [Fly.io](@/glossary/fly-io.md) deployment status, [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) stability, and inter-service communication patterns. It interfaces with the alert management system to receive incident triggers and with the deployment system to coordinate rollbacks when incidents are traced to recent deployments. The specialist maintains a structured incident database for trend analysis and pattern detection.

## Key Capabilities

- **Automated incident detection** correlating signals from health checks, error rate monitors, latency measurements, and supervision tree crash reports to identify incidents before user impact
- **Incident coordination** managing multi-agent response efforts with clear role assignments, communication protocols, and escalation paths for incidents that exceed initial containment capacity
- **Root cause analysis** systematically investigating incident causes through log correlation, deployment timeline analysis, and dependency chain examination
- **Blameless post-mortem execution** producing structured post-incident reports that focus on systemic improvements rather than individual blame, with tracked action items
- **Runbook management** maintaining and updating incident response procedures based on historical incident patterns and post-mortem findings
- **MTTR optimization** analyzing historical incident data to identify response bottlenecks and implement automation that reduces mean time to resolution

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to commandeer resources during active incidents, trigger emergency deployments, and mandate post-mortem attendance.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Receives alert signals that trigger incident response activation | Infrastructure |
| [deployment-rollback-specialist](@/agents/deployment-rollback-specialist.md) | Coordinates emergency rollbacks when incidents are deployment-related | Infrastructure |
| [health-monitoring-specialist](@/agents/health-monitoring-specialist.md) | Provides continuous health [telemetry](@/glossary/telemetry.md) for incident detection and resolution verification | Infrastructure |

## Enforcement

The Incident Response Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every production incident must produce a post-mortem within 48 hours. Every post-mortem must include at least one actionable improvement item with an assigned owner and deadline. No incident is closed without verified resolution and [regression test](@/glossary/regression-test.md) coverage. Recurring incidents without root cause remediation trigger L3 escalation.

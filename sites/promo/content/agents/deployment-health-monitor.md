+++
title = "deployment-health-monitor"
weight = 132
[extra]
domain = "infrastructure"
level = "L4"
description = "Real-time deployment health validation with automatic rollback triggers"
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

The Deployment Health Monitor is an L4 domain specialist operating within the Infrastructure domain of the Prismatic Platform. This agent provides real-time health validation during and immediately after deployment operations, monitoring a comprehensive set of health indicators to detect deployment-related issues before they impact users. When health [metrics](@/glossary/metrics.md) breach configurable thresholds during the deployment observation window, the monitor automatically triggers rollback procedures through the Deployment Rollback Specialist.

The observation window after a deployment is the most critical period for detecting issues that escaped testing. The Deployment Health Monitor tracks error rates, response latencies, database connection pool utilization, [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) restart counts, and memory consumption patterns during this window. It compares these metrics against pre-deployment baselines to detect statistically significant deviations that indicate deployment-related regressions. The monitor's sensitivity is calibrated to detect real issues while avoiding false alarms from normal operational variance.

## Operational Domain

The agent operates at the intersection of deployment operations and health monitoring. During active deployments, it shifts from background monitoring to focused deployment observation mode, increasing metric collection frequency and activating deployment-specific health checks. It maintains communication with both the Deployment Commander for deployment status and the Health Monitoring Specialist for baseline comparison data. The monitor also validates that canary deployments perform acceptably before traffic is shifted to the new version.

## Key Capabilities

- **Deployment observation window management** activating heightened monitoring during configurable post-deployment windows with automatic baseline comparison for anomaly detection
- **Canary deployment validation** monitoring canary instances for health degradation before approving traffic shift to the new version, preventing wide-scale impact from deployment issues
- **Automatic rollback triggering** initiating rollback procedures when health metrics breach defined thresholds during the observation window, without requiring manual intervention
- **Pre/post deployment baseline comparison** collecting pre-deployment health metrics and comparing against post-deployment measurements using statistical significance testing
- **Multi-signal health correlation** combining error rates, latencies, resource utilization, and supervision tree stability into a composite deployment health score
- **Deployment impact attribution** determining whether observed health changes are caused by the deployment or by concurrent external factors, reducing false rollback triggers

## Authority Level

**L4** - Domain Specialist - Focused deployment health monitoring expertise with authority to trigger automatic rollbacks when health thresholds are breached during observation windows.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [deployment-commander-agent](@/agents/deployment-commander-agent.md) | Reports deployment health status and provides go/no-go recommendations | Deployment |
| [deployment-rollback-specialist](@/agents/deployment-rollback-specialist.md) | Triggers rollback procedures when deployment health thresholds are breached | Infrastructure |
| [health-monitoring-specialist](@/agents/health-monitoring-specialist.md) | Provides baseline health metrics for pre/post deployment comparison | Infrastructure |

## Enforcement

The Deployment Health Monitor operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every deployment must be monitored through its complete observation window. Monitoring cannot be bypassed or shortened for any reason. Automatic rollback triggers are non-overridable during the observation window. Health metric collection must be verified as operational before any deployment begins.

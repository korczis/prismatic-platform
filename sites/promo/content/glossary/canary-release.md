+++
title = "Canary Release"
weight = 54
[extra]
category = "architecture"
description = "Gradual rollout strategy routing a small percentage of traffic to a new version first"
related_terms = ["blue-green-deployment", "feature-flag", "continuous-deployment", "load-balancing", "observability"]
+++

## Definition

A canary release is a deployment strategy where a new software version is gradually rolled out to a small percentage of users before being deployed to the entire infrastructure. Named after the canary-in-a-coal-mine practice, it allows teams to detect problems by monitoring error rates, latency, and user behavior on the canary population. If metrics remain healthy, traffic is progressively shifted to the new version; if issues appear, the canary is terminated with minimal user impact.

## Context in Prismatic

The Prismatic Platform supports canary releases through Fly.io's traffic weighting and the platform's comprehensive observability stack. New releases can be deployed to a subset of instances while telemetry, quality metrics, and error rates are monitored. The Quality Floor Guardian's threshold monitoring automatically detects degradation in canary instances, enabling automated rollback decisions based on objective quality metrics rather than manual observation.

## Key Characteristics

- **Gradual Exposure**: New versions receive increasing traffic percentages based on health metrics
- **Automated Monitoring**: Quality Floor Guardian detects canary degradation automatically
- **Minimal Blast Radius**: Problems affect only the small canary population, not all users

## Related Terms

- [Blue-Green Deployment](@/glossary/blue-green-deployment.md) - Atomic switching alternative to gradual canary rollout
- [Feature Flag](@/glossary/feature-flag.md) - Runtime toggles enabling per-user canary targeting
- [Observability](@/glossary/observability.md) - Monitoring capabilities required for canary health assessment
- [Continuous Deployment](@/glossary/continuous-deployment.md) - Pipeline orchestrating canary release stages

## See Also

- [Architecture](@/architecture/_index.md) - Release strategy architecture
- [Technologies](@/technologies/_index.md) - Deployment infrastructure

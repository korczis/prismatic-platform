+++
title = "Feature Flag"
weight = 52
[extra]
category = "architecture"
description = "Runtime toggle enabling or disabling features without code deployment"
related_terms = ["continuous-deployment", "blue-green-deployment", "canary-release", "ets", "phoenix"]
+++

## Definition

A feature flag (also called feature toggle) is a software technique that allows enabling or disabling features at runtime without deploying new code. Feature flags decouple deployment from release, enabling trunk-based development, gradual rollouts, A/B testing, and instant kill switches for problematic features. Flags can be targeted by user, role, percentage, or environment.

## Context in Prismatic

The Prismatic Platform uses feature flags managed through application configuration and ETS-cached runtime state. New capabilities such as EASM modules, AI drift detection, and vision analysis can be enabled per-environment or per-tenant without redeployment. The AIAD agent system supports feature-flagged agent activation, allowing experimental agents to run in staging while remaining disabled in production.

## Key Characteristics

- **Deployment-Release Decoupling**: Code ships to production before features are visible to users
- **Gradual Rollout**: Features can be enabled for increasing percentages of users to validate behavior
- **Instant Kill Switch**: Problematic features are disabled immediately without a deployment cycle

## Related Terms

- [Continuous Deployment](@/glossary/continuous-deployment.md) - Deployment practice enabled by feature flag safety
- [Blue-Green Deployment](@/glossary/blue-green-deployment.md) - Complementary zero-downtime deployment strategy
- [Canary Release](@/glossary/canary-release.md) - Gradual rollout strategy using feature flags
- [ETS](@/glossary/ets.md) - In-memory store caching feature flag state for fast evaluation

## See Also

- [Architecture](@/architecture/_index.md) - Feature management architecture
- [Technologies](@/technologies/_index.md) - Runtime configuration

+++
title = "Blue-Green Deployment"
weight = 53
[extra]
category = "architecture"
description = "Zero-downtime deployment strategy using two identical production environments"
related_terms = ["continuous-deployment", "canary-release", "feature-flag", "fly-io", "load-balancing"]
+++

## Definition

Blue-green deployment is a release strategy that maintains two identical production environments: "blue" (current live) and "green" (new version). Traffic is switched from blue to green atomically once the new version is validated, achieving zero-downtime deployments. If the green environment exhibits problems, traffic is instantly switched back to blue, providing an immediate rollback capability without redeployment.

## Context in Prismatic

The Prismatic Platform leverages Fly.io's deployment infrastructure for blue-green style releases. New versions are deployed to fresh instances while existing instances continue serving traffic. Once health checks pass on the new instances, the Fly.io edge network routes all traffic to them. The BEAM VM's hot code reload capabilities complement this by enabling in-place code updates for smaller changes without full environment switching.

## Key Characteristics

- **Zero Downtime**: Traffic switches atomically between environments with no service interruption
- **Instant Rollback**: Previous environment remains available for immediate traffic switchback
- **Validation Window**: New environment is fully tested under production conditions before receiving traffic

## Related Terms

- [Continuous Deployment](@/glossary/continuous-deployment.md) - Automated pipeline triggering blue-green deployments
- [Canary Release](@/glossary/canary-release.md) - Gradual traffic migration alternative to atomic switching
- [Feature Flag](@/glossary/feature-flag.md) - Runtime control complementing deployment strategies
- [Load Balancing](@/glossary/load-balancing.md) - Traffic routing enabling environment switching

## See Also

- [Architecture](@/architecture/_index.md) - Deployment architecture
- [Technologies](@/technologies/_index.md) - Fly.io deployment infrastructure

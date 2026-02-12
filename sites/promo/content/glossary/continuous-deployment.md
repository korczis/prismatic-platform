+++
title = "Continuous Deployment"
weight = 18
[extra]
category = "quality"
description = "Automated release of validated code changes to production environments after CI passes"
related_terms = ["continuous-integration", "gitlab-ci", "fly-io", "feature-flag", "blue-green-deployment"]
+++

## Definition

Continuous Deployment (CD) is the practice of automatically deploying code changes to production after they pass all automated quality checks in the CI pipeline. Every validated commit is a potential release, eliminating manual release processes and reducing the time from code change to production availability. CD requires high confidence in automated testing and quality enforcement to safely release without human gatekeeping.

## Context in Prismatic

The Prismatic Platform implements continuous deployment through GitLab CI/CD pipelines deploying to Fly.io infrastructure. After a commit passes all 13 quality domains, compilation, Credo, Dialyzer, and the full test suite, the pipeline automatically builds a Docker release and deploys to staging (`prismatic-staging.fly.dev`). Production deployment (`prismatic.fly.dev`) follows after staging validation, with automatic rollback on health check failures.

## Key Characteristics

- **Automated Release**: Validated commits flow to production without manual intervention
- **Staged Rollout**: Changes deploy to staging first, then production after validation
- **Automatic Rollback**: Failed health checks trigger immediate rollback to the previous release

## Related Terms

- [Continuous Integration](@/glossary/continuous-integration.md) - Quality validation preceding deployment
- [GitLab CI](@/glossary/gitlab-ci.md) - Pipeline orchestrating the deployment process
- [Feature Flag](@/glossary/feature-flag.md) - Runtime toggle controlling feature visibility in production
- [Blue-Green Deployment](@/glossary/blue-green-deployment.md) - Zero-downtime deployment strategy

## See Also

- [Architecture](@/architecture/_index.md) - Deployment architecture
- [Technologies](@/technologies/_index.md) - Deployment infrastructure

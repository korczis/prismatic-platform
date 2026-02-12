+++
title = "GitLab CI/CD"
weight = 68
[extra]
category = "architecture"
description = "Continuous integration and deployment pipeline for automated quality enforcement"
related_terms = ["quality-gates", "pre-commit-hooks", "session-discipline", "docker", "fly-io", "release", "clean-run"]
+++

## Definition

GitLab CI/CD is the continuous integration and continuous deployment pipeline that automates testing, quality enforcement, and deployment for the Prismatic Platform. Defined in `.gitlab-ci.yml`, it executes quality gates, runs test suites, performs static analysis, and deploys to staging and production environments on Fly.io. The pipeline enforces the same quality standards locally enforced by pre-commit hooks, providing a server-side safety net that prevents any non-compliant code from reaching production.

## Context in Prismatic

Within the Prismatic Platform, GitLab CI enforces strict YAML patterns due to GitLab's 10-level nesting limit. Literal block scalars (`|`) and heredocs (`<< EOF`) are forbidden in CI YAML -- complex logic must be extracted to shell scripts under `scripts/`. The pipeline runs `mix compile --warnings-as-errors`, `mix credo --strict`, `mix test --cover`, and `mix quality.gates` on every commit across all 89 umbrella applications. Deployment proceeds to staging (`prismatic-staging.fly.dev`) and production (`prismatic.fly.dev`) from the main branch only. The platform manages 20 milestones with 102+ issues tracked through GitLab.

## Key Characteristics

- **YAML Pattern Restrictions**: 10-level nesting limit; literal block scalars and heredocs forbidden; complex logic extracted to scripts
- **Full Quality Pipeline**: Runs compiler warnings, Credo strict, Dialyzer, test coverage, and quality gates on every commit
- **Staged Deployment**: Staging (`prismatic-staging.fly.dev`) validates before production (`prismatic.fly.dev`) deployment from main only
- **Milestone Tracking**: 20 milestones with 102+ issues managed through GitLab's project management features

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline executed within CI on every commit
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Local enforcement complementing server-side CI checks
- [Clean Run](@/glossary/clean-run.md) - Zero-warning compilation standard enforced in CI pipeline
- [Docker](@/glossary/docker.md) - Container technology used for CI execution environments
- [Session Discipline](@/glossary/session-discipline.md) - Workflow protocol requiring CI integration and issue tracking
- [Release](@/glossary/release.md) - OTP release packaging deployed through CI pipeline

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

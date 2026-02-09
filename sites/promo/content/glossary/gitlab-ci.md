+++
title = "GitLab CI/CD"
weight = 68
[extra]
description = "Continuous integration and deployment pipeline for automated quality enforcement"
category = "architecture"
related_terms = ["quality-gates", "pre-commit-hooks", "session-discipline", "docker", "fly-io", "release"]
+++

## Definition

GitLab CI/CD is the continuous integration and continuous deployment pipeline that automates testing, quality enforcement, and deployment for the Prismatic Platform. Defined in `.gitlab-ci.yml`, it executes quality gates, runs test suites, performs static analysis, and deploys to staging and production environments on Fly.io.

## Context

Within the Prismatic Platform, GitLab CI enforces strict YAML patterns due to GitLab's 10-level nesting limit. Literal block scalars (`|`) and heredocs (`<< EOF`) are forbidden in CI YAML -- complex logic must be extracted to shell scripts under `scripts/`. The pipeline runs `mix compile --warnings-as-errors`, `mix credo --strict`, `mix test --cover`, and `mix quality.gates` on every commit. Deployment proceeds to staging (`prismatic-staging.fly.dev`) and production (`prismatic.fly.dev`) from the main branch only.

## See Also

- [Quality Gates](/glossary/quality-gates/) - Enforcement pipeline within CI
- [Pre-Commit Hooks](/glossary/pre-commit-hooks/) - Local enforcement before CI
- [Session Discipline](/glossary/session-discipline/) - Workflow requiring CI integration
- [Zero Warning Policy](/glossary/zero-warning-policy/) - CI compilation standard

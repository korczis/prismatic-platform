+++
title = "GitLab CI/CD"
weight = 52
[extra]
category = "infrastructure"
description = "Integrated continuous integration and delivery pipelines for automated testing, quality enforcement, and deployment"
url = "https://docs.gitlab.com/ee/ci/"
version = "16+"
icon = "gitlab"
color = "orange"
+++

## Overview

GitLab CI/CD is the Prismatic Platform's automation backbone, running all testing, quality enforcement, and deployment pipelines. Every commit triggers a comprehensive pipeline that compiles with zero warnings, runs the full test suite, checks [Credo](@/glossary/credo.md) and [Dialyzer](@/glossary/dialyzer.md) compliance, and deploys to [Fly.io](@/glossary/fly-io.md) -- all enforced by the platform's [NO MERCY](@/capabilities/no-mercy.md) quality doctrine.

The Prismatic Platform's GitLab pipeline implements a 9-phase quality gate system: compilation, formatting, Credo analysis, Dialyzer type checking, unit tests, integration tests, security scans, performance benchmarks, and deployment. Every phase must pass before the pipeline proceeds, ensuring that no quality regression reaches production.

GitLab's pipeline-as-code approach through `.gitlab-ci.yml` enables the platform to version-control its entire CI/CD configuration alongside the codebase, with merge request pipelines providing pre-merge quality validation.

## Key Features

- **Pipeline as Code**: YAML-defined CI/CD pipelines in version control
- **Parallel Jobs**: Run independent pipeline stages concurrently
- **Cache/Artifacts**: Efficient dependency caching and build artifact sharing
- **Environments**: Staging and production deployment management
- **Merge Request Pipelines**: Pre-merge quality validation
- **Protected Branches**: Deployment restrictions for production branches

## Platform Integration

GitLab CI/CD enforces the platform's [quality gates](@/glossary/quality-gates.md) on every commit.

```yaml
# .gitlab-ci.yml excerpt
stages:
  - compile
  - quality
  - test
  - deploy

compile:
  stage: compile
  script:
    - mix deps.get
    - mix compile --warnings-as-errors --force

quality:
  stage: quality
  script:
    - mix format --check-formatted
    - mix credo --strict
  parallel:
    matrix:
      - CHECK: [format, credo]

test:
  stage: test
  script:
    - mix test --cover
  services:
    - postgres:16
    - redis:7

deploy_staging:
  stage: deploy
  script:
    - flyctl deploy --app prismatic-staging
  only:
    - main
```

## Configuration

```yaml
# Pipeline variables
variables:
  MIX_ENV: test
  POSTGRES_DB: prismatic_test
  POSTGRES_USER: postgres
  POSTGRES_PASSWORD: postgres

# Cache configuration
cache:
  key: "$CI_COMMIT_REF_SLUG"
  paths:
    - deps/
    - _build/
```

## Related Technologies

- [Docker](@/technologies/docker.md) - Container builds in CI
- [Fly.io](@/technologies/flyio.md) - Deployment target
- [Dialyzer](@/technologies/dialyzer.md) - Type checking in pipeline
- [Credo](@/technologies/credo.md) - Code quality in pipeline

## Related Apps

- All 90 Prismatic Platform applications share the CI/CD pipeline

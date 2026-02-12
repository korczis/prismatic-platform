+++
title = "Continuous Integration"
weight = 17
[extra]
category = "quality"
description = "Practice of automatically building and testing code on every commit to detect issues early"
related_terms = ["continuous-deployment", "gitlab-ci", "quality-gates", "pre-commit-hooks", "zero-warning-policy"]
+++

## Definition

Continuous Integration (CI) is a development practice where code changes are automatically built, tested, and validated on every commit or merge request. CI systems detect integration errors, test failures, and quality regressions within minutes of code changes, providing rapid feedback to developers. By catching issues early, CI reduces the cost and risk of software delivery.

## Context in Prismatic

The Prismatic Platform uses GitLab CI for continuous integration with a comprehensive pipeline. Every commit triggers compilation with `--warnings-as-errors`, Credo strict checks, Dialyzer analysis, full test suite execution, and quality gate validation across 13 domains. The pre-commit hooks run a subset of these checks locally before code even reaches the CI server, creating a two-layer quality enforcement system.

## Key Characteristics

- **Automated Quality Gates**: Every commit is validated against 13 quality domains before acceptance
- **Two-Layer Enforcement**: Pre-commit hooks catch issues locally; CI validates comprehensively
- **Zero-Tolerance Standard**: CI pipeline fails on any warning, Credo violation, or test failure

## Related Terms

- [Continuous Deployment](@/glossary/continuous-deployment.md) - Automated deployment following successful CI
- [GitLab CI](@/glossary/gitlab-ci.md) - CI/CD platform executing the pipeline
- [Quality Gates](@/glossary/quality-gates.md) - Automated checks enforced during CI
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Local validation before CI submission

## See Also

- [Architecture](@/architecture/_index.md) - CI/CD architecture
- [Technologies](@/technologies/_index.md) - CI tooling stack

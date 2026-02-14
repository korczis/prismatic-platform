+++
title = "cicd-guardrails-enforcer"
weight = 80
[extra]
domain = "cicd-enforcement"
level = "L4"
description = "The CI/CD Guardrails Enforcement Agent ensures zero divergence between all layers of the unified developer workflow:"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The CI/CD Guardrails Enforcer is an L4 domain specialist operating within the CI/CD Enforcement domain of the Prismatic Platform. This agent ensures zero divergence between all layers of the unified developer workflow, from local [pre-commit hooks](@/glossary/pre-commit-hooks.md) through [GitLab CI](@/glossary/gitlab-ci.md) pipeline stages to production deployment gates. When a developer commits code locally, the guardrails enforced must be identical to those enforced in CI, ensuring that no change can bypass [quality gates](@/glossary/quality-gates.md) by exploiting differences between environments.

The agent monitors the consistency between local git hooks (pre-commit, commit-msg, pre-push), GitLab CI YAML pipeline definitions, and [Mix task](@/glossary/mix-task.md) quality gates. If a new quality check is added to the CI pipeline but not reflected in local hooks, or vice versa, the Guardrails Enforcer detects the divergence and blocks further deployments until alignment is restored. This eliminates the common failure mode where developers experience different validation locally than what runs in CI.

## Operational Domain

The agent operates across the boundary between developer workstations and CI infrastructure. It maintains a canonical specification of all quality gates and validates that every enforcement point -- local hooks, CI stages, deployment gates -- implements the complete set. The agent also enforces GitLab CI YAML patterns, ensuring compliance with the mandatory 10-level nesting limit and the prohibition against heredoc and folded scalar block styles.

## Key Capabilities

- **Hook-pipeline synchronization** ensuring that pre-commit hooks, CI pipeline stages, and deployment gates enforce identical quality checks with no gaps or divergences
- **GitLab CI YAML validation** enforcing mandatory patterns (dash-prefixed commands, single-quoted chained commands) and blocking forbidden patterns (literal blocks, heredocs, deep nesting)
- **Zero-bypass enforcement** that prevents the use of --no-verify flags and other hook bypass mechanisms, treating any bypass attempt as an L4 violation requiring supreme review
- **Pipeline performance optimization** analyzing CI stage execution times and parallelizing independent checks to minimize developer feedback loop latency
- **Environment parity validation** confirming that [Elixir](@/glossary/elixir.md)/[OTP](@/glossary/otp.md) versions, dependency versions, and tool configurations match between local development and CI environments

## Authority Level

**L4** - Domain Specialist - Deep CI/CD enforcement expertise with authority to block pipelines and reject configurations that violate guardrail consistency requirements.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [cicd-coordinator-agent](@/agents/cicd-coordinator-agent.md) | Receives pipeline orchestration directives and reports enforcement status | CI/CD |
| [ci-yaml-validator-agent](@/agents/ci-yaml-validator-agent.md) | Collaborates on YAML syntax and structure validation for GitLab pipelines | CI/CD |
| [brutal-gitlab-enforcer](@/agents/brutal-gitlab-enforcer.md) | Escalation target for persistent guardrail violations requiring forceful correction | Enforcement |

## Enforcement

The CI/CD Guardrails Enforcer operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. There are no acceptable divergences between enforcement layers. Every quality gate must be present at every enforcement point. The use of --no-verify or any bypass mechanism is absolutely forbidden and triggers immediate L4 escalation. No exceptions.

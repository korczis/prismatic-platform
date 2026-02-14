+++
title = "Prismatic Credo"
weight = 77
[extra]
icon = "check-circle"
color = "green"
description = "Enhanced Credo integration with custom checks and quality rule management"
category = "DevOps"
files = "70"
status = "Production"
+++

## Overview

Prismatic [Credo](@/glossary/credo.md) provides enhanced Credo integration with custom quality checks specific to the Prismatic Platform. It extends the standard Credo linter with platform-specific rules, enforces coding standards across all 90+ [umbrella application](@/glossary/umbrella-application.md)s, and manages the evolution of quality rules as the platform grows. Where stock Credo catches generic [Elixir](@/glossary/elixir.md) anti-patterns, Prismatic Credo enforces the architectural decisions and [OTP](@/glossary/otp.md) conventions that define the platform's [NO MERCY NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. The module is central to maintaining the platform's perfect 100/100 quality score across 13 quality domains.

The module currently ships 28 custom checks covering areas that standard Credo does not address: [supervision tree](@/glossary/supervision-tree.md) topology, storage adapter [protocol](@/glossary/protocol.md) compliance, [NABLA](@/glossary/nabla-infinity.md) axiom annotation requirements, and naming conventions specific to the [AIAD](@/glossary/aiad.md) agent framework. Each check includes a detailed explanation and suggested fix, making it actionable rather than merely informative. The checks are designed to catch violations at development time rather than discovering them through runtime failures -- embodying the [quality gates](@/glossary/quality-gates.md) philosophy of preventing [quality debt](@/glossary/quality-debt.md) from entering the codebase.

Prismatic Credo also manages rule evolution over time. As the platform introduces new patterns -- such as the transition from manual process registration to the `PrismaticSupervisor` dynamic [registry](@/glossary/registry-otp.md) -- Credo rules are versioned and updated to enforce the new standard while providing a grace period for migration of existing code. This evolution tracking ensures that quality standards advance with the platform rather than becoming stale.

## Architecture

```
.credo.exs Config → CheckRegistry (GenServer) → Check Execution → Result Aggregation
       ↓                    ↓                          ↓                   ↓
  Umbrella Root        Active Checks Set           AST Analysis       Per-App Scores
  App Overrides        Priority Ordering           Pattern Match      Trend Tracking
  Version Tags         Category Groups             Source Location    Regression Alert
  Exception Rules      Override Resolution         Fix Suggestions    Dashboard Feed
```

The module wraps Credo's plugin architecture with a `PrismaticCredo.CheckRegistry` [GenServer](@/glossary/genserver.md) that maintains the active set of checks, their priorities, and per-application overrides. Checks are organized into four categories: **Consistency** (naming, formatting), **Design** (OTP [pattern matching](@/glossary/pattern-matching.md), protocol compliance), **Readability** (documentation, module structure), and **Warning** (potential bugs, unsafe patterns). The registry loads check configuration from `.credo.exs` files at both the umbrella root and individual application levels, with application-level overrides taking precedence.

Check execution is parallelized across available CPU cores via [BEAM](@/glossary/beam.md) process spawning, with results aggregated by a collector process. [Telemetry](@/glossary/telemetry.md) events are emitted for each check run, enabling [observability](@/glossary/observability.md) into which checks are slowest and which applications generate the most findings.

## Key Features

### Custom Checks
- Prismatic naming convention enforcement (no `Manager`, `Handler`, `Utils`, or `Helper` suffixes)
- OTP pattern compliance checking for proper GenServer, [Supervisor](@/glossary/supervisor.md), and Task usage
- Storage adapter protocol compliance verification against `PrismaticStorageCore` [behaviour](@/glossary/behaviour.md)s
- NABLA axiom annotation verification on [epistemic pipeline](@/glossary/epistemic-pipeline.md) modules

### Rule Management
- Priority-based check ordering with critical checks blocking commit via [quality gates](@/glossary/quality-gates.md)
- Per-application rule customization via app-level `.credo.exs` overrides
- Rule evolution tracking with version-stamped check definitions
- Exception management with mandatory expiry dates preventing permanent waivers

### Reporting and Dashboards
- Platform-wide quality dashboard aggregating results across all umbrella apps
- Per-application quality breakdown with trend graphs tracked by [Quality DNA](@/glossary/quality-dna.md)
- Regression alerts when new violations appear in previously clean modules
- Integration with [Prismatic Quality Intelligence](@/apps/prismatic-quality-intelligence.md) for cross-domain quality correlation

### CI/CD Integration
- Pre-commit hook enforcement blocking commits with any Credo violations
- [GitLab CI](@/glossary/gitlab-ci.md) pipeline stage producing JSON quality reports for trend analysis
- [Dialyzer](@/glossary/dialyzer.md) cross-validation ensuring Credo design checks align with type analysis
- Automated fix suggestions for common violations via `mix credo --autofix`

## Usage

```bash
# Run full Credo analysis with platform-specific checks
mix credo --strict

# Run only Prismatic-specific custom checks
mix credo --checks-with-tag prismatic

# Generate JSON quality report for CI pipeline
mix credo --strict --format json > quality_report.json

# Check a single application
mix credo apps/prismatic_agents --strict
```

```elixir
# Programmatic access to check results
{:ok, results} = PrismaticCredo.analyze(:prismatic_perimeter)
# => %{issues: 0, checks_passed: 28, category_scores: %{consistency: 100, design: 100}}

# List all active custom checks
PrismaticCredo.CheckRegistry.list_checks()
# => [%Check{name: :no_manager_suffix, category: :consistency, priority: :high}, ...]
```

## Integration Points

- **[Prismatic Safety](@/apps/prismatic-safety.md)** -- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) monitors Credo violation counts and triggers alerts if platform-wide count rises above zero
- **[Prismatic Tidewave](@/apps/prismatic-tidewave.md)** -- Validates AI-generated code against all 28 custom checks before acceptance
- **[Prismatic Claude](@/apps/prismatic-claude.md)** -- Session lifecycle hooks run Credo on changed files at pre-commit and post-command phases
- **[Prismatic Quality Intelligence](@/apps/prismatic-quality-intelligence.md)** -- Credo scores feed into cross-domain quality correlation analysis

## Related Components

- [Prismatic Safety](@/apps/prismatic-safety.md) -- Quality Floor Guardian monitors Credo compliance
- [Prismatic Tidewave](@/apps/prismatic-tidewave.md) -- Generated code validated against Credo rules
- [Prismatic Labs](@/apps/prismatic-labs.md) -- Experimental checks prototyped before promotion
- [Prismatic Claude](@/apps/prismatic-claude.md) -- Session lifecycle hooks run Credo on changed files

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Defines OTP and naming conventions that Credo custom checks enforce
- [CI/CD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Ensures Credo gates are active in all CI pipeline configurations
- [DX Brutalist Analyst](@/agents/dx-brutalist-analyst.md) -- Developer experience analysis of Credo check messages and fix suggestions

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Credo as a mandatory quality gate in the pre-commit pipeline
- [AIAD Compliance](@/capabilities/aiad-compliance.md) -- Custom checks verify AIAD agent specification compliance
- [Regression Tests](@/capabilities/regression-tests.md) -- Every new Credo check includes regression test coverage

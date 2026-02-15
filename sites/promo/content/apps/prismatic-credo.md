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

The module currently ships 28 custom checks covering areas that standard Credo does not address: [supervision tree](@/glossary/supervision-tree.md) topology, storage adapter [protocol](@/glossary/protocol.md) compliance, [NABLA](@/glossary/nabla-infinity.md) axiom annotation requirements, and naming conventions specific to the [AIAD](@/glossary/aiad.md) agent framework. Each check includes a detailed explanation and suggested fix, making it actionable rather than merely informative. The checks are designed to catch violations at development time rather than discovering them through runtime failures.

Prismatic Credo also manages rule evolution over time. As the platform introduces new patterns, Credo rules are versioned and updated to enforce the new standard while providing a grace period for migration of existing code. This evolution tracking ensures that quality standards advance with the platform rather than becoming stale.

## Architecture

```
.credo.exs Config --> CheckRegistry (GenServer) --> Check Execution --> Result Aggregation
       |                    |                          |                   |
  Umbrella Root        Active Checks Set           AST Analysis       Per-App Scores
  App Overrides        Priority Ordering           Pattern Match      Trend Tracking
  Version Tags         Category Groups             Source Location    Regression Alert
  Exception Rules      Override Resolution         Fix Suggestions    Dashboard Feed
```

The module wraps Credo's plugin architecture with a `PrismaticCredo.CheckRegistry` [GenServer](@/glossary/genserver.md) that maintains the active set of checks, their priorities, and per-application overrides. Checks are organized into four categories: Consistency (naming, formatting), Design (OTP patterns, protocol compliance), Readability (documentation, module structure), and Warning (potential bugs, unsafe patterns).

Check execution is parallelized across available CPU cores via [BEAM](@/glossary/beam.md) process spawning, with results aggregated by a collector process. [Telemetry](@/glossary/telemetry.md) events are emitted for each check run.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCredo` | Public facade: `analyze/1`, check management API |
| `PrismaticCredo.Application` | OTP application entry point |
| `PrismaticCredo.CheckRegistry` | GenServer tracking active checks, priorities, and overrides |

Custom checks enforce Prismatic naming conventions (no `Manager`, `Handler`, `Utils`, or `Helper` suffixes), OTP pattern compliance for proper GenServer, [Supervisor](@/glossary/supervisor.md), and Task usage, storage adapter protocol compliance against `PrismaticStorageCore` [behaviour](@/glossary/behaviour.md)s, and NABLA axiom annotation verification on [epistemic pipeline](@/glossary/epistemic-pipeline.md) modules.

## Configuration

```elixir
# .credo.exs at umbrella root
%{
  configs: [
    %{
      name: "default",
      strict: true,
      checks: [
        # Prismatic custom checks
        {PrismaticCredo.Checks.NoManagerSuffix, priority: :high},
        {PrismaticCredo.Checks.OtpPatternCompliance, priority: :high},
        {PrismaticCredo.Checks.StorageAdapterCompliance, priority: :normal},
        {PrismaticCredo.Checks.NablaAnnotation, priority: :normal}
      ]
    }
  ]
}
```

Per-application overrides are supported through app-level `.credo.exs` files. Rule exceptions require mandatory expiry dates preventing permanent waivers.

## API Reference

```elixir
# Run full Credo analysis with platform-specific checks
# mix credo --strict

# Programmatic access to check results
{:ok, results} = PrismaticCredo.analyze(:prismatic_perimeter)
# => %{issues: 0, checks_passed: 28, category_scores: %{consistency: 100, design: 100}}

# List all active custom checks
PrismaticCredo.CheckRegistry.list_checks()
# => [%Check{name: :no_manager_suffix, category: :consistency, priority: :high}, ...]

# Run only Prismatic-specific custom checks
# mix credo --checks-with-tag prismatic

# Generate JSON quality report for CI pipeline
# mix credo --strict --format json > quality_report.json
```

## Testing

Check implementation tests verify that each custom check correctly identifies violations in crafted source code fixtures and does not false-positive on compliant code. CheckRegistry tests verify priority ordering, override resolution, and version tracking.

Integration tests run the full Credo suite against the actual platform codebase to verify zero violations. Regression tests ensure that previously clean modules remain clean across code changes.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic Safety](/apps/prismatic-safety/) | [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) monitors Credo violation counts |
| [Prismatic Tidewave](/apps/prismatic-tidewave/) | AI-generated code validated against all 28 custom checks |
| [Prismatic Claude](/apps/prismatic-claude/) | Session lifecycle hooks run Credo on changed files |
| [Prismatic Quality Intelligence](/apps/prismatic-quality-intelligence/) | Credo scores feed into cross-domain quality correlation |
| [Prismatic Labs](/apps/prismatic-labs/) | Experimental checks prototyped before promotion |

Pre-commit hook enforcement blocks commits with any Credo violations. [GitLab CI](@/glossary/gitlab-ci.md) pipeline stage produces JSON quality reports for trend analysis.

## NABLA Compliance

| NABLA Axiom | Credo Enforcement | Implementation |
|-------------|------------------|----------------|
| Provenance Mandatory | Custom check verifies NABLA annotation on epistemic modules | NablaAnnotation check enforces provenance metadata |
| Signal Plurality | Multiple independent checks provide quality signals | 28 checks across 4 categories |
| Source Independence | Per-app overrides ensure independent evaluation | Application-level configuration isolation |

Prismatic Credo serves as a quality enforcement mechanism that helps maintain NABLA compliance indirectly by catching code patterns that would violate epistemic framework requirements.

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Full platform analysis | 30-60s | All 90+ apps in parallel |
| Single app analysis | 2-5s | Depends on codebase size |
| Check registry lookup | < 1ms | ETS-backed |

Telemetry events: `[:prismatic, :credo, :check_run]`, `[:prismatic, :credo, :violation_found]`.

## Related Resources

- [Prismatic Safety](/apps/prismatic-safety/) -- Quality Floor Guardian monitors Credo compliance
- [Prismatic Tidewave](/apps/prismatic-tidewave/) -- Generated code validated against Credo rules
- [Prismatic Labs](/apps/prismatic-labs/) -- Experimental checks prototyped before promotion
- [Elixir Architect](@/agents/elixir-architect.md) -- Defines OTP and naming conventions that Credo custom checks enforce
- [CI/CD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Ensures Credo gates are active in all CI pipeline configurations
- [DX Brutalist Analyst](@/agents/dx-brutalist-analyst.md) -- Developer experience analysis of Credo check messages
- [Quality Gates](@/capabilities/quality-gates.md) -- Credo as a mandatory quality gate in the pre-commit pipeline
- [AIAD Compliance](@/capabilities/aiad-compliance.md) -- Custom checks verify AIAD agent specification compliance
- [Regression Tests](@/capabilities/regression-tests.md) -- Every new Credo check includes regression test coverage

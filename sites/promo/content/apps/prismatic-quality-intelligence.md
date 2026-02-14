+++
title = "Prismatic Quality Intelligence"
weight = 53
[extra]
icon = "star"
color = "amber"
description = "Code quality monitoring, technical debt tracking, and quality evolution analysis"
category = "DevOps"
files = "190"
status = "Production"
+++

## Overview

Prismatic Quality Intelligence monitors and manages code quality across the entire Prismatic Platform. It tracks quality [metrics](@/glossary/metrics.md) across 13 independent domains, detects technical debt accumulation, identifies anti-patterns, and drives continuous quality improvement through automated gates and evolution triggers. The module enforces the platform's target of a perfect 100/100 quality score -- a standard that has been achieved and maintained through disciplined automation.

Quality Intelligence operates as the platform's immune system for code health. Every commit, every compilation, and every test run feeds data into the quality scoring engine, which computes a composite score from domain-specific assessments. When quality dips below configured thresholds, the [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) triggers automatic remediation cycles. When quality holds steady, the evolution scanner proactively identifies improvement opportunities that would further strengthen the codebase.

The system embodies the platform's [NO MERCY](@/glossary/no-mercy.md) doctrine: zero tolerance for incomplete implementations, untested code, or deferred [quality debt](@/glossary/quality-debt.md). Every [Quality Debt Point](@/glossary/qdp.md) is tracked individually and targeted for elimination through automated healing cycles.

## Architecture

```
Source Analysis → Domain Scorers (13) → Composite Score → Quality Floor Guardian
       ↓                ↓                     ↓                    ↓
  Dialyzer          Per-Domain            0-100 Score         Threshold Monitor
  Credo             Metrics               Trend Analysis      Auto-Heal Trigger
  Compilation       Violation Count       Regression Detect   Evolution Scan
  Coverage          Pass/Fail Gate        Quality DNA         Commit Gate
```

Quality data persists in [Quality DNA](@/glossary/quality-dna.md) files that provide cross-session continuity, ensuring quality improvements survive session boundaries and can be tracked over the platform's full evolutionary history.

## Key Features

### Quality Metrics (13 Domains)
- [Dialyzer](@/glossary/dialyzer.md) static analysis, [Credo](@/glossary/credo.md) style checks, compilation warnings
- [Typespec](@/glossary/typespec.md) coverage, `@impl` annotation tracking, guard function usage
- DateTime precision, memory safety, performance patterns
- Dead code detection, unsafe map access, timing pattern validation
- Composite quality score computation (0-100) with per-app breakdown

### Technical Debt Tracking
- QDP (Quality Debt Point) identification and elimination tracking
- Anti-pattern detection (`length() > 0`, `Process.sleep`, unguarded map access)
- Dead code identification with dependency graph analysis
- Missing `@spec` and `@impl` annotation detection

### Quality Gates
- [Pre-commit](@/glossary/pre-commit-hooks.md) quality validation blocking substandard code
- CI/CD quality gate enforcement at pipeline level
- Quality floor guardian with emergency mode below 95% score
- Predictive pre-commit regression prevention using pattern analysis

## Usage

```elixir
# Check platform-wide quality score
{:ok, score} = PrismaticQualityIntelligence.score()
# => %{total: 100, domains: %{dialyzer: 100, credo: 100, compilation: 100, ...}}

# Scan for technical debt points
{:ok, debt} = PrismaticQualityIntelligence.scan_debt()
# => %{total_qdp: 0, by_category: %{anti_patterns: 0, missing_specs: 0}}

# Run quality gate check
{:ok, :pass} = PrismaticQualityIntelligence.gate_check(:pre_commit)

# Per-application quality breakdown
{:ok, apps} = PrismaticQualityIntelligence.per_app_scores()
# => [%{app: :prismatic_kernel, score: 100}, ...]
```

## Integration Points

- **[Prismatic Tooling](@/apps/prismatic-tooling.md)** -- [Mix task](@/glossary/mix-task.md)s (`mix quality.gates`, `mix autoheal.cycle`) powered by Quality Intelligence
- **[Prismatic Safety](@/apps/prismatic-safety.md)** -- Quality floor enforcement as a safety constraint
- **[Prismatic Telemetry](@/apps/prismatic-telemetry.md)** -- Quality metrics emitted as telemetry events
- **[Prismatic Claude](@/apps/prismatic-claude.md)** -- Session lifecycle hooks trigger quality checks automatically

## Related Components

- [Prismatic Credo](@/apps/prismatic-credo.md) -- Custom [Credo](@/glossary/credo.md) checks specific to platform conventions
- [Prismatic Testing](@/apps/prismatic-testing.md) -- Test infrastructure feeding coverage data to quality scoring
- [Prismatic Traits](@/apps/prismatic-traits.md) -- Conceptual parallel: trait-based profiling applied to code quality

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Enforces evidence-based quality claims ensuring every quality score is backed by verifiable metrics
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews quality domain architecture and anti-pattern detection strategies for completeness
- [CICD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Enforces quality gate checks in CI/CD pipelines blocking substandard code from merging

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Pre-commit validation, CI/CD enforcement, and quality floor guardian threshold monitoring
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Automatic evolution triggers and QDP elimination when quality scores dip below thresholds
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Quality claims carry provenance and confidence metadata per epistemic framework requirements

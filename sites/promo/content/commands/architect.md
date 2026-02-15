+++
title = "/architect"
weight = 810
[extra]
category = "Architecture"
description = "Architecture design and recommendation generation"
syntax = "/architect [options]"
authority = "L3"
agent = "architecture-analyst"
status = "Production"
usage = "medium"
+++

## Overview

The **/architect** command provides comprehensive architectural analysis and design recommendation generation for the Prismatic Platform. As the primary entry point for architecture-level decision making, this command enables developers and system designers to perform deep structural analysis of individual components, services, or the entire platform, producing actionable insights in the form of reports, Architecture Decision Records (ADRs), and system diagrams.

Architecture is the skeleton upon which all other platform capabilities depend. Without deliberate, well-documented architectural decisions, systems inevitably accumulate structural debt that compounds over time. The /architect command addresses this challenge by automating the analytical process that typically requires senior engineering effort, synthesizing knowledge from the platform's [AIAD](@/glossary/aiad.md) agent ecosystem, code structure analysis, dependency graphs, and established architectural patterns to produce recommendations that are both evidence-based and immediately actionable.

Within the Prismatic Platform's 216-command [registry](@/glossary/registry-otp.md), /architect occupies the Architecture category alongside related structural analysis tools. It operates at the L3 authority level, granting it sufficient permissions to read across all application boundaries, inspect supervision trees, analyze inter-process communication patterns, and generate formal architectural artifacts. The command is executed by the `architecture-analyst` agent, a specialist in structural evaluation, pattern recognition, and design trade-off analysis.

## Usage

```bash
/architect [scope] [depth] [output]
```

The command accepts a required scope parameter that determines the breadth of analysis, with optional depth and output format modifiers.

### Examples

```bash
# Complete system-wide architecture analysis
/architect system

# Detailed analysis of a specific service
/architect service payment-service detailed

# Comprehensive component analysis with ADR output
/architect component api-gateway comprehensive adr

# High-level overview for architecture review meetings
/architect system high-level report

# Generate architecture diagram for the storage layer
/architect service prismatic-storage detailed diagram
```

## Options and Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| **scope** | string | Yes | - | Architecture scope to analyze: `system` (full platform), `service` (individual app), or `component` (specific module) |
| **depth** | string | No | `detailed` | Analysis depth: `high-level` (executive summary), `detailed` (standard analysis), or `comprehensive` (exhaustive deep-dive) |
| **output** | string | No | `report` | Output format: `report` (markdown document), `adr` (Architecture Decision Record), or `diagram` (visual representation) |

## Authority and Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 - Strategic Operations |
| **Executing Agent** | `architecture-analyst` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Architecture |
| **Read Access** | All application boundaries, supervision trees, dependency graphs |
| **Write Access** | Architecture reports, ADR documents, diagram artifacts |
| **Escalation Path** | L3 -> ARCHER SUPREME for cross-cutting architectural decisions |

## Technical Implementation

The /architect command follows a five-phase execution workflow that progressively builds a comprehensive architectural understanding before generating its output artifacts. Internally, the command leverages the platform's Git Trees infrastructure for rapid codebase traversal and the AIAD agent registry for accessing domain-specific knowledge.

```elixir
defmodule Prismatic.Commands.Architect do
  @moduledoc """
  Comprehensive architectural analysis and design recommendation generation.
  Operates at L3 authority with full cross-application read access.
  """

  @spec execute(scope :: String.t(), opts :: keyword()) :: {:ok, ArchitectureReport.t()} | {:error, term()}
  def execute(scope, opts \\ []) do
    depth = Keyword.get(opts, :depth, "detailed")
    output = Keyword.get(opts, :output, "report")

    with {:ok, topology} <- analyze_topology(scope),
         {:ok, dependencies} <- map_dependencies(scope),
         {:ok, patterns} <- detect_patterns(topology, dependencies),
         {:ok, recommendations} <- generate_recommendations(patterns, depth),
         {:ok, artifact} <- format_output(recommendations, output) do
      {:ok, artifact}
    end
  end
end
```

Phase 1 performs topology analysis, mapping the supervision tree structure, process relationships, and message-passing patterns within the specified scope. Phase 2 builds a dependency graph covering both compile-time module dependencies and runtime process interactions. Phase 3 applies pattern detection algorithms to identify architectural patterns (and anti-patterns) against the platform's established pattern library. Phase 4 synthesizes findings into prioritized recommendations with trade-off analysis. Phase 5 formats the output into the requested artifact type.

## Workflow Integration

The /architect command is most effective when used at specific points in the development lifecycle. During the planning phase of new features, running `/architect system high-level` provides a current state overview that informs design decisions. Before major refactoring efforts, a `/architect component [target] comprehensive` analysis reveals hidden dependencies and coupling that must be addressed. After completing significant changes, running the command again validates that architectural integrity has been maintained.

The command integrates naturally with the platform's CI/CD pipeline. Architecture reports can be generated automatically on pull requests that modify critical application boundaries, ensuring that structural changes receive appropriate review. The ADR output format is designed to be committed directly to the `docs/architecture/` directory, maintaining a living record of architectural decisions.

Common workflow patterns include:

1. **Pre-Implementation Analysis**: Run before starting a new feature to understand the current landscape
2. **Post-Refactoring Validation**: Verify that refactoring preserved or improved architectural quality
3. **Architecture Review Preparation**: Generate reports for scheduled architecture review meetings
4. **Dependency Audit**: Identify circular dependencies and coupling hotspots across the umbrella

## Integration Points

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `architecture-analyst` agent with cross-domain knowledge |
| AIAD Registry | Command specification, discovery, and version management |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation ensuring architectural standards |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |
| Git Trees | Rapid codebase traversal for dependency analysis (~100x faster than filesystem) |
| Supervision Trees | OTP supervision hierarchy inspection for topology mapping |
| SEADF Framework | Scanner subsystem integration for ecosystem-wide analysis |
| Quality DNA | Architecture quality metrics persisted across sessions |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Architectural analysis is exhaustive. No dependencies are overlooked, no coupling is ignored, no anti-patterns are tolerated. Reports that fail to meet completeness thresholds are rejected and re-generated. The command enforces zero tolerance for incomplete analysis results.
- **NO DOUBTS**: Every recommendation is backed by evidence from the codebase. Pattern detections include file paths, line numbers, and concrete examples. Trade-off analyses present both sides with quantified metrics. The command never produces speculative recommendations without supporting data.
- **NABLA Compliance**: Architectural claims pass through the Trinity Gate verification system. Signal plurality is enforced by requiring at least two independent sources of evidence for each recommendation. Contradiction preservation ensures that conflicting architectural pressures are surfaced rather than suppressed.

## Best Practices

1. **Start broad, then narrow**: Begin with `/architect system high-level` to establish context before diving into specific components with `detailed` or `comprehensive` depth
2. **Use ADR output for decisions**: When the analysis reveals a decision point, use the `adr` output format to create a permanent record that captures the context, options, and rationale
3. **Combine with benchmarking**: After /architect identifies performance-sensitive architectural boundaries, use [/benchmark](@/commands/benchmark.md) to validate assumptions with empirical data
4. **Regular cadence**: Schedule architecture reviews on a regular cadence (weekly or bi-weekly) using `/architect system` to detect drift before it becomes debt
5. **Cross-reference with quality**: Use the architecture analysis alongside [/cascade](@/commands/cascade.md) pattern detection to identify files where structural issues correlate with quality violations
6. **Diagram for communication**: Use the `diagram` output when communicating architectural concepts to stakeholders who may not engage with detailed markdown reports

## Related Commands

- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
- [/cascade](@/commands/cascade.md) - Execute [CASCADE pattern](@/glossary/cascade-pattern.md) fix for systematic anti-pattern removal
- [/benchmark](@/commands/benchmark.md) - Comprehensive performance benchmarking with P95/P99 analysis

+++
title = "/coordinate"
weight = 2020
[extra]
category = "Framework"
description = "Orchestrate complex multi-agent operations with sequential and parallel execution"
syntax = "/coordinate [options]"
authority = "L3"
agent = "multi-agent-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/coordinate** is a production command in the **Framework** category of the Prismatic Platform that orchestrates complex multi-agent operations requiring sequential dependencies, parallel verification, and inter-agent communication. When a problem exceeds the capability of a single specialist agent, the `/coordinate` command assembles a team of specialists, establishes execution order based on dependencies, and manages the handoff of results between agents to produce a unified solution.

The command implements three coordination patterns: Sequential + Parallel (the most common, used for problems with both dependent and independent verification phases), Pure Parallel (for independent verification tasks that can run simultaneously), and Pure Sequential (for strictly dependent operations where each step builds on previous results). The coordination engine manages the full lifecycle from problem analysis through result aggregation, with MCP blackboard integration enabling real-time inter-agent communication.

This command operates under the **L3** authority level and is executed by the `multi-agent-coordinator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The command was developed from the successful pattern of the Operation Type Inference Fix, where coordinated multi-agent execution resolved complex type system and pattern matching bugs that no single agent could address independently.

The coordination approach delivers 30-50% time savings through parallelization of independent work phases, while maintaining strict sequential ordering where dependencies exist. Every coordinated operation produces a comprehensive audit trail documenting each agent's contribution, timing, and results.

## Architecture

The coordination system uses a squad-based architecture with a central coordinator managing multiple agent teams.

```
Multi-Agent Coordinator
    |
    +-- Problem Analyzer
    |       |-- Classify complexity
    |       |-- Identify required domains
    |       |-- Determine coordination pattern
    |
    +-- Agent Selector
    |       |-- Alpha Squad (primary specialists)
    |       |-- Bravo Squad (verification specialists)
    |       |-- Audit Team (platform validators)
    |
    +-- Execution Manager
    |       |-- Sequential execution engine
    |       |-- Parallel execution engine
    |       |-- Handoff coordinator
    |       |-- MCP blackboard integration
    |
    +-- Result Aggregator
            |-- Collect outputs
            |-- Verify no conflicts
            |-- Check for regressions
            |-- Generate unified report
```

### Coordination Patterns

| Pattern | Structure | Use Case | Time Savings |
|---------|-----------|----------|-------------|
| **Sequential + Parallel** | Alpha -> Bravo -> Audit (parallel) | Complex problems with dependencies | 30-50% |
| **Pure Parallel** | All teams simultaneously | Independent verification | Maximum |
| **Pure Sequential** | Step 1 -> Step 2 -> Step 3 | Strictly dependent operations | None (safety focus) |

## Usage

### Complex Problem Coordination

```bash
# Type system bug fix (real-world example)
/coordinate "Fix type inference causing Dialyzer warnings + pattern matching causing FunctionClauseError"

# Performance investigation
/coordinate "Investigate and fix ETS adapter timeout on large queries"

# Security audit
/coordinate "Comprehensive security audit for production deployment"
```

### Multi-Domain Tasks

```bash
# Cross-cutting concern
/coordinate "Implement telemetry across all storage adapters with dashboard integration"

# Architecture migration
/coordinate "Migrate authentication from Guardian to custom JWT implementation"

# Quality improvement
/coordinate "Eliminate all Dialyzer warnings across prismatic_agents and prismatic_web apps"
```

### Verification Operations

```bash
# Platform-wide verification
/coordinate "Verify all public API contracts match documentation"

# Regression testing
/coordinate "Run comprehensive regression analysis after storage layer refactoring"
```

## Options & Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `problem` | string | required | Problem description requiring coordination |
| `--pattern` | string | auto-detected | Coordination pattern: sequential-parallel, parallel, sequential |
| `--squads` | string | auto-selected | Override squad composition |
| `--dry-run` | boolean | false | Show plan without executing |
| `--timeout` | integer | 3600 | Maximum execution time in seconds |
| `--verbose` | boolean | false | Show real-time agent communication |

## Execution Flow

```
PHASE 1: PROBLEM ANALYSIS (1-2 min)
    |-- Parse problem description
    |-- Assess complexity (simple/medium/complex)
    |-- Identify required specialist domains
    |-- Determine coordination pattern
    |-- Estimate execution time
    |
PHASE 2: AGENT SELECTION (< 1 min)
    |-- Alpha Squad: Primary specialists (P0)
    |-- Bravo Squad: Verification specialists (P1)
    |-- Audit Team: Platform validators (P2)
    |-- Present team composition for approval
    |
PHASE 3: EXECUTION PLAN
    |-- Define sequential dependencies
    |-- Identify parallel opportunities
    |-- Establish handoff points
    |-- Set success criteria per squad
    |
PHASE 4: COORDINATION EXECUTION
    |-- Launch Alpha Squad
    |-- Monitor progress via MCP blackboard
    |-- Execute handoff to Bravo Squad
    |-- Launch Audit Team (parallel if independent)
    |-- Track all operations
    |
PHASE 5: RESULT AGGREGATION
    |-- Collect outputs from all agents
    |-- Verify no inter-agent conflicts
    |-- Check for regressions
    |-- Validate success criteria
    |
PHASE 6: COMPREHENSIVE REPORT
    |-- Problem summary
    |-- Agent contributions with timing
    |-- Fixes implemented
    |-- Verification results
    |-- Success metrics
```

## MCP Blackboard Integration

Agents communicate during coordination through the MCP blackboard, a shared state mechanism that enables real-time status updates and data handoffs:

```elixir
# Alpha Squad writes completion status
PrismaticMcp.Blackboard.write("alpha_status", "typespec_fixes_complete")

# Bravo Squad reads and proceeds
case PrismaticMcp.Blackboard.read("alpha_status") do
  "typespec_fixes_complete" -> start_pattern_audit()
  _ -> wait_for_alpha()
end

# Audit Team monitors progress
PrismaticMcp.Blackboard.subscribe("alpha_status")
PrismaticMcp.Blackboard.subscribe("bravo_status")
```

## Real-World Example

### Operation Type Inference Fix

```bash
/coordinate "Fix type inference + pattern matching bugs"
```

**Execution**:

| Phase | Squad | Duration | Result |
|-------|-------|----------|--------|
| Alpha | type-inference-debugger | 8 min | 4 conflicting typespecs removed |
| Bravo | pattern-matching-auditor | 12 min | 3 arity mismatches fixed |
| Audit | systematic-verifier | 15 min (parallel) | Zero regressions confirmed |

**Total Duration**: 20 minutes (with parallelization, would be 35 sequential)

**Results**: 7 issues fixed, 5 regression tests added, zero regressions, 100% success rate

## Integration Points

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Multi-agent coordination | Squad-based team management |
| AIAD Registry | Agent discovery | Specialist selection from registry |
| [Quality Gates](@/glossary/quality-gates.md) | Post-coordination validation | All squads pass gates |
| [Telemetry](@/glossary/telemetry.md) | Execution [metrics](@/glossary/metrics.md) | Coordination event tracking |
| MCP Blackboard | Inter-agent communication | Real-time status and data sharing |
| Session Context | Result persistence | Reports saved to `.claude/reports/` |

## Best Practices

1. **Describe Problems Completely**: The problem description drives agent selection and pattern detection. Include all symptoms, error messages, and affected areas for optimal team composition.

2. **Review Team Composition**: Before approving execution, verify that the selected squads include all necessary domain expertise. Override squad selection if needed with `--squads`.

3. **Use Dry Run for Complex Operations**: For operations affecting many files or critical systems, use `--dry-run` to review the execution plan before committing.

4. **Monitor via Verbose Mode**: For long-running coordinations, use `--verbose` to see real-time agent communication and progress tracking.

5. **Prefer Sequential-Parallel Pattern**: Unless you have confirmed independence between all tasks, use the default sequential-parallel pattern to maintain safety.

6. **Review Audit Team Results**: The Audit Team provides independent verification. If their results conflict with Alpha or Bravo findings, investigate the discrepancy rather than dismissing it.

## Error Handling

| Error | Cause | Resolution |
|-------|-------|------------|
| `SQUAD_SELECTION_FAILED` | No suitable specialists found | Provide more specific problem description |
| `HANDOFF_TIMEOUT` | Alpha Squad exceeded time limit | Check Alpha progress, increase timeout |
| `CONFLICT_DETECTED` | Agent outputs conflict with each other | Manual review and resolution required |
| `REGRESSION_FOUND` | Audit Team detected regression | Rollback changes, investigate cause |
| `BLACKBOARD_ERROR` | MCP communication failure | Restart coordination with fresh blackboard |

## Performance

| Metric | Value | Notes |
|--------|-------|-------|
| Problem Analysis | 1-2 minutes | Complexity-dependent |
| Agent Selection | < 1 minute | Registry-based discovery |
| Coordination Execution | 10-60 minutes | Problem-dependent |
| Parallelization Savings | 30-50% | Compared to pure sequential |
| Result Aggregation | 1-3 minutes | Cross-validation overhead |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: All agents must complete successfully, all quality gates must pass, and zero regressions are tolerated. Partial success is treated as failure.
- **NO DOUBTS**: Full investigation by multiple independent agents before conclusions. The multi-squad approach ensures that no single perspective dominates decision-making.

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/rc1-orchestrate](@/commands/rc1-orchestrate.md) - Complete RC1 delivery pipeline execution with ROC optimization
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/debug-investigation](@/commands/debug-investigation.md) - Comprehensive debugging investigation

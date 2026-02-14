+++
title = "UnsafeMapAccess Specialist Agent"
weight = 410
[extra]
domain = "specialist"
level = "L3"
description = "Agent: unsafe-map-access-specialist"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 133
quality_score = 31
+++

## Overview

The UnsafeMapAccess Specialist Agent operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's quality specialist domain, dedicated to detecting and eliminating unsafe map access patterns across the entire [Elixir](@/glossary/elixir.md) codebase. Unsafe map access -- using `map.field` dot notation or `map[:key]` bracket syntax on potentially nil maps -- represents a critical memory safety concern in [OTP](@/glossary/otp.md) applications, as it produces runtime `KeyError` or `nil` propagation that can crash [GenServer](@/glossary/genserver.md) processes and cascade through [supervision tree](@/glossary/supervision-tree.md)s.

This agent enforces the platform's zero-tolerance policy for unsafe map access under the [NO MERCY](@/glossary/no-mercy.md) doctrine. The platform maintains 0 violations in the Unsafe Map Access quality domain as part of its 100/100 quality score. Every map access must use safe patterns: `Map.get/3` with explicit defaults, `Map.fetch/2` with `{:ok, value}` / `:error` handling, or [pattern matching](@/glossary/pattern-matching.md) in function heads. The agent scans the codebase's 6,652 `.ex` files using AST analysis to detect violations that static analysis tools like [Dialyzer](@/glossary/dialyzer.md) and [Credo](@/glossary/credo.md) cannot catch on their own.

## Operational Domain

The specialist domain covers map access safety across all Elixir source files in the [umbrella application](@/glossary/umbrella-application.md). This includes struct field access, nested map traversal, configuration lookups, and external data handling where map structure is not guaranteed. The agent understands Elixir's type system and uses [ETS](@/glossary/ets.md)-cached analysis results for incremental scanning performance.

## Key Capabilities

- **AST-level map access detection** -- Parses Elixir source files into Abstract Syntax Trees to identify dot-notation access (`map.field`) and bracket access (`map[:key]`) patterns on non-guaranteed map structures
- **Safe pattern replacement** -- Generates correct replacement code using `Map.get/3`, `Map.fetch/2`, or function-head pattern matching appropriate to the specific access context
- **[CASCADE](@/glossary/cascade.md) pattern integration** -- Operates as part of the CASCADE elimination pipeline, contributing to the platform's systematic anti-pattern removal infrastructure
- **Incremental scanning** -- Targets only modified files and their dependents rather than full-codebase scans, leveraging ETS-cached analysis state
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed scanning and remediation cycles
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** publishing violation counts and remediation [metrics](@/glossary/metrics.md)

## Authority Level

**L3** - Strategic Command - Authority to block commits containing unsafe map access patterns through pre-commit hook enforcement.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/unsafe-map scan` | Scan codebase for unsafe map access violations | L3+ |
| `/unsafe-map fix` | Apply safe-access replacements to detected violations | L3+ |
| `/unsafe-map report` | Generate violation report with remediation statistics | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [code-quality-commander](@/agents/code-quality-commander.md) | Reports violation counts to the supreme quality authority |
| [Performance Benchmarking Agent](@/agents/performance-benchmarking-agent.md) | Validates that safe-access replacements maintain performance characteristics |
| [quality-floor-guardian](@/agents/quality.md) | Feeds into the [Quality Floor Guardian](@/glossary/quality-floor-guardian.md)'s domain monitoring |

## Enforcement

Zero tolerance under [NO MERCY](@/glossary/no-mercy.md). Any commit introducing an unsafe map access pattern is blocked at the pre-commit gate. No exceptions, no overrides. The platform's Unsafe Map Access quality domain must maintain 0 violations at all times.

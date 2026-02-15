+++
title = "/pattern"
weight = 1980
[extra]
category = "Framework"
description = "AI pattern lookup and pattern library access"
syntax = "/pattern [options]"
authority = "L2+"
agent = "pattern-lookup-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/pattern** is a production command in the **Framework** category of the Prismatic Platform that provides AI-powered pattern lookup and access to the platform's comprehensive pattern library. The pattern library encodes over 55 architectural, design, and implementation patterns extracted from the platform's 20+ year development history across the GARDEN knowledge base and the current Prismatic Platform codebase. Each pattern is formally documented with its context, forces, solution structure, consequences, known uses, and relationship to other patterns.

The command serves two primary functions. First, it enables developers and agents to query the pattern library by name, category, problem description, or architectural context, retrieving structured pattern definitions that guide implementation decisions. Second, it performs pattern detection against existing code, identifying where established patterns are already in use and where they could be beneficially applied. This dual capability -- lookup and detection -- bridges the gap between documented architectural knowledge and live codebase practice.

This command operates under the **L2+** authority level and is executed by the `pattern-lookup-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The pattern lookup specialist agent maintains an in-memory index of all patterns, enabling sub-millisecond lookups by name and rapid semantic search by description.

## Syntax and Usage

```bash
# Look up pattern by name
/pattern --name="Supervision Tree"

# Search patterns by problem description
/pattern --search="how to handle concurrent state across distributed nodes"

# List all patterns in a category
/pattern --category=otp

# Detect patterns in specific application
/pattern --detect --app=prismatic_perimeter

# Show pattern relationships and dependencies
/pattern --name="GenServer State Machine" --show-related

# List all available patterns
/pattern --list

# Show pattern with implementation examples
/pattern --name="Event Sourcing" --with-examples

# Export pattern catalog
/pattern --export --format=json --output=/tmp/patterns.json

# Search GARDEN legacy patterns
/pattern --search="blackboard architecture" --include-garden
```

## Parameters and Options

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `--name` | string | none | Exact pattern name lookup |
| `--search` | string | none | Semantic search across pattern descriptions |
| `--category` | enum | all | Pattern category: `otp`, `architectural`, `behavioral`, `structural`, `integration`, `security`, `performance` |
| `--detect` | boolean | false | Enable pattern detection mode |
| `--app` | string | all | Target application for detection |
| `--show-related` | boolean | false | Display related patterns |
| `--list` | boolean | false | List all patterns with summaries |
| `--with-examples` | boolean | false | Include implementation examples from codebase |
| `--export` | boolean | false | Export pattern catalog |
| `--format` | enum | text | Output format: `text`, `json`, `markdown` |
| `--output` | path | stdout | Output destination |
| `--include-garden` | boolean | false | Include GARDEN legacy patterns |
| `--confidence` | float | 0.7 | Minimum confidence for pattern detection |
| `--verbose` | boolean | false | Detailed output with full pattern descriptions |

## Implementation Architecture

The pattern system is built on a three-layer architecture separating storage, indexing, and query processing.

```
Pattern Library (55+ patterns)
    |
    v
[Storage Layer]
    +---> AIAD Pattern Files (.aiad/patterns/*.pattern.md)
    +---> GARDEN Legacy Patterns (.aiad/patterns/garden-patterns.library.md)
    +---> Runtime Pattern Cache (ETS)
    |
    v
[Index Layer]
    +---> Name Index (exact match, O(1))
    +---> Category Index (grouped by domain)
    +---> Semantic Index (embedding-based similarity)
    +---> Usage Index (codebase occurrence tracking)
    |
    v
[Query Engine]
    +---> Exact Lookup (--name)
    +---> Semantic Search (--search)
    +---> Pattern Detection (--detect + AST analysis)
    +---> Relationship Traversal (--show-related)
    |
    v
Structured Pattern Response
```

Each pattern in the library follows a standardized structure derived from the Gang of Four format, extended with Elixir/OTP-specific sections. A pattern definition includes: name, category, intent (one-sentence summary), context (when to apply), problem (the forces at play), solution (structural and behavioral description), consequences (tradeoffs), known uses (real examples from the codebase), related patterns (with relationship type), and implementation guidance specific to the Prismatic Platform.

Pattern detection operates at the Elixir AST level, analyzing module structures, function signatures, supervision tree shapes, and GenServer callback patterns to identify which architectural patterns are present in a given codebase section. The detector uses configurable confidence thresholds to distinguish between definite pattern usage and coincidental structural similarity.

## Examples

### OTP Pattern Lookup

```bash
/pattern --name="Circuit Breaker"
# Returns: Full pattern definition including OTP-specific implementation
# with GenServer state machine, telemetry integration, and health monitoring
```

### Semantic Search

```bash
/pattern --search="preventing cascading failures in distributed systems"
# Returns: Circuit Breaker, Bulkhead, Timeout, Retry with Backoff patterns
# ranked by relevance to the query
```

### Pattern Detection Report

```bash
/pattern --detect --app=prismatic_perimeter --verbose
# Detected Patterns:
#   Facade Pattern (confidence: 0.95) - PrismaticPerimeter module
#   Strategy Pattern (confidence: 0.88) - Scanner implementations
#   Observer Pattern (confidence: 0.92) - Telemetry event handlers
#   Repository Pattern (confidence: 0.85) - Asset storage layer
```

## Integration with Platform

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `pattern-lookup-specialist` | Pattern expertise |
| AIAD Registry | Pattern catalog | Patterns registered as AIAD components |
| [GARDEN](@/glossary/garden.md) | Legacy patterns | 55+ patterns from 20+ years |
| [/inject](@/commands/inject.md) | Pattern deployment | Inject applies patterns to code |
| [/mycelialize](@/commands/mycelialize.md) | Pattern propagation | Biological-inspired pattern spreading |
| [/analyze](@/commands/analyze.md) | Architecture analysis | Pattern detection informs analysis |
| [Telemetry](@/glossary/telemetry.md) | Usage metrics | Pattern lookup and detection tracking |

## Workflow Integration

The `/pattern` command plays a central role in the platform's knowledge-driven development workflow. When a developer or agent encounters an architectural decision point, they invoke `/pattern --search` to discover applicable patterns from the library. The retrieved patterns provide proven solutions with documented consequences, reducing the risk of ad-hoc architectural decisions that may introduce technical debt.

In the code review workflow, `/pattern --detect` identifies which patterns are used in submitted code, enabling reviewers to verify that patterns are correctly implemented and consistently applied. The detection capability also supports the platform's quality evolution by identifying areas where beneficial patterns could be applied but are currently absent.

During [SEADF](@/glossary/seadf.md) evolution cycles, the pattern library is consulted to evaluate proposed changes against established architectural conventions. Changes that introduce patterns not present in the library trigger a review process to determine whether a new pattern should be added or whether the change represents an architectural deviation that requires justification.

## NABLA Compliance

The pattern library adheres to [NABLA](@/glossary/nabla-infinity.md) epistemic axioms throughout its operation. **Provenance Mandatory** is satisfied by tracking the origin of each pattern -- whether it was extracted from the GARDEN legacy codebase, developed during the Prismatic Platform's evolution, or adapted from external pattern catalogs. **Signal Plurality** is enforced by requiring each pattern to document multiple known uses (minimum two independent implementations) before it is promoted from candidate to established status. **Time Decay** is reflected in the pattern's version history and last-verified date, ensuring that patterns are periodically re-validated against current architectural standards.

Pattern detection results include confidence scores that directly support the **Unknown Valid** axiom -- when detection confidence is below the threshold, the result is reported as uncertain rather than being silently suppressed or artificially elevated.

## Performance

| Metric | Target | Typical |
|--------|--------|---------|
| Exact name lookup | < 1ms | ~0.1ms (ETS) |
| Semantic search | < 500ms | ~200ms |
| Pattern detection (per app) | < 5s | ~2s |
| Full catalog listing | < 100ms | ~30ms |
| GARDEN pattern search | < 2s | ~800ms |

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/mycelialize](@/commands/mycelialize.md) - Biological-inspired pattern propagation at 500K patterns/sec
- [/pack](@/commands/pack.md) - Unified source archive command for AI/LLM context sharing
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation

+++
title = "Prismatic Tooling"
weight = 58
[extra]
icon = "wrench-screwdriver"
color = "slate"
description = "Developer tooling - mix tasks, generators, debugging utilities, and platform CLI"
category = "DevOps"
files = "175"
status = "Production"
+++

## Overview

Prismatic Tooling provides developer productivity tools that accelerate development across all platform applications. It includes custom [mix task](@/glossary/mix-task.md)s for codebase exploration, code generators for scaffolding new components, debugging utilities for runtime inspection, and the platform CLI for operational control. The tooling module reduces boilerplate, enforces code standards, and ensures that developers can navigate and modify a 90-application umbrella with confidence.

The cornerstone tool is `mix git_trees`, which provides codebase exploration approximately 100x faster than traditional `find` or `ls -R` commands by leveraging Git's internal tree data structures. For a repository with 37,000+ files, this translates to sub-100ms response times for file searches, [pattern matching](@/glossary/pattern-matching.md), and repository statistics -- making it practical to explore the codebase interactively during development.

Code generators ensure that new applications, adapters, and test suites follow established platform patterns. Rather than copying and modifying existing code, generators produce standards-compliant scaffolds with proper [supervision tree](@/glossary/supervision-tree.md)s, [quality DNA](@/glossary/quality-dna.md) files, CLAUDE.md documentation, and test infrastructure pre-configured. This eliminates the "drift" that occurs when manually created components subtly deviate from platform conventions.

## Architecture

```
Prismatic Tooling
├── Mix Tasks              # Custom mix commands
│   ├── git_trees          # Fast codebase exploration
│   ├── quality.*          # Quality gate validation
│   ├── autoheal.*         # Automatic quality healing
│   └── autoevolve.*       # Evolution scanning
├── Generators             # Code scaffolding
│   ├── osint_adapter      # OSINT adapter scaffold
│   ├── storage_adapter    # Storage adapter scaffold
│   └── app_scaffold       # New application scaffold
└── Debug Utilities        # Runtime inspection
    ├── sup_tree           # Supervision tree dump
    ├── process_tree       # Process visualization
    └── ets_browser        # ETS table inspection
```

All mix tasks follow the standard Mix.Task [behaviour](@/glossary/behaviour.md) and integrate with the platform's [telemetry](@/glossary/telemetry.md) system for execution tracking.

## Key Features

### Mix Tasks
- `mix git_trees` -- Fast codebase exploration with pattern matching (~100x faster than find)
- `mix quality.gates` -- Run all quality checks across 13 domains
- `mix autoheal.cycle` -- Automatic quality issue remediation
- `mix autoevolve.scan` -- Detect evolution and improvement opportunities
- `mix seadf status` -- [SEADF](@/glossary/seadf.md) framework health and status

### Code Generators
- Application scaffold generator with full [OTP](@/glossary/otp.md) supervision structure
- [OSINT](@/glossary/osint.md) adapter generator with source [protocol](@/glossary/protocol.md) implementation
- Storage adapter generator implementing the adapter behaviour
- Test suite generator with unit, integration, and property-based test templates

### Debugging Utilities
- [Supervision tree](@/glossary/supervision-tree.md) visualization and health inspection
- Process tree rendering with memory and message queue stats
- [ETS](@/glossary/ets.md) table browser for runtime state inspection
- Message queue inspection for detecting mailbox buildup

## Key Commands

| Task | Description |
|------|-------------|
| `mix git_trees` | Repository statistics and file search |
| `mix git_trees find <regex>` | Pattern-based file discovery |
| `mix quality.gates` | Run all quality domain checks |
| `mix quality.gates.check --fast` | Quick quality validation |
| `mix autoheal.baseline` | Establish quality baseline |
| `mix autoheal.cycle` | Automatic quality healing |
| `mix autoevolve.mega` | Full evolution cycle |
| `mix seadf status` | SEADF framework status |

## Usage

```bash
# Generate a new OSINT adapter with full scaffold
mix prismatic.gen.osint_adapter my_source

# Run all quality gates with detailed output
mix quality.gates

# Explore codebase for specific patterns
mix git_trees find "defmodule.*Controller"

# Debug supervision tree of a specific application
mix prismatic.debug.sup_tree prismatic_perimeter

# List all applications with file counts
mix git_trees apps
```

## Integration Points

- **[Prismatic Quality Intelligence](@/apps/prismatic-quality-intelligence.md)** -- Quality tasks powered by Quality Intelligence scoring
- **[Prismatic Claude](@/apps/prismatic-claude.md)** -- Session lifecycle hooks invoke tooling tasks automatically
- **[Prismatic Testing](@/apps/prismatic-testing.md)** -- Test generators produce testing infrastructure
- **[Prismatic Telemetry](@/apps/prismatic-telemetry.md)** -- Task execution [metrics](@/glossary/metrics.md) emitted as telemetry events

## Related Components

- [Prismatic Credo](@/apps/prismatic-credo.md) -- Custom Credo checks invoked through [quality gates](@/glossary/quality-gates.md)
- [Prismatic Core](@/apps/prismatic-core.md) -- Core platform utilities used by tooling implementations
- [Prismatic Safety](@/apps/prismatic-safety.md) -- Safety constraints on automated healing and evolution actions

## Related Agents

- [CI/CD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Enforces quality gates within the CI/CD pipeline using tooling tasks
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes quality metrics produced by tooling mix tasks
- [DX Brutalist Analyst](@/agents/dx-brutalist-analyst.md) -- Evaluates developer experience with platform tooling and identifies friction

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Mix tasks implementing the 13-domain quality gate validation pipeline
- [Regression Tests](@/capabilities/regression-tests.md) -- Test generators producing regression test infrastructure for bug fixes
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Autoheal mix tasks performing automatic quality remediation

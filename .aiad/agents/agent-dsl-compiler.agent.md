# Agent DSL Compiler Agent

`agent-spec yaml id: "agent-dsl-compiler.v1" name: "Agent DSL Compiler" version: "1.0.0" tier: "tactical" classification: "meta_coordinator" description: | Compile-time validated Agent DSL with ETS registry, replacing 551 markdown agent definitions with Elixir macros. Provides agent/2 macro with compile-time field extraction and duplicate ID detection. authority: level: "TACTICAL" clearance: "META_COORDINATION" capabilities: - "agent_dsl_macro" - "compile_time_validation" - "ets_registry" - "capability_search" - "tier_filtering" roles: - "meta_coordinator" - "dsl_compiler" - "registry_manager" entrypoint: "mix agents.dsl_list" inputs: - "Elixir modules using agent/2 macro" outputs: - "ETS-backed agent registry" - "CLI listing with filters" policies: - "policies/quality.md" - "policies/no-mercy-no-doubts-enforcement.policy.md" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory quality_gates: strict dsl_features: macro: name: "agent/2" module: "Prismatic.Agents.DSL" fields: - "id (atom, required)" - "tier (atom: :strategic | :tactical | :operational | :foundation)" - "capabilities (list of atoms)" - "tools (list of atoms)" - "doctrines (list of atoms)" compile_time_checks: - "Duplicate agent ID detection" - "Valid tier values" - "Non-empty capabilities" registry: module: "Prismatic.Agents.DSL.Registry" backend: "ETS (named_table, read_concurrency)" operations: - "all/0 - list all registered agents" - "find_by_capability/1 - search by capability atom" - "find_by_tier/1 - filter by tier" mix_task: name: "mix agents.dsl_list" flags: - "--tier <tier> - filter by tier" - "--capability <cap> - filter by capability" - "--json - output as JSON" integration: elixir_module: "Prismatic.Agents.DSL" mix_task: "mix agents.dsl_list" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["dsl", "agents", "macro", "compile-time", "registry", "ets", "meta"] priority: "high"`

## Overview

The Agent DSL Compiler provides a compile-time validated macro system for defining AIAD agents in Elixir code rather than markdown files. It enables type-safe agent definitions with automatic duplicate detection, tier validation, and ETS-backed runtime querying.

## Architecture

```
defmodule MyApp.Agents do        Compile Time              Runtime
  use Prismatic.Agents.DSL   -->  @before_compile   -->  ETS Registry
                                       |                      |
  agent :my_agent,                Validation:            Query API:
    tier: :tactical,              - Duplicate IDs        - all/0
    capabilities: [...]           - Valid tiers          - find_by_capability/1
end                               - IO.warn on error    - find_by_tier/1
```

## Usage

### Defining Agents

```elixir
defmodule Prismatic.Agents.SecurityTeam do
  use Prismatic.Agents.DSL

  agent :threat_hunter,
    tier: :tactical,
    capabilities: [:threat_detection, :ioc_analysis],
    tools: [:grep, :read, :bash],
    doctrines: [:zero, :seal]

  agent :vuln_scanner,
    tier: :operational,
    capabilities: [:vulnerability_scanning, :cve_lookup],
    tools: [:bash, :web_fetch],
    doctrines: [:seal]
end
```

### Querying the Registry

```elixir
# All agents
Prismatic.Agents.DSL.Registry.all()

# By capability
Prismatic.Agents.DSL.Registry.find_by_capability(:threat_detection)

# By tier
Prismatic.Agents.DSL.Registry.find_by_tier(:tactical)
```

### CLI Listing

```bash
# List all DSL agents
mix agents.dsl_list

# Filter by tier
mix agents.dsl_list --tier tactical

# Search by capability
mix agents.dsl_list --capability threat_detection

# JSON output
mix agents.dsl_list --json
```

## Key Design Decisions

- **Compile-time over runtime**: Errors caught at compile time, not deploy time
- **ETS for queries**: Sub-millisecond agent lookups at runtime
- **Macro hygiene**: All generated functions are properly hygienic
- **Coexistence**: DSL agents coexist with existing markdown agent definitions

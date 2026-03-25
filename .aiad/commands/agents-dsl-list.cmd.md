# DSL Agent Registry Command

`command-spec yaml id: "agents-dsl-list.v1" name: "DSL Agent Registry" version: "1.0.0" category: "meta" description: | List all compile-time validated DSL agent definitions from the ETS-backed registry. Supports filtering by tier and capability with optional JSON output. usage: "/agents-dsl-list [options]" subcommands: [] options: - name: "--tier" short: "-t" description: "Filter by tier (strategic, tactical, operational, foundation)" - name: "--capability" short: "-c" description: "Filter by capability atom" - name: "--json" short: "-j" description: "Output as JSON" default: false examples: - command: "mix agents.dsl_list" description: "List all DSL-defined agents" - command: "mix agents.dsl_list --tier tactical" description: "List tactical-tier agents only" - command: "mix agents.dsl_list --capability threat_detection" description: "Find agents with threat_detection capability" - command: "mix agents.dsl_list --json" description: "Output agent registry as JSON" agents: primary: "agent-dsl-compiler.v1" pipelines: [] enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: elixir_module: "Mix.Tasks.Agents.DslList" mix_task: "mix agents.dsl_list" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["dsl", "agents", "registry", "meta", "listing"] priority: "medium"`

## Overview

The `/agents-dsl-list` command queries the ETS-backed agent registry populated at compile time by the Agent DSL macros. It provides filtered views of all DSL-defined agents.

## Usage

```bash
# List all DSL agents
mix agents.dsl_list

# Filter by tier
mix agents.dsl_list --tier tactical

# Search by capability
mix agents.dsl_list --capability platform_introspection

# JSON for tooling
mix agents.dsl_list --json
```

## Output Format

```
DSL Agent Registry
==================
ID: threat_hunter | Tier: tactical | Capabilities: threat_detection, ioc_analysis
ID: vuln_scanner  | Tier: operational | Capabilities: vulnerability_scanning, cve_lookup
---
Total: 2 agents
```

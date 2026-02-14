+++
title = "AIAD Standard"
weight = 8
[extra]
icon = "document-text"
color = "indigo"
description = "AI-Agent Interface Definitions for 400+ autonomous agents"
+++

## Overview

[AIAD](@/glossary/aiad.md) (AI-Agent Interface Definition) is the standard format for defining autonomous agents in the Prismatic ecosystem. Every agent, every command, every workflow follows this specification.

## Components

### Agents

```yaml
# .aiad/agents/archer-supreme.agent.md
agent-spec:
  name: "archer-supreme"
  version: "2.0.0"
  tier: "L5-Supreme"
  description: "Ultimate authority for impossible missions"

  capabilities:
    - multi-phase operations
    - crisis intervention
    - zero-error execution

  tools:
    - Read
    - Write
    - Edit
    - Bash
    - Task
    - WebFetch

  enforcement:
    doctrine: "no-mercy-no-doubts"
    compliance: mandatory
```

### Commands

```yaml
# .aiad/commands/orchestrate.cmd.md
command-spec:
  name: "orchestrate"
  trigger: "/orchestrate"
  description: "Multi-agent task orchestration"

  parameters:
    - name: "task"
      type: "string"
      required: true

  agents:
    - strategic-command
    - tactical-execution
    - quality-validator
```

### Pipelines

```yaml
# .aiad/pipelines/quality.pipeline.md
pipeline-spec:
  name: "quality-enforcement"
  stages:
    - compile
    - lint
    - test
    - analyze

  gates:
    - zero-warnings
    - credo-strict
    - full-coverage
```

## Agent Tiers

| Tier | Authority | Examples |
|------|-----------|----------|
| **L5** | Supreme | archer-supreme, supreme-coordinator |
| **L4** | Strategic | strategic-command, mission-control |
| **L3** | Operational | color-team commanders |
| **L2** | Tactical | specialists, executors |
| **L1** | Basic | helpers, validators |

## Registry

| Category | Count |
|----------|-------|
| Total Agents | 404 |
| Commands | 210 |
| Pipelines | 45 |
| Policies | 32 |

## Auto-Indexing

```bash
# Rebuild AIAD index
./.aiad/bin/aiad index

# Validate all definitions
./.aiad/bin/aiad validate

# List agents by tier
./.aiad/bin/aiad agents --tier L5
```

## Commands

| Command | Purpose |
|---------|---------|
| `/agents` | Browse [agent registry](@/glossary/agent-registry.md) |
| `/aiad-dashboard` | Interactive agent view |

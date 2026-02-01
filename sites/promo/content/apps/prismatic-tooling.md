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

Prismatic Tooling provides developer productivity tools for the platform. It includes custom mix tasks, code generators, debugging utilities, and the platform CLI. The tooling module reduces boilerplate, enforces code standards, and accelerates development across all platform applications.

## Key Features

### Mix Tasks
- `mix git_trees` - Fast codebase exploration (~100x faster than find)
- `mix quality.gates` - Quality gate validation
- `mix autoheal.cycle` - Automatic quality healing
- `mix autoevolve.scan` - Evolution opportunity detection

### Code Generators
- Application scaffold generator
- OSINT adapter generator
- Storage adapter generator
- Test suite generator

### Debugging
- Process tree visualization
- Message queue inspection
- ETS table browser
- Supervision tree dump

## Key Commands

| Task | Description |
|------|-------------|
| `mix git_trees` | Repository statistics and file search |
| `mix quality.gates` | Run all quality checks |
| `mix quality.gates.check --fast` | Quick quality validation |
| `mix autoheal.baseline` | Establish quality baseline |
| `mix autoevolve.mega` | Full evolution cycle |
| `mix seadf status` | SEADF framework status |

## Usage

```bash
# Generate new OSINT adapter
mix prismatic.gen.osint_adapter my_source

# Run quality gates
mix quality.gates

# Explore codebase
mix git_trees find "defmodule.*Controller"

# Debug supervision tree
mix prismatic.debug.sup_tree
```

# Prismatic Credo

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Custom Credo checks for Prismatic Platform code quality enforcement.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Tooling](../prismatic_tooling/README.md)** - Platform tooling integration

---

## Overview

`prismatic_credo` provides platform-specific Credo checks that enforce coding standards, architectural guidelines, and best practices unique to the Prismatic Platform. These custom checks integrate with CI/CD quality gates.

## Key Features

- **Custom Checks** - Platform-specific code quality rules
- **Style Enforcement** - Consistent coding patterns
- **Best Practices** - Enforce architectural guidelines
- **CI Integration** - Automated quality gates

## Custom Checks

| Check | Purpose | Priority |
|-------|---------|----------|
| `StorageTraitUsage` | Ensure proper storage trait implementation | High |
| `AgentBehaviour` | Validate agent module structure | High |
| `TelemetryEvents` | Check telemetry event naming | Medium |
| `ConfigValidation` | Verify configuration patterns | Medium |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_credo, in_umbrella: true}
```

### Usage

```bash
# Run all Credo checks including custom
mix credo --strict

# Run only Prismatic checks
mix credo --checks-with-tag prismatic

# Run with JSON output for CI
mix credo --strict --format json
```

## Adding Custom Checks

```elixir
defmodule PrismaticCredo.Check.CustomCheck do
  use Credo.Check,
    base_priority: :high,
    category: :warning,
    tags: [:prismatic]

  @impl true
  def run(%SourceFile{} = source_file, params) do
    # Check implementation
  end
end
```

## Configuration

```elixir
# .credo.exs
%{
  configs: [
    %{
      name: "default",
      checks: [
        {PrismaticCredo.Check.StorageTraitUsage, []},
        {PrismaticCredo.Check.AgentBehaviour, []},
        {PrismaticCredo.Check.TelemetryEvents, []},
        {PrismaticCredo.Check.ConfigValidation, []}
      ]
    }
  ]
}
```

## Testing

```bash
cd apps/prismatic_credo
mix test
```

## AIAD Integration

### Related Agents
- **[quality-gate-guardian](.aiad/agents/)** - Quality enforcement
- **[code-review-specialist](.aiad/agents/)** - Code review automation

### Related Commands
- **/review** - Code review command
- **/quality-enforce** - Quality debt elimination

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Quality Gate Protocol** - All checks must pass

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Tooling](../prismatic_tooling/README.md)** - Platform tooling
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

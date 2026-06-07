# Prismatic Tooling — jednotná páteř pro health, kvalitu a kontext

## 🇨🇿 Manažerské shrnutí

`prismatic_tooling` je jednotný backbone pro monitoring zdraví platformy, vynucování kvality a operační inteligenci. Konsoliduje tři dříve roztříštěné subsystémy — **Quality** (kvalitativní brány a statická analýza), **MCP** (zdraví Model Context Protocol infrastruktury) a **Context** (správa session kontextu) — do jednoho stateless API. Funguje jako single source of truth: Mix tasky, CI/CD pipeline, AI agenti a UI dashboardy jsou tenké klienty, které jen volají funkce tohoto modulu.

Hlavní vstupní body: `health/0` vrátí kompletní zhodnocení (overall_status `:healthy` / `:degraded` / `:unhealthy` / `:critical` + numerické skóre 0–100), `verdict/0` poskytne binární `:ok | :error` pro deployment gates a `status/0` lehkou variantu pro časté polling. Quality subsystém pokrývá memory safety (`String.to_atom` violations), timing patterns (`Process.sleep` v lib/), kompilaci ve všech prostředích, Credo strict, formátování, testy, TODO management s povinnými ticket referencemi a guard funkce. MCP subsystém monitoruje šest serverů (prismatic-mcp, context7, github, postgres, filesystem, memory) v pěti zdravotních stavech. Context subsystém validuje sessiony, kontroluje staleness (30 min / 4 h / 24 h prahy), spravuje snapshoty a zjišťuje dostupnost závislostí (IR/PVM, detection engine, MCP blackboard, agent coordination).

Architektura je čistě funkcionální (žádný GenServer), všechny health checky běží paralelně v `Task.await_many` s 30 s timeoutem, defenzivní programování graceful degraduje při chybějících závislostech. Trvání cca 100–500 ms. Připraveno pro Prometheus telemetrii a LiveView dashboardy.

## Original English content

# Prismatic Tooling
## Abstract

Developer tooling and utilities providing CLI commands, build tools, and development infrastructure support.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Unified tooling spine infrastructure for the Prismatic Platform.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Claude Integration](../prismatic_claude/README.md)** - Claude integration

---

## Overview

PrismaticTooling is the single source of truth for platform health monitoring, quality enforcement, and operational intelligence. It consolidates functionality from three core subsystems:

- **Quality**: Code quality gates and assessment
- **MCP**: MCP infrastructure health monitoring
- **Context**: Session context management and validation

## Architecture

PrismaticTooling follows a stateless design where all logic lives in pure Elixir modules. External systems (Mix tasks, CI/CD, AI agents, UI dashboards) are thin clients that consume this module's functions.

## Design Principle

**Single Source of Truth**: Eliminates scattered bash/YAML/JavaScript implementations for quality gates, MCP health checks, and context management. All platform tooling logic is centralized here.

## Quick Start

### Primary Health Check

```elixir
# Get complete platform health assessment
{:ok, health} = PrismaticTooling.health()

# Check overall status
health.overall_status  # :healthy | :degraded | :unhealthy | :critical

# Get quality score
health.quality_score   # 0-100

# Check MCP infrastructure
health.mcp_servers_healthy  # Count of healthy servers

# Check active sessions
health.active_sessions      # Number of active context sessions
```elixir

### Binary Verdict for CI/CD

```elixir
# Simple OK/ERROR verdict for deployment gates
case PrismaticTooling.verdict() do
  :ok ->
    IO.puts("✅ Platform ready for deployment")
  :error ->
    IO.puts("❌ Critical issues detected - blocking deployment")
end
```elixir

### Lightweight Status for Monitoring

```elixir
# Minimal overhead status check for frequent polling
status = PrismaticTooling.status()
# Returns: %{platform: :healthy, quality: 95, mcp: :connected, context: :healthy, ...}
```elixir

## Subsystem Usage

### Quality Gates

```elixir
# Run all quality checks
{:ok, quality_results} = PrismaticTooling.Quality.check_all()

# Check specific gates
{:ok, memory_result} = PrismaticTooling.Quality.check_memory_safety()
{:ok, timing_result} = PrismaticTooling.Quality.check_timing_patterns()
{:ok, compile_result} = PrismaticTooling.Quality.check_compilation_dev()

# Calculate quality score (0-100)
score = PrismaticTooling.Quality.calculate_score(quality_results)

# Get binary verdict
verdict = PrismaticTooling.Quality.verdict(quality_results)  # :ok | :error
```text

**Quality Gates Include**:
- **Memory Safety**: String.to_atom violations
- **Compilation**: Dev/test/prod compilation with warnings-as-errors
- **Code Quality**: Credo static analysis
- **Timing Patterns**: Process.sleep violations in lib/
- **TODO Management**: Proper ticket format validation
- **Guard Functions**: Function calls in guard clauses
- **Tests**: Test suite execution
- **Formatting**: Code formatting compliance

### MCP Infrastructure

```elixir
# Get comprehensive MCP health status
{:ok, mcp_status} = PrismaticTooling.Mcp.health()

# Check specific server
{:ok, server_status} = PrismaticTooling.Mcp.check_server("prismatic-mcp")

# List all configured servers
{:ok, servers} = PrismaticTooling.Mcp.list_servers()

# Get binary verdict
verdict = PrismaticTooling.Mcp.verdict()  # :ok | :error

# Get detailed metrics
{:ok, metrics} = PrismaticTooling.Mcp.metrics()
```text

**Supported MCP Servers**:
- **prismatic-mcp**: Internal platform tools
- **context7**: Library documentation
- **github**: Repository management
- **postgres**: Database queries
- **filesystem**: File operations
- **memory**: Knowledge base

**Health States**:
- `:healthy` - Server running normally
- `:degraded` - Performance issues
- `:unhealthy` - Not responding
- `:not_loaded` - Configured but not started
- `:disabled` - Disabled in configuration

### Context Management

```elixir
# Validate session context
{:ok, validation} = PrismaticTooling.Context.validate_session("session_123")

# Check context staleness
staleness = PrismaticTooling.Context.check_staleness(context)
# Returns: :fresh | :stale | :expired | :corrupted

# Create context snapshot
{:ok, snapshot} = PrismaticTooling.Context.create_snapshot(session_data)

# Restore from snapshot
{:ok, restored_context} = PrismaticTooling.Context.restore_from_snapshot(snapshot)

# Get context system health
{:ok, context_health} = PrismaticTooling.Context.health()
```text

**Context Features**:
- **Session Validation**: Required fields and data consistency
- **Staleness Checking**: Age-based context relevance (30min/4h/24h thresholds)
- **Snapshot/Restore**: Complete context persistence
- **Dependency Resolution**: IR/PVM, detection engine, blackboard integration
- **Health Monitoring**: Active session tracking and distribution

## Health Assessment Logic

### Overall Health Calculation

- **Healthy**: All subsystems healthy, quality score > 90
- **Degraded**: Minor issues in 1+ subsystems, quality score 70-90
- **Unhealthy**: Major issues in 1+ subsystems, quality score 50-70
- **Critical**: Critical failures or quality score < 50

### Performance Characteristics

- **Duration**: Typically 100-500ms depending on test suite size
- **Caching**: No caching - always returns current state
- **Concurrency**: Subsystem checks run in parallel for optimal performance
- **Timeout**: 30-second timeout for all health checks

## Integration Examples

### Mix Task Integration

```elixir
# In a Mix task
defmodule Mix.Tasks.Platform.Health do
  use Mix.Task

  def run(_args) do
    case PrismaticTooling.health() do
      {:ok, health} ->
        IO.puts("Platform Status: #{health.overall_status}")
        IO.puts("Quality Score: #{health.quality_score}/100")
        IO.puts("Healthy MCP Servers: #{health.mcp_servers_healthy}")

      {:error, reason} ->
        IO.puts("Health check failed: #{inspect(reason)}")
        System.halt(1)
    end
  end
end
```text

### CI/CD Pipeline Integration

```bash
#!/bin/bash
# In CI/CD pipeline

elixir -e "
case PrismaticTooling.verdict() do
  :ok ->
    IO.puts('✅ Platform healthy - proceeding with deployment')
    System.halt(0)
  :error ->
    IO.puts('❌ Platform unhealthy - blocking deployment')
    System.halt(1)
end
"
```elixir

### Monitoring Dashboard Integration

```elixir
# In Phoenix LiveView or controller
defmodule PrismaticWeb.HealthLive do
  use Phoenix.LiveView

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(30_000, self(), :update_health)
    end

    {:ok, assign(socket, :health, get_health_status())}
  end

  def handle_info(:update_health, socket) do
    {:noreply, assign(socket, :health, get_health_status())}
  end

  defp get_health_status do
    case PrismaticTooling.health() do
      {:ok, health} -> health
      {:error, _} -> %{overall_status: :critical, quality_score: 0}
    end
  end
end
```elixir

## Error Handling

All functions return structured results:

```elixir
# Success cases
{:ok, result} = PrismaticTooling.health()
{:ok, quality} = PrismaticTooling.Quality.check_all()

# Error cases
{:error, {:health_check_failed, reason}} = PrismaticTooling.health()
{:error, :not_found} = PrismaticTooling.Mcp.check_server("unknown")
```text

## Development

### Dependencies

- `jason` - JSON encoding/decoding
- `finch` - HTTP client for external health checks
- `ecto_sql` - Database interaction patterns

#
---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
# Run tests
cd apps/prismatic_tooling && mix test

# Run with coverage
cd apps/prismatic_tooling && mix test --cover
```text

### Quality Gates

```bash
# Verify code quality
mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted
```

## License

Same as parent project.

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Archer.Patterns.UnusedAlias`
- `Archer.Patterns.UnusedVariable`
- `Archer.Safety`
- `Mix.Tasks.Archer.Categorize`
- `Mix.Tasks.Archer.Eliminate`
- `Mix.Tasks.Archer.Scan`
- `Mix.Tasks.Archer.Validate`
- `Mix.Tasks.Docs.Enforce`
- `Mix.Tasks.Docs.Links`
- `Mix.Tasks.Docs.Stats`
- `Mix.Tasks.GeneticEvolve`
- `Mix.Tasks.SpecCoverage`
- `PrismaticTooling`
- `PrismaticTooling.Context`
- `PrismaticTooling.Docs`
- `PrismaticTooling.Docs.Generator`
- `PrismaticTooling.Docs.LinkChecker`
- `PrismaticTooling.Docs.Stats`
- `PrismaticTooling.Docs.Validator`
- `PrismaticTooling.Mcp`
- `PrismaticTooling.Quality`
- `PrismaticTooling.Quality.Check`
- `PrismaticTooling.Quality.Score`
<!-- /RDME:MODULE-INDEX -->

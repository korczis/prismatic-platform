# Prismatic Stats (`prismatic_stats`) - Dynamic Platform Statistics Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-Platform_Infrastructure-blue.svg)]()

## Abstract

`prismatic_stats` is the dynamic statistics engine that eliminates all hardcoded platform metrics through real-time data collection and automated documentation generation. It uses an ETS-based registry with self-registering providers to deliver sub-millisecond access to live platform statistics -- agent counts, command counts, code metrics, quality scores, and more. The engine follows NMND/NWB principles: zero manual updates, permanent automation, and real-time accuracy.

---

## 1. Architecture & Design

### 1.1 System Composition

```
PrismaticStats (Facade)
  |-- Registry (GenServer)       -- ETS-based central storage, cache management
  |-- Provider (Behaviour)       -- Self-registering provider contract + macro
  |-- Providers/
  |   |-- AgentProvider          -- AIAD agent discovery and counting
  |   |-- CommandProvider        -- AIAD command and Mix task counting
  |   |-- CodeMetricsProvider    -- Source file counting, LOC estimation
  |-- FileWatcher (GenServer)    -- File system change detection, cache invalidation
  |-- Validator                  -- Cross-provider consistency checking
  |-- Application                -- OTP supervisor
```

### 1.2 Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticStats` | Main facade -- get statistics, validate, update docs |
| `PrismaticStats.Registry` | ETS-based GenServer -- stores, caches, and serves metrics |
| `PrismaticStats.Provider` | Behaviour + `use` macro for self-registering providers |
| `PrismaticStats.Providers.AgentProvider` | Scans `.aiad/agents/` for live agent count |
| `PrismaticStats.Providers.CommandProvider` | Discovers AIAD commands and Mix tasks |
| `PrismaticStats.Providers.CodeMetricsProvider` | Counts `.ex`/`.exs` files, estimates LOC |
| `PrismaticStats.FileWatcher` | Watches file system for changes, invalidates cache |
| `PrismaticStats.Validator` | Validates consistency across providers and documentation |

### 1.3 ETS Tables

| Table | Type | Purpose |
|-------|------|---------|
| `:platform_statistics` | `:set` | Current statistics by category |
| `:platform_stats_providers` | `:set` | Registered provider modules |
| `:platform_stats_cache` | `:set` | Cached aggregated stats (30s TTL) |
| `:platform_stats_history` | `:bag` | Historical statistics snapshots |

---

## 2. Usage

### 2.1 API

```elixir
# Get all current statistics
stats = PrismaticStats.get_all_statistics()

# Get specific category
agent_stats = PrismaticStats.get_statistics(:agents)
# => %{"aiad_agents_total" => 1090, "color_team_agents" => 45, ...}

# Get formatted stats for documentation templates
formatted = PrismaticStats.get_formatted_statistics()
# => %{"aiad_agents_total" => 1090, "apps_count" => 141, ...}

# Force cache refresh
PrismaticStats.invalidate_cache()

# Validate consistency
{:ok, results} = PrismaticStats.validate()

# Check engine health
status = PrismaticStats.get_status()
# => %{registry_active: true, file_watcher_active: true, ...}

# Format helpers
PrismaticStats.format_loc(928_238)     # => "928K"
PrismaticStats.format_loc(1_500_000)   # => "1.5M"
```

### 2.2 Mix Tasks

```bash
mix stats --summary              # Real-time platform overview
mix stats.update_docs --force    # Regenerate documentation from live data
mix prismatic.stats.validate     # Validate all platform claims (15/15)
```

### 2.3 Creating a Custom Provider

```elixir
defmodule PrismaticStats.Providers.MyProvider do
  use PrismaticStats.Provider

  @impl true
  def get_statistics do
    %{
      "my_metric" => compute_metric(),
      "my_count" => safe_file_count("apps/my_app/lib/**/*.ex")
    }
  end

  # Optional: override refresh interval (default 30s)
  @impl true
  def get_refresh_interval, do: 60_000

  defp compute_metric, do: 42
end
```

The provider auto-registers with the Registry via the `@after_compile` hook.

---

## 3. Platform Integration

- **[CLAUDE.md](../../CLAUDE.md)**: Stats engine drives all platform statistics displayed in the root documentation
- **[AGENTS.md](../../AGENTS.md)**: Agent counts auto-generated from live data
- **[Prismatic Core (`prismatic_core`)](../prismatic_core/README.md)**: Core platform utilities
- **[Apps Overview](../README.md)**: Full umbrella application directory

---

## 4. Dependencies

| Dependency | Purpose |
|------------|---------|
| `file_system` ~> 1.0 | File system change notifications |
| `jason` ~> 1.4 | JSON encoding/decoding |

---

## 5. Testing

```bash
cd apps/prismatic_stats
mix test
```

---

## 6. Configuration

```elixir
config :prismatic_stats,
  project_root: "/path/to/prismatic-platform",
  cache_ttl: 30_000
```

---

## References

- **[Dynamic Statistics Achievement](../../CLAUDE.md#-dynamic-statistics-achievement-completed-2026-03-13)**: Complete elimination of hardcoded statistics
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

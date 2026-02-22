# Prismatic Perimeter Phase Architecture

## Overview

The Prismatic Perimeter Web application implements a canonical 5-phase architecture to ensure proper isolation and progressive enhancement.

## Phase Structure

### Phase 1: Health Monitoring
- **Routes**: `/health`
- **Dependencies**: None
- **Storage**: None
- **Purpose**: Basic health checks and system monitoring

### Phase 2: Network Discovery
- **Routes**: `/api/v1/discovery`, `/api/v1/asset-discovery`
- **Dependencies**: Network analyzers only
- **Storage**: Memory store (GenServer)
- **Purpose**: Real-time network analysis without persistence

### Phase 3: Security Rating Computation
- **Routes**: `/api/v1/security-ratings`
- **Dependencies**: Discovery data from Phase 2
- **Storage**: Memory store (GenServer)
- **Purpose**: Pure computation of security ratings

### Phase 4: Query Interface
- **Routes**: `/api/v1/discoveries` (list)
- **Dependencies**: Memory store from Phases 2-3
- **Storage**: Memory store (GenServer)
- **Purpose**: Query and aggregation of in-memory data

### Phase 5: Database Persistence
- **Routes**: All routes with database backing
- **Dependencies**: Ecto, PostgreSQL
- **Storage**: Database
- **Purpose**: Full persistence layer

## Configuration

Edit `config/phases.exs` to enable phases:

```elixir
# Start with Phase 1 only (canonical)
config :prismatic_perimeter_web,
  enabled_phases: [1]

# Progressive enablement
config :prismatic_perimeter_web,
  enabled_phases: [1, 2, 3]  # Health + Discovery + Rating
```

## Phase Guard API

```elixir
# Check if phase is enabled
PhaseGuard.phase_enabled?(2)  # => true/false

# Guard function execution
PhaseGuard.guard(3, fn ->
  # Phase 3 code
end)

# Guard with fallback
PhaseGuard.guard_with_fallback(5,
  fn -> # Database path end,
  fn -> # Memory path end
)

# Get phase status
PhaseGuard.status()
# => %{
#   enabled_phases: [1, 2, 3],
#   phase_status: %{...},
#   configuration: %{canonical: false, progressive: true}
# }
```

## Memory Store API (Phases 2-4)

```elixir
# Discovery storage
MemoryStore.store_discovery(discovery_id, data)
MemoryStore.get_discovery(discovery_id)
MemoryStore.list_discoveries()

# Rating storage
MemoryStore.store_rating(domain, rating)
MemoryStore.get_rating(domain)

# Management
MemoryStore.clear()
MemoryStore.stats()
```

## Testing Phases

```bash
# Test with only Phase 1
MIX_ENV=test elixir -e "
  Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1])
" -S mix test

# Test with Phases 1-3
MIX_ENV=test elixir -e "
  Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])
" -S mix test
```

## Phase Violations to Avoid

1. **Never** access database from Phases 1-4
2. **Never** skip phases (e.g., enable 3 without 2)
3. **Never** mix memory and database storage in same phase
4. **Never** assume Phase 5 is enabled by default
5. **Always** check phase before accessing phase-specific features

## Migration Strategy

When Phase 5 is enabled, data from memory store can be migrated:

```elixir
# One-time migration from memory to database
defmodule MigrateToDatabase do
  def run do
    if PhaseGuard.phase_enabled?(5) do
      # Get all discoveries from memory
      MemoryStore.list_discoveries()
      |> Enum.each(fn discovery_id ->
        {:ok, data} = MemoryStore.get_discovery(discovery_id)
        # Persist to database
        Prismatic.Perimeter.DiscoveryService.create_discovery(data.domain, data)
      end)
    end
  end
end
```

## Benefits

1. **Clean separation** - Each phase has clear boundaries
2. **Progressive enhancement** - System grows capability over time
3. **Testability** - Each phase can be tested in isolation
4. **Deployment flexibility** - Deploy with minimal features first
5. **Risk mitigation** - Database issues don't affect core functionality

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

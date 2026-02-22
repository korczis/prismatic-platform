# CLAUDE.md - Prismatic OSINT Core

## Overview

`prismatic_osint_core` is the foundational component of the Prismatic OSINT (Open Source Intelligence) ecosystem. It defines the core behaviors, protocols, schemas, and infrastructure that enable a standardized, extensible OSINT investigation framework.

**Status**: Day 1 Complete - Foundation Ready
**Created**: 2025-11-16 (ALPHA SQUAD Mission - Day 1)
**LOC**: ~800 lines (3 behaviours, 2 schemas, 1 infrastructure service)

## Purpose

This application provides:

- **Core behavior definitions** - Standardized interfaces for OSINT providers and sources
- **Schema specifications** - Type-safe data structures for investigation findings
- **Infrastructure services** - Rate limiting, circuit breakers, telemetry
- **Investigation orchestration** - Multi-source coordination framework (planned)

## Architecture

### Key Components

#### 1. Behaviours System

Three core behaviours that define the OSINT plugin architecture:

**`PrismaticOsintCore.Behaviours.Provider`** (268 lines)
- Interface for OSINT investigation providers
- Defines `init/1`, `run/2`, `name/0` callbacks
- Standardized Finding generation
- Telemetry integration
- Example: Czech business registry provider, LinkedIn provider

**`PrismaticOsintCore.Behaviours.Source`** (372 lines)
- Interface for intelligence sources (27K+ sources)
- Defines `search/2`, `get_details/2`, `health_check/0`, `rate_limit_info/0` callbacks
- Standardized result format
- Source-specific metadata
- Example: Google dorks, breach databases, social media

**`PrismaticOsintCore.Behaviours.Client`** (planned)
- HTTP client interface for external APIs
- Connection pooling, retry logic, timeout handling

#### 2. Schemas

Type-safe data structures for intelligence data:

**`PrismaticOsintCore.Schemas.Finding`** (251 lines)
- Individual intelligence findings with risk assessment
- 7 categories: identity, legal, financial, reputation, technical, relationships, activity
- 4 risk levels: low, medium, high, critical
- 6 source types: registry, news, social, tech_analysis, court, financial_records
- Confidence scoring (0.0-1.0)
- UUID identification, timestamp tracking
- JSON serialization support

**`PrismaticOsintCore.Schemas.SourceResult`** (planned)
- Query results from intelligence sources
- Pagination metadata, caching hints

#### 3. Infrastructure

Shared infrastructure services:

**`PrismaticOsintCore.Infrastructure.RateLimiter`** (344 lines)
- Production-grade token bucket algorithm
- Per-source rate limits (11 pre-configured sources)
- ETS-based high-performance storage
- Automatic token refill (background GenServer)
- Graceful degradation (returns `:rate_limited` instead of crashing)
- Wait-for-rate-limit with async receive/after (ARCHER SUPREME fix)

**Configuration** (example):
```elixir
%{
  "czech_ares" => %{max_tokens: 10, refill_rate: 2, refill_interval: 1000},
  "linkedin" => %{max_tokens: 5, refill_rate: 1, refill_interval: 1000},
  "default" => %{max_tokens: 10, refill_rate: 2, refill_interval: 1000}
}
```

**`PrismaticOsintCore.Infrastructure.CircuitBreaker`** (planned)
- Fault tolerance for unstable APIs
- States: closed (healthy), open (failing), half-open (testing recovery)

**`PrismaticOsintCore.Infrastructure.Telemetry`** (planned)
- Standardized telemetry events
- Metrics collection (duration, result counts, error rates)

#### 4. Investigation (Planned - Day 2+)

Investigation orchestration and coordination:

**`PrismaticOsintCore.Investigation.Orchestrator`**
- Multi-source coordination
- Parallel execution with error handling
- Result aggregation and deduplication

**`PrismaticOsintCore.Investigation.Supervisor`**
- OTP supervision tree
- Dynamic provider/source management

## Implementation Status (Day 1 Complete)

### Completed
- Scaffold both apps (mix.exs, directory structure)
- Core behaviours migrated and updated (Provider, Source)
- Schemas migrated (Finding)
- Infrastructure services migrated (RateLimiter with ARCHER SUPREME fix)
- Zero compilation warnings (all environments)
- All tests passing
- Documentation stubs created

### Day 2+ (Planned)
- Investigation orchestration modules
- Circuit breaker implementation
- Telemetry infrastructure
- Contract testing framework
- Migration of remaining OSINT modules from `apps/prismatic`

## Dependencies

- **Elixir**: 1.17+
- **Ecto**: 3.11+ (schemas and changesets)
- **Jason**: 1.4+ (JSON encoding/decoding)
- **Telemetry**: 1.2+ (metrics and monitoring)
- **Phoenix.PubSub**: 2.1+ (event broadcasting)

## Usage Examples

### Implementing a Provider

```elixir
defmodule MyApp.Providers.CustomProvider do
  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @impl true
  def init(opts) do
    api_key = Keyword.fetch!(opts, :api_key)
    {:ok, %{api_key: api_key}}
  end

  @impl true
  def run(subject, state) do
    with :ok <- RateLimiter.check_rate_limit("custom_provider"),
         {:ok, data} <- fetch_data(subject, state) do
      findings = [
        Finding.new(
          title: "Data Found",
          category: :identity,
          risk_level: :low,
          confidence: 0.95,
          source_type: :registry,
          metadata: %{provider: "custom"}
        )
      ]
      {:ok, findings}
    else
      {:error, :rate_limited} = error -> error
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def name, do: :custom_provider
end
```

### Implementing a Source

```elixir
defmodule MyApp.Sources.GoogleDorks do
  @behaviour PrismaticOsintCore.Behaviours.Source

  @impl true
  def search(query, opts \\ []) do
    results = perform_google_search(query, opts)
    {:ok, format_results(results)}
  end

  @impl true
  def get_details(source_id, opts \\ []) do
    {:ok, fetch_url_details(source_id, opts)}
  end

  @impl true
  def health_check do
    case test_google_api() do
      :ok -> :ok
      _error -> {:error, :api_unavailable}
    end
  end

  @impl true
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 100,
      remaining: RateLimiter.get_status("google").current_tokens,
      reset_at: DateTime.add(DateTime.utc_now(), 60),
      current_usage: 0.45
    }
  end
end
```

### Using Rate Limiter

```elixir
alias PrismaticOsintCore.Infrastructure.RateLimiter

# Check if request allowed
case RateLimiter.check_rate_limit("czech_ares") do
  :ok ->
    make_api_call()
  {:error, :rate_limited} ->
    {:error, :rate_limited}
end

# Wait for rate limit to clear (with timeout)
RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)

# Get current status
status = RateLimiter.get_status("czech_ares")
# => %{current_tokens: 8.5, max_tokens: 10, refill_rate: 2, ...}

# Reset rate limit (testing)
RateLimiter.reset("czech_ares")

# List all sources
RateLimiter.list_all()
```

### Creating Findings

```elixir
alias PrismaticOsintCore.Schemas.Finding

# Create finding with auto-generated ID and timestamp
finding = Finding.new(
  title: "Company Active in Czech Registry",
  snippet: "ARES registry shows active status for IČO 24138819",
  category: :legal,
  source_type: :registry,
  source_ref: "https://ares.gov.cz/...",
  risk_level: :low,
  confidence: 0.98,
  metadata: %{ico: "24138819", country: "CZ"}
)

# Validate finding
Finding.valid?(finding)
# => true

# Convert to JSON-serializable map
Finding.to_map(finding)

# Get UI badge color
Finding.risk_badge_color(:high)
# => "orange"

# Get category label
Finding.category_label(:legal)
# => "Legal & Compliance"
```

## Testing

### Running Tests

```bash
cd apps/prismatic_osint_core
mix test

# With coverage
mix test --cover

# Specific test
mix test test/prismatic_osint_core_test.exs
```

### Contract Testing (Day 2+)

```elixir
defmodule MyProviderTest do
  use ExUnit.Case
  use PrismaticOsintCore.ContractTest,
    behaviour: PrismaticOsintCore.Behaviours.Provider,
    module: MyProvider

  # Contract tests automatically verify:
  # - All callbacks implemented
  # - Correct return types
  # - Telemetry emission
  # - Error handling
end
```

## Performance Characteristics

- **Zero runtime overhead** - Behavior dispatch is compile-time
- **Minimal memory footprint** - No runtime behavior objects
- **High-performance rate limiting** - ETS with read/write concurrency
- **Non-blocking waits** - Async receive/after instead of Process.sleep
- **Efficient protocol dispatch** - Native Elixir protocol system

## Development Guidelines

### Adding New Behaviours

1. Define behavior in `lib/prismatic_osint_core/behaviours/`
2. Document all callbacks with @callback
3. Add helper functions for common patterns
4. Provide comprehensive examples in @moduledoc
5. Add contract tests

### Adding New Schemas

1. Define schema in `lib/prismatic_osint_core/schemas/`
2. Use @enforce_keys for required fields
3. Provide comprehensive @type specifications
4. Add validation functions
5. Implement JSON serialization
6. Add unit tests

### Adding Infrastructure Services

1. Implement as GenServer if stateful
2. Use ETS for high-concurrency access
3. Emit telemetry events
4. Provide health check functions
5. Document configuration options
6. Add integration tests

## Migration Status (Day 1)

### Migrated from `apps/prismatic/lib/prismatic/osint/`:
- `provider.ex` → `behaviours/provider.ex`
- `sources/source_behaviour.ex` → `behaviours/source.ex`
- `rate_limiter.ex` → `infrastructure/rate_limiter.ex`
- `finding.ex` → `schemas/finding.ex`

### Remaining (Day 2+):
- 66 additional OSINT modules (~8K LOC)
- Czech legal client infrastructure
- Google dork sources
- Investigation coordination modules
- Circuit breaker patterns
- Telemetry infrastructure

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[OSINT Sources Documentation](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[Prismatic Core](../prismatic/CLAUDE.md)** - Main application

## Troubleshooting

### Common Issues

**Module Not Found**
```elixir
# Error: module PrismaticOsintCore.Behaviours.Provider is not loaded
# Solution: Add dependency to mix.exs
{:prismatic_osint_core, in_umbrella: true}
```

**Rate Limit Exceeded**
```elixir
# Error: {:error, :rate_limited}
# Solution: Wait or reset rate limiter
RateLimiter.wait_for_rate_limit("source_name", timeout: 5_000)
# Or for testing:
RateLimiter.reset("source_name")
```

**Invalid Finding**
```elixir
# Error: {:error, {:invalid_finding, %Finding{...}}}
# Solution: Ensure all required fields present
Finding.new(
  title: "...",
  category: :legal,  # Must be valid category
  risk_level: :low,  # Must be valid risk level
  confidence: 0.95   # Must be 0.0-1.0
)
```

---

**Built with precision. Designed for excellence. Ready for OSINT at scale.** 

*ALPHA SQUAD - Day 1 Deliverable*
*Last Updated: 2025-11-16*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

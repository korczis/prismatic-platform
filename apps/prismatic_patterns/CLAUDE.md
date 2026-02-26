# PrismaticPatterns - Fool-Proof Operation Patterns

**Version**: 1.0.0
**Status**: Active Development
**Purpose**: Reusable fool-proof operation design patterns for robust, reliable software

---

## Overview

PrismaticPatterns implements 6 critical fool-proof operation patterns discovered through robustness analysis across the Prismatic Platform. These patterns prevent common failure modes and ensure reliable operation in production environments.

## Implemented Patterns

### 1. Defensive Service Call Pattern (`SafeCall`)
**Source**: Observed in `SelfHealingCoordinator`
**Pattern**: `Process.whereis` → `Task.async` → `Task.yield(timeout)` → handle timeout
**Purpose**: Safe calls to optional services without crashing

```elixir
# Call a service safely
case SafeCall.call_if_alive(MyService, :process_data, [data], 5000) do
  {:ok, result} -> handle_success(result)
  {:error, :not_running} -> log_service_unavailable()
  {:error, :timeout} -> handle_timeout()
end

# Call multiple services concurrently
calls = [
  {Service1, :fetch_data, []},
  {Service2, :get_status, []}
]
results = SafeCall.call_multiple_if_alive(calls, 10_000)
```

### 2. Multi-Mode Startup Pattern (`MultiModeStartup`)
**Source**: `PrismaticWeb.Application` (4 runtime modes)
**Pattern**: Environment-based conditional children lists
**Purpose**: Different supervision trees for different runtime modes

```elixir
defmodule MyApp.Application do
  def start(_type, _args) do
    mode = Application.get_env(:my_app, :startup_mode, :full)
    children = MultiModeStartup.children_for_mode(mode)
    Supervisor.start_link(children, opts)
  end
end
```

**Supported Modes**: `:full`, `:minimal`, `:ui_preview`, `:hawkeye_mode`, `:test`, `:development`

### 3. Fail-Fast Secret Validation Pattern (`SecretValidation`)
**Source**: `PrismaticWeb.Application.validate_secrets!/0`
**Pattern**: Required secrets validation at application start with immediate crash
**Purpose**: Prevent runtime failures due to missing configuration

```elixir
defmodule MyApp.Application do
  def start(_type, _args) do
    # Validate before starting supervision tree
    SecretValidation.validate_required!([
      "DATABASE_URL",
      {"SECRET_KEY_BASE", [min_length: 64]},
      {"EXTERNAL_API_URL", [format: :url]},
      {"API_KEY", fn key -> String.starts_with?(key, "sk_") end}
    ])

    # Application continues only if validation passes
    children = [...]
    Supervisor.start_link(children, opts)
  end
end
```

**Validation Types**: Environment existence, minimum length, URL/base64/hex/email format, regex matching, custom functions

### 4. Idempotent Start Pattern (`IdempotentStart`)
**Source**: `start_pubsub/0` handling `{:already_started, pid}`
**Pattern**: Handle both `{:ok, pid}` and `{:error, {:already_started, pid}}`
**Purpose**: Safe restarts of shared infrastructure

```elixir
# Start service idempotently
case IdempotentStart.start_service(MyWorker, []) do
  {:ok, pid} -> Logger.info("Service started")
  {:already_started, pid} -> Logger.info("Service already running")
  {:error, reason} -> handle_error(reason)
end

# Ensure named process is running
IdempotentStart.ensure_running(:my_cache, MyCacheWorker, [])

# Start multiple services
services = [{Worker1, []}, {Worker2, [name: :worker2]}]
IdempotentStart.start_services(services)
```

### 5. ETS Pre-Initialization Pattern (`ETSPreInit`)
**Source**: `PrismaticWeb.Application` (FeatureFlags)
**Pattern**: Create ETS tables BEFORE supervision tree starts
**Purpose**: Prevent race conditions where children start before ETS exists

```elixir
defmodule MyApp.Application do
  def start(_type, _args) do
    # Create ETS tables BEFORE supervision tree
    ETSPreInit.ensure_table(:my_cache, [:set, :public, :named_table])
    ETSPreInit.ensure_table(:my_stats, [:ordered_set, :public, :named_table])

    # Now children can safely use tables
    children = [...]
    Supervisor.start_link(children, opts)
  end
end
```

**Features**: Automatic cleanup, ownership transfer, backup/restore, validation

### 6. Content Hash Diff Detection Pattern (`ContentDiff`)
**Source**: `PrismaticDD` pipeline
**Pattern**: SHA256 content hash → skip unchanged processing
**Purpose**: Prevent redundant operations for unchanged data

```elixir
# Basic diff detection
content = fetch_external_data()
previous_hash = get_stored_hash(:data_source)

case ContentDiff.changed?(content, previous_hash) do
  {true, new_hash} ->
    process_data(content)
    store_hash(:data_source, new_hash)
  {false, _hash} ->
    :skipped
end

# Using persistent manager
{:ok, _} = ContentDiff.Manager.start_link(storage_backend: :ets)

case ContentDiff.Manager.check_and_update(:source, content) do
  {:changed, old_hash, new_hash} -> process_content(content)
  {:unchanged, hash} -> :skipped
end

# Batch processing
sources = [{:source1, "content1"}, {:source2, "content2"}]
changed_sources = ContentDiff.batch_filter_changed(sources, previous_hashes)
```

**Storage Backends**: `:memory`, `:ets`, `:file`, custom modules

---

## Circuit Breaker Integration

All patterns integrate with circuit breakers for external service calls:

```elixir
# Circuit breaker for external APIs
CircuitBreakers.Supervisor.start_circuit_breaker(:external_api,
  failure_threshold: 5, reset_timeout: 60_000)

# Use with SafeCall
SafeCall.call_if_alive(:external_api, :fetch_data, [params])
```

---

## Multi-Environment Reliability

### Dependency Isolation Standards

| Service Type | Circuit Breaker | Timeout | Retry |
|--------------|----------------|---------|-------|
| External HTTP APIs | ✅ | 30s | 3x exponential |
| PostgreSQL | Optional | 15s | 1x |
| Redis | ✅ | 5s | 3x |
| OSINT Sources | ✅ Per-source | 60s | 2x |

### Environment-Agnostic Compilation

All patterns compile cleanly across dev, test, prod environments with zero warnings.

---

## Testing Strategy

### Coverage Requirements
- **Unit Tests**: 100% coverage for all pattern modules
- **Integration Tests**: Cross-pattern interactions
- **Property-Based Tests**: Edge cases and random inputs
- **Performance Tests**: Timeout behavior, concurrent access

### Test Categories
- **Defensive Patterns**: Service unavailability, timeouts, errors
- **Startup Patterns**: Environment variations, missing dependencies
- **Validation Patterns**: Invalid inputs, edge cases
- **Storage Patterns**: Concurrent access, persistence

---

## Architecture

```
PrismaticPatterns/
├── SafeCall              # Defensive service calls
├── MultiModeStartup      # Environment-aware startup
├── SecretValidation      # Fail-fast configuration
├── IdempotentStart       # Safe infrastructure restarts
├── ETSPreInit           # Race-free table creation
├── ContentDiff          # Hash-based change detection
│   └── Manager          # Persistent hash storage
└── CircuitBreakers/     # Failure isolation
    ├── Supervisor       # Circuit breaker management
    └── CircuitBreaker   # Individual breaker
```

---

## Integration Examples

### Application Startup with All Patterns

```elixir
defmodule RobustApp.Application do
  use Application

  def start(_type, _args) do
    # 1. Fail-fast secret validation
    SecretValidation.validate_required!([
      "DATABASE_URL",
      {"API_KEY", [min_length: 32]}
    ])

    # 2. ETS pre-initialization
    ETSPreInit.ensure_tables([
      {:app_cache, [:set, :public, :named_table]},
      {:metrics, [:ordered_set, :public, :named_table]}
    ])

    # 3. Multi-mode startup
    mode = get_startup_mode()
    children = MultiModeStartup.children_for_mode(mode)

    # 4. Idempotent shared services
    IdempotentStart.ensure_running(:shared_cache, SharedCache, [])

    # Start application
    Supervisor.start_link(children, strategy: :one_for_one)
  end

  defp get_startup_mode do
    Application.get_env(:robust_app, :startup_mode, :full)
  end
end
```

### Background Worker with Defensive Patterns

```elixir
defmodule DataProcessor do
  use GenServer

  def handle_info(:process_batch, state) do
    # 1. Safe external service call
    case SafeCall.call_if_alive(ExternalAPI, :fetch_data, [], 30_000) do
      {:ok, data} ->
        # 2. Content diff detection
        case ContentDiff.Manager.check_and_update(:external_data, data) do
          {:changed, _old, _new} -> process_new_data(data)
          {:unchanged, _hash} -> :skipped
        end

      {:error, :not_running} ->
        Logger.warn("External API not available, skipping batch")

      {:error, :timeout} ->
        Logger.error("External API timeout, will retry")
    end

    schedule_next_batch()
    {:noreply, state}
  end
end
```

---

## Performance Characteristics

### Latency Targets
- **SafeCall**: < 10ms overhead for local calls
- **ContentDiff**: < 5ms for SHA256 hashing (< 1MB content)
- **ETSPreInit**: < 1ms table lookup
- **SecretValidation**: < 50ms application startup overhead

### Memory Usage
- **ContentDiff Manager**: ~100 bytes per stored hash
- **Circuit Breakers**: ~1KB per breaker instance
- **ETS Tables**: Configured per application needs

---

## Quality Assurance

### Static Analysis
- ✅ **Dialyzer**: Zero violations
- ✅ **Credo**: Strict quality checks
- ✅ **Compilation**: Zero warnings across all environments

### Test Coverage
- ✅ **Unit Tests**: 100% line coverage
- ✅ **Integration**: Cross-pattern scenarios
- ✅ **Property-Based**: Edge case generation
- ✅ **Performance**: Timeout and concurrency testing

### Patterns Applied
- ✅ **NO MERCY, NO DOUBTS**: Complete implementation, no stubs
- ✅ **Elixir Best Practices**: OTP-compliant, functional design
- ✅ **Fail-Fast**: Immediate error detection and handling

---

## Deployment Integration

### Required Configuration

```elixir
# config/config.exs
config :prismatic_patterns,
  startup_mode: :full,
  circuit_breaker_defaults: [
    failure_threshold: 5,
    reset_timeout: 60_000
  ]

# config/prod.exs
config :prismatic_patterns,
  startup_mode: :full,
  content_diff_storage: :ets

# config/test.exs
config :prismatic_patterns,
  startup_mode: :minimal,
  content_diff_storage: :memory
```

### Health Checks

```elixir
# Health check endpoint
case PrismaticPatterns.health_check() do
  {:ok, checks} -> {:ok, checks}
  {:error, failed_checks} -> {:error, failed_checks}
end
```

---

## Future Enhancements

### Planned Patterns (v2.0)
1. **Graceful Degradation Pattern** - Feature flags with fallbacks
2. **Bulkhead Isolation Pattern** - Resource pool segregation
3. **Retry with Exponential Backoff** - Smart failure recovery
4. **Health Check Aggregation** - System-wide health monitoring

### Integration Targets
- [ ] Apply SafeCall to all OSINT providers (120+ sources)
- [ ] Implement MultiModeStartup in all 115+ umbrella apps
- [ ] Add SecretValidation to production applications
- [ ] Deploy ContentDiff in periodic data pipelines

---

## Commands & Usage

### Development
```bash
cd apps/prismatic_patterns

# Compile and test
mix compile
mix test

# Quality checks
mix quality

# Run specific pattern tests
mix test test/prismatic_patterns/safe_call_test.exs
```

### Integration Testing
```bash
# Test all patterns together
mix test --only integration

# Performance benchmarks
mix test --only performance

# Property-based testing
mix test --only property
```

---

## Support & Documentation

**Maintainer**: Prismatic Platform Team
**Issues**: Report to GitLab project
**Documentation**: This file + inline documentation
**Examples**: See `test/` directory for usage patterns

---

*Built for robust, fool-proof operations. No compromises.*
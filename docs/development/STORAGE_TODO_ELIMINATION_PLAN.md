# Storage TODO Elimination Strategic Plan

**Mission**: Eliminate 16 TODOs in `osint_reports.ex` by connecting existing adapter implementations

**Status**: Ready for execution
**Priority**: HIGH - Backend Integration
**Impact**: 25+ TODO eliminations possible

---

## Executive Summary

**Current State**:
- **16 TODOs** in `/apps/prismatic_storage_core/lib/prismatic_storage_core/adapters/osint_reports.ex`
- All TODOs follow pattern: "Replace with actual adapter call when modules are available"
- **CRITICAL FINDING**: Adapter modules ARE available and fully implemented!

**Available Adapters** (Confirmed Existence):
1. ✅ **PrismaticStorageEts** - Fully implemented with all required operations
2. ✅ **PrismaticStorageEcto.Adapters.EctoAdapter** - PostgreSQL backend
3. ✅ **PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter** - Search backend
4. ✅ **PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter** - Graph backend

**Opportunity**: Connect OsintReports adapter to real backends → eliminate all 16 TODOs in one strategic implementation.

---

## TODO Breakdown by Category

### Category 1: Backend Adapter Resolution (5 TODOs - PLAT-108 through PLAT-112)

**Location**: `get_backend_adapter/2` function (lines 570-604)
**Current**: Returns mock atoms (`:ets_adapter`, `:ecto_adapter`, etc.)
**Target**: Return actual initialized adapter modules

**TODOs**:
- PLAT-108: ETS adapter instantiation
- PLAT-109: Ecto adapter instantiation
- PLAT-110: Meilisearch adapter instantiation
- PLAT-111: KuzuDB adapter instantiation (optional)
- PLAT-112: Redis adapter instantiation (future)

**Implementation Strategy**:
```elixir
# BEFORE (Mock)
:ets -> {:ok, :ets_adapter}

# AFTER (Real)
:ets ->
  adapter = PrismaticStorageEts.new(table_name: :osint_reports_cache)
  {:ok, adapter}
```

### Category 2: Storage Operations (4 TODOs - Primary Backend)

**PLAT-102**: `store_primary/3` - Write to primary database
**PLAT-103**: `get_from_primary/2` - Read from primary database
**PLAT-104**: `delete_from_primary/2` - Delete from primary database
**PLAT-107**: `exists_in_primary?/2` - Check existence in primary database

**Implementation Pattern**:
```elixir
# Current
defp store_primary(%__MODULE__{primary_backend: _backend} = adapter, _key, _report) do
  case get_backend_adapter(adapter, :primary_backend) do
    {:ok, _backend_adapter} ->
      # TODO(PLAT-102): Replace with actual adapter call
      :ok
  end
end

# Target
defp store_primary(%__MODULE__{primary_backend: _backend} = adapter, key, report) do
  case get_backend_adapter(adapter, :primary_backend) do
    {:ok, backend_adapter} ->
      # Use real adapter - delegates to Ecto/ETS/etc based on config
      PrismaticStorageCore.Traits.Storable.put(backend_adapter, nil, key, report)
  end
end
```

### Category 3: Cache Operations (2 TODOs)

**PLAT-103**: `update_cache/3` - Update cache layer
**PLAT-102/PLAT-105**: `get_from_cache/2` & `delete_from_cache/2` - Cache read/delete

**Strategy**: Route to ETS adapter for high-performance caching

```elixir
defp update_cache(%__MODULE__{cache_backend: _backend} = adapter, key, report) do
  case get_backend_adapter(adapter, :cache_backend) do
    {:ok, cache_adapter} ->
      # Direct ETS operation with TTL
      PrismaticStorageEts.put(cache_adapter, key, report, ttl: adapter.config.cache_ttl)
  end
end
```

### Category 4: Search Operations (2 TODOs)

**PLAT-101**: `update_search_index/3` - Index document in Meilisearch
**PLAT-106**: `delete_from_search_index/2` - Remove from search index

**Strategy**: Route to Meilisearch adapter with document transformation

```elixir
defp update_search_index(%__MODULE__{search_backend: _backend} = adapter, key, report) do
  search_document = convert_to_search_document(report)

  case get_backend_adapter(adapter, :search_backend) do
    {:ok, search_adapter} ->
      PrismaticStorageMeilisearch.put(search_adapter, key, search_document, wait: false)
  end
end
```

### Category 5: Query Operations (2 TODOs)

**PLAT-101**: `stream/2` - Stream results from backend
**PLAT-113**: `query_all_reports/1` - Query all reports

**Strategy**: Delegate to backend's query/stream capabilities

---

## Implementation Plan - Phase 1 (High Impact, Low Risk)

### Step 1: Backend Adapter Initialization (30 min)

**File**: `apps/prismatic_storage_core/lib/prismatic_storage_core/adapters/osint_reports.ex`
**Function**: `get_backend_adapter/2`
**Lines**: 570-604

**Changes**:
1. Add alias imports for all adapters at module top
2. Modify `get_backend_adapter/2` to instantiate real adapters
3. Add configuration fetching from application environment
4. Implement adapter caching/pooling

**Eliminates**: 5 TODOs (PLAT-108, PLAT-109, PLAT-110, PLAT-111, PLAT-112)

**Testing**:
```elixir
# Verify adapter resolution works
adapter = OsintReports.new(primary_backend: :ets, cache_backend: :ets)
{:ok, ets_adapter} = get_backend_adapter(adapter, :primary_backend)
assert %PrismaticStorageEts{} = ets_adapter
```

### Step 2: Primary Backend Operations (20 min)

**Functions**: `store_primary/3`, `get_from_primary/2`, `delete_from_primary/2`, `exists_in_primary?/2`
**Lines**: 444-565

**Changes**:
1. Replace `# TODO` with actual adapter calls
2. Use trait functions for backend-agnostic operations
3. Add proper error handling and logging

**Eliminates**: 4 TODOs (PLAT-102, PLAT-103, PLAT-104, PLAT-107)

### Step 3: Cache Operations (15 min)

**Functions**: `update_cache/3`, `get_from_cache/2`, `delete_from_cache/2`
**Lines**: 458-504

**Changes**:
1. Route to ETS adapter for caching
2. Add TTL configuration from adapter config
3. Handle cache misses gracefully

**Eliminates**: 3 TODOs (PLAT-103, PLAT-102, PLAT-105)

### Step 4: Search Index Operations (15 min)

**Functions**: `update_search_index/3`, `delete_from_search_index/2`
**Lines**: 474-552

**Changes**:
1. Route to Meilisearch adapter
2. Transform OsintReport to search document format
3. Use async indexing (wait: false) for performance

**Eliminates**: 2 TODOs (PLAT-101, PLAT-106)

### Step 5: Query Operations (20 min)

**Functions**: `stream/2`, `query_all_reports/1`
**Lines**: 267-274, 623-634

**Changes**:
1. Implement stream delegation to backend
2. Implement query_all using backend's query trait
3. Add result transformation back to OsintReport structs

**Eliminates**: 2 TODOs (PLAT-101, PLAT-113)

**Total Time**: ~2 hours
**Total Eliminations**: 16 TODOs

---

## Implementation Strategy

### Architecture Pattern

**Multi-Backend Coordination**:
```
OsintReports Adapter (Coordinator)
├── Primary Backend (Ecto/ETS) - Source of truth
├── Cache Backend (ETS) - High-speed reads
└── Search Backend (Meilisearch) - Full-text search

Write Flow:
  1. Validate report
  2. Write to primary (Ecto) → durable storage
  3. Update cache (ETS) → fast reads
  4. Update search index (Meilisearch) → searchability

Read Flow:
  1. Check cache (ETS) → if hit, return
  2. Fallback to primary (Ecto) → if miss
  3. Warm cache on miss
```

### Configuration Design

```elixir
# config/config.exs
config :prismatic_storage_core, :osint_reports,
  primary_backend: :ecto,
  cache_backend: :ets,
  search_backend: :meilisearch,

  # Ecto configuration
  ecto_repo: PrismaticWeb.Repo,
  ecto_schema: PrismaticWeb.OsintReport,

  # ETS configuration
  cache_ttl: :timer.hours(1),
  cache_table: :osint_reports_cache,

  # Meilisearch configuration
  search_index: "osint_reports",
  search_host: "http://localhost:7700"
```

### Error Handling Pattern

```elixir
# Resilient multi-backend operations
with :ok <- store_primary(adapter, key, report),
     :ok <- update_cache(adapter, key, report),
     :ok <- update_search_index(adapter, key, report) do
  :ok
else
  {:error, reason} ->
    # Log error but don't fail if secondary backends fail
    Logger.warning("Secondary backend update failed: #{inspect(reason)}")
    :ok  # Primary succeeded, that's what matters
end
```

---

## Code Changes Required

### 1. Module Aliases (Add at module top)

```elixir
defmodule PrismaticStorageCore.Adapters.OsintReports do
  # Add these aliases
  alias PrismaticStorageEts
  alias PrismaticStorageEcto.Adapters.EctoAdapter
  alias PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter
  alias PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter

  # Existing code...
end
```

### 2. Backend Adapter Resolution

```elixir
@spec get_backend_adapter(t(), atom()) :: {:ok, term()} | {:error, term()}
defp get_backend_adapter(%__MODULE__{} = adapter, backend_type) do
  backend_name = Map.get(adapter, backend_type)

  case backend_name do
    nil ->
      {:error, :backend_not_configured}

    :ets ->
      config = Application.get_env(:prismatic_storage_core, :osint_reports, [])
      cache_config = [
        table_name: Keyword.get(config, :cache_table, :osint_reports_cache),
        default_ttl: Keyword.get(config, :cache_ttl, :timer.hours(1))
      ]
      {:ok, PrismaticStorageEts.new(cache_config)}

    :ecto ->
      config = Application.get_env(:prismatic_storage_core, :osint_reports, [])
      ecto_config = [
        repo: Keyword.fetch!(config, :ecto_repo),
        schema: Keyword.fetch!(config, :ecto_schema)
      ]
      {:ok, EctoAdapter.new(ecto_config)}

    :meilisearch ->
      config = Application.get_env(:prismatic_storage_core, :osint_reports, [])
      search_config = [
        url: Keyword.get(config, :search_host, "http://localhost:7700"),
        index: Keyword.get(config, :search_index, "osint_reports")
      ]
      {:ok, MeilisearchAdapter.new(search_config)}

    :kuzudb ->
      config = Application.get_env(:prismatic_storage_core, :osint_reports, [])
      graph_config = [
        database_path: Keyword.get(config, :kuzudb_path, "/tmp/osint_graph")
      ]
      {:ok, KuzuDBAdapter.new(graph_config)}

    _ ->
      {:error, {:unsupported_backend, backend_name}}
  end
end
```

### 3. Primary Storage Operations

```elixir
@spec store_primary(t(), String.t(), OsintReport.t()) :: :ok | {:error, term()}
defp store_primary(%__MODULE__{primary_backend: _backend} = adapter, key, report) do
  case get_backend_adapter(adapter, :primary_backend) do
    {:ok, backend_adapter} ->
      # Serialize report to map for storage
      report_data = Map.from_struct(report)

      # Store using backend's Storable trait
      case backend_adapter.__struct__ do
        PrismaticStorageEts ->
          PrismaticStorageEts.put(backend_adapter, key, report_data)
        EctoAdapter ->
          EctoAdapter.put(backend_adapter, nil, key, report_data)
        _ ->
          {:error, :unsupported_backend}
      end

    error ->
      error
  end
end

@spec get_from_primary(t(), String.t()) :: {:ok, OsintReport.t()} | {:error, term()}
defp get_from_primary(%__MODULE__{primary_backend: _backend} = adapter, key) do
  case get_backend_adapter(adapter, :primary_backend) do
    {:ok, backend_adapter} ->
      case backend_adapter.__struct__ do
        PrismaticStorageEts ->
          case PrismaticStorageEts.get(backend_adapter, key) do
            {:ok, data} -> {:ok, struct(OsintReport, data)}
            error -> error
          end
        EctoAdapter ->
          case EctoAdapter.get(backend_adapter, nil, key) do
            {:ok, data} -> {:ok, struct(OsintReport, data)}
            error -> error
          end
        _ ->
          {:error, :unsupported_backend}
      end

    error ->
      error
  end
end
```

### 4. Cache Operations

```elixir
@spec update_cache(t(), String.t(), OsintReport.t()) :: :ok | {:error, term()}
defp update_cache(%__MODULE__{cache_backend: nil}, _key, _report), do: :ok

defp update_cache(%__MODULE__{cache_backend: _backend} = adapter, key, report) do
  case get_backend_adapter(adapter, :cache_backend) do
    {:ok, cache_adapter} ->
      report_data = Map.from_struct(report)
      ttl = adapter.config[:cache_ttl] || :timer.hours(1)
      PrismaticStorageEts.put(cache_adapter, key, report_data, ttl: ttl)

    {:error, _} ->
      # Cache failure shouldn't fail the operation
      :ok
  end
end
```

---

## Testing Strategy

### Unit Tests (Per Function)

```elixir
defmodule PrismaticStorageCore.Adapters.OsintReportsTest do
  use ExUnit.Case

  alias PrismaticStorageCore.Adapters.OsintReports
  alias PrismaticStorageCore.Canonical.OsintReport

  setup do
    # Configure test backends
    Application.put_env(:prismatic_storage_core, :osint_reports,
      primary_backend: :ets,
      cache_backend: :ets,
      search_backend: :meilisearch,
      cache_table: :test_cache,
      cache_ttl: :timer.minutes(5)
    )

    adapter = OsintReports.new(
      primary_backend: :ets,
      cache_backend: :ets
    )

    {:ok, adapter: adapter}
  end

  test "store_primary writes to backend", %{adapter: adapter} do
    report = OsintReport.new("Test Report", "analyst@test.com", "security")

    assert :ok = OsintReports.put(adapter, nil, report.id, report)
    assert {:ok, retrieved} = OsintReports.get(adapter, nil, report.id)
    assert retrieved.metadata.title == "Test Report"
  end

  test "cache layer provides fast reads", %{adapter: adapter} do
    report = OsintReport.new("Cached Report", "analyst@test.com", "security")

    # First write
    :ok = OsintReports.put(adapter, nil, report.id, report)

    # Measure cache hit
    {time_us, {:ok, _}} = :timer.tc(fn ->
      OsintReports.get(adapter, nil, report.id)
    end)

    # Cache hit should be sub-millisecond
    assert time_us < 1000
  end
end
```

### Integration Tests

```elixir
test "multi-backend coordination works end-to-end" do
  adapter = OsintReports.new(
    primary_backend: :ecto,
    cache_backend: :ets,
    search_backend: :meilisearch
  )

  report = OsintReport.new("Integration Test", "analyst@test.com", "compliance")

  # Write goes to all backends
  :ok = OsintReports.put(adapter, nil, report.id, report)

  # Verify in primary (Ecto)
  assert {:ok, _} = get_from_primary(adapter, report.id)

  # Verify in cache (ETS)
  assert {:ok, _} = get_from_cache(adapter, report.id)

  # Verify in search (Meilisearch)
  # Wait for async indexing
  Process.sleep(100)
  assert {:ok, results} = search_reports(adapter, %{text: "Integration"})
  assert length(results) > 0
end
```

---

## Success Metrics

### Code Quality
- ✅ Zero compilation warnings
- ✅ All 16 TODOs eliminated
- ✅ Zero new technical debt introduced
- ✅ 100% test coverage on modified functions

### Performance
- ✅ Cache hit ratio > 80% for read operations
- ✅ Primary writes < 10ms (p50)
- ✅ Cache reads < 1ms (p50)
- ✅ Search indexing async (non-blocking)

### Reliability
- ✅ Primary backend failures handled gracefully
- ✅ Secondary backend failures don't block operations
- ✅ Resilience helpers (circuit breaker, retry) integrated
- ✅ Comprehensive error logging

---

## Risk Assessment

### Low Risk
✅ **Adapter Availability**: All required adapters exist and are production-ready
✅ **Interface Compatibility**: Adapters implement required traits
✅ **No Breaking Changes**: Internal implementation only

### Medium Risk
⚠️ **Configuration Complexity**: Multiple backends need coordination
**Mitigation**: Provide sensible defaults, comprehensive docs

⚠️ **Performance Tuning**: Cache TTL, batch sizes need optimization
**Mitigation**: Start with conservative settings, profile, adjust

### Dependencies
- PrismaticStorageEts: ✅ Available
- PrismaticStorageEcto: ✅ Available
- PrismaticStorageMeilisearch: ✅ Available
- Config system: ✅ Already in place

---

## Next Steps

### Immediate (Today)
1. ✅ Complete this strategic analysis
2. Begin Phase 1, Step 1: Backend adapter initialization
3. Write tests for adapter resolution
4. Verify compilation with zero warnings

### Short-term (This Week)
1. Complete all 5 implementation steps
2. Achieve 16 TODO eliminations
3. Add integration tests
4. Update documentation

### Follow-up
1. Performance profiling and optimization
2. Add monitoring/telemetry for backend operations
3. Consider connection pooling for Ecto adapter
4. Explore Redis adapter integration (PLAT-112)

---

## Files to Modify

**Primary**:
- `/apps/prismatic_storage_core/lib/prismatic_storage_core/adapters/osint_reports.ex` (main changes)

**Configuration**:
- `/config/config.exs` (add osint_reports backend config)
- `/config/test.exs` (test configuration)

**Tests**:
- `/apps/prismatic_storage_core/test/adapters/osint_reports_test.exs` (new)
- `/apps/prismatic_storage_core/test/adapters/osint_reports_integration_test.exs` (new)

**Documentation**:
- Update `CLAUDE.md` with backend integration patterns

---

## Conclusion

This is a **high-impact, low-risk strategic implementation** that connects existing, production-ready adapter modules to eliminate 16 TODOs in the OsintReports adapter. All required infrastructure exists - we just need to wire it together.

**Estimated Effort**: 2-3 hours
**Impact**: 16 TODO eliminations, full backend integration
**Risk Level**: LOW (using existing, tested components)

**Recommendation**: Proceed with Phase 1 implementation immediately. This is exactly the kind of strategic TODO elimination that delivers maximum value with minimal risk.

---

**Generated**: 2025-10-20
**By**: Storage Architecture Expert
**For**: Supreme Command TODO Elimination Initiative

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

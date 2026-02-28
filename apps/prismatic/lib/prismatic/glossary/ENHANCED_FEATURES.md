# GlossaryIndexer Enhanced Features

The GlossaryIndexer has been enhanced with comprehensive production-ready features for performance monitoring, observability, and reliability.

## New Features Overview

### 1. Performance Telemetry

The system now emits detailed telemetry events for monitoring:

```elixir
# Telemetry events emitted:
[:glossary_indexer, :indexing, :start]      # When indexing begins
[:glossary_indexer, :indexing, :stop]       # When indexing completes
[:glossary_indexer, :indexing, :error]      # When indexing fails
[:glossary_indexer, :batch, :start]         # When batch processing starts
[:glossary_indexer, :batch, :stop]          # When batch processing completes
[:glossary_indexer, :search, :start]        # When search begins
[:glossary_indexer, :search, :stop]         # When search completes
[:glossary_indexer, :health_check, :start]  # When health check begins
[:glossary_indexer, :health_check, :stop]   # When health check completes
[:glossary_indexer, :cache, :hit]           # When ETS cache hit occurs
[:glossary_indexer, :cache, :miss]          # When ETS cache miss occurs
```

### 2. GenServer Architecture

The indexer now runs as a GenServer for state management and concurrent access:

```elixir
# Start the indexer
{:ok, pid} = Prismatic.Glossary.GlossaryIndexer.start_link([
  cache_enabled: true,
  batch_size: 50,
  max_retries: 3,
  retry_base_delay: 1000
])

# Get comprehensive statistics
stats = Prismatic.Glossary.GlossaryIndexer.get_stats()
# => %{
#   stats: %{
#     total_indexed: 1234,
#     total_searches: 5678,
#     cache_hits: 890,
#     cache_misses: 123,
#     cache_hit_ratio: 0.878,
#     health_status: :healthy
#   },
#   config: %{
#     cache_enabled: true,
#     batch_size: 50,
#     max_retries: 3
#   }
# }
```

### 3. Health Checks

Comprehensive health monitoring with quick and full diagnostic modes:

```elixir
# Quick health check (connection only)
{:ok, health} = Prismatic.Glossary.GlossaryIndexer.health_check(quick: true)

# Full health check (includes data integrity)
{:ok, health} = Prismatic.Glossary.GlossaryIndexer.health_check(quick: false)
# => %{
#   status: :healthy | :degraded | :unhealthy,
#   checks: %{
#     meilisearch_connection: :ok,
#     index_exists: :ok,
#     data_integrity: :ok,
#     response_time_ms: 45
#   },
#   timestamp: ~U[2026-02-22 10:30:00Z]
# }

# System diagnostic with recommendations
{:ok, diagnostic} = Prismatic.Glossary.GlossaryIndexer.system_diagnostic()
# => %{
#   system_status: :healthy,
#   diagnostics: %{...},
#   recommendations: [
#     %{priority: :medium, action: "Optimize caching strategy"}
#   ]
# }
```

### 4. Batch Processing Optimization

Enhanced batch processing with configurable sizes and parallel processing:

```elixir
# Load with custom batch processing
{:ok, stats} = Prismatic.Glossary.GlossaryIndexer.load_all_terms([
  batch_size: 75,           # Custom batch size
  parallel_batches: 4,      # 4 parallel workers
  force_reload: true
])
```

### 5. Error Recovery

Automatic retry logic with exponential backoff:

```elixir
# Automatic retry configuration
{:ok, _pid} = Prismatic.Glossary.GlossaryIndexer.start_link([
  max_retries: 5,           # Retry up to 5 times
  retry_base_delay: 2000    # Start with 2 second delay, exponential backoff
])
```

### 6. ETS Cache Layer

Optional high-performance ETS caching for frequently accessed terms:

```elixir
# Enable caching
{:ok, _pid} = Prismatic.Glossary.GlossaryIndexer.start_link(cache_enabled: true)

# Search with caching
{:ok, results} = Prismatic.Glossary.GlossaryIndexer.search_enhanced("elixir", [
  use_cache: true,
  limit: 20
])

# Clear cache if needed
:ok = Prismatic.Glossary.GlossaryIndexer.clear_cache()
```

### 7. Monitoring Dashboard Data

Rich analytics for monitoring dashboards:

```elixir
# Get comprehensive dashboard analytics
analytics = Prismatic.Glossary.GlossaryIndexer.get_dashboard_analytics()
# => %{
#   overview: %{
#     total_terms: 1234,
#     index_health: :healthy,
#     cache_hit_ratio: 0.85
#   },
#   performance: %{
#     avg_search_time_ms: 45.2,
#     total_searches: 5678,
#     cache_performance: %{hit_ratio: 0.85}
#   },
#   cache_stats: %{
#     enabled: true,
#     total_entries: 89,
#     memory_usage_mb: 12.4
#   }
# }

# Get time-series performance metrics
metrics = Prismatic.Glossary.GlossaryIndexer.get_performance_metrics([
  minutes: 60,        # Last 60 minutes
  granularity: 300    # 5-minute intervals
])
# => %{
#   metrics: %{
#     search_requests: [%{timestamp: ~U[...], value: 45.2}, ...],
#     cache_hit_ratio: [%{timestamp: ~U[...], value: 85.3}, ...],
#     health_status: %{current: :healthy, history: [...]}
#   }
# }
```

## Configuration Options

### GenServer Options

```elixir
opts = [
  cache_enabled: true,           # Enable ETS caching
  batch_size: 50,               # Indexing batch size
  max_retries: 3,               # Maximum retry attempts
  retry_base_delay: 1000,       # Base retry delay (ms)
  health_check_interval: 300000  # Health check interval (ms)
]

{:ok, pid} = Prismatic.Glossary.GlossaryIndexer.start_link(opts)
```

### Search Options

```elixir
search_opts = [
  limit: 100,                   # Maximum results
  offset: 0,                    # Pagination offset
  filters: [{"category", "ai"}], # Field filters
  use_cache: true,              # Use ETS cache
  cache_key: "custom-key"       # Custom cache key
]

{:ok, results} = Prismatic.Glossary.GlossaryIndexer.search_enhanced(
  "machine learning",
  search_opts
)
```

### Indexing Options

```elixir
indexing_opts = [
  force_reload: true,           # Force reload even if data exists
  glossary_dir: "custom/path",  # Custom glossary directory
  batch_size: 75,               # Override default batch size
  parallel_batches: 4,          # Number of parallel workers
  skip_cache_update: false      # Skip updating ETS cache
]

{:ok, stats} = Prismatic.Glossary.GlossaryIndexer.load_all_terms(indexing_opts)
```

## Backward Compatibility

All existing APIs continue to work unchanged:

```elixir
# Legacy APIs still work
{:ok, results} = Prismatic.Glossary.GlossaryIndexer.search("query", limit: 10)
{:ok, count} = Prismatic.Glossary.GlossaryIndexer.count()
{:ok, term} = Prismatic.Glossary.GlossaryIndexer.get_by_slug("term-id")
{:ok, results} = Prismatic.Glossary.GlossaryIndexer.list_all(domain: "ai")
```

## Production Deployment

### Supervision Tree Integration

Add to your application supervision tree:

```elixir
defmodule MyApp.Application do
  use Application

  def start(_type, _args) do
    children = [
      # ... other children
      {Prismatic.Glossary.GlossaryIndexer, [
        cache_enabled: true,
        batch_size: 100,
        max_retries: 5
      ]}
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

### Telemetry Integration

Set up telemetry event handlers:

```elixir
:telemetry.attach_many(
  "glossary-indexer-handler",
  [
    [:glossary_indexer, :search, :stop],
    [:glossary_indexer, :indexing, :stop],
    [:glossary_indexer, :health_check, :stop]
  ],
  &MyApp.TelemetryHandler.handle_event/4,
  %{}
)
```

### Health Check Monitoring

Set up periodic health monitoring:

```elixir
# In your monitoring system
case Prismatic.Glossary.GlossaryIndexer.health_check() do
  {:ok, %{status: :unhealthy}} ->
    send_alert("GlossaryIndexer unhealthy")
  {:ok, %{status: :degraded}} ->
    send_warning("GlossaryIndexer degraded")
  _ -> :ok
end
```

## Migration from Legacy Version

The enhanced version is fully backward compatible. To migrate:

1. **Update supervision tree** (optional but recommended):
   ```elixir
   # Add to your app's children list
   {Prismatic.Glossary.GlossaryIndexer, []}
   ```

2. **Enable telemetry monitoring** (optional):
   ```elixir
   # Set up telemetry handlers for metrics collection
   ```

3. **Configure caching** (optional):
   ```elixir
   # Enable ETS caching for better performance
   {Prismatic.Glossary.GlossaryIndexer, [cache_enabled: true]}
   ```

4. **Set up health monitoring** (optional):
   ```elixir
   # Add periodic health checks to your monitoring
   ```

No code changes are required for existing usage - all legacy functions continue to work exactly as before.
# Performance Optimizations Configuration
# Added: 2026-02-24 - Task #32: Performance Optimization Sprint

import Config

# ============================================================================
# MEMORY MANAGEMENT OPTIMIZATIONS
# ============================================================================

# Reduce logger message size to prevent memory buildup
config :logger,
  # Reduce truncate from 8KB to 4KB for memory efficiency
  truncate: 4096,
  # Increase minimum flush timeout to batch writes
  handle_otp_reports: true,
  handle_sasl_reports: false,
  # Optimize logger disk writes
  discard_threshold: 1000

# Configure VM memory management (only for releases)
if System.get_env("RELEASE_MODE") do
  config :kernel,
    # Set conservative memory thresholds
    memory_check_interval: 30_000,
    # Enable memory monitoring
    logger: [{:handler, :default, :logger_std_h, %{}}]
end

# ============================================================================
# DATABASE POOL OPTIMIZATION
# ============================================================================

# Reduce database pool sizes for development efficiency
config :prismatic, Prismatic.Repo,
  # Reduce from 10 to 5 for memory efficiency
  pool_size: 5,
  # Increase timeouts to reduce connection churn
  queue_target: 1000,
  queue_interval: 10_000,
  # Longer timeout for complex queries
  timeout: 45_000,
  # Enable connection pooling optimizations
  pool_timeout: 5000,
  # Additional memory optimizations
  parameters: [
    application_name: "prismatic_optimized",
    tcp_keepalives_idle: "300",
    tcp_keepalives_interval: "60",
    tcp_keepalives_count: "3",
    # Memory-efficient connection settings
    shared_preload_libraries: "",
    max_connections: "20",
    shared_buffers: "32MB",
    effective_cache_size: "128MB"
  ]

# ============================================================================
# OBAN BACKGROUND JOBS OPTIMIZATION
# ============================================================================

config :prismatic, Oban,
  # Reduce queue worker counts for memory efficiency
  queues: [
    # Critical queues with minimal workers
    default: 2,
    events: 1,
    mailers: 1,
    # OSINT processing with controlled concurrency
    osint_fetch: 2,
    osint_enrichment: 1,
    osint_validation: 1,
    # Data processing queues
    data_sync: 1,
    long_running: 1,
    # Academy and quality systems
    academy: 1,
    quality_gates: 1,
    # Reduced crawler concurrency
    crawler: 1
  ],
  # Memory-efficient plugin configuration
  plugins: [
    # Reduce gossip frequency to save memory
    {Oban.Plugins.Gossip, interval: 30_000},
    # Less frequent lifeline checks
    {Oban.Plugins.Lifeline, rescue_after: 1_800_000},
    # Optimize pruner for memory
    {Oban.Plugins.Pruner, max_age: 300}
  ],
  # Global memory limits
  global_limit: 10,
  # Reduce shutdown timeout
  shutdown_timeout: 10_000

# ============================================================================
# PHOENIX LIVE VIEW OPTIMIZATIONS
# ============================================================================

config :phoenix_live_view,
  # Disable expensive runtime checks in production
  enable_expensive_runtime_checks: false,
  # Optimize live socket configuration
  live_socket_opts: [
    # Reduce ping interval to free connections faster
    ping_interval: 45_000,
    # Optimize reconnection
    reconnect_after_ms: [100, 500, 1000, 2000, 5000]
  ]

# ============================================================================
# COMPILATION AND BUILD OPTIMIZATIONS
# ============================================================================

# Optimize Elixir compiler for memory usage
config :elixir,
  # Enable compiler optimizations
  ansi_enabled: true

# Configure esbuild for memory efficiency
config :esbuild,
  # Add memory optimization flags
  prismatic_web: [
    args: ~w(
      js/app.js
      --bundle
      --target=es2022
      --outdir=../priv/static/assets
      --external:/fonts/*
      --external:/images/*
      --alias:@=.
      --minify
      --tree-shaking
      --memory-limit=256
    ),
    cd: Path.expand("../apps/prismatic_web/assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# ============================================================================
# TELEMETRY OPTIMIZATION
# ============================================================================

# Reduce telemetry overhead
config :telemetry,
  # Optimize event handling
  max_listeners_per_event: 5

# ============================================================================
# ETS TABLE OPTIMIZATION
# ============================================================================

# Configure ETS tables for memory efficiency
config :prismatic_storage_core,
  # Default ETS options for all adapters
  default_ets_options: [
    :public,
    :named_table,
    {:write_concurrency, false},
    {:read_concurrency, true},
    # Use compressed storage to save memory
    :compressed
  ]

# ============================================================================
# PROCESS OPTIMIZATION
# ============================================================================

# Configure process limits and GC behavior (only for releases)
if System.get_env("RELEASE_MODE") do
  config :kernel,
    # More frequent garbage collection
    garbage_collection: %{
      min_heap_size: 233,
      min_bin_vheap_size: 46422,
      fullsweep_after: 65535
    }
end

# ============================================================================
# CACHE OPTIMIZATION
# ============================================================================

# Configure application-level caching
config :prismatic,
  # Cache configuration for memory efficiency
  cache_config: %{
    # Reduce default TTLs
    default_ttl: 300_000,  # 5 minutes
    # Limit cache sizes
    max_cache_size: 1000,
    # Enable cache cleanup
    cleanup_interval: 60_000,
    # Memory pressure handling
    memory_pressure_threshold: 0.8
  }
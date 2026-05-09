# Performance Optimizations Configuration
# Added: 2026-02-24 - Task #32: Performance Optimization Sprint

import Config

# ============================================================================
# MEMORY MANAGEMENT OPTIMIZATIONS
# ============================================================================

# Reduce logger message size to prevent memory buildup.
#
# NOTE: handle_otp_reports / handle_sasl_reports were previously set to
# `true` here, but those keys control REPORT INCLUSION, not memory. They
# turn on SASL "progress" reports which dump every supervisor child's full
# config struct on startup (e.g. 100 lines per ThousandIsland acceptor pool,
# each ~700 chars). Phoenix's dev convention is `handle_sasl_reports: false`
# (the OTP default). Removed the lines — the actual memory-related keys
# (`truncate`, `discard_threshold`) stay.
config :logger,
  # Truncate aligned to 8KB across all environments (was 4KB here, 8KB
  # in dev.exs — last-write-wins meant non-deterministic behavior).
  # Standardized 2026-05-07 as part of the logger overhaul. See
  # docs/architecture/logger-observability-audit.md §H2.
  truncate: 8192,
  # Optimize logger disk writes
  discard_threshold: 1000

# Configure VM memory management (only for releases).
#
# WARNING: Do NOT add `logger:` here. The `:kernel` app's `:logger` env key
# triggers Erlang's boot-time handler installation; combining that with
# Elixir's runtime Logger setup (config/config.exs) can cause the default
# `logger_std_h` handler to recurse on its own io:put_chars/2 failures —
# the symptom is repeated "Failed to write log message to stdout" lines.
# Logger handlers are configured in `config/config.exs` and attached at
# runtime via `Prismatic.Observability.LoggerHandler.attach/1`.
if System.get_env("RELEASE_MODE") do
  config :kernel,
    memory_check_interval: 30_000
end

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

    # ============================================================================
    # OBAN BACKGROUND JOBS OPTIMIZATION
    # ============================================================================

    cd: Path.expand("../apps/prismatic_web/assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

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

config :prismatic, Oban,
  # ============================================================================
  # OBAN BACKGROUND JOBS OPTIMIZATION (tiered-pool-architecture, 2026-03-11)
  # ============================================================================
  # Canonical queues matching config.exs DiscoveryJob cron setup.
  # Prismatic app workers: discovery(2) + extraction(4) + processing(2) = 8
  # Cross-instance totals in production:
  #   prismatic(8) + prismatic_czech_courts(11) + prismatic_web(7) = 26 total
  # 26 workers operate within the background pool (DB_BACKGROUND_POOL_SIZE=15)
  # because connections are held only during active query execution, not job duration.
  queues: [
    # Czech source discovery - cron-driven via Oban.Plugins.Cron in config.exs
    discovery: 2,
    # Data extraction - primary throughput queue, feeds processing
    extraction: 4,
    # Post-extraction transforms and enrichment
    processing: 2
  ],
  plugins: [
    # Gossip: cluster-wide queue health coordination (30s interval for memory)
    {Oban.Plugins.Gossip, interval: 30_000},
    # Lifeline: rescue stuck executing jobs after 30 minutes
    {Oban.Plugins.Lifeline, rescue_after: 1_800_000},
    # Pruner: retain completed/discarded jobs for 7 days (604_800 seconds)
    # BUGFIX: was max_age: 300 (5 minutes) - caused premature deletion of job audit records
    {Oban.Plugins.Pruner, max_age: 604_800}
  ],
  shutdown_timeout: 10_000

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
    tcp_keepalives_count: "3"
  ]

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
# TELEMETRY OPTIMIZATION
# ============================================================================

# Reduce telemetry overhead
config :telemetry,
  # Optimize event handling
  max_listeners_per_event: 5

# ============================================================================
# PROCESS OPTIMIZATION
# ============================================================================

# Configure process limits and GC behavior (only for releases)
if System.get_env("RELEASE_MODE") do
  config :kernel,
    # More frequent garbage collection
    garbage_collection: %{
      min_heap_size: 233,
      min_bin_vheap_size: 46_422,
      fullsweep_after: 65_535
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
    # 5 minutes
    default_ttl: 300_000,
    # Limit cache sizes
    max_cache_size: 1000,
    # Enable cache cleanup
    cleanup_interval: 60_000,
    # Memory pressure handling
    memory_pressure_threshold: 0.8
  }

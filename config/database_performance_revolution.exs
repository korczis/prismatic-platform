# Database Performance Revolution Configuration
# STEP 1: Eliminate ALL database operations >100ms
#
# This configuration provides maximum performance database settings
# for achieving sub-100ms query response times across all endpoints.

import Config

# ============================================================================
# ARCHER SUPREME: ULTIMATE DATABASE PERFORMANCE CONFIGURATION
# ============================================================================

# Target: ALL queries < 100ms
# Strategy: Aggressive pool sizing + optimized connection parameters

# Calculate optimal pool size based on system cores
# Formula: cores * 2 + 1 for high-concurrency workloads
system_cores = case System.schedulers() do
  cores when cores > 0 -> cores
  _ -> 8  # Default fallback
end

optimal_pool_size = min(system_cores * 2 + 1, 50)  # Cap at 50 for safety

config :prismatic, Prismatic.Repo,
  # Ultra-high performance pool configuration
  pool_size: optimal_pool_size,

  # Aggressive queue settings for sub-100ms response
  # 25ms queue target - if queries take longer, pool grows immediately
  queue_target: 25,

  # Check queue every 250ms for rapid response
  queue_interval: 250,

  # 10 second timeout for complex queries (safety net)
  timeout: 10_000,

  # Fast ownership timeout to prevent connection hoarding
  ownership_timeout: 30_000,

  # Maximum pool timeout for rapid connection acquisition
  pool_timeout: 2_000,

  # Enable all prepared statement optimizations
  prepare: :named,

  # Disable development-only features
  stacktrace: false,
  log: false,

  # Ultra-optimized PostgreSQL connection parameters
  parameters: [
    application_name: "prismatic_performance_optimized",

    # TCP keepalives for immediate dead connection detection
    tcp_keepalives_idle: "60",
    tcp_keepalives_interval: "10",
    tcp_keepalives_count: "3",

    # Statement timeout at PostgreSQL level (8s safety)
    statement_timeout: "8s",

    # Lock timeout to prevent deadlocks
    lock_timeout: "5s",

    # Idle session timeout
    idle_session_timeout: "10min",

    # Memory optimizations
    work_mem: "16MB",
    maintenance_work_mem: "64MB",

    # Parallel query optimizations
    max_parallel_workers_per_gather: "4",
    parallel_tuple_cost: "0.01",
    parallel_setup_cost: "100",

    # Query planner optimizations
    random_page_cost: "1.1",  # SSD optimization
    seq_page_cost: "1.0",
    cpu_tuple_cost: "0.01",
    cpu_index_tuple_cost: "0.005",
    cpu_operator_cost: "0.0025",

    # Connection-level optimizations
    shared_preload_libraries: "pg_stat_statements",
    track_io_timing: "on",
    track_functions: "pl"
  ]

# Configure other Repos with similar optimization
config :ai_drift, AiDrift.Repo,
  pool_size: max(div(optimal_pool_size, 4), 2),  # Smaller pool for secondary repo
  queue_target: 25,
  queue_interval: 250,
  timeout: 10_000,
  ownership_timeout: 30_000,
  pool_timeout: 2_000,
  prepare: :named,
  stacktrace: false,
  log: false,
  parameters: [
    application_name: "ai_drift_optimized",
    tcp_keepalives_idle: "60",
    tcp_keepalives_interval: "10",
    tcp_keepalives_count: "3",
    statement_timeout: "8s",
    lock_timeout: "5s"
  ]

config :prismatic_hawkeye, PrismaticHawkeye.Repo,
  pool_size: max(div(optimal_pool_size, 4), 2),
  queue_target: 25,
  queue_interval: 250,
  timeout: 10_000,
  ownership_timeout: 30_000,
  pool_timeout: 2_000,
  prepare: :named,
  stacktrace: false,
  log: false,
  parameters: [
    application_name: "hawkeye_optimized",
    tcp_keepalives_idle: "60",
    tcp_keepalives_interval: "10",
    tcp_keepalives_count: "3",
    statement_timeout: "8s",
    lock_timeout: "5s"
  ]

config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  pool_size: max(div(optimal_pool_size, 4), 2),
  queue_target: 25,
  queue_interval: 250,
  timeout: 10_000,
  ownership_timeout: 30_000,
  pool_timeout: 2_000,
  prepare: :named,
  stacktrace: false,
  log: false,
  parameters: [
    application_name: "ir_pvm_optimized",
    tcp_keepalives_idle: "60",
    tcp_keepalives_interval: "10",
    tcp_keepalives_count: "3",
    statement_timeout: "8s",
    lock_timeout: "5s"
  ]

# ============================================================================
# PERFORMANCE MONITORING CONFIGURATION
# ============================================================================

config :prismatic, Prismatic.Database.PerformanceMonitor,
  enabled: true,

  # AGGRESSIVE: 100ms threshold for slow query detection
  slow_query_threshold_ms: 100,

  # Enable automatic EXPLAIN ANALYZE for optimization
  enable_query_explain: true,

  # Real-time alerts for performance degradation
  alert_on_slow_queries: true,

  # Extended metrics retention for analysis
  metrics_retention_hours: 48,

  # Connection pool monitoring
  monitor_pool_saturation: true,
  pool_saturation_threshold: 0.8,  # Alert at 80% pool usage

  # Query cache optimization
  enable_query_cache: true,
  cache_hit_ratio_threshold: 0.9,  # Alert if cache hit ratio < 90%

  # Automatic index recommendations
  enable_index_analysis: true,
  analyze_missing_indexes: true

# ============================================================================
# CONNECTION POOL OPTIMIZER CONFIGURATION
# ============================================================================

config :prismatic, Prismatic.Database.ConnectionPoolOptimizer,
  enabled: true,

  # Dynamic pool sizing based on load
  auto_scale_pools: true,
  min_pool_size: 2,
  max_pool_size: optimal_pool_size * 2,  # Can scale up to 2x base size

  # Scale triggers
  scale_up_threshold: 0.8,    # Scale up at 80% utilization
  scale_down_threshold: 0.3,  # Scale down at 30% utilization

  # Monitoring intervals
  check_interval_ms: 5_000,   # Check every 5 seconds

  # Safety controls
  max_scale_events_per_hour: 10,  # Prevent thrashing

  # Performance targets
  target_queue_time_ms: 10,   # Target <10ms queue time
  target_checkout_time_ms: 5   # Target <5ms checkout time

# ============================================================================
# QUERY CACHE CONFIGURATION
# ============================================================================

config :prismatic, Prismatic.Database.QueryCache,
  enabled: true,

  # Large cache for maximum hit ratio
  max_cache_size: 50_000,

  # Aggressive TTL for frequently changing data
  default_ttl_ms: 60_000,  # 1 minute default

  # Query pattern-specific TTLs
  ttl_patterns: [
    # Static/reference data - longer TTL
    {~r/SELECT.*FROM.*investigation_cases.*WHERE.*id/, 300_000},  # 5 minutes
    {~r/SELECT.*FROM.*epistemic_reports/, 300_000},

    # Frequently changing data - shorter TTL
    {~r/SELECT.*FROM.*epistemic_runs.*WHERE.*status/, 30_000},   # 30 seconds
    {~r/SELECT.*FROM.*ir_results/, 60_000},                      # 1 minute

    # Real-time data - very short TTL
    {~r/SELECT.*COUNT/, 15_000},                                 # 15 seconds
    {~r/SELECT.*FROM.*oban_jobs/, 10_000}                       # 10 seconds
  ],

  # Cache warming for hot queries
  warm_cache_on_startup: true,
  preload_queries: [
    "SELECT COUNT(*) FROM investigation_cases WHERE status = 'active'",
    "SELECT COUNT(*) FROM epistemic_runs WHERE status IN ('pending', 'running')",
    "SELECT id, identifier, status FROM investigation_cases ORDER BY updated_at DESC LIMIT 100"
  ]

# ============================================================================
# ETS OPTIMIZATION FOR CACHING LAYERS
# ============================================================================

config :prismatic_storage_ets,
  # Memory-optimized ETS settings
  default_ets_options: [
    :public,
    :named_table,
    {:write_concurrency, true},   # Enable concurrent writes
    {:read_concurrency, true},    # Enable concurrent reads
    {:decentralized_counters, true},  # Better counter performance
    :compressed                   # Compress data to save memory
  ],

  # Table size limits to prevent memory exhaustion
  max_table_size: 1_000_000,

  # Memory pressure handling
  memory_check_interval_ms: 30_000,
  max_memory_usage_mb: 512,
  eviction_strategy: :lru

# ============================================================================
# APPLICATION-LEVEL OPTIMIZATIONS
# ============================================================================

# Oban job processing optimization
config :prismatic, Oban,
  # Reduce database polling frequency to decrease load
  poll_interval: 5_000,  # Check for jobs every 5 seconds instead of 1

  # Optimize queue processing
  queues: [
    default: 10,
    mailers: 20,
    media: 5,
    analysis: 15,
    osint: 25,
    investigation: 20
  ],

  # Connection pool optimization for Oban
  repo: Prismatic.Repo,

  # Enable performance plugins
  plugins: [
    Oban.Plugins.Pruner,     # Clean old jobs to reduce table size
    Oban.Plugins.Cron,      # Scheduled jobs
    {Oban.Plugins.Lifeline, rescue_after: :timer.minutes(30)},  # Rescue stuck jobs
    {Oban.Plugins.Stager, interval: 5_000}  # Reduce staging frequency
  ]

# Phoenix PubSub optimization
config :prismatic, Prismatic.PubSub,
  # Use ETS adapter for maximum speed
  adapter: Phoenix.PubSub.PG2,

  # Optimize for high message throughput
  pool_size: System.schedulers_online()

# ============================================================================
# TELEMETRY AND MONITORING
# ============================================================================

config :prismatic, :telemetry,
  # Enhanced database performance tracking
  enabled: true,

  # Track all database operations
  track_repo_queries: true,

  # Performance thresholds for alerts
  slow_query_threshold_ms: 100,
  very_slow_query_threshold_ms: 500,
  critical_query_threshold_ms: 1000,

  # Pool monitoring
  track_pool_metrics: true,
  pool_warning_threshold: 0.8,
  pool_critical_threshold: 0.95,

  # Memory monitoring
  track_memory_usage: true,
  memory_warning_threshold_mb: 1024,
  memory_critical_threshold_mb: 2048

# ============================================================================
# RUNTIME CONFIGURATION VALIDATION
# ============================================================================

if config_env() in [:dev, :prod] do
  # Validate pool configuration at startup
  config :prismatic, :validate_config, true

  # Log optimization settings
  config :logger, :console,
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id, :mfa, :file, :line],
    level: :info
end
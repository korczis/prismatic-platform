# ARCHER SUPREME Performance Configuration
# Ultra-high performance settings for breakthrough agent coordination

import Config

# System introspection for optimal configuration
system_cores = System.schedulers_online()
system_memory_mb =
  case :erlang.memory(:total) do
    total when is_integer(total) -> div(total, 1024 * 1024)
    _ -> 2048  # Default 2GB assumption
  end

# Calculate optimal pool sizes based on system resources
optimal_base_pool = system_cores * 4
optimal_max_pool = system_cores * 8

# ============================================================================
# ULTRA-HIGH PERFORMANCE RESOURCE POOLS
# ============================================================================

config :prismatic, Prismatic.Performance.ArcherSupremePool,
  # Dynamic pool sizing based on CPU cores and load
  base_pool_size: optimal_base_pool,
  max_pool_size: optimal_max_pool,

  # Zero-latency pool configuration
  queue_target: 5,           # 5ms max queue time (vs 25ms default)
  queue_interval: 100,       # Check every 100ms (vs 250ms default)

  # Pre-warmed connections for instant availability
  pre_warm_connections: true,
  warmup_connection_count: system_cores,

  # Performance monitoring and auto-tuning
  performance_tracking: true,
  latency_threshold_ms: 10,
  auto_scale_enabled: true,
  scale_check_interval: 5_000

# Agent pool with dedicated workers per domain
config :prismatic, Prismatic.Performance.AgentPoolSupervisor,
  pools: [
    # High-priority agent coordination
    coordinator_pool: [size: 8, max_overflow: 4],
    # OSINT operations pool
    osint_pool: [size: 16, max_overflow: 8],
    # Quality validation pool
    quality_pool: [size: 12, max_overflow: 6],
    # Security operations pool
    security_pool: [size: 10, max_overflow: 5],
    # Evolution and mycelial operations
    evolution_pool: [size: 8, max_overflow: 4]
  ]

# ============================================================================
# ZERO-LATENCY COMMUNICATION SYSTEM
# ============================================================================

config :prismatic, Prismatic.Performance.ArcherSupremeMessaging,
  # Message channel configuration
  channels: [
    :coordination_channel,
    :osint_channel,
    :quality_channel,
    :security_channel,
    :evolution_channel
  ],

  # ETS optimization for maximum read performance
  ets_options: [
    :public,
    :named_table,
    {:write_concurrency, true},
    {:read_concurrency, true},
    {:decentralized_counters, true}
    # REMOVED :compressed for maximum read performance
  ],

  # Message delivery optimization
  batch_size: 100,
  delivery_timeout: 1_000,
  retry_attempts: 3

# ============================================================================
# OPTIMIZED DATABASE PERFORMANCE
# ============================================================================

config :prismatic, Prismatic.Repo,
  # Ultra-high performance pool configuration
  pool_size: optimal_base_pool,

  # Aggressive queue settings for sub-25ms response
  queue_target: 5,           # 5ms queue target (vs 25ms)
  queue_interval: 100,       # Check every 100ms (vs 250ms)

  # Fast timeouts for rapid feedback
  timeout: 15_000,           # 15s total timeout
  ownership_timeout: 20_000, # 20s ownership timeout
  pool_timeout: 1_000,       # 1s pool timeout (vs 2s)

  # Maximum prepared statement optimization
  prepare: :named,

  # Performance-optimized settings
  stacktrace: false,
  log: false,

  # Ultra-optimized PostgreSQL connection parameters
  parameters: [
    application_name: "archer_supreme_performance",

    # Aggressive TCP keepalives
    tcp_keepalives_idle: "30",      # 30s (vs 60s)
    tcp_keepalives_interval: "5",   # 5s (vs 10s)
    tcp_keepalives_count: "3",

    # Query optimization
    statement_timeout: "10s",       # 10s (vs 8s)
    lock_timeout: "3s",             # 3s (vs 5s)
    idle_session_timeout: "5min",   # 5min (vs 10min)

    # Memory optimizations for performance
    work_mem: "32MB",               # 32MB (vs 16MB)
    maintenance_work_mem: "128MB",  # 128MB (vs 64MB)

    # Parallel query optimizations
    max_parallel_workers_per_gather: "8",  # 8 (vs 4)
    parallel_tuple_cost: "0.005",          # Optimized for fast CPUs
    parallel_setup_cost: "50",             # Lower setup cost

    # SSD optimization
    random_page_cost: "1.0",    # SSD optimized
    seq_page_cost: "1.0",
    cpu_tuple_cost: "0.005",    # Fast CPU optimization
    cpu_index_tuple_cost: "0.0025",
    cpu_operator_cost: "0.00125",

    # Performance monitoring
    shared_preload_libraries: "pg_stat_statements",
    track_io_timing: "on",
    track_functions: "pl",
    track_activity_query_size: "2048"
  ]

# ============================================================================
# PARALLEL EXECUTION ENGINE
# ============================================================================

config :prismatic, Prismatic.Performance.ParallelExecutionEngine,
  # Optimal concurrency calculation
  base_concurrency: system_cores * 2,
  max_concurrency: system_cores * 4,

  # Work-stealing configuration
  work_stealing_enabled: true,
  steal_ratio: 0.5,
  work_queue_size: 1000,

  # Task distribution optimization
  load_balancing_strategy: :least_loaded,
  task_timeout: 30_000,
  batch_size: system_cores,

  # Performance monitoring
  execution_tracking: true,
  bottleneck_detection: true

# ============================================================================
# PREDICTIVE AUTO-OPTIMIZATION
# ============================================================================

config :prismatic, Prismatic.Performance.PredictiveOptimizer,
  # Optimization intervals
  optimization_interval: 60_000,     # 1 minute
  metrics_collection_interval: 5_000, # 5 seconds

  # Machine learning parameters
  learning_window_size: 1000,
  prediction_accuracy_threshold: 0.85,
  optimization_confidence_threshold: 0.9,

  # Auto-tuning configuration
  auto_tune_pools: true,
  auto_tune_timeouts: true,
  auto_tune_concurrency: true,

  # Safety limits
  max_pool_size_change: 0.25,        # 25% max change
  min_optimization_interval: 30_000, # 30s min interval
  rollback_on_degradation: true

# ============================================================================
# REAL-TIME PERFORMANCE MONITORING
# ============================================================================

config :prismatic, Prismatic.Performance.RealTimeMonitor,
  # Monitoring precision
  timing_precision: :microsecond,

  # Performance thresholds
  thresholds: %{
    agent_execution: 5_000_000,      # 5 seconds
    database_query: 100_000,        # 100ms
    coordination: 50_000,            # 50ms
    message_delivery: 5_000,         # 5ms
    validation: 1_000_000            # 1 second
  },

  # Alert configuration
  alert_on_threshold_breach: true,
  alert_aggregation_window: 10_000,  # 10 seconds
  max_alerts_per_minute: 10,

  # Metrics retention
  metrics_buffer_size: 10_000,
  metrics_retention_time: 3_600_000, # 1 hour

  # Telemetry optimization
  telemetry_sampling_rate: 1.0,      # 100% sampling
  batch_telemetry_events: true,
  telemetry_buffer_size: 1000

# ============================================================================
# MEMORY OPTIMIZATION
# ============================================================================

config :prismatic, Prismatic.Performance.MemoryOptimizer,
  # ETS optimization
  ets_compressed_tables: [
    # Only compress tables that are read infrequently
    :archived_metrics,
    :historical_data,
    :backup_data
  ],

  # Garbage collection optimization
  gc_optimization: true,
  gc_target_heap_size: div(system_memory_mb * 1024 * 1024, 10), # 10% of system memory
  force_gc_interval: 300_000,         # 5 minutes

  # Process optimization
  max_heap_size: 50 * 1024 * 1024,   # 50MB per process
  message_queue_size_limit: 1000,
  binary_optimization: true

# ============================================================================
# TELEMETRY OPTIMIZATION
# ============================================================================

config :prismatic, :archer_supreme_telemetry,
  # High-frequency, low-overhead telemetry
  enabled: true,

  # Performance metrics
  track_agent_execution: true,
  track_database_queries: true,
  track_coordination: true,
  track_message_passing: true,
  track_resource_utilization: true,

  # Sampling configuration
  sampling_rates: %{
    agent_execution: 1.0,      # 100% - critical
    database_query: 1.0,       # 100% - critical
    coordination: 1.0,         # 100% - critical
    message_delivery: 0.1,     # 10% - high volume
    memory_usage: 0.01         # 1% - very high volume
  },

  # Export configuration
  export_interval: 10_000,    # 10 seconds
  export_format: :prometheus,

  # Performance impact minimization
  async_processing: true,
  buffer_telemetry: true,
  compress_exports: true

# Environment-specific overrides
if config_env() == :dev do
  config :prismatic, Prismatic.Performance.ArcherSupremePool,
    base_pool_size: max(optimal_base_pool - 4, 4),
    max_pool_size: max(optimal_max_pool - 8, 8)

  config :prismatic, :archer_supreme_telemetry,
    sampling_rates: %{
      agent_execution: 0.5,
      database_query: 0.5,
      coordination: 0.5,
      message_delivery: 0.05,
      memory_usage: 0.001
    }
end

if config_env() == :test do
  config :prismatic, Prismatic.Performance.ArcherSupremePool,
    base_pool_size: 2,
    max_pool_size: 4,
    performance_tracking: false

  config :prismatic, :archer_supreme_telemetry,
    enabled: false
end

if config_env() == :prod do
  config :prismatic, Prismatic.Performance.ArcherSupremePool,
    # Production uses full system resources
    base_pool_size: optimal_base_pool + 2,
    max_pool_size: optimal_max_pool + 4,

    # Additional production optimizations
    connection_preload: true,
    health_check_interval: 30_000,
    performance_alerts: true

  config :prismatic, :archer_supreme_telemetry,
    # Full monitoring in production
    export_to_prometheus: true,
    export_to_statsd: true,
    alert_on_performance_regression: true
end
# =============================================================================
# NMND Performance Optimization Telemetry Configuration
# =============================================================================
# Production monitoring setup for the NMND optimization infrastructure
# Tracks performance metrics, cache efficiency, and quality enforcement
#
# Integration Points:
# - Prismatic.Performance.NmndOptimizer
# - Prismatic.Performance.PatternCache
# - Prismatic.Performance.MemoryBoundedProcessing
# - CI/CD pipeline telemetry
# =============================================================================

import Config

# =============================================================================
# Telemetry Events Configuration
# =============================================================================

alias Prismatic.Telemetry.NmndHandler

config :prismatic, :nmnd_alerts,
  # Performance degradation alerts
  performance: [
    # Alert if speedup < 15x
    speedup_factor_below: 15.0,
    throughput_below_files_per_sec: 100.0,
    scan_duration_above_ms: 30_000,
    memory_usage_above_mb: 2048
  ],

  # Cache efficiency alerts
  cache: [
    hit_rate_below_pct: 85.0,
    cache_size_above: 8000,
    eviction_rate_above_per_min: 100
  ],

  # Quality enforcement alerts
  quality: [
    violation_detection_rate_above_pct: 5.0,
    blocking_violations_above: 10,
    enforcement_failure_rate_above_pct: 1.0
  ]

config :prismatic, :nmnd_metrics,
  # Collection intervals
  collection: [
    real_time_interval_ms: 1000,
    aggregate_interval_ms: 60_000,
    # 1 week
    retention_hours: 168
  ],

  # Metric categories
  categories: [
    # Scan duration, throughput, speedup
    :performance,
    # Hit rates, memory usage, evictions
    :cache,
    # Memory usage, GC pressure, OOM prevention
    :memory,
    # Worker count, task distribution, backpressure
    :concurrency,
    # =============================================================================
    # Violations, enforcement actions, compliance
    :quality,
    # Performance Monitoring Configuration
    # CPU usage, system load, scheduler stats
    :system
  ],
  # =============================================================================

  # Export configuration
  export: [
    prometheus_enabled: true,
    prometheus_port: 9568,
    influxdb_enabled: false,
    json_logs_enabled: true
  ]

config :prismatic, :nmnd_performance,
  # Cache configuration
  pattern_cache: [
    # Maximum cached patterns
    max_size: 10_000,
    # Cache TTL (1 hour)
    ttl_seconds: 3600,
    eviction_policy: :lru,
    memory_pressure_threshold: 0.85
  ],

  # Memory management
  memory_bounded: [
    default_limit_mb: 1024,
    gc_pressure_threshold: 0.70,
    emergency_gc_threshold: 0.90,
    monitor_interval_ms: 5000
  ],

  # Adaptive concurrency
  concurrency: [
    min_workers: 1,
    max_workers: 64,
    scale_factor: 2.0,
    memory_usage_threshold: 0.85,
    cpu_usage_threshold: 0.90,
    adjustment_interval_ms: 10_000
  ],

  # Performance baselines
  # =============================================================================
  # Alerting Configuration
  # =============================================================================

  baselines: [
    standard_scan_ms_per_file: 2.5,
    optimized_scan_ms_per_file: 0.1,
    expected_speedup_factor: 25.0,
    memory_savings_factor: 0.60
  ]

config :prismatic, :nmnd_telemetry,
  # Core performance events
  events: [
    # NMND scanning events
    [:prismatic, :nmnd, :scan, :start],
    [:prismatic, :nmnd, :scan, :stop],
    [:prismatic, :nmnd, :scan, :exception],

    # Pattern cache events
    [:prismatic, :nmnd, :pattern_cache, :hit],
    [:prismatic, :nmnd, :pattern_cache, :miss],
    [:prismatic, :nmnd, :pattern_cache, :warm],
    [:prismatic, :nmnd, :pattern_cache, :eviction],

    # Memory management events
    [:prismatic, :nmnd, :memory, :allocated],
    [:prismatic, :nmnd, :memory, :released],
    [:prismatic, :nmnd, :memory, :gc_pressure],
    [:prismatic, :nmnd, :memory, :oom_prevention],

    # Concurrency events
    # =============================================================================
    # Metrics Collection Configuration
    # =============================================================================

    [:prismatic, :nmnd, :concurrency, :adaptive_change],
    [:prismatic, :nmnd, :concurrency, :backpressure],
    [:prismatic, :nmnd, :concurrency, :task_timeout],

    # Quality enforcement events
    [:prismatic, :nmnd, :violations, :detected],
    [:prismatic, :nmnd, :violations, :resolved],
    [:prismatic, :nmnd, :enforcement, :blocked],

    # Performance benchmark events
    [:prismatic, :nmnd, :benchmark, :speedup],
    [:prismatic, :nmnd, :benchmark, :regression],
    [:prismatic, :nmnd, :benchmark, :comparison]
  ]

# =============================================================================
# Development/Testing Configuration
# =============================================================================

if Mix.env() == :dev do
  config :prismatic, :nmnd_performance,
    pattern_cache: [
      max_size: 1000,
      ttl_seconds: 300
    ],
    memory_bounded: [
      default_limit_mb: 512
    ]

  config :prismatic, :nmnd_telemetry,
    verbose_logging: true,
    debug_events: true,
    console_reporter: true
end

if Mix.env() == :test do
  config :prismatic, :nmnd_performance,
    pattern_cache: [
      max_size: 100,
      ttl_seconds: 60
    ],
    memory_bounded: [
      default_limit_mb: 256
    ]

  config :prismatic, :nmnd_telemetry,
    # Disable telemetry in tests
    events: [],
    test_mode: true
end

# =============================================================================
# Production Configuration
# =============================================================================

if Mix.env() == :prod do
  config :prismatic, :nmnd_performance,
    pattern_cache: [
      max_size: 50_000,
      # 2 hours in production
      ttl_seconds: 7200
    ],
    memory_bounded: [
      # Higher limits in production
      default_limit_mb: 4096,
      monitor_interval_ms: 2000
    ],
    concurrency: [
      # Scale up in production
      max_workers: 128
    ]

  config :prismatic, :nmnd_telemetry,
    verbose_logging: false,
    debug_events: false,
    console_reporter: false,
    structured_logging: true
end

# =============================================================================
# Telemetry Handler Registration
# =============================================================================

# Configure telemetry handlers for different environments
config :telemetry, :handlers,
  nmnd_performance: [
    event: [:prismatic, :nmnd, :scan, :stop],
    handler: {NmndHandler, :handle_scan_completed, []},
    config: %{
      alert_thresholds: %{
        duration_ms: 30_000,
        violations_count: 50
      }
    }
  ],
  nmnd_cache: [
    event: [:prismatic, :nmnd, :pattern_cache, :miss],
    handler: {NmndHandler, :handle_cache_miss, []},
    config: %{
      # Alert if miss rate > 15%
      alert_threshold_pct: 15.0
    }
  ],
  nmnd_memory: [
    event: [:prismatic, :nmnd, :memory, :oom_prevention],
    handler: {NmndHandler, :handle_oom_prevention, []},
    config: %{
      alert_priority: :critical
    }
  ]

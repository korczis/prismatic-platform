import Config

# Production-specific configuration for Prismatic API
#
# Note: This file is compiled into releases and cannot be changed
# after compilation. For runtime configuration, see config/runtime.exs

# Production endpoint configuration
# The actual host/port is set in runtime.exs from environment variables
config :prismatic_api, PrismaticApi.Endpoint,
  cache_static_manifest: "priv/static/cache_manifest.json",
  server: true

# Production cache settings - optimized for high throughput
config :prismatic_api, PrismaticApi.Cache.CacheManager,
  l1_enabled: true,
  l2_enabled: true,
  l3_enabled: false,
  l2_max_size: 50_000,
  l2_ttl_seconds: 3600,
  compression_threshold: 1024

config :prismatic_api, PrismaticApi.Cache.ResponseCache,
  enabled: true,
  max_entries: 10_000,
  max_body_size: 1_048_576,
  default_ttl: 300

config :prismatic_api, PrismaticApi.Cache.RegistryCache,
  hot_set_size: 500,
  hot_set_threshold: 5,
  warm_on_start: true

# Production worker pool - sized for concurrent load
config :prismatic_api, PrismaticApi.Pools.WorkerPool,
  size: 50,
  max_overflow: 25,
  checkout_timeout: 10_000,
  max_queue_size: 500

# Production resource monitoring
config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
  memory_threshold_mb: 2048,
  memory_critical_mb: 3072,
  cpu_threshold_percent: 85,
  check_interval_ms: 5_000,
  circuit_reset_timeout_ms: 60_000

# Production health checks
config :prismatic_api, PrismaticApi.Monitoring.HealthChecker,
  check_interval_ms: 30_000,
  timeout_ms: 10_000,
  checks: [:registry, :cache, :worker_pool, :resource_monitor]

# Production metrics
config :prismatic_api, PrismaticApi.Monitoring.PrometheusMetrics,
  enabled: true,
  prefix: "prismatic_api"

# Production performance tracking
config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
  window_size_seconds: 60,
  bucket_count: 60,
  slow_request_threshold_ms: 2000,
  error_rate_threshold: 0.01,
  throughput_drop_threshold: 0.3

# Disable Swagger UI in production by default
config :prismatic_api,
  swagger_ui_enabled: false

# Production logging - info level
config :logger, level: :info

# Do not include metadata or timestamps in production logs
# These should be handled by log aggregation infrastructure
config :logger, :console,
  format: "$message\n",
  metadata: [:request_id]

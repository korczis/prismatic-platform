import Config

# Development-specific configuration for Prismatic API

# Endpoint configuration for development
config :prismatic_api, PrismaticApi.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4004],
  check_origin: false,
  code_reloader: false,
  debug_errors: true,
  secret_key_base: "prismatic_api_dev_secret_key_base_do_not_use_in_production_1234567890"

# Development cache settings - smaller sizes, shorter TTLs
config :prismatic_api, PrismaticApi.Cache.CacheManager,
  l1_enabled: true,
  l2_enabled: true,
  l3_enabled: false,
  l2_max_size: 1_000,
  l2_ttl_seconds: 300,
  compression_threshold: 4096

config :prismatic_api, PrismaticApi.Cache.ResponseCache,
  enabled: true,
  max_entries: 500,
  max_body_size: 524_288,
  default_ttl: 60

# Smaller worker pool for development
config :prismatic_api, PrismaticApi.Pools.WorkerPool,
  size: 4,
  max_overflow: 2,
  checkout_timeout: 5_000,
  max_queue_size: 20

# More relaxed resource thresholds for development
config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
  memory_threshold_mb: 512,
  memory_critical_mb: 768,
  cpu_threshold_percent: 90,
  check_interval_ms: 10_000,
  circuit_reset_timeout_ms: 10_000

# More frequent health checks in development
config :prismatic_api, PrismaticApi.Monitoring.HealthChecker,
  check_interval_ms: 10_000,
  timeout_ms: 5_000

# Lower slow request threshold for development
config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
  slow_request_threshold_ms: 500

# Enable Swagger UI in development
config :prismatic_api,
  swagger_ui_enabled: true

# Development logging
config :logger, :console,
  format: "[$level] $message\n",
  level: :debug

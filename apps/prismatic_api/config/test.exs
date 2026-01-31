import Config

# Test-specific configuration for Prismatic API

# Endpoint configuration for testing
config :prismatic_api, PrismaticApi.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4014],
  secret_key_base: "prismatic_api_test_secret_key_base_only_for_tests_1234567890",
  server: false

# Disable most caching in tests for predictability
config :prismatic_api, PrismaticApi.Cache.CacheManager,
  l1_enabled: false,
  l2_enabled: true,
  l3_enabled: false,
  l2_max_size: 100,
  l2_ttl_seconds: 60

config :prismatic_api, PrismaticApi.Cache.ResponseCache,
  enabled: false,
  max_entries: 100,
  default_ttl: 10

config :prismatic_api, PrismaticApi.Cache.RegistryCache,
  warm_on_start: false

# Minimal worker pool for tests
config :prismatic_api, PrismaticApi.Pools.WorkerPool,
  size: 2,
  max_overflow: 1,
  checkout_timeout: 1_000,
  max_queue_size: 10

# Relaxed resource monitoring for tests
config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
  memory_threshold_mb: 2048,
  memory_critical_mb: 4096,
  cpu_threshold_percent: 95,
  check_interval_ms: 60_000,
  circuit_reset_timeout_ms: 1_000

# Less frequent health checks in tests
config :prismatic_api, PrismaticApi.Monitoring.HealthChecker,
  check_interval_ms: 60_000,
  timeout_ms: 1_000

# Disable metrics in tests unless explicitly needed
config :prismatic_api, PrismaticApi.Monitoring.PrometheusMetrics,
  enabled: false

# Minimal performance tracking in tests
config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
  window_size_seconds: 10,
  bucket_count: 10,
  slow_request_threshold_ms: 5000

# Disable Swagger UI in tests
config :prismatic_api,
  swagger_ui_enabled: false

# Test logging - warnings and above only
config :logger, level: :warning

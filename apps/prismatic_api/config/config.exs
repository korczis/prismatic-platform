# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
import Config

# General application configuration
config :prismatic_api,
  namespace: PrismaticApi,
  ecto_repos: []

# Configures the endpoint
config :prismatic_api, PrismaticApi.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: PrismaticApi.ErrorJSON],
    layout: false
  ],
  pubsub_server: PrismaticApi.PubSub,
  live_view: [signing_salt: "prismatic_api_salt"]

# Configure JSON library
config :phoenix, :json_library, Jason

# Telemetry configuration
config :prismatic_api, PrismaticApi.Telemetry,
  enabled: true,
  poll_interval: 10_000

# Cache Manager configuration
config :prismatic_api, PrismaticApi.Cache.CacheManager,
  l1_enabled: true,
  l2_enabled: true,
  l3_enabled: false,
  l2_max_size: 10_000,
  l2_ttl_seconds: 3600,
  compression_threshold: 1024

# Response Cache configuration
config :prismatic_api, PrismaticApi.Cache.ResponseCache,
  enabled: true,
  max_entries: 5_000,
  max_body_size: 1_048_576,
  default_ttl: 300

# Registry Cache configuration
config :prismatic_api, PrismaticApi.Cache.RegistryCache,
  hot_set_size: 100,
  hot_set_threshold: 10,
  warm_on_start: true

# Worker Pool configuration
config :prismatic_api, PrismaticApi.Pools.WorkerPool,
  size: 10,
  max_overflow: 5,
  checkout_timeout: 5_000,
  max_queue_size: 100

# Resource Monitor configuration
config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
  memory_threshold_mb: 1024,
  memory_critical_mb: 1536,
  cpu_threshold_percent: 80,
  check_interval_ms: 5_000,
  circuit_reset_timeout_ms: 30_000

# Health Checker configuration
config :prismatic_api, PrismaticApi.Monitoring.HealthChecker,
  check_interval_ms: 30_000,
  timeout_ms: 5_000,
  checks: [:registry, :cache, :worker_pool, :resource_monitor]

# Prometheus Metrics configuration
config :prismatic_api, PrismaticApi.Monitoring.PrometheusMetrics,
  enabled: true,
  prefix: "prismatic_api",
  histogram_buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10]

# Performance Tracker configuration
config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
  window_size_seconds: 60,
  bucket_count: 60,
  percentiles: [0.5, 0.9, 0.95, 0.99],
  slow_request_threshold_ms: 1000

# Import environment specific config
import_config "#{config_env()}.exs"

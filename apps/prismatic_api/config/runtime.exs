import Config

# Runtime configuration for Prismatic API
#
# This file is executed at runtime, after compilation.
# Configuration here is loaded from environment variables.

if config_env() == :prod do
  # Endpoint configuration from environment
  host = System.get_env("API_HOST") || "localhost"
  port = String.to_integer(System.get_env("API_PORT") || "4004")

  secret_key_base =
    System.get_env("API_SECRET_KEY_BASE") ||
      raise """
      environment variable API_SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  config :prismatic_api, PrismaticApi.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port,
      transport_options: [
        # Optimize socket options for high throughput
        socket_opts: [
          :inet6,
          {:sndbuf, 4_194_304},
          {:recbuf, 4_194_304},
          {:nodelay, true}
        ]
      ]
    ],
    secret_key_base: secret_key_base

  # Cache configuration from environment
  if System.get_env("REDIS_URL") do
    config :prismatic_api, PrismaticApi.Cache.CacheManager,
      l3_enabled: true,
      l3_redis_url: System.get_env("REDIS_URL")
  end

  # Worker pool size from environment
  if pool_size = System.get_env("WORKER_POOL_SIZE") do
    config :prismatic_api, PrismaticApi.Pools.WorkerPool,
      size: String.to_integer(pool_size),
      max_overflow: div(String.to_integer(pool_size), 2)
  end

  # Memory thresholds from environment (useful for container deployments)
  if memory_limit = System.get_env("MEMORY_LIMIT_MB") do
    limit = String.to_integer(memory_limit)

    config :prismatic_api, PrismaticApi.Pools.ResourceMonitor,
      memory_threshold_mb: div(limit * 75, 100),
      memory_critical_mb: div(limit * 90, 100)
  end

  # Swagger UI configuration
  config :prismatic_api,
    swagger_ui_enabled: System.get_env("SWAGGER_UI_ENABLED", "false") == "true"

  # CORS configuration
  allowed_origins =
    case System.get_env("CORS_ORIGINS") do
      nil -> ["*"]
      origins -> String.split(origins, ",")
    end

  config :prismatic_api,
    cors_origins: allowed_origins

  # Rate limiting configuration
  config :prismatic_api,
    rate_limit_requests: String.to_integer(System.get_env("RATE_LIMIT_REQUESTS") || "100"),
    rate_limit_window_seconds: String.to_integer(System.get_env("RATE_LIMIT_WINDOW") || "60")
end

# Configuration that applies to all environments at runtime

# Logging configuration
if log_level = System.get_env("LOG_LEVEL") do
  config :logger, level: String.to_atom(log_level)
end

# Performance tracking configuration
if slow_threshold = System.get_env("SLOW_REQUEST_THRESHOLD_MS") do
  config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
    slow_request_threshold_ms: String.to_integer(slow_threshold)
end

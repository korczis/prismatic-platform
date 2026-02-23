# AI Drift Configuration - DISABLED
# Apps not yet implemented - commenting out to prevent startup warnings
#
# This configuration uses environment variables for sensitive values.
# All secrets should be provided via environment variables in production.

import Config

# AI DRIFT CONFIGURATION DISABLED - UNCOMMENT WHEN APPS ARE IMPLEMENTED
if false do
  # Base configuration for AI Drift
  config :app_ai_drift,
    # Detection settings
    detection_threshold: String.to_float(System.get_env("AI_DRIFT_DETECTION_THRESHOLD") || "0.95"),
    min_samples: String.to_integer(System.get_env("AI_DRIFT_MIN_SAMPLES") || "100"),
    window_size: String.to_integer(System.get_env("AI_DRIFT_WINDOW_SIZE") || "1000"),

    # Processing settings
    max_batch_size: String.to_integer(System.get_env("AI_DRIFT_MAX_BATCH_SIZE") || "1000"),
    batch_timeout_ms: String.to_integer(System.get_env("AI_DRIFT_BATCH_TIMEOUT") || "100"),

    # Risk settings
    risk_decay_factor: String.to_float(System.get_env("AI_DRIFT_RISK_DECAY") || "0.95"),
    accumulation_window: String.to_integer(System.get_env("AI_DRIFT_ACCUMULATION_WINDOW") || "3600000"),

    # Security settings
    require_auth: System.get_env("AI_DRIFT_REQUIRE_AUTH") != "false",
    rate_limiting: System.get_env("AI_DRIFT_RATE_LIMITING") != "false",
    audit_logging: System.get_env("AI_DRIFT_AUDIT_LOGGING") != "false",

    # Rate limiting configuration
    rate_limit_requests_per_minute: String.to_integer(System.get_env("AI_DRIFT_RATE_LIMIT_RPM") || "60"),
    rate_limit_burst_size: String.to_integer(System.get_env("AI_DRIFT_RATE_LIMIT_BURST") || "10"),

    # Database configuration (for production)
    database_url: System.get_env("AI_DRIFT_DATABASE_URL"),
    database_pool_size: String.to_integer(System.get_env("AI_DRIFT_DB_POOL_SIZE") || "10"),

    # Redis/Cache configuration (optional)
    redis_url: System.get_env("AI_DRIFT_REDIS_URL"),

    # Telemetry and monitoring
    telemetry_enabled: System.get_env("AI_DRIFT_TELEMETRY") != "false",
    metrics_port: String.to_integer(System.get_env("AI_DRIFT_METRICS_PORT") || "9090")

  # Environment-specific overrides
  if config_env() == :prod do
    config :app_ai_drift,
      # Production requires authentication
      require_auth: true,
      rate_limiting: true,
      audit_logging: true,

      # Production database (required)
      database_url: System.fetch_env!("AI_DRIFT_DATABASE_URL"),

      # Production API keys (required)
      api_keys: System.fetch_env!("AI_DRIFT_API_KEYS")
  end

  if config_env() == :dev do
    config :app_ai_drift,
      # Development can optionally disable auth for testing
      require_auth: System.get_env("AI_DRIFT_REQUIRE_AUTH", "false") == "true",
      rate_limiting: System.get_env("AI_DRIFT_RATE_LIMITING", "false") == "true",

      # Development database
      database_url: System.get_env("AI_DRIFT_DATABASE_URL", "postgres://postgres:postgres@localhost/ai_drift_dev")
  end

  if config_env() == :test do
    config :app_ai_drift,
      # Test environment disables security features
      require_auth: false,
      rate_limiting: false,
      audit_logging: false,

      # Test database
      database_url: "postgres://postgres:postgres@localhost/ai_drift_test"
  end
end

# End of disabled AI drift configuration

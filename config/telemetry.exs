# Telemetry and Structured Logging Configuration
# This file configures telemetry collection, structured logging,
# and monitoring for the Prismatic Platform.
#
# NOTE 2026-05-07 (logger overhaul): this file is *dormant* — it is not
# `import_config`-ed from `config/config.exs`. The legacy console
# format / per-env Logger overrides have been removed because they
# were duplicates of the new canonical formatter
# (`Prismatic.Observability.Formatter`). The remaining
# `config :prismatic_telemetry, ...` blocks are still useful for the
# Prometheus / metrics aggregation subsystem and stay.

import Config

# ============================================================================
# Telemetry Configuration
# ============================================================================
#
# Logger formatter and Logger level are configured in `config/config.exs`
# (default_formatter / :console) and `config/dev.exs|prod.exs|test.exs`
# (per-env level + truncate). Do not duplicate here.

config :prismatic_telemetry,
  # Enable structured JSON logging
  structured_logging: true,

  # JSON formatter configuration
  json_format: %{
    timestamp_key: "@timestamp",
    level_key: "level",
    message_key: "message",
    metadata_key: "metadata"
  },

  # Error tracking configuration
  error_tracking: %{
    max_recent_errors: 100,
    # errors per minute
    alert_threshold: 10,
    rate_window_minutes: 5,
    # ============================================================================
    # Logger Configuration - Structured JSON Logging
    # ============================================================================
    # Event aggregation configuration
    reset_interval_minutes: 60
  },
  event_aggregation: %{
    max_event_types: 1000,
    rate_window_minutes: 5,
    top_events_count: 20,
    aggregation_interval_ms: 30_000
  },

  # Metrics reporters (disabled by default, enable per environment)
  prometheus: nil,
  statsd: nil,

  # Log level filtering
  log_level_filters: %{
    # Suppress noisy telemetry events
    "phoenix.endpoint.start" => :debug,
    "phoenix.endpoint.stop" => :info,
    "vm.memory" => :debug,
    "vm.system_counts" => :debug
  }

# ============================================================================
# Environment-Specific Overrides
# ============================================================================

if config_env() == :dev do
  config :prismatic_telemetry,
    # More verbose logging in development
    log_level_filters: %{},

    # Shorter aggregation intervals for development
    event_aggregation: %{
      max_event_types: 500,
      rate_window_minutes: 1,
      top_events_count: 10,
      aggregation_interval_ms: 10_000
    }
end

if config_env() == :test do
  config :prismatic_telemetry,
    # Minimal logging in tests
    structured_logging: false,

    # Faster aggregation for tests
    event_aggregation: %{
      max_event_types: 100,
      rate_window_minutes: 1,
      top_events_count: 5,
      aggregation_interval_ms: 1_000
    },

    # Immediate error tracking in tests
    error_tracking: %{
      max_recent_errors: 10,
      alert_threshold: 1,
      rate_window_minutes: 1,
      reset_interval_minutes: 1
    }
end

if config_env() == :prod do
  # Logger backend file rotation was previously configured here with
  # `LoggerFileBackend`, but that hex package is NOT in any mix.exs.
  # The reference was dead code (this file isn't import_config'd) but
  # also actively misleading. Removed 2026-05-07. If file-based log
  # archiving is needed in the future, add the dep first.

  config :prismatic_telemetry,
    # Enable Prometheus metrics in production
    prometheus: [
      port: 9568,
      path: "/metrics",
      format: :auto
    ],

    # Enable StatsD if configured
    statsd: [
      host: System.get_env("STATSD_HOST", "localhost"),
      port: String.to_integer(System.get_env("STATSD_PORT", "8125")),
      prefix: "prismatic"
    ]
end

# ============================================================================
# Telemetry Poller Configuration
# ============================================================================

# Phoenix telemetry configuration
config :phoenix, :json_library, Jason

# ============================================================================
# Integration with Other Apps
# ============================================================================

# Phoenix LiveDashboard integration
config :phoenix_live_dashboard,
  metrics: PrismaticTelemetry.Metrics

config :telemetry_poller,
  # Default polling interval
  default_period: 10_000,

  # VM measurements
  vm_measurements: [
    {PrismaticTelemetry.Application, :dispatch_vm_memory, []},
    {PrismaticTelemetry.Application, :dispatch_vm_system_counts, []},
    {PrismaticTelemetry.Application, :dispatch_vm_statistics, []}
  ],

  # Custom measurements
  custom_measurements: [
    {PrismaticTelemetry.Application, :dispatch_telemetry_stats, []},
    {PrismaticTelemetry.Application, :dispatch_health_check, []}
  ]

# Ecto telemetry
config :telemetry_ui,
  # Only enable telemetry UI in dev
  enabled: config_env() == :dev,
  metrics: PrismaticTelemetry.Metrics.all()

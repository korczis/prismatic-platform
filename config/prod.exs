import Config

# Enterprise asset optimization for production
# CRITICAL: Output format is IIFE (default) to match <script> tags in templates.
# Do NOT use --format=esm or --splitting as they require type="module" script tags.
# Output path is assets/js/ to match config.exs esbuild configuration.
config :esbuild,
  version: "0.25.4",
  prismatic_web: [
    args: ~w(
      js/app.js
      --bundle
      --target=es2022
      --outdir=../priv/static/assets
      --external:/fonts/*
      --external:/images/*
      --minify
      --tree-shaking=true
      --legal-comments=none
      --drop:console
      --drop:debugger
      --charset=utf8
      --define:process.env.NODE_ENV=\"production\"
    ),
    cd: Path.expand("../apps/prismatic_web/assets", __DIR__),
    env: %{"NODE_ENV" => "production"}
  ]

# Logger console format/metadata are inherited from `config/config.exs`
# via `Prismatic.Observability.Formatter` (mode :json in prod, selected
# at compile time via `Mix.env/0`). Do NOT re-define
# `config :logger, :console, format: ...` here — it would silently
# override the JSON formatter and break log aggregation.

# Enterprise logging configuration — purge debug and info logs at
# compile time for maximum performance. Production runs at :info but
# the compile-time purge means debug strings are erased entirely from
# beam output, removing eager-interpolation cost at hot callsites.
config :logger,
  level: :info,
  truncate: 8192,
  compile_time_purge_matching: [
    [level_lower_than: :info]
  ]

# Phoenix performance tuning
config :phoenix,
  # Disable logger in production for Phoenix internals
  logger: false,
  # Use Jason as JSON library (already configured, reinforced here)
  json_library: Jason

# Enterprise LiveView performance optimization
config :phoenix_live_view,
  # Disable expensive runtime checks in production
  enable_expensive_runtime_checks: false,
  # Disable debug annotations in production
  debug_heex_annotations: false,
  # Optimize socket serialization
  signing_salt: System.get_env("LIVE_VIEW_SIGNING_SALT") || "production_salt"

# Enterprise database configuration for production
# ARCHER SUPREME: Maximum performance database tuning
config :prismatic, Prismatic.Repo,
  # Connection pool optimized for enterprise load on Fly.io
  pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "20"),
  # Queue target: 50ms - if queries take longer, pool grows
  queue_target: 50,
  # Queue interval: 1s - check queue health every second
  queue_interval: 1000,
  # Statement timeout: 15s for regular queries
  timeout: 15_000,
  ownership_timeout: 60_000,
  # Enable prepared statements for query plan caching (20-40% faster)
  prepare: :named,
  # Disable stacktraces in production (significant perf improvement)
  stacktrace: false,
  # Disable SQL logging in production
  log: false,
  # Connection parameters tuned for performance
  parameters: [
    application_name: "prismatic_prod",
    # TCP keepalives to detect dead connections faster
    tcp_keepalives_idle: "300",
    tcp_keepalives_interval: "15",
    tcp_keepalives_count: "3",
    # Statement timeout at PG level (30s safety net)
    statement_timeout: "30000",
    # Disable synchronous commit for non-critical writes (2-5x faster writes)
    # Enable per-transaction for critical operations
    synchronous_commit: "off",
    # Work memory for complex queries
    work_mem: "16MB",
    # Maintenance work memory for VACUUM/CREATE INDEX
    maintenance_work_mem: "64MB"
  ]

# Transcendence Production Cache Configuration
config :prismatic, Prismatic.Transcendence.Cache,
  # ETS cache configuration for performance
  cache_enabled: true,
  # 5 minutes
  cache_ttl_ms: String.to_integer(System.get_env("TRANSCENDENCE_CACHE_TTL_MS") || "300000"),
  cache_max_size: String.to_integer(System.get_env("TRANSCENDENCE_CACHE_MAX_SIZE") || "1000"),
  # 10 minutes
  cache_cleanup_interval_ms: String.to_integer(System.get_env("TRANSCENDENCE_CACHE_CLEANUP_INTERVAL_MS") || "600000"),

  # Cache warming configuration
  cache_warming_enabled: true,
  # 30 minutes
  cache_warming_interval_ms: String.to_integer(System.get_env("TRANSCENDENCE_CACHE_WARMING_INTERVAL_MS") || "1800000")

# ============================================================================
# ARCHER SUPREME TRANSCENDENCE PRODUCTION CONFIGURATION
# ============================================================================
# MISSION: Delta-001 Phase 4 - Production Deployment Validation
# Authority: COSMIC CLEARANCE
# Purpose: Safety-validated autonomous evolution system production deployment

# Transcendence MetaEvolutionEngine Production Configuration
config :prismatic, Prismatic.Transcendence.MetaEvolutionEngine,
  # Production-grade performance settings
  # 5 minutes
  evolution_cycle_interval_ms: String.to_integer(System.get_env("META_EVOLUTION_CYCLE_INTERVAL_MS") || "300000"),
  max_concurrent_evolutions: String.to_integer(System.get_env("META_EVOLUTION_MAX_CONCURRENT") || "3"),
  # 2 minutes
  evolution_timeout_ms: String.to_integer(System.get_env("META_EVOLUTION_TIMEOUT_MS") || "120000"),

  # Safety configuration - NEVER compromise in production
  safety_validation_enabled: true,
  safety_threshold_percentage:
    (System.get_env("META_EVOLUTION_SAFETY_THRESHOLD") || "95.0") |> Float.parse() |> elem(0),
  emergency_shutdown_enabled: true,

  # Performance monitoring
  performance_tracking_enabled: true,
  telemetry_enabled: true,

  # Production logging
  log_level: String.to_atom(System.get_env("META_EVOLUTION_LOG_LEVEL") || "info")

# Transcendence Safety Bridge Production Configuration
config :prismatic, Prismatic.Transcendence.MetaEvolutionSafetyBridge,
  # Critical safety settings - Zero tolerance for safety violations
  # 5 seconds
  safety_assessment_interval_ms: String.to_integer(System.get_env("SAFETY_BRIDGE_ASSESSMENT_INTERVAL_MS") || "5000"),
  critical_safety_threshold: (System.get_env("SAFETY_BRIDGE_CRITICAL_THRESHOLD") || "90.0") |> Float.parse() |> elem(0),
  # 10 seconds
  emergency_containment_timeout_ms:
    String.to_integer(System.get_env("SAFETY_BRIDGE_CONTAINMENT_TIMEOUT_MS") || "10000"),

  # Safety validation strictness - Maximum in production
  validation_strictness: :maximum,
  require_safety_approval: true,
  auto_containment_enabled: true,

  # Safety monitoring and alerting
  safety_telemetry_enabled: true,
  safety_alert_enabled: true,
  safety_log_level: String.to_atom(System.get_env("SAFETY_BRIDGE_LOG_LEVEL") || "info")

# 1 week

# Transcendence Production Alerting Configuration
config :prismatic, Prismatic.Transcendence.Production.Alerting,
  # Alert processing configuration
  alert_processing_enabled: true,
  # 5 minutes
  alert_deduplication_window_ms: String.to_integer(System.get_env("TRANSCENDENCE_ALERT_DEDUP_WINDOW_MS") || "300000"),
  alert_grouping_enabled: true,
  # 1 minute
  alert_grouping_window_ms: String.to_integer(System.get_env("TRANSCENDENCE_ALERT_GROUPING_WINDOW_MS") || "60000"),

  # Escalation configuration
  escalation_enabled: true,
  escalation_levels: [
    %{
      level: :warning,
      # 5 minutes
      delay_ms: String.to_integer(System.get_env("TRANSCENDENCE_WARNING_ESCALATION_DELAY_MS") || "300000"),
      channels: ["slack"]
    },
    %{
      level: :critical,
      # 15 minutes
      delay_ms: String.to_integer(System.get_env("TRANSCENDENCE_CRITICAL_ESCALATION_DELAY_MS") || "900000"),
      channels: ["slack", "email", "sms"]
    },
    %{
      level: :emergency,
      # Immediate
      delay_ms: String.to_integer(System.get_env("TRANSCENDENCE_EMERGENCY_ESCALATION_DELAY_MS") || "0"),
      channels: ["slack", "email", "sms", "pagerduty"]
    }
  ],

  # Notification channels
  notification_channels: %{
    slack: %{
      enabled: System.get_env("TRANSCENDENCE_SLACK_ENABLED", "true") == "true",
      webhook_url: System.get_env("TRANSCENDENCE_SLACK_WEBHOOK_URL"),
      channel: System.get_env("TRANSCENDENCE_SLACK_CHANNEL") || "#transcendence-alerts"
    },
    email: %{
      enabled: System.get_env("TRANSCENDENCE_EMAIL_ENABLED", "true") == "true",
      smtp_config: %{
        relay: System.get_env("TRANSCENDENCE_SMTP_RELAY"),
        username: System.get_env("TRANSCENDENCE_SMTP_USERNAME"),
        password: System.get_env("TRANSCENDENCE_SMTP_PASSWORD"),
        port: String.to_integer(System.get_env("TRANSCENDENCE_SMTP_PORT") || "587")
      },
      recipients: String.split(System.get_env("TRANSCENDENCE_EMAIL_RECIPIENTS") || "", ",")
    },
    sms: %{
      enabled: System.get_env("TRANSCENDENCE_SMS_ENABLED", "false") == "true",
      provider: System.get_env("TRANSCENDENCE_SMS_PROVIDER") || "twilio",
      account_sid: System.get_env("TRANSCENDENCE_SMS_ACCOUNT_SID"),
      auth_token: System.get_env("TRANSCENDENCE_SMS_AUTH_TOKEN"),
      from_number: System.get_env("TRANSCENDENCE_SMS_FROM_NUMBER"),
      recipients: String.split(System.get_env("TRANSCENDENCE_SMS_RECIPIENTS") || "", ",")
    },
    pagerduty: %{
      enabled: System.get_env("TRANSCENDENCE_PAGERDUTY_ENABLED", "false") == "true",
      service_key: System.get_env("TRANSCENDENCE_PAGERDUTY_SERVICE_KEY"),
      api_url: System.get_env("TRANSCENDENCE_PAGERDUTY_API_URL") || "https://events.pagerduty.com/v2/enqueue"
    }
  }

# Transcendence Production Benchmarking Configuration
config :prismatic, Prismatic.Transcendence.Production.Benchmarking,
  # Benchmarking execution configuration
  benchmarking_enabled: System.get_env("TRANSCENDENCE_BENCHMARKING_ENABLED", "true") == "true",
  # Daily at 2 AM
  benchmark_schedule_cron: System.get_env("TRANSCENDENCE_BENCHMARK_SCHEDULE_CRON") || "0 2 * * *",

  # Performance thresholds for production validation
  performance_thresholds: %{
    meta_evolution_engine: %{
      max_execution_time_ms: String.to_integer(System.get_env("META_EVOLUTION_MAX_EXECUTION_TIME_MS") || "5000"),
      max_memory_usage_mb:
        (System.get_env("META_EVOLUTION_MAX_MEMORY_USAGE_MB") || "100.0") |> Float.parse() |> elem(0),
      min_throughput_ops_sec:
        (System.get_env("META_EVOLUTION_MIN_THROUGHPUT_OPS_SEC") || "10.0") |> Float.parse() |> elem(0)
    },
    meta_evolution_safety_bridge: %{
      max_execution_time_ms: String.to_integer(System.get_env("SAFETY_BRIDGE_MAX_EXECUTION_TIME_MS") || "150"),
      max_memory_usage_mb: (System.get_env("SAFETY_BRIDGE_MAX_MEMORY_USAGE_MB") || "50.0") |> Float.parse() |> elem(0),
      min_throughput_ops_sec:
        (System.get_env("SAFETY_BRIDGE_MIN_THROUGHPUT_OPS_SEC") || "50.0") |> Float.parse() |> elem(0)
    },
    safety_coordinator: %{
      max_execution_time_ms: String.to_integer(System.get_env("SAFETY_COORDINATOR_MAX_EXECUTION_TIME_MS") || "100"),
      max_memory_usage_mb:
        (System.get_env("SAFETY_COORDINATOR_MAX_MEMORY_USAGE_MB") || "30.0") |> Float.parse() |> elem(0),
      min_throughput_ops_sec:
        (System.get_env("SAFETY_COORDINATOR_MIN_THROUGHPUT_OPS_SEC") || "100.0") |> Float.parse() |> elem(0)
    },
    orchestrator: %{
      max_execution_time_ms: String.to_integer(System.get_env("ORCHESTRATOR_MAX_EXECUTION_TIME_MS") || "10000"),
      max_memory_usage_mb: (System.get_env("ORCHESTRATOR_MAX_MEMORY_USAGE_MB") || "150.0") |> Float.parse() |> elem(0),
      min_throughput_ops_sec:
        (System.get_env("ORCHESTRATOR_MIN_THROUGHPUT_OPS_SEC") || "5.0") |> Float.parse() |> elem(0)
    }
  },

  # Load testing configuration
  load_test_config: %{
    baseline_users: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_BASELINE_USERS") || "10"),
    peak_users: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_PEAK_USERS") || "50"),
    stress_users: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_STRESS_USERS") || "100"),
    endurance_users: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_ENDURANCE_USERS") || "25"),
    # 30 minutes
    endurance_duration_ms: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_ENDURANCE_DURATION_MS") || "1800000"),
    # 1 minute
    ramp_up_duration_ms: String.to_integer(System.get_env("TRANSCENDENCE_LOAD_RAMP_UP_DURATION_MS") || "60000")
  },

  # Regression detection configuration
  regression_detection_enabled: true,
  regression_threshold_percentage:
    (System.get_env("TRANSCENDENCE_REGRESSION_THRESHOLD") || "10.0") |> Float.parse() |> elem(0),
  baseline_retention_days: String.to_integer(System.get_env("TRANSCENDENCE_BASELINE_RETENTION_DAYS") || "90"),

  # Benchmark reporting
  benchmark_reporting_enabled: true,
  benchmark_report_recipients: String.split(System.get_env("TRANSCENDENCE_BENCHMARK_REPORT_RECIPIENTS") || "", ","),
  benchmark_metrics_retention_days:
    String.to_integer(System.get_env("TRANSCENDENCE_BENCHMARK_METRICS_RETENTION_DAYS") || "180")

# Transcendence Production Deployment Configuration
config :prismatic, Prismatic.Transcendence.Production.Deployment,
  # Deployment strategy configuration
  default_strategy: String.to_atom(System.get_env("TRANSCENDENCE_DEPLOYMENT_STRATEGY") || "rolling_update"),

  # Strategy-specific configuration
  strategy_config: %{
    rolling_update: %{
      batch_size_percentage: String.to_integer(System.get_env("TRANSCENDENCE_ROLLING_BATCH_SIZE") || "25"),
      # 30 seconds
      batch_delay_ms: String.to_integer(System.get_env("TRANSCENDENCE_ROLLING_BATCH_DELAY_MS") || "30000"),
      rollback_threshold:
        (System.get_env("TRANSCENDENCE_ROLLING_ROLLBACK_THRESHOLD") || "0.95") |> Float.parse() |> elem(0),
      max_concurrent_updates: String.to_integer(System.get_env("TRANSCENDENCE_ROLLING_MAX_CONCURRENT") || "2")
    },
    blue_green: %{
      # 2 minutes
      environment_warmup_ms: String.to_integer(System.get_env("TRANSCENDENCE_BG_WARMUP_MS") || "120000"),
      # 10 seconds
      traffic_switch_duration_ms: String.to_integer(System.get_env("TRANSCENDENCE_BG_SWITCH_DURATION_MS") || "10000"),
      rollback_threshold: (System.get_env("TRANSCENDENCE_BG_ROLLBACK_THRESHOLD") || "0.98") |> Float.parse() |> elem(0),
      # 5 minutes
      validation_duration_ms: String.to_integer(System.get_env("TRANSCENDENCE_BG_VALIDATION_DURATION_MS") || "300000")
    },
    canary_release: %{
      initial_traffic_percentage: String.to_integer(System.get_env("TRANSCENDENCE_CANARY_INITIAL_TRAFFIC") || "5"),
      increment_percentage: String.to_integer(System.get_env("TRANSCENDENCE_CANARY_INCREMENT") || "10"),
      # 5 minutes
      increment_delay_ms: String.to_integer(System.get_env("TRANSCENDENCE_CANARY_INCREMENT_DELAY_MS") || "300000"),
      rollback_threshold:
        (System.get_env("TRANSCENDENCE_CANARY_ROLLBACK_THRESHOLD") || "0.99") |> Float.parse() |> elem(0),
      # 10 minutes
      observation_window_ms: String.to_integer(System.get_env("TRANSCENDENCE_CANARY_OBSERVATION_WINDOW_MS") || "600000")
    }
  },

  # Health check configuration for deployments
  health_check_config: %{
    enabled: true,
    endpoint: System.get_env("TRANSCENDENCE_HEALTH_CHECK_ENDPOINT") || "/health/transcendence",
    # 10 seconds
    timeout_ms: String.to_integer(System.get_env("TRANSCENDENCE_HEALTH_CHECK_TIMEOUT_MS") || "10000"),
    # 5 seconds
    interval_ms: String.to_integer(System.get_env("TRANSCENDENCE_HEALTH_CHECK_INTERVAL_MS") || "5000"),
    success_threshold: String.to_integer(System.get_env("TRANSCENDENCE_HEALTH_CHECK_SUCCESS_THRESHOLD") || "3"),
    failure_threshold: String.to_integer(System.get_env("TRANSCENDENCE_HEALTH_CHECK_FAILURE_THRESHOLD") || "3")
  },

  # Rollback configuration
  automatic_rollback_enabled: System.get_env("TRANSCENDENCE_AUTO_ROLLBACK_ENABLED", "true") == "true",
  # 5 minutes
  rollback_timeout_ms: String.to_integer(System.get_env("TRANSCENDENCE_ROLLBACK_TIMEOUT_MS") || "300000"),

  # Deployment logging and monitoring
  deployment_logging_enabled: true,
  deployment_telemetry_enabled: true,
  deployment_metrics_retention_days:
    String.to_integer(System.get_env("TRANSCENDENCE_DEPLOYMENT_METRICS_RETENTION_DAYS") || "30")

# Transcendence Production Monitoring Configuration
config :prismatic, Prismatic.Transcendence.Production.Monitoring,
  # Real-time monitoring configuration
  # 5 seconds
  monitoring_interval_ms: String.to_integer(System.get_env("TRANSCENDENCE_MONITORING_INTERVAL_MS") || "5000"),
  health_check_enabled: true,
  metrics_collection_enabled: true,

  # Component monitoring thresholds
  component_health_thresholds: %{
    meta_evolution_engine: %{
      cpu_threshold: (System.get_env("META_EVOLUTION_CPU_THRESHOLD") || "80.0") |> Float.parse() |> elem(0),
      memory_threshold_mb: String.to_integer(System.get_env("META_EVOLUTION_MEMORY_THRESHOLD_MB") || "512"),
      response_time_threshold_ms: String.to_integer(System.get_env("META_EVOLUTION_RESPONSE_THRESHOLD_MS") || "5000")
    },
    meta_evolution_safety_bridge: %{
      cpu_threshold: (System.get_env("SAFETY_BRIDGE_CPU_THRESHOLD") || "70.0") |> Float.parse() |> elem(0),
      memory_threshold_mb: String.to_integer(System.get_env("SAFETY_BRIDGE_MEMORY_THRESHOLD_MB") || "256"),
      response_time_threshold_ms: String.to_integer(System.get_env("SAFETY_BRIDGE_RESPONSE_THRESHOLD_MS") || "1000")
    }
  },

  # Alert configuration
  alert_enabled: true,
  alert_channels: String.split(System.get_env("TRANSCENDENCE_ALERT_CHANNELS") || "slack,email", ","),

  # Telemetry configuration
  telemetry_enabled: true,
  metrics_retention_hours: String.to_integer(System.get_env("TRANSCENDENCE_METRICS_RETENTION_HOURS") || "168")

## Prismatic.Transcendence.Repo config removed 2026-03-29:
## Module does not exist. Config was ghost (no backing Ecto.Repo module).
## If Transcendence needs its own pool, create the module first.

# KuzuDB Configuration - EMERGENCY FIX (2025-12-03)
# Disable KuzuDB in production due to GLIBC 2.38 dependency conflict
# The kuzu_nif NIF library requires GLIBC 2.38 but Debian bookworm-slim provides 2.36
# This causes immediate application crash: "version `GLIBC_2.38' not found"
# Solution: Disable the app until infrastructure is upgraded or KuzuDB is made truly optional
config :prismatic, :disabled_apps, [:prismatic_storage_kuzudb]

# ============================================================================
# EPISTEMIC ASSERTIONS - PRODUCTION (SAMPLED MODE)
# ============================================================================
# HAWKEYE Epistemic Hardening - Phase 2.5
# Sampled mode for minimal performance impact with monitoring coverage
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # Only check sampled requests
  mode: :sampled,
  # 1% of requests (adjustable via env var)
  sample_rate: 0.01

# Enterprise-scale production configuration
# ARCHER SUPREME: Maximum performance HTTP + WebSocket tuning
# Static files manifest generated by `mix assets.deploy`
config :prismatic_web, PrismaticWeb.Endpoint,
  # NOTE: url, check_origin, secret_key_base, and live_view signing_salt are
  # all set at runtime in config/runtime.exs based on PHX_HOST, FLY_APP_NAME,
  # SECRET_KEY_BASE, and LIVE_VIEW_SIGNING_SALT env vars (with fail-fast on
  # missing secrets). Compile-time values here would otherwise be evaluated
  # at build time, capturing whatever env vars existed during the build.
  cache_static_manifest: "priv/static/cache_manifest.json",
  server: true,
  # Bandit HTTP server performance tuning
  http: [
    # HTTP/2 options
    http_2_options: [
      default_local_settings: [
        max_concurrent_streams: 250,
        initial_window_size: 1_048_576,
        max_frame_size: 65_536
      ]
    ],
    # HTTP/1 options
    http_1_options: [
      # Max requests per keepalive connection
      max_requests: 10_000,
      # Max header length (32KB)
      max_header_length: 32_768
    ],
    # Thousand island (transport layer) options
    thousand_island_options: [
      # Number of acceptor processes
      num_acceptors: 100,
      # Max concurrent connections
      num_connections: 50_000,
      # Read timeout (30s)
      read_timeout: 30_000
    ]
  ]

# LiveView signing salt is mandated at runtime via runtime.exs
# (LIVE_VIEW_SIGNING_SALT env var, fail-fast on missing).
# Intentionally NOT defined here to avoid silent fallbacks if runtime.exs
# evaluation is ever bypassed.

# Account lockout configuration - production security settings
config :prismatic_web, :account_lockout,
  # Maximum failed login attempts before lockout (env: ACCOUNT_LOCKOUT_MAX_ATTEMPTS)
  max_attempts: String.to_integer(System.get_env("ACCOUNT_LOCKOUT_MAX_ATTEMPTS") || "5"),
  # Lockout duration in minutes (env: ACCOUNT_LOCKOUT_DURATION_MINUTES)
  lockout_duration_minutes: String.to_integer(System.get_env("ACCOUNT_LOCKOUT_DURATION_MINUTES") || "60"),
  # Time window for counting failed attempts in hours (env: ACCOUNT_LOCKOUT_WINDOW_HOURS)
  attempt_window_hours: String.to_integer(System.get_env("ACCOUNT_LOCKOUT_WINDOW_HOURS") || "24"),
  # Enable exponential backoff for repeat offenders (env: ACCOUNT_LOCKOUT_EXPONENTIAL_BACKOFF)
  exponential_backoff: System.get_env("ACCOUNT_LOCKOUT_EXPONENTIAL_BACKOFF", "true") == "true"

# Enterprise caching configuration - ARCHER SUPREME Maximum Caching
config :prismatic_web, :caching,
  # Aggressive caching for fingerprinted static content (1 year, immutable)
  static_cache_control: "public, max-age=31536000, immutable",
  # Non-fingerprinted static content (1 hour with revalidation)
  etag_cache_control: "public, max-age=3600, must-revalidate",
  # API response caching (5 minutes)
  api_cache_ttl: 300,
  # Page fragment caching (10 minutes)
  fragment_cache_ttl: 600,
  # LiveView static rendering cache (30 minutes)
  liveview_static_ttl: 1800

# Enterprise metrics and alerting
config :prismatic_web, :monitoring,
  # Enable comprehensive metrics collection
  enable_metrics: true,
  # Performance alerting thresholds
  alert_thresholds: %{
    # 2 seconds
    response_time_p95: 2000,
    # 1%
    error_rate: 0.01,
    # 85%
    memory_usage: 0.85,
    # 80%
    cpu_usage: 0.80
  }

# Enterprise rate limiting configuration
config :prismatic_web, :rate_limiting,
  enabled: true,
  # High limit for enterprise users
  requests_per_minute: 5_000,
  burst_allowance: 500,
  # Whitelist for internal services
  whitelist: [
    "127.0.0.1",
    # Fly.io internal network
    "172.16.0.0/12"
  ]

# Enterprise security configuration
config :prismatic_web, :security,
  # CSRF protection
  # 24 hours
  csrf_token_max_age: 86_400,
  # Session security
  # 8 hours
  session_max_age: 28_800,
  # CSP is enforced via PrismaticWeb.Plugs.SecurityHeaders (hardcoded)
  # See apps/prismatic_web/lib/prismatic_web/plugs/security_headers.ex
  csp_enabled: true

# Configures Swoosh API Client for enterprise email
config :swoosh,
  api_client: Swoosh.ApiClient.Req,
  local: false

config :tailwind,
  version: "3.4.13",
  # See config/config.exs for the full rationale on why this writes
  # `app.tailwind.css` rather than `app.css` (esbuild + monaco-editor
  # CSS auto-extraction collision).
  prismatic_web: [
    args: ~w(
      --config=assets/tailwind.config.js
      --input=assets/css/app.css
      --output=priv/static/assets/app.tailwind.css
      --minify
      --no-autoprefixer
    ),
    cd: Path.expand("../apps/prismatic_web", __DIR__)
  ]

# Enterprise performance monitoring
# ARCHER SUPREME: Reduced polling frequency in production for lower overhead
config :telemetry_poller,
  measurements: [
    # VM measurements for scheduler utilization, memory, etc.
    {PrismaticWeb.Telemetry, :vm_measurements, []},
    # Database measurements for pool health
    {PrismaticWeb.Telemetry, :database_measurements, []}
  ],
  # 15 seconds for production (reduced CPU overhead vs 10s)
  period: 15_000

# Intelligence Fusion Production Configuration
import_config "intelligence_fusion_prod.exs"

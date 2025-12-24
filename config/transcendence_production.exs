import Config

# ============================================================================
# TRANSCENDENCE PRODUCTION CONFIGURATION
# ARCHER SUPREME Mission Delta-001 Phase 4
# ============================================================================
# Production-grade configuration for Transcendence system deployment
# Integrates: Safety Systems, Evolution Engine, Orchestration, Monitoring
#
# Last Updated: 2025-12-23
# Authority: ARCHER SUPREME - COSMIC CLEARANCE
# ============================================================================

# Environment validation
is_prod =
  try do
    Config.config_env() == :prod
  rescue
    _ -> true
  end

if is_prod do
  # ============================================================================
  # CORE TRANSCENDENCE CONFIGURATION
  # ============================================================================

  config :prismatic, Prismatic.Transcendence,
    # Enable transcendence system in production
    enabled: String.to_atom(System.get_env("TRANSCENDENCE_ENABLED", "true")),

    # Quality floor enforcement (100/100 requirement)
    quality_floor: %{
      enabled: true,
      minimum_score: String.to_integer(System.get_env("QUALITY_FLOOR_MINIMUM", "100")),
      enforcement_mode: String.to_atom(System.get_env("QUALITY_FLOOR_MODE", "strict")),
      grace_period_ms: String.to_integer(System.get_env("QUALITY_GRACE_PERIOD_MS", "0"))
    },

    # Emergency response configuration
    emergency_response: %{
      enabled: true,
      max_response_time_ms: String.to_integer(System.get_env("EMERGENCY_RESPONSE_TIME_MS", "100")),
      rollback_strategy: String.to_atom(System.get_env("EMERGENCY_ROLLBACK_STRATEGY", "immediate")),
      notification_channels: String.split(System.get_env("EMERGENCY_NOTIFICATION_CHANNELS", "slack,pagerduty,dashboard"), ",")
    },

    # Safety coordinator configuration
    safety_coordinator: %{
      enabled: true,
      authority_level: String.to_atom(System.get_env("SAFETY_AUTHORITY_LEVEL", "supreme")),
      auto_intervention: String.to_atom(System.get_env("SAFETY_AUTO_INTERVENTION", "true")),
      validation_interval_ms: String.to_integer(System.get_env("SAFETY_VALIDATION_INTERVAL_MS", "30000"))
    },

    # Emergence containment configuration
    emergence_containment: %{
      enabled: true,
      containment_strategy: String.to_atom(System.get_env("EMERGENCE_CONTAINMENT_STRATEGY", "aggressive")),
      boundary_enforcement: String.to_atom(System.get_env("EMERGENCE_BOUNDARY_ENFORCEMENT", "strict")),
      monitoring_interval_ms: String.to_integer(System.get_env("EMERGENCE_MONITORING_INTERVAL_MS", "10000"))
    }

  # ============================================================================
  # PRODUCTION MONITORING CONFIGURATION
  # ============================================================================

  config :prismatic, Prismatic.Transcendence.Production.Monitoring,
    enabled: true,
    health_check_interval: String.to_integer(System.get_env("MONITORING_HEALTH_CHECK_INTERVAL_MS", "30000")),
    metrics_collection_interval: String.to_integer(System.get_env("MONITORING_METRICS_INTERVAL_MS", "5000")),
    alert_evaluation_interval: String.to_integer(System.get_env("MONITORING_ALERT_INTERVAL_MS", "10000")),

    # Alert thresholds
    alert_thresholds: %{
      quality_floor_critical: String.to_integer(System.get_env("ALERT_QUALITY_CRITICAL", "95")),
      quality_floor_warning: String.to_integer(System.get_env("ALERT_QUALITY_WARNING", "98")),
      emergency_response_slow_ms: String.to_integer(System.get_env("ALERT_EMERGENCY_SLOW_MS", "15")),
      cpu_usage_warning: String.to_float(System.get_env("ALERT_CPU_WARNING", "80.0")),
      memory_usage_warning: String.to_float(System.get_env("ALERT_MEMORY_WARNING", "85.0"))
    },

    # External integrations
    external_integrations: %{
      datadog: %{
        enabled: System.get_env("DATADOG_ENABLED") == "true",
        api_key: System.get_env("DATADOG_API_KEY"),
        app_key: System.get_env("DATADOG_APP_KEY")
      },
      prometheus: %{
        enabled: System.get_env("PROMETHEUS_ENABLED") == "true",
        port: String.to_integer(System.get_env("PROMETHEUS_PORT", "9568"))
      },
      grafana: %{
        enabled: System.get_env("GRAFANA_ENABLED") == "true",
        url: System.get_env("GRAFANA_URL")
      }
    }

  # ============================================================================
  # PRODUCTION ALERTING CONFIGURATION
  # ============================================================================

  config :prismatic, Prismatic.Transcendence.Production.Alerting,
    enabled: true,

    # Notification channels
    slack: %{
      enabled: System.get_env("SLACK_ALERTS_ENABLED") == "true",
      webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
      channel: System.get_env("SLACK_ALERT_CHANNEL", "#transcendence-alerts"),
      username: System.get_env("SLACK_USERNAME", "Transcendence Monitor")
    },

    email: %{
      enabled: System.get_env("EMAIL_ALERTS_ENABLED") == "true",
      smtp: %{
        host: System.get_env("ALERT_SMTP_HOST", "smtp.gmail.com"),
        port: String.to_integer(System.get_env("ALERT_SMTP_PORT", "587")),
        username: System.get_env("ALERT_SMTP_USERNAME"),
        password: System.get_env("ALERT_SMTP_PASSWORD")
      },
      recipients: String.split(System.get_env("ALERT_EMAIL_RECIPIENTS", ""), ",")
    },

    sms: %{
      enabled: System.get_env("SMS_ALERTS_ENABLED") == "true",
      provider: String.to_atom(System.get_env("SMS_PROVIDER", "twilio")),
      account_sid: System.get_env("TWILIO_ACCOUNT_SID"),
      auth_token: System.get_env("TWILIO_AUTH_TOKEN"),
      from_number: System.get_env("TWILIO_FROM_NUMBER"),
      phone_numbers: String.split(System.get_env("ALERT_SMS_NUMBERS", ""), ",")
    },

    pagerduty: %{
      enabled: System.get_env("PAGERDUTY_ENABLED") == "true",
      api_key: System.get_env("PAGERDUTY_API_KEY"),
      routing_key: System.get_env("PAGERDUTY_ROUTING_KEY"),
      service_id: System.get_env("PAGERDUTY_SERVICE_ID")
    },

    # Escalation policies
    escalation_policies: %{
      emergency: [
        %{delay_seconds: 0, channels: [:slack, :sms, :pagerduty, :dashboard]},
        %{delay_seconds: 60, channels: [:email]},
        %{delay_seconds: 300, channels: [:management_email]}
      ],
      critical: [
        %{delay_seconds: 0, channels: [:slack, :pagerduty, :dashboard]},
        %{delay_seconds: 300, channels: [:email, :sms]},
        %{delay_seconds: 900, channels: [:management_email]}
      ],
      warning: [
        %{delay_seconds: 0, channels: [:slack, :dashboard]},
        %{delay_seconds: 1800, channels: [:email]}
      ],
      info: [
        %{delay_seconds: 0, channels: [:dashboard]}
      ]
    },

    # Maintenance mode configuration
    maintenance_mode: %{
      enabled: System.get_env("MAINTENANCE_MODE_ENABLED") == "true",
      suppress_warnings: String.to_atom(System.get_env("MAINTENANCE_SUPPRESS_WARNINGS", "true")),
      suppress_info: String.to_atom(System.get_env("MAINTENANCE_SUPPRESS_INFO", "true"))
    }

  # ============================================================================
  # PRODUCTION DEPLOYMENT CONFIGURATION
  # ============================================================================

  config :prismatic, Prismatic.Transcendence.Production.Deployment,
    enabled: true,

    # Default deployment strategy
    default_strategy: String.to_atom(System.get_env("DEPLOYMENT_STRATEGY", "blue_green")),

    # Rolling update configuration
    rolling_update: %{
      batch_size_percentage: String.to_integer(System.get_env("ROLLING_BATCH_SIZE_PCT", "25")),
      batch_delay_ms: String.to_integer(System.get_env("ROLLING_BATCH_DELAY_MS", "30000")),
      health_check_timeout_ms: String.to_integer(System.get_env("ROLLING_HEALTH_TIMEOUT_MS", "60000")),
      rollback_threshold: String.to_float(System.get_env("ROLLING_ROLLBACK_THRESHOLD", "0.95"))
    },

    # Blue-green deployment configuration
    blue_green: %{
      environment_warmup_ms: String.to_integer(System.get_env("BLUE_GREEN_WARMUP_MS", "120000")),
      traffic_switch_duration_ms: String.to_integer(System.get_env("BLUE_GREEN_SWITCH_MS", "10000")),
      validation_duration_ms: String.to_integer(System.get_env("BLUE_GREEN_VALIDATION_MS", "300000")),
      rollback_threshold: String.to_float(System.get_env("BLUE_GREEN_ROLLBACK_THRESHOLD", "0.98"))
    },

    # Canary release configuration
    canary_release: %{
      initial_traffic_percentage: String.to_integer(System.get_env("CANARY_INITIAL_PCT", "5")),
      increment_percentage: String.to_integer(System.get_env("CANARY_INCREMENT_PCT", "10")),
      increment_delay_ms: String.to_integer(System.get_env("CANARY_INCREMENT_DELAY_MS", "180000")),
      max_traffic_percentage: String.to_integer(System.get_env("CANARY_MAX_PCT", "50")),
      rollback_threshold: String.to_float(System.get_env("CANARY_ROLLBACK_THRESHOLD", "0.99"))
    },

    # Health validation configuration
    health_validation: %{
      pre_deployment: String.to_atom(System.get_env("HEALTH_PRE_DEPLOYMENT", "true")),
      post_deployment: String.to_atom(System.get_env("HEALTH_POST_DEPLOYMENT", "true")),
      continuous: String.to_atom(System.get_env("HEALTH_CONTINUOUS", "true")),
      timeout_ms: String.to_integer(System.get_env("HEALTH_TIMEOUT_MS", "30000"))
    }

  # ============================================================================
  # TELEMETRY AND METRICS CONFIGURATION
  # ============================================================================

  config :prismatic, :transcendence_telemetry,
    enabled: true,

    # Metric collection
    metrics: %{
      quality_score: true,
      emergency_response_time: true,
      deployment_performance: true,
      system_health: true,
      component_status: true
    },

    # Telemetry reporters
    reporters: %{
      console: String.to_atom(System.get_env("TELEMETRY_CONSOLE", "true")),
      file: String.to_atom(System.get_env("TELEMETRY_FILE", "true")),
      prometheus: String.to_atom(System.get_env("TELEMETRY_PROMETHEUS", "true")),
      datadog: String.to_atom(System.get_env("TELEMETRY_DATADOG", "false"))
    },

    # Reporting intervals
    intervals: %{
      metrics_collection_ms: String.to_integer(System.get_env("TELEMETRY_COLLECTION_MS", "5000")),
      health_check_ms: String.to_integer(System.get_env("TELEMETRY_HEALTH_CHECK_MS", "30000")),
      report_aggregation_ms: String.to_integer(System.get_env("TELEMETRY_AGGREGATION_MS", "60000"))
    }

  # ============================================================================
  # INFRASTRUCTURE INTEGRATION
  # ============================================================================

  config :prismatic, :transcendence_infrastructure,
    # Load balancer configuration
    load_balancer: %{
      type: String.to_atom(System.get_env("LB_TYPE", "fly_io")),
      health_check_path: System.get_env("LB_HEALTH_CHECK_PATH", "/api/health"),
      health_check_interval_s: String.to_integer(System.get_env("LB_HEALTH_CHECK_INTERVAL_S", "10")),
      timeout_s: String.to_integer(System.get_env("LB_TIMEOUT_S", "30"))
    },

    # Database configuration
    database: %{
      pool_size: String.to_integer(System.get_env("TRANSCENDENCE_DB_POOL_SIZE", "10")),
      queue_target: String.to_integer(System.get_env("TRANSCENDENCE_DB_QUEUE_TARGET", "50")),
      timeout: String.to_integer(System.get_env("TRANSCENDENCE_DB_TIMEOUT", "15000"))
    },

    # Redis configuration for state management
    redis: %{
      enabled: String.to_atom(System.get_env("TRANSCENDENCE_REDIS_ENABLED", "true")),
      host: System.get_env("TRANSCENDENCE_REDIS_HOST", "localhost"),
      port: String.to_integer(System.get_env("TRANSCENDENCE_REDIS_PORT", "6379")),
      database: String.to_integer(System.get_env("TRANSCENDENCE_REDIS_DB", "3")),
      pool_size: String.to_integer(System.get_env("TRANSCENDENCE_REDIS_POOL_SIZE", "10"))
    }

  # ============================================================================
  # SECURITY CONFIGURATION
  # ============================================================================

  config :prismatic, :transcendence_security,
    # API authentication
    api_authentication: %{
      enabled: String.to_atom(System.get_env("TRANSCENDENCE_AUTH_ENABLED", "true")),
      api_key: System.get_env("TRANSCENDENCE_API_KEY"),
      require_ssl: String.to_atom(System.get_env("TRANSCENDENCE_REQUIRE_SSL", "true"))
    },

    # Rate limiting
    rate_limiting: %{
      enabled: String.to_atom(System.get_env("TRANSCENDENCE_RATE_LIMIT_ENABLED", "true")),
      requests_per_minute: String.to_integer(System.get_env("TRANSCENDENCE_RATE_LIMIT_RPM", "1000")),
      burst_allowance: String.to_integer(System.get_env("TRANSCENDENCE_RATE_LIMIT_BURST", "100"))
    },

    # Encryption
    encryption: %{
      enabled: String.to_atom(System.get_env("TRANSCENDENCE_ENCRYPTION_ENABLED", "true")),
      algorithm: String.to_atom(System.get_env("TRANSCENDENCE_ENCRYPTION_ALGO", "aes_256_gcm")),
      key_rotation_days: String.to_integer(System.get_env("TRANSCENDENCE_KEY_ROTATION_DAYS", "90"))
    }

  # ============================================================================
  # LOGGING CONFIGURATION
  # ============================================================================

  config :logger, :transcendence,
    level: String.to_atom(System.get_env("TRANSCENDENCE_LOG_LEVEL", "info")),
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id, :component, :deployment_id, :run_id],

    # Production logging backends
    backends: [
      :console,
      {LoggerFileBackend, :transcendence_file}
    ]

  config :logger, :transcendence_file,
    path: System.get_env("TRANSCENDENCE_LOG_PATH", "/var/log/prismatic/transcendence.log"),
    level: String.to_atom(System.get_env("TRANSCENDENCE_FILE_LOG_LEVEL", "info")),
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id, :component, :deployment_id, :run_id]

else
  # Development/Test environment - use defaults
  config :prismatic, Prismatic.Transcendence,
    enabled: true,
    quality_floor: %{enabled: true, minimum_score: 100, enforcement_mode: :strict},
    emergency_response: %{enabled: true, max_response_time_ms: 100},
    safety_coordinator: %{enabled: true, authority_level: :supreme}

  config :prismatic, Prismatic.Transcendence.Production.Monitoring,
    enabled: false

  config :prismatic, Prismatic.Transcendence.Production.Alerting,
    enabled: false

  config :prismatic, Prismatic.Transcendence.Production.Deployment,
    enabled: false
end

# ============================================================================
# ENVIRONMENT VARIABLE DOCUMENTATION
# ============================================================================
#
# Core Transcendence:
#   TRANSCENDENCE_ENABLED             - Enable/disable transcendence system (default: true)
#   QUALITY_FLOOR_MINIMUM             - Minimum quality score (default: 100)
#   QUALITY_FLOOR_MODE                - Enforcement mode: strict|permissive (default: strict)
#   EMERGENCY_RESPONSE_TIME_MS        - Max emergency response time (default: 100)
#   SAFETY_AUTHORITY_LEVEL            - Safety authority: supreme|high|medium (default: supreme)
#
# Monitoring:
#   MONITORING_HEALTH_CHECK_INTERVAL_MS    - Health check interval (default: 30000)
#   MONITORING_METRICS_INTERVAL_MS         - Metrics collection interval (default: 5000)
#   ALERT_QUALITY_CRITICAL                 - Critical quality threshold (default: 95)
#   ALERT_QUALITY_WARNING                  - Warning quality threshold (default: 98)
#
# Alerting:
#   SLACK_ALERTS_ENABLED              - Enable Slack alerts (default: false)
#   SLACK_WEBHOOK_URL                 - Slack webhook URL
#   EMAIL_ALERTS_ENABLED              - Enable email alerts (default: false)
#   ALERT_EMAIL_RECIPIENTS            - Comma-separated email list
#   PAGERDUTY_ENABLED                 - Enable PagerDuty (default: false)
#   PAGERDUTY_ROUTING_KEY             - PagerDuty routing key
#
# Deployment:
#   DEPLOYMENT_STRATEGY               - Strategy: rolling_update|blue_green|canary_release (default: blue_green)
#   ROLLING_BATCH_SIZE_PCT            - Rolling update batch size % (default: 25)
#   BLUE_GREEN_WARMUP_MS              - Blue-green warmup time (default: 120000)
#   CANARY_INITIAL_PCT                - Canary initial traffic % (default: 5)
#
# Infrastructure:
#   LB_TYPE                           - Load balancer type: fly_io|aws|nginx (default: fly_io)
#   LB_HEALTH_CHECK_PATH              - Health check endpoint (default: /api/health)
#   TRANSCENDENCE_REDIS_ENABLED       - Enable Redis state management (default: true)
#   TRANSCENDENCE_REDIS_HOST          - Redis host (default: localhost)
#
# Security:
#   TRANSCENDENCE_AUTH_ENABLED        - Enable API authentication (default: true)
#   TRANSCENDENCE_API_KEY             - API key for authentication
#   TRANSCENDENCE_RATE_LIMIT_RPM      - Rate limit requests/minute (default: 1000)
#
# Logging:
#   TRANSCENDENCE_LOG_LEVEL           - Log level: debug|info|warning|error (default: info)
#   TRANSCENDENCE_LOG_PATH            - Log file path (default: /var/log/prismatic/transcendence.log)
#
# ============================================================================

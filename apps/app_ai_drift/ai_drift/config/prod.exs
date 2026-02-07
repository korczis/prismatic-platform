import Config

# Production configuration for AI Drift
config :ai_drift,
  # High performance settings
  max_batch_size: 5000,
  batch_timeout_ms: 50,

  # Detection thresholds
  detection_threshold: 0.95,
  min_samples: 100,
  window_size: 10_000,

  # Risk scoring
  risk_decay_factor: 0.98,
  # 2 hours
  accumulation_window: 7_200_000,

  # Performance
  parallel_processing: true,
  max_workers: System.schedulers_online() * 2,

  # Security
  encryption_enabled: true,
  audit_logging: true,

  # Monitoring
  telemetry_enabled: true,
  metrics_export_interval: 30_000,

  # Database
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 1000,

  # Circuit breakers
  circuit_breaker: [
    failure_threshold: 5,
    reset_timeout: 60_000,
    half_open_requests: 3
  ],

  # Rate limiting
  rate_limits: [
    ingestion: [requests: 10_000, window: 60_000],
    api: [requests: 1000, window: 60_000],
    webhooks: [requests: 100, window: 60_000]
  ]

# Configure Repo for production
config :ai_drift, AppAiDrift.Repo,
  ssl: true,
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 1000,
  timeout: 30_000,
  connect_timeout: 10_000,
  handshake_timeout: 10_000,
  prepare: :unnamed,
  parameters: [
    tcp_keepalives_idle: 300,
    tcp_keepalives_interval: 30,
    tcp_keepalives_count: 3
  ]

# Production logging
config :logger,
  level: :info,
  metadata: [:request_id, :trace_id, :span_id]

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

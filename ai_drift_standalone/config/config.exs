import Config

# Configure the AI Drift Standalone endpoint
config :ai_drift_standalone, AiDriftStandalone.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [port: 4005],
  server: true,
  code_reloader: true,
  secret_key_base: "ai_drift_secret_key_base_change_in_production_using_mix_phx_gen_secret",
  render_errors: [
    formats: [json: AiDriftWeb.ErrorJSON, html: AiDriftWeb.ErrorHTML],
    layout: false
  ],
  pubsub_server: AiDrift.PubSub,
  live_view: [signing_salt: "ai_drift_liveview_salt"]

# Configure Ecto repos
config :ai_drift_standalone, ecto_repos: [AiDrift.Repo]

# Configure the database with shared settings
config :ai_drift_standalone, AiDrift.Repo,
  migration_primary_key: [type: :binary_id],
  migration_timestamps: [type: :utc_datetime_usec]

# Keep AiDriftStandalone.Repo configured for compatibility
config :ai_drift_standalone, AiDriftStandalone.Repo,
  migration_primary_key: [type: :binary_id],
  migration_timestamps: [type: :utc_datetime_usec]

# Configure Phoenix
config :phoenix, :json_library, Jason
config :phoenix, :format_encoders, json: Jason

# Configure Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Configure OpenAPI Spec
config :ai_drift_standalone, :open_api_spec,
  title: "AI Drift Detection API",
  version: "1.0.0",
  info: %{
    description: "API for AI Drift Detection and Decision System Monitoring",
    contact: %{
      name: "Prismatic Platform Team",
      email: "support@prismatic.ai"
    }
  },
  servers: [
    %{url: "http://localhost:4005", description: "Local development server"},
    %{url: "https://ai-drift.fly.dev", description: "Production server"}
  ]

# Configure AI Drift specific settings
config :ai_drift_standalone, AiDrift,
  # Event retention in days
  event_retention_days: 90,
  # Baseline computation interval in minutes
  baseline_interval_minutes: 60,
  # Drift detection sensitivity (0.0 - 1.0)
  drift_sensitivity: 0.75,
  # Risk score thresholds
  risk_thresholds: %{
    low: 0.3,
    medium: 0.6,
    high: 0.85,
    critical: 0.95
  },
  # Alert configuration
  alert_config: %{
    enabled: true,
    rate_limit: 100,  # max alerts per hour
    cooldown_minutes: 15
  }

# Configure multi-tenancy
config :ai_drift_standalone, :multi_tenant,
  enabled: true,
  default_organization_id: "00000000-0000-0000-0000-000000000000"

# Configure ChromicPDF for report generation
config :ai_drift_standalone, :chromic_pdf, chrome_executable: "/usr/bin/chromium"

# Import environment specific config
import_config "#{config_env()}.exs"
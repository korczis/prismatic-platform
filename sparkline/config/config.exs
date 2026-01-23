# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :sparkline,
  ecto_repos: [Sparkline.Repo],
  generators: [timestamp_type: :utc_datetime],
  environment: config_env()

# Application-specific configuration
config :sparkline, :features,
  max_analysis_size_mb: 10,
  max_concurrent_analyses: 100,
  analysis_timeout_seconds: 300,
  rate_limit_per_minute: 60,
  rate_limit_per_hour: 1000

config :sparkline, :billing,
  free_analyses_per_month: 100,
  free_api_calls_per_month: 1000,
  trial_duration_days: 14

config :sparkline, :security,
  api_key_length: 32,
  api_key_prefix: "slk_",
  password_min_length: 8,
  max_failed_login_attempts: 5,
  lockout_duration_minutes: 30

# Guardian configuration for JWT
config :sparkline, Sparkline.Auth.Guardian,
  issuer: "sparkline",
  secret_key:
    System.get_env("GUARDIAN_SECRET_KEY") || "development_secret_key_change_in_production"

config :sparkline, :workers,
  analysis_concurrency: 10,
  usage_aggregation_interval_hours: 1,
  subscription_sync_interval_hours: 6

# Oban configuration for background jobs
config :sparkline, Oban,
  repo: Sparkline.Repo,
  queues: [
    default: 10,
    monitoring: 5,
    alerts: 10,
    maintenance: 2
  ],
  plugins: [
    {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},  # 7 days
    {Oban.Plugins.Cron,
     crontab: [
       # Sync all monitoring configs every hour
       {"0 * * * *", Sparkline.Perimeter.Monitoring.Jobs.ConfigSyncJob}
     ]}
  ]

# Nebulex cache configuration for risk assessments
config :sparkline, Sparkline.Perimeter.RiskCache,
  # Cache backend adapter
  adapter: Nebulex.Adapters.Local,
  # GC interval: 12 hours
  gc_interval: :timer.hours(12),
  # Max 1000 entries by default
  max_size: 1000,
  # Allocated memory: 100 MB
  allocated_memory: 100_000_000,
  # TTL check interval: 1 minute
  gc_cleanup_min_timeout: :timer.minutes(1),
  gc_cleanup_max_timeout: :timer.minutes(5)

# Configure the endpoint
config :sparkline, SparklineWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: SparklineWeb.ErrorHTML, json: SparklineWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Sparkline.PubSub,
  live_view: [signing_salt: "eFpDbD98"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :sparkline, Sparkline.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  sparkline: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  sparkline: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"

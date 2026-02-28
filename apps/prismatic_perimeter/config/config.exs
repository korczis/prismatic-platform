import Config

# Configuration for Prismatic Perimeter
config :prismatic_perimeter,
  # Monitoring defaults
  default_check_interval: 60,
  default_alert_threshold: :medium,

  # Discovery settings
  discovery_timeout: 60_000,
  max_concurrent_discoveries: 10,

  # Threat intelligence
  ti_feed_refresh_interval: 3600,
  ti_ioc_cache_ttl: 1800,

  # Compliance
  default_frameworks: [:nis2, :zkb],

  # Sandbox
  sandbox_enabled: true

# Phoenix endpoint configuration
config :prismatic_perimeter, PerimeterWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [port: 4001],
  server: true,
  code_reloader: true,
  secret_key_base: "perimeter_secret_key_base_change_in_production_using_mix_phx_gen_secret",
  render_errors: [
    formats: [json: PerimeterWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: PrismaticPerimeter.PubSub

# Configures Elixir's Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Phoenix configuration
config :phoenix, :json_library, Jason

# Import environment specific config
import_config "#{config_env()}.exs"

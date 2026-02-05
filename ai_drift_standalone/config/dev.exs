import Config

# Configure the database for standalone development
config :ai_drift_standalone, AiDrift.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "ai_drift_standalone_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# Keep AiDriftStandalone.Repo pointing to same database for compatibility
config :ai_drift_standalone, AiDriftStandalone.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "ai_drift_standalone_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# For development, we disable any cache and enable
# debugging and code reloading.
config :ai_drift_standalone, AiDriftStandalone.Endpoint,
  # Binding to loopback ipv4 address prevents access from other machines.
  http: [ip: {127, 0, 0, 1}, port: 4005],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "ai_drift_dev_secret_key_base_not_used_in_production_minimum_64_bytes_required",
  watchers: []

# Watch static and templates for browser reloading.
config :ai_drift_standalone, AiDriftStandalone.Endpoint,
  live_reload: [
    patterns: [
      ~r"priv/static/(?!uploads/).*(js|css|png|jpeg|jpg|gif|svg)$",
      ~r"priv/gettext/.*(po)$",
      ~r"lib/ai_drift_web/(controllers|live|components)/.*(ex|heex)$"
    ]
  ]

# Do not include metadata nor timestamps in development logs
config :logger, :console, format: "[$level] $message\n"

# Set a higher stacktrace during development.
config :phoenix, :stacktrace_depth, 20

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

# Enable dev routes for dashboard
config :ai_drift_standalone, dev_routes: true

# Disable swoosh api client as it is only required for production
config :swoosh, :api_client, false
import Config

# Configure the database
config :prismatic_perimeter_web, PerimeterStandalone.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "perimeter_standalone_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# Configure Ecto repos
config :prismatic_perimeter_web, ecto_repos: [PerimeterStandalone.Repo]

# For development, we disable any cache and enable
# debugging and code reloading.
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  # Binding to loopback ipv4 address prevents access from other machines.
  http: [ip: {127, 0, 0, 1}, port: 4001],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "perimeter_dev_secret_key_base_not_used_in_production",
  watchers: []

# Do not include metadata nor timestamps in development logs
config :logger, :console, format: "[$level] $message\n"

# Set a higher stacktrace during development.
config :phoenix, :stacktrace_depth, 20

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

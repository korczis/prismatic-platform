import Config

# Configure endpoint for development
config :prismatic_perimeter, PerimeterWeb.Endpoint,
  http: [port: 4001],
  server: true,
  debug_errors: true,
  code_reloader: true,
  check_origin: false

# Enable dev routes for dashboard and mailbox
config :prismatic_perimeter, dev_routes: true

# Configure logger for development
config :logger, :console, format: "[$level] $message\n"

# Set a higher stacktrace during development
config :phoenix, :stacktrace_depth, 20

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

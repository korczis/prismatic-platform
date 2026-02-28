import Config

# For development, we disable any cache and enable
# debugging and code reloading.
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  # Binding to loopback ipv4 address prevents access from other machines.
  # Port 4006 is dedicated for perimeter_web to avoid conflicts with other endpoints
  http: [ip: {127, 0, 0, 1}, port: 4006],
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

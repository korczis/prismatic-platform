import Config

# Configure endpoint for production
config :prismatic_perimeter, PerimeterWeb.Endpoint,
  url: [host: System.get_env("PHX_HOST") || "localhost", port: 443, scheme: "https"],
  http: [port: String.to_integer(System.get_env("PORT") || "4001")],
  server: true

# Do not print debug messages in production
config :logger, level: :info

# Runtime configuration
config :prismatic_perimeter,
  sandbox_enabled: false

import Config

# Configure endpoint for testing
config :prismatic_perimeter, PerimeterWeb.Endpoint,
  http: [port: 4002],
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# In test we don't send emails
config :prismatic_perimeter, sandbox_enabled: false

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime
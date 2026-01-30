import Config

# We don't run a server during test
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "perimeter_test_secret_key_base",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

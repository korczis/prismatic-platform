import Config

# Configure the test database
config :prismatic_perimeter_web, PerimeterStandalone.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "perimeter_standalone_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# Configure Ecto repos
config :prismatic_perimeter_web, ecto_repos: [PerimeterStandalone.Repo]

# We don't run a server during test
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "perimeter_test_secret_key_base",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

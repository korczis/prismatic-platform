import Config

# Configure the database for tests
config :ai_drift_standalone, AiDrift.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "ai_drift_standalone_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

config :ai_drift_standalone, AiDriftStandalone.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "ai_drift_standalone_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :ai_drift_standalone, AiDriftStandalone.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "test_secret_key_base_at_least_64_bytes_long_for_testing_purposes_only_never_use_in_production",
  server: false,
  code_reloader: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Disable swoosh api client as it is only required for production
config :swoosh, :api_client, false
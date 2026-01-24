import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :sparkline, Sparkline.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "sparkline_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :sparkline, SparklineWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "***REMOVED***",
  server: false

# In test we don't send emails
config :sparkline, Sparkline.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Enable dev routes in test for DevSparklineConsoleController testing
config :sparkline, dev_routes: true

# Configure Oban for testing (use inline testing mode)
config :sparkline, Oban, testing: :inline

# Configure InterpretationLLM to use mock in test environment
config :sparkline, interpretation_llm_impl: Sparkline.Analysis.InterpretationLLM.Mock

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# SECURITY: Ensure dev bypass is NEVER enabled in test
config :sparkline, :dev_api_bypass, false

# Run analysis processing synchronously in test environment
# This prevents DBConnection.OwnershipError with SQL Sandbox
config :sparkline, :analysis_async, false

# Use mock implementations for testing
config :sparkline, :image_ingestor_impl, Sparkline.Image.IngestorMock
config :sparkline, :vision_analyzer_impl, Sparkline.Vision.AnalyzerMock

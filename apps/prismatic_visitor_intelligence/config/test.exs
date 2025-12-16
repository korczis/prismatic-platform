import Config

# Configure Ecto repos
config :prismatic_visitor_intelligence,
  ecto_repos: [Prismatic.Repo]

# Reduce concurrency for tests
config :prismatic_visitor_intelligence, :broadway,
  producer_concurrency: 1,
  processor_concurrency: 2,
  batch_size: 10,
  batch_timeout: 100

# Disable background processing in tests
config :prismatic_visitor_intelligence, :enable_oban, false

# Use mock enrichment providers in tests
config :prismatic_visitor_intelligence, :enrichment,
  providers: [:mock_provider],
  timeout: 1_000,
  parallel: false

# Disable Slack notifications in tests by default
config :prismatic_visitor_intelligence, :slack,
  webhook_url: nil,
  enabled: false

# Use shorter cache TTL in tests
config :prismatic_visitor_intelligence, :cache,
  default_ttl: :timer.seconds(10),
  max_entries: 100,
  gc_interval: :timer.seconds(60)

# Disable telemetry reporters in tests
config :prismatic_visitor_intelligence, :telemetry,
  reporters: [],
  metrics_interval: nil

# Test-specific compliance settings
config :prismatic_visitor_intelligence, :compliance,
  gdpr_enabled: true,
  ccpa_enabled: true,
  default_consent: :allowed,
  retention_days: 1
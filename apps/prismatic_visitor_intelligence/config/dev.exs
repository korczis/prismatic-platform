import Config

# Development-specific configuration

# Enable debug logging
config :logger, level: :debug

# Use lower concurrency for easier debugging
config :prismatic_visitor_intelligence, :broadway,
  producer_concurrency: 2,
  processor_concurrency: 4,
  batch_size: 50,
  batch_timeout: 500

# Enable verbose telemetry
config :prismatic_visitor_intelligence, :telemetry,
  reporters: [:console],
  metrics_interval: 30_000,
  verbose: true
import Config

# Prismatic Platform - Timeout Configuration
# Extracted from hard-coded timeout values throughout the codebase
#
# Usage: Application.get_env(:prismatic, :timeouts)[:key]
# Example: Application.get_env(:prismatic, :timeouts)[:genserver_call]

config :prismatic, :timeouts,
  # GenServer call timeouts (milliseconds)
  genserver_call: 5_000,
  genserver_call_long: 30_000,
  genserver_call_extra_long: 60_000,

  # HTTP request timeouts
  http_request: 30_000,
  http_request_long: 60_000,
  http_connection: 10_000,

  # Task and async operation timeouts
  task_execution: 30_000,
  async_stream: 30_000,
  investigation_timeout: 60_000,

  # MCP (Model Context Protocol) timeouts
  mcp_request: 30_000,
  mcp_connection: 10_000,
  mcp_health_check: 5_000,

  # Database operation timeouts
  database_query: 15_000,
  database_migration: 600_000,  # 10 minutes
  database_connection: 5_000,

  # Health check and monitoring intervals
  health_check_interval: 30_000,
  monitoring_interval: 60_000,
  metrics_collection: 10_000,

  # Retry and backoff settings
  retry_initial_delay: 1_000,
  retry_max_delay: 60_000,
  retry_exponential_base: 2,

  # File and data processing timeouts
  file_processing: 120_000,  # 2 minutes
  data_export: 300_000,      # 5 minutes
  report_generation: 180_000, # 3 minutes

  # Network and connection timeouts
  socket_timeout: 30_000,
  ssl_handshake: 10_000,
  dns_resolution: 5_000,

  # Agent and AI operation timeouts
  agent_execution: 300_000,   # 5 minutes
  ai_request: 120_000,        # 2 minutes
  llm_inference: 60_000,      # 1 minute

  # Background job timeouts
  background_job: 600_000,    # 10 minutes
  cleanup_job: 300_000,       # 5 minutes
  sync_job: 180_000          # 3 minutes

# Development and testing timeouts (shorter for faster feedback)
config :prismatic, :dev_timeouts,
  genserver_call: 3_000,
  http_request: 10_000,
  task_execution: 15_000,
  health_check_interval: 10_000,
  test_timeout: 5_000

# Production timeouts (longer for stability)
config :prismatic, :prod_timeouts,
  genserver_call: 10_000,
  http_request: 60_000,
  task_execution: 120_000,
  health_check_interval: 60_000,
  agent_execution: 600_000    # 10 minutes

# Timeout categories for easy access
config :prismatic, :timeout_categories,
  short: [
    dns_resolution: 5_000,
    mcp_health_check: 5_000,
    database_connection: 5_000
  ],
  medium: [
    genserver_call: 30_000,
    http_request: 30_000,
    task_execution: 30_000
  ],
  long: [
    investigation_timeout: 60_000,
    ai_request: 120_000,
    file_processing: 120_000
  ],
  extra_long: [
    agent_execution: 300_000,
    database_migration: 600_000,
    background_job: 600_000
  ]

# Helper functions for timeout management
config :prismatic, :timeout_helpers,
  # Get timeout with environment adjustment
  get_timeout: fn category, default ->
    env_timeouts = case Mix.env() do
      :dev -> Application.get_env(:prismatic, :dev_timeouts, %{})
      :prod -> Application.get_env(:prismatic, :prod_timeouts, %{})
      _ -> %{}
    end

    Map.get(env_timeouts, category) ||
      Application.get_env(:prismatic, :timeouts)[category] ||
      default
  end,

  # Convert seconds to milliseconds
  seconds_to_ms: fn seconds -> seconds * 1_000 end,

  # Convert minutes to milliseconds
  minutes_to_ms: fn minutes -> minutes * 60 * 1_000 end
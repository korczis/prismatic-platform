import Config

# HTTP Timeout Configuration Module
# Mycelial Node: Timeouts > HTTP
#
# This module provides timeout configurations for HTTP requests,
# including external API calls and internal service communication.

config :prismatic, :timeouts_http,
  # Metadata for mycelial network
  __metadata__: %{
    id: :timeouts_http,
    category: :timeouts,
    subcategory: :http,
    version: "2.0.0",
    dependencies: [],
    dependents: [:external_apis, :mcp, :webhooks],
    tags: [:http, :network, :external],
    load_strategy: :eager,
    description: "HTTP request timeout configurations"
  },

  # Environment-specific timeout values
  prod: %{
    request: 30_000,           # Standard HTTP: 30 seconds
    request_short: 10_000,     # Short requests: 10 seconds
    request_long: 120_000,     # Long requests: 2 minutes
    llm_request: 180_000,      # LLM API: 3 minutes
    llm_stream: 300_000,       # LLM streaming: 5 minutes
    search_request: 30_000,    # Search APIs: 30 seconds
    czech_registry: 60_000,    # Czech registries: 1 minute
    osint_source: 45_000,      # OSINT sources: 45 seconds
    webhook_delivery: 30_000,  # Webhooks: 30 seconds
    health_check: 5_000        # Health checks: 5 seconds
  },

  dev: %{
    request: 15_000,           # Standard HTTP: 15 seconds
    request_short: 5_000,      # Short requests: 5 seconds
    request_long: 60_000,      # Long requests: 1 minute
    llm_request: 120_000,      # LLM API: 2 minutes
    llm_stream: 180_000,       # LLM streaming: 3 minutes
    search_request: 15_000,    # Search APIs: 15 seconds
    czech_registry: 30_000,    # Czech registries: 30 seconds
    osint_source: 30_000,      # OSINT sources: 30 seconds
    webhook_delivery: 15_000,  # Webhooks: 15 seconds
    health_check: 3_000        # Health checks: 3 seconds
  },

  test: %{
    request: 5_000,            # Standard HTTP: 5 seconds
    request_short: 2_000,      # Short requests: 2 seconds
    request_long: 10_000,      # Long requests: 10 seconds
    llm_request: 10_000,       # LLM API: 10 seconds
    llm_stream: 15_000,        # LLM streaming: 15 seconds
    search_request: 5_000,     # Search APIs: 5 seconds
    czech_registry: 5_000,     # Czech registries: 5 seconds
    osint_source: 5_000,       # OSINT sources: 5 seconds
    webhook_delivery: 5_000,   # Webhooks: 5 seconds
    health_check: 1_000        # Health checks: 1 second
  }

# HTTP connection pool configurations
config :prismatic, :timeouts_http_pool,
  # Connection establishment timeout
  connect_timeout: 10_000,

  # Time to wait for connection from pool
  checkout_timeout: 5_000,

  # Maximum connection lifetime
  max_lifetime: 600_000,  # 10 minutes

  # Idle connection timeout
  idle_timeout: 300_000   # 5 minutes

# Retry configurations with exponential backoff
config :prismatic, :timeouts_http_retry,
  # Maximum number of retries
  max_retries: 3,

  # Base delay between retries (milliseconds)
  base_delay: 1_000,

  # Maximum delay between retries
  max_delay: 30_000,

  # Exponential backoff multiplier
  backoff_multiplier: 2.0,

  # Jitter factor (0.0 to 1.0) to prevent thundering herd
  jitter: 0.1,

  # HTTP status codes that should trigger retry
  retryable_status_codes: [408, 429, 500, 502, 503, 504]

# Per-service timeout overrides
config :prismatic, :timeouts_http_services,
  openai: %{
    timeout: 180_000,    # OpenAI can be slow
    stream_timeout: 300_000,
    retry_max: 3
  },

  anthropic: %{
    timeout: 180_000,    # Anthropic can be slow
    stream_timeout: 300_000,
    retry_max: 3
  },

  meilisearch: %{
    timeout: 30_000,
    retry_max: 2
  },

  czech_registries: %{
    timeout: 60_000,     # Government APIs often slow
    retry_max: 5,        # Retry more for unreliable services
    retry_delay: 5_000
  }

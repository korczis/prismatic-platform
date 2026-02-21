import Config

# MCP (Model Context Protocol) Services URL Configuration Module
# Mycelial Node: URLs > MCP Services
#
# This module provides URL configurations for MCP (Model Context Protocol) services.
# Includes SSE endpoints, MCP blackboard services, and coordination interfaces.

config :prismatic, :urls_mcp,
  # Metadata for mycelial network
  __metadata__: %{
    id: :urls_mcp,
    category: :urls,
    subcategory: :mcp_services,
    version: "1.0.0",
    dependencies: [:urls_base],
    dependents: [:sse_consumer, :mcp_blackboard, :coordination],
    tags: [:mcp, :model_context_protocol, :realtime],
    load_strategy: :eager,
    description: "MCP service URL configurations for all environments"
  },

  # Environment-specific MCP service URLs
  prod: %{
    mcp_base_url: System.get_env("MCP_URL") || "https://mcp.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev",
    sse_base_url: System.get_env("MCP_URL") || "https://mcp.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev",
    blackboard_base_url: System.get_env("BLACKBOARD_URL") || "https://blackboard.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev"
  },

  staging: %{
    mcp_base_url: System.get_env("MCP_URL") || "https://mcp-staging.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev",
    sse_base_url: System.get_env("MCP_URL") || "https://mcp-staging.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev",
    blackboard_base_url: System.get_env("BLACKBOARD_URL") || "https://blackboard-staging.#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev"
  },

  dev: %{
    mcp_base_url: "http://localhost:4001",
    sse_base_url: "http://localhost:4001",
    blackboard_base_url: "http://localhost:4000"
  },

  test: %{
    mcp_base_url: "http://localhost:4002",
    sse_base_url: "http://localhost:4002",
    blackboard_base_url: "http://localhost:4003"
  }

# MCP service endpoints
config :prismatic, :urls_mcp_endpoints,
  sse_events: "/mcp/events",
  blackboard_frames: "/blackboard/frames",
  coordination: "/coordination",
  health: "/health",
  status: "/status"

# MCP connection configuration
config :prismatic, :mcp_connection,
  timeout: 30_000,
  reconnect_interval: 5_000,
  max_retries: 5,
  backoff_multiplier: 2

# Validation rules
config :prismatic, :urls_mcp_validation,
  rules: [
    :validate_mcp_url_format,
    :validate_sse_compatibility,
    :validate_blackboard_connectivity
  ]
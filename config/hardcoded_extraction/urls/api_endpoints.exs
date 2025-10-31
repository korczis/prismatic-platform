import Config

# API Endpoints Configuration Module
# Mycelial Node: URLs > API Endpoints
#
# This module provides API endpoint patterns and paths.
# Depends on base URLs for full URL construction.

config :prismatic, :urls_api,
  # Metadata for mycelial network
  __metadata__: %{
    id: :urls_api,
    category: :urls,
    subcategory: :api,
    version: "2.0.0",
    dependencies: [:urls_base],
    dependents: [:mcp, :agents, :societies],
    tags: [:api, :endpoints],
    load_strategy: :eager,
    description: "API endpoint patterns and paths"
  },

  # MCP (Model Context Protocol) endpoints
  mcp_base: "/api/mcp",
  mcp_describe: "/api/mcp/describe",
  mcp_state: "/api/mcp/state",
  mcp_tools: "/api/mcp/tools",
  mcp_exec: "/api/mcp/exec",
  mcp_events: "/api/mcp/events",
  mcp_jsonrpc: "/api/mcp/jsonrpc",

  # Agent API endpoints
  agents_base: "/api/agents",
  agents_registry: "/api/agents/registry",
  agents_execute: "/api/agents/execute",
  agents_status: "/api/agents/status",

  # Society API endpoints
  societies_base: "/api/societies",
  societies_create: "/api/societies/create",
  societies_status: "/api/societies/status",
  societies_results: "/api/societies/results",

  # Health check endpoints
  health: "/api/health",
  health_ready: "/api/health/ready",
  health_live: "/api/health/live",
  health_components: "/api/health/components",

  # Telemetry and metrics endpoints
  telemetry: "/api/telemetry",
  metrics: "/api/metrics",
  prometheus: "/api/metrics/prometheus",

  # Admin endpoints
  admin_dashboard: "/admin/dashboard",
  admin_config: "/admin/config",
  admin_agents: "/admin/agents",
  admin_quality: "/admin/quality-metrics"

# Endpoint patterns with parameter placeholders
config :prismatic, :urls_api_patterns,
  agent_detail: "/api/agents/:agent_id",
  agent_execute: "/api/agents/:agent_id/execute",
  society_detail: "/api/societies/:society_id",
  society_run: "/api/societies/:society_id/run",
  telemetry_event: "/api/telemetry/events/:event_type"

# Helper for building full URLs
config :prismatic, :urls_api_helpers,
  build_url: fn endpoint ->
    base = Application.get_env(:prismatic, :urls_base)[:api_base_url]
    "#{base}#{endpoint}"
  end,

  build_url_with_params: fn pattern, params ->
    base = Application.get_env(:prismatic, :urls_base)[:api_base_url]
    path = Enum.reduce(params, pattern, fn {key, value}, acc ->
      String.replace(acc, ":#{key}", to_string(value))
    end)
    "#{base}#{path}"
  end

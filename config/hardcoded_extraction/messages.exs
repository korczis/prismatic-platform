import Config

# Prismatic Platform - Message Configuration
# System and internal messages extracted from hard-coded values
#
# Usage: Application.get_env(:prismatic, :messages)[:category][:key]
# For user-facing messages, see: priv/messages/en.json

config :prismatic, :messages,
  # System status messages
  system: %{
    startup_complete: "Prismatic Platform startup complete",
    shutdown_initiated: "Prismatic Platform shutdown initiated",
    health_check_ok: "Health check passed",
    health_check_failed: "Health check failed",
    initialization_error: "Initialization error occurred"
  },

  # Application titles and descriptions
  app_titles: %{
    storage_core: "Prismatic Storage Core",
    platform_main: "Prismatic Platform",
    osint_intelligence: "OSINT Intelligence",
    property_intelligence: "Property Intelligence",
    dark_web_intelligence: "Dark Web Intelligence"
  },

  # Component classifications
  classifications: %{
    storage_adapters: "Storage Adapters",
    osint_intelligence: "OSINT Intelligence",
    kernel_core: "Kernel Core",
    property_intelligence: "Property Intelligence",
    web_components: "Web Components"
  },

  # Investigation status messages
  investigation: %{
    case_created: "Investigation case created",
    case_updated: "Investigation case updated",
    evidence_added: "Evidence added to case",
    chain_of_custody_updated: "Chain of custody updated",
    scope_defined: "Investigation scope defined",
    status_changed: "Investigation status changed"
  },

  # MCP (Model Context Protocol) messages
  mcp: %{
    server_starting: "Starting MCP server",
    server_stopping: "Stopping MCP server",
    connection_established: "MCP connection established",
    connection_lost: "MCP connection lost",
    tool_registration: "MCP tool registered",
    health_monitoring: "MCP health monitoring active"
  },

  # Agent system messages
  agents: %{
    deployment_started: "Agent deployment started",
    deployment_complete: "Agent deployment complete",
    execution_started: "Agent execution started",
    execution_complete: "Agent execution complete",
    coordination_active: "Agent coordination active",
    registry_updated: "Agent registry updated"
  },

  # Storage system messages
  storage: %{
    adapter_registered: "Storage adapter registered",
    adapter_failed: "Storage adapter failed",
    migration_started: "Storage migration started",
    migration_complete: "Storage migration complete",
    backup_created: "Storage backup created",
    backup_restored: "Storage backup restored"
  },

  # Security and authentication messages
  security: %{
    authentication_required: "Authentication required",
    authorization_granted: "Authorization granted",
    authorization_denied: "Authorization denied",
    session_created: "Session created",
    session_terminated: "Session terminated",
    security_violation: "Security violation detected"
  },

  # Performance and monitoring messages
  monitoring: %{
    metrics_collected: "Performance metrics collected",
    threshold_exceeded: "Performance threshold exceeded",
    alert_triggered: "Monitoring alert triggered",
    system_degraded: "System performance degraded",
    system_recovered: "System performance recovered"
  },

  # Development and debugging messages
  development: %{
    debug_mode_enabled: "Debug mode enabled",
    trace_started: "Execution trace started",
    profiling_active: "Performance profiling active",
    test_environment: "Test environment detected",
    development_mode: "Development mode active"
  }

# HTTP security headers and standards
config :prismatic, :security_headers,
  frame_options: "X-Frame-Options",
  content_type_options: "X-Content-Type-Options",
  frame_deny: "DENY",
  nosniff: "nosniff"

# Type documentation strings
config :prismatic, :type_docs,
  investigation_case: "Investigation case structure",
  investigation_scope: "Investigation scope definition",
  investigation_status: "Investigation status tracking",
  evidence_item: "Evidence item structure",
  evidence_type: "Evidence type classification",
  custody_event: "Chain of custody event"

# Page titles and metadata
config :prismatic, :page_metadata,
  default_title: "Prismatic Platform",
  osint_dashboard: "OSINT Dashboard",
  agent_monitoring: "Agent Monitoring",
  system_health: "System Health",
  investigation_dashboard: "Investigation Dashboard"

# Helper function to get localized messages
config :prismatic, :message_helpers,
  get_message: fn category, key, locale ->
    case locale do
      :en ->
        messages = Application.get_env(:prismatic, :messages, %{})
        get_in(messages, [category, key])
      _ ->
        # Fallback to English for now
        messages = Application.get_env(:prismatic, :messages, %{})
        get_in(messages, [category, key])
    end
  end,

  get_message_default: fn category, key ->
    messages = Application.get_env(:prismatic, :messages, %{})
    get_in(messages, [category, key])
  end,

  # Format message with interpolation
  format_message: fn template, params ->
    Enum.reduce(params, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end
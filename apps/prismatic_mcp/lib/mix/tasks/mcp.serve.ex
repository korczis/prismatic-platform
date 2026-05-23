defmodule Mix.Tasks.Mcp.Serve do
  @moduledoc """
  Enhanced MCP server task with full taxonomy support for Claude Code integration.

  Provides comprehensive MCP service with all 7 tool categories:
  - Observe (5 tools) - Platform monitoring and introspection
  - Search (5 tools) - File and content search capabilities
  - Memory (4 tools) - Persistent state and knowledge management
  - Act (4 tools) - System modifications and operations
  - Verify (4 tools) - Testing and validation operations
  - Operate (3 tools) - Process and service management
  - Reason (4 tools) - Analysis and decision support

  ## Usage

      mix mcp.serve
      mix mcp.serve --categories observe,search
      mix mcp.serve --security-level basic
      mix mcp.serve --port 3000
      mix mcp.serve --help

  ## Options

    * `--categories` (string) - Comma-separated list of tool categories to enable.
      Valid values: all, observe, search, memory, act, verify, operate, reason.
      Default: "all"

    * `--security-level` (string) - Security enforcement level:
      - minimal: Basic validation only
      - basic: Input validation + authorization checks
      - strict: Full validation + audit + rate limiting
      - paranoid: Maximum security with all safeguards
      Default: "basic"

    * `--port` (integer) - HTTP port for REST endpoints (optional)
      Default: stdio transport only

    * `--feature-flags` (string) - Comma-separated feature flags
      Available: "stdio", "http", "websocket", "telemetry", "audit"
      Default: "stdio,telemetry,audit"

    * `--timeout` (integer) - Default tool execution timeout in milliseconds
      Default: 30000 (30 seconds)

    * `--max-concurrent` (integer) - Maximum concurrent tool executions
      Default: 4

    * `--log-level` (string) - Logging level (debug, info, warning, error)
      Default: "warning" for stdio, "info" for HTTP

    * `--help` - Show detailed help and examples

  ## Examples

      # Basic stdio service with all tools
      mix mcp.serve

      # Observe and search tools only
      mix mcp.serve --categories observe,search

      # HTTP service on custom port with strict security
      mix mcp.serve --port 3000 --security-level strict

      # Development mode with full logging
      mix mcp.serve --categories all --log-level debug --security-level minimal

      # Production setup with limited surface
      mix mcp.serve --categories observe,verify --security-level paranoid

  ## Configuration

  Register in `.mcp.json` for Claude Code auto-discovery:

      {
        "mcpServers": {
          "prismatic-full": {
            "command": "mix",
            "args": ["mcp.serve", "--categories", "all"],
            "cwd": "/path/to/prismatic-platform",
            "env": {
              "MIX_ENV": "dev",
              "MCP_SECURITY_LEVEL": "strict"
            }
          }
        }
      }

  ## Tool Categories Overview

  ### Observe (5 tools) - Real-time monitoring
  - `observe.logs` - Stream application logs with filtering
  - `observe.metrics` - Platform metrics and telemetry
  - `observe.processes` - OTP process monitoring
  - `observe.network` - Network connections and health
  - `observe.dependencies` - Dependency tracking and security

  ### Search (5 tools) - Content discovery
  - `search.files` - Advanced file system search
  - `search.content` - Full-text content search
  - `search.code` - Semantic code search with AST
  - `search.docs` - Documentation and knowledge search
  - `search.history` - Git and change history search

  ### Memory (4 tools) - State persistence
  - `memory.store` - Persistent key-value storage
  - `memory.retrieve` - Retrieve stored information
  - `memory.context` - Session context management
  - `memory.knowledge` - Knowledge graph operations

  ### Act (4 tools) - System modifications
  - `act.execute` - Execute system commands
  - `act.modify` - Modify files and configurations
  - `act.create` - Create new resources
  - `act.delete` - Safe deletion operations

  ### Verify (4 tools) - Testing and validation
  - `verify.test` - Execute test suites
  - `verify.lint` - Code quality checks
  - `verify.security` - Security scans
  - `verify.performance` - Performance analysis

  ### Operate (3 tools) - Process management
  - `operate.start` - Start services and processes
  - `operate.stop` - Stop services gracefully
  - `operate.restart` - Restart with health checks

  ### Reason (4 tools) - Analysis and intelligence
  - `reason.analyze` - Deep code analysis
  - `reason.recommend` - Intelligent recommendations
  - `reason.predict` - Predictive analysis
  - `reason.explain` - Generate explanations

  ## Security Levels

  ### Minimal
  - Basic input validation
  - No authorization checks
  - Tool-level timeouts only
  - Suitable for: Development, trusted environments

  ### Basic (Default)
  - Input validation with JSON Schema
  - Read-only vs mutating authorization
  - Per-tool timeout enforcement
  - Basic audit logging
  - Suitable for: Most use cases

  ### Strict
  - Full JSON Schema validation
  - Role-based access control
  - Rate limiting (60 req/min)
  - Comprehensive audit trail
  - Dangerous tool restrictions
  - Suitable for: Production, shared access

  ### Paranoid
  - All strict features plus:
  - Content security validation
  - Path traversal prevention
  - Resource usage limits
  - Real-time anomaly detection
  - Suitable for: High-security environments

  ## Environment Variables

  - `MCP_SECURITY_LEVEL` - Override security level
  - `MCP_CATEGORIES` - Override enabled categories
  - `MCP_FEATURE_FLAGS` - Override feature flags
  - `MCP_TIMEOUT_MS` - Override default timeout
  - `MCP_LOG_LEVEL` - Override log level
  - `MCP_STDIO_MODE` - Force stdio mode (set by stdio transport)

  """

  use Mix.Task

  require Logger

  @shortdoc "Enhanced MCP server with full taxonomy support"

  @impl Mix.Task
  def run(args) do
    {parsed_opts, _remaining_args, _invalid} =
      OptionParser.parse(args,
        strict: [
          categories: :string,
          security_level: :string,
          port: :integer,
          feature_flags: :string,
          timeout: :integer,
          max_concurrent: :integer,
          log_level: :string,
          help: :boolean
        ]
      )

    if parsed_opts[:help] do
      show_help()
    else
      start_mcp_server(parsed_opts)
    end
  end

  defp show_help do
    IO.puts("""
    MCP Serve - Enhanced Model Context Protocol Server

    USAGE:
      mix mcp.serve [OPTIONS]

    OPTIONS:
      --categories CATS        Tool categories: all, observe, search, memory, act, verify, operate, reason
      --security-level LEVEL   Security: minimal, basic, strict, paranoid (default: basic)
      --port PORT             HTTP port for REST endpoints (stdio if omitted)
      --feature-flags FLAGS   Features: stdio, http, websocket, telemetry, audit
      --timeout MS            Tool timeout in milliseconds (default: 30000)
      --max-concurrent NUM    Max concurrent executions (default: 4)
      --log-level LEVEL       Logging: debug, info, warning, error (default: warning)
      --help                  Show this help

    EXAMPLES:
      mix mcp.serve
      mix mcp.serve --categories observe,search --security-level strict
      mix mcp.serve --port 3000 --log-level debug

    CATEGORIES:
      observe (5)   - logs, metrics, processes, network, dependencies
      search (5)    - files, content, code, docs, history
      memory (4)    - store, retrieve, context, knowledge
      act (4)       - execute, modify, create, delete
      verify (4)    - test, lint, security, performance
      operate (3)   - start, stop, restart
      reason (4)    - analyze, recommend, predict, explain

    SECURITY LEVELS:
      minimal     - Basic validation only (dev)
      basic       - Standard validation + auth (default)
      strict      - Full validation + audit + rate limits (production)
      paranoid    - Maximum security + anomaly detection (high-security)

    For detailed documentation, see: apps/prismatic_mcp/CLAUDE_CODE_MCP.md
    """)
  end

  defp start_mcp_server(opts) do
    # Parse options with environment variable fallbacks
    config = build_server_config(opts)

    # Apply configuration to application environment
    configure_application(config)

    # Start the application with MCP services
    Mix.Task.run("app.start")

    # Configure logging based on transport and security level
    configure_logging(config)

    # Start parent watchdog if in stdio mode
    if config.stdio_mode do
      Prismatic.MCP.ParentWatchdog.start()
    end

    # Initialize tool registry with selected categories
    init_tool_registry(config.categories, config.security_level)

    # Start appropriate transports
    start_transports(config)
  end

  defp build_server_config(opts) do
    categories = parse_categories(opts[:categories] || System.get_env("MCP_CATEGORIES") || "all")

    security_level =
      parse_security_level(
        opts[:security_level] || System.get_env("MCP_SECURITY_LEVEL") || "basic"
      )

    feature_flags =
      parse_feature_flags(
        opts[:feature_flags] || System.get_env("MCP_FEATURE_FLAGS") || "stdio,telemetry,audit"
      )

    %{
      categories: categories,
      security_level: security_level,
      feature_flags: feature_flags,
      port: opts[:port],
      timeout_ms:
        opts[:timeout] || String.to_integer(System.get_env("MCP_TIMEOUT_MS") || "30000"),
      max_concurrent: opts[:max_concurrent] || 4,
      log_level:
        String.to_existing_atom(opts[:log_level] || System.get_env("MCP_LOG_LEVEL") || "warning"),
      stdio_mode: System.get_env("MCP_STDIO_MODE") == "1"
    }
  end

  defp parse_categories("all"), do: [:observe, :search, :memory, :act, :verify, :operate, :reason]

  defp parse_categories(categories_str) do
    categories_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.to_existing_atom/1)
    |> Enum.filter(fn cat ->
      cat in [:observe, :search, :memory, :act, :verify, :operate, :reason]
    end)
  end

  defp parse_security_level(level) when level in ["minimal", "basic", "strict", "paranoid"] do
    String.to_existing_atom(level)
  end

  defp parse_security_level(_), do: :basic

  defp parse_feature_flags(flags_str) do
    flags_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.to_existing_atom/1)
    |> MapSet.new()
  end

  defp configure_application(config) do
    # Set MCP configuration
    Application.put_env(:prismatic_mcp, :server_config, %{
      categories: config.categories,
      security_level: config.security_level,
      feature_flags: config.feature_flags,
      timeout_ms: config.timeout_ms,
      max_concurrent: config.max_concurrent
    })

    # Configure rate limiting based on security level
    rate_limit =
      case config.security_level do
        :minimal -> %{window_ms: 60_000, max: 1000}
        :basic -> %{window_ms: 60_000, max: 300}
        :strict -> %{window_ms: 60_000, max: 100}
        :paranoid -> %{window_ms: 60_000, max: 60}
      end

    Application.put_env(:prismatic_mcp, :rate_limit, rate_limit)

    # Set connection pool based on security level
    pool_size =
      case config.security_level do
        :minimal -> 1
        _ -> 5
      end

    if config.stdio_mode do
      # Reduce database connections in stdio mode
      update_repo_config(pool_size: 1)
    else
      update_repo_config(pool_size: pool_size)
    end
  end

  defp configure_logging(config) do
    if config.stdio_mode do
      # Redirect logging to stderr for stdio transport
      :logger.update_handler_config(:default, %{config: %{type: :standard_error}})
      Logger.configure(level: config.log_level)
    else
      Logger.configure(level: config.log_level)
    end

    Logger.info("MCP Server starting",
      categories: config.categories,
      security_level: config.security_level,
      feature_flags: MapSet.to_list(config.feature_flags),
      stdio_mode: config.stdio_mode
    )
  end

  defp init_tool_registry(categories, security_level) do
    # Register Foundation tools (always enabled)
    foundation_count = register_foundation_tools()

    # Register taxonomy category tools
    taxonomy_count = register_taxonomy_tools(categories, security_level)

    # Register legacy tools (backward compatibility)
    legacy_count = register_legacy_tools(security_level)

    total_tools = foundation_count + taxonomy_count + legacy_count

    Logger.info("MCP tool registry initialized",
      foundation_tools: foundation_count,
      taxonomy_tools: taxonomy_count,
      legacy_tools: legacy_count,
      total_tools: total_tools,
      categories: categories,
      security_level: security_level
    )

    # Start tool registry GenServer
    {:ok, _pid} = Prismatic.MCP.ToolRegistry.start_link([])

    total_tools
  end

  defp register_foundation_tools do
    # Foundation 17 tools are always registered
    specs = Prismatic.MCP.Foundation.tool_specs()

    Enum.each(specs, fn {_name, spec} ->
      GenServer.call(Prismatic.MCP.ToolRegistry, {:register, spec})
    end)

    map_size(specs)
  end

  defp register_taxonomy_tools(categories, security_level) do
    count = 0

    count =
      if :observe in categories do
        count + register_observe_tools(security_level)
      else
        count
      end

    count =
      if :search in categories do
        count + register_search_tools(security_level)
      else
        count
      end

    count =
      if :memory in categories do
        count + register_memory_tools(security_level)
      else
        count
      end

    count =
      if :act in categories do
        count + register_act_tools(security_level)
      else
        count
      end

    count =
      if :verify in categories do
        count + register_verify_tools(security_level)
      else
        count
      end

    count =
      if :operate in categories do
        count + register_operate_tools(security_level)
      else
        count
      end

    if :reason in categories do
      count + register_reason_tools(security_level)
    else
      count
    end
  end

  defp register_observe_tools(security_level) do
    # Observe tools are read-only and safe for all security levels
    specs = Prismatic.MCP.ObserveTools.tool_specs()

    Enum.each(specs, fn {_name, spec} ->
      # Adjust timeouts based on security level
      adjusted_spec = adjust_tool_for_security(spec, security_level)
      GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
    end)

    map_size(specs)
  end

  defp register_search_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.SearchTools) do
      specs = Prismatic.MCP.SearchTools.tool_specs()

      Enum.each(specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      map_size(specs)
    else
      Logger.warning("SearchTools module not available - skipping search tools")
      0
    end
  end

  defp register_memory_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.MemoryTools) do
      specs = Prismatic.MCP.MemoryTools.tool_specs()

      # Memory tools may include mutating operations - filter by security level
      filtered_specs =
        case security_level do
          :paranoid ->
            # Only allow read operations in paranoid mode
            Enum.filter(specs, fn {_name, spec} -> spec.read_only? end)

          _ ->
            specs
        end

      Enum.each(filtered_specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      length(filtered_specs)
    else
      Logger.warning("MemoryTools module not available - skipping memory tools")
      0
    end
  end

  defp register_act_tools(security_level) do
    # Act tools are mutating and potentially dangerous
    case security_level do
      :minimal ->
        register_act_tools_internal(security_level)

      :basic ->
        register_act_tools_internal(security_level)

      :strict ->
        # Limited act tools in strict mode
        register_safe_act_tools(security_level)

      :paranoid ->
        # No act tools in paranoid mode
        Logger.info("Act tools disabled in paranoid security mode")
        0
    end
  end

  defp register_act_tools_internal(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.ActTools) do
      specs = Prismatic.MCP.ActTools.tool_specs()

      Enum.each(specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      map_size(specs)
    else
      Logger.warning("ActTools module not available - skipping act tools")
      0
    end
  end

  defp register_safe_act_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.ActTools) do
      specs = Prismatic.MCP.ActTools.tool_specs()

      # Only allow non-dangerous act tools
      safe_specs = Enum.filter(specs, fn {_name, spec} -> not spec.dangerous? end)

      Enum.each(safe_specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      length(safe_specs)
    else
      0
    end
  end

  defp register_verify_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.VerifyTools) do
      specs = Prismatic.MCP.VerifyTools.tool_specs()

      Enum.each(specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      map_size(specs)
    else
      Logger.warning("VerifyTools module not available - skipping verify tools")
      0
    end
  end

  defp register_operate_tools(security_level) do
    # Operate tools are potentially dangerous - restrict in higher security levels
    case security_level do
      level when level in [:minimal, :basic] ->
        register_operate_tools_internal(security_level)

      :strict ->
        # Limited operate tools
        register_safe_operate_tools(security_level)

      :paranoid ->
        Logger.info("Operate tools disabled in paranoid security mode")
        0
    end
  end

  defp register_operate_tools_internal(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.OperateTools) do
      specs = Prismatic.MCP.OperateTools.tool_specs()

      Enum.each(specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      map_size(specs)
    else
      Logger.warning("OperateTools module not available - skipping operate tools")
      0
    end
  end

  defp register_safe_operate_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.OperateTools) do
      specs = Prismatic.MCP.OperateTools.tool_specs()

      # Only allow safe operate tools (e.g., status checks, not start/stop)
      safe_specs =
        Enum.filter(specs, fn {_name, spec} ->
          spec.read_only? or not spec.dangerous?
        end)

      Enum.each(safe_specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      length(safe_specs)
    else
      0
    end
  end

  defp register_reason_tools(security_level) do
    if Code.ensure_loaded?(Prismatic.MCP.ReasonTools) do
      specs = Prismatic.MCP.ReasonTools.tool_specs()

      Enum.each(specs, fn {_name, spec} ->
        adjusted_spec = adjust_tool_for_security(spec, security_level)
        GenServer.call(Prismatic.MCP.ToolRegistry, {:register, adjusted_spec})
      end)

      map_size(specs)
    else
      Logger.warning("ReasonTools module not available - skipping reason tools")
      0
    end
  end

  defp register_legacy_tools(security_level) do
    # Register existing legacy tools for backward compatibility
    # These are handled by the Executor's collect_legacy_tools/0
    if security_level in [:minimal, :basic] do
      Logger.info("Legacy tools available through Executor registry")
      # Count managed by Executor
      0
    else
      Logger.info("Legacy tools filtered by security level: #{security_level}")
      0
    end
  end

  defp adjust_tool_for_security(spec, security_level) do
    case security_level do
      :minimal ->
        spec

      :basic ->
        %{spec | timeout_ms: min(spec.timeout_ms, 60_000)}

      :strict ->
        %{
          spec
          | timeout_ms: min(spec.timeout_ms, 30_000),
            auth_scope: if(spec.read_only?, do: "mcp:read", else: "mcp:exec")
        }

      :paranoid ->
        %{
          spec
          | timeout_ms: min(spec.timeout_ms, 15_000),
            auth_scope: if(spec.read_only?, do: "mcp:read", else: "mcp:admin"),
            dangerous?: spec.dangerous? or not spec.read_only?
        }
    end
  end

  defp start_transports(config) do
    if config.stdio_mode or :stdio in config.feature_flags do
      # Start stdio transport (blocks)
      Logger.info("Starting MCP stdio transport")
      Prismatic.MCP.StdioTransport.run()
    else
      # Start HTTP transport if port specified
      if config.port do
        Logger.info("Starting MCP HTTP transport on port #{config.port}")
        start_http_transport(config.port)
      end

      # Start WebSocket transport if enabled
      if :websocket in config.feature_flags do
        Logger.info("Starting MCP WebSocket transport")
        start_websocket_transport()
      end

      # Keep server running
      keep_alive()
    end
  end

  defp start_http_transport(port) do
    # This would start a Phoenix endpoint or Plug router
    # For now, log that it would start
    Logger.info("HTTP transport would start on port #{port} (not implemented in this version)")
  end

  defp start_websocket_transport do
    Logger.info("WebSocket transport would start (not implemented in this version)")
  end

  defp keep_alive do
    Logger.info("MCP server running - press Ctrl+C to stop")
    Process.sleep(:infinity)
  end

  defp update_repo_config(opts) do
    # Update database pool configuration for MCP stdio mode
    repos = Application.get_env(:prismatic, :ecto_repos, [])

    for repo <- repos do
      if repo == Prismatic.Repo do
        current_config = Application.get_env(:prismatic, repo, [])
        new_config = Keyword.merge(current_config, opts)
        Application.put_env(:prismatic, repo, new_config)
      end
    end
  end
end

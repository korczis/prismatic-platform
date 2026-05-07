defmodule Prismatic.MCP.Tools.Reload do
  @moduledoc """
  MCP Tool integration for AIAD hot-reload functionality.

  Provides MCP tool endpoints for the `/reload` command that can be called
  from the background MCP service without requiring Claude session restart.

  ## Tools Provided

  - `reload.all` - Hot-reload entire AIAD ecosystem
  - `reload.aiad` - Reload AIAD registry only
  - `reload.mcp` - Reload MCP configurations only
  - `reload.config` - Reload platform configuration
  - `reload.status` - Get reload status and history

  ## Usage via MCP

      {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "tools/call",
        "params": {
          "name": "reload.all",
          "arguments": {
            "preserve_state": true,
            "timeout": 30000
          }
        }
      }

  ## Integration with PrismaticClaude.AiadHotReload

  All tools delegate to the AiadHotReload GenServer for actual reload execution,
  ensuring consistent behavior between direct calls and MCP invocations.
  """
  require Logger

  # ============================================================================
  # Tool Definitions
  # ============================================================================

  def tool_definitions do
    [
      %{
        "name" => "reload.all",
        "description" => "Hot-reload entire AIAD ecosystem (agents, commands, MCP, config)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "preserve_state" => %{
              "type" => "boolean",
              "description" => "Keep blackboard and circuit breaker state",
              "default" => true
            },
            "reset_circuits" => %{
              "type" => "boolean",
              "description" => "Reset all circuit breakers to closed state",
              "default" => false
            },
            "timeout" => %{
              "type" => "integer",
              "description" => "Maximum reload time in milliseconds",
              "default" => 30_000,
              "minimum" => 5000,
              "maximum" => 120_000
            },
            "dry_run" => %{
              "type" => "boolean",
              "description" => "Validate changes without applying reload",
              "default" => false
            }
          },
          "required" => []
        }
      },
      %{
        "name" => "reload.aiad",
        "description" => "Reload AIAD registry (agents, commands, workflows, pipelines)",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "preserve_state" => %{
              "type" => "boolean",
              "description" => "Keep blackboard state",
              "default" => true
            },
            "timeout" => %{
              "type" => "integer",
              "description" => "Maximum reload time in milliseconds",
              "default" => 15_000
            },
            "dry_run" => %{
              "type" => "boolean",
              "description" => "Validate without applying changes",
              "default" => false
            }
          }
        }
      },
      %{
        "name" => "reload.mcp",
        "description" => "Reload MCP server configurations and tool registry",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "reset_circuits" => %{
              "type" => "boolean",
              "description" => "Reset circuit breakers during reload",
              "default" => false
            },
            "timeout" => %{
              "type" => "integer",
              "description" => "Maximum reload time in milliseconds",
              "default" => 10_000
            }
          }
        }
      },
      %{
        "name" => "reload.config",
        "description" => "Reload platform configuration and environment settings",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "timeout" => %{
              "type" => "integer",
              "description" => "Maximum reload time in milliseconds",
              "default" => 5000
            }
          }
        }
      },
      %{
        "name" => "reload.status",
        "description" => "Get current reload status and history",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "include_history" => %{
              "type" => "boolean",
              "description" => "Include reload history in response",
              "default" => false
            }
          }
        }
      }
    ]
  end

  # ============================================================================
  # Tool Execution
  # ============================================================================

  def execute_tool("reload.all", args) do
    Logger.info("MCP Tool: reload.all", args: args)

    options = [
      preserve_state: Map.get(args, "preserve_state", true),
      reset_circuits: Map.get(args, "reset_circuits", false),
      timeout: Map.get(args, "timeout", 30_000),
      dry_run: Map.get(args, "dry_run", false),
      components: [:all]
    ]

    with {:ok, module} <- ensure_hot_reload_available(),
         {:ok, result} <- apply(module, :reload_all, [options]) do
      {:ok, format_reload_success(result, "all")}
    else
      {:error, :hot_reload_not_available} ->
        {:error, format_reload_error("Hot-reload service not available", :module_not_loaded)}

      {:error, {:rollback_executed, reason}} ->
        {:error, format_reload_error("Reload failed, rollback executed", reason)}

      {:error, reason} ->
        {:error, format_reload_error("Reload failed", reason)}
    end
  end

  def execute_tool("reload.aiad", args) do
    Logger.info("MCP Tool: reload.aiad", args: args)

    options = [
      preserve_state: Map.get(args, "preserve_state", true),
      timeout: Map.get(args, "timeout", 15_000),
      dry_run: Map.get(args, "dry_run", false),
      components: [:aiad]
    ]

    with {:ok, module} <- ensure_hot_reload_available(),
         {:ok, result} <- apply(module, :reload_components, [[:aiad], options]) do
      {:ok, format_reload_success(result, "aiad")}
    else
      {:error, :hot_reload_not_available} ->
        {:error, format_reload_error("Hot-reload service not available", :module_not_loaded)}

      {:error, reason} ->
        {:error, format_reload_error("AIAD reload failed", reason)}
    end
  end

  def execute_tool("reload.mcp", args) do
    Logger.info("MCP Tool: reload.mcp", args: args)

    options = [
      reset_circuits: Map.get(args, "reset_circuits", false),
      timeout: Map.get(args, "timeout", 10_000),
      components: [:mcp]
    ]

    with {:ok, module} <- ensure_hot_reload_available(),
         {:ok, result} <- apply(module, :reload_components, [[:mcp], options]) do
      {:ok, format_reload_success(result, "mcp")}
    else
      {:error, :hot_reload_not_available} ->
        {:error, format_reload_error("Hot-reload service not available", :module_not_loaded)}

      {:error, reason} ->
        {:error, format_reload_error("MCP reload failed", reason)}
    end
  end

  def execute_tool("reload.config", args) do
    Logger.info("MCP Tool: reload.config", args: args)

    options = [
      timeout: Map.get(args, "timeout", 5_000),
      components: [:config]
    ]

    with {:ok, module} <- ensure_hot_reload_available(),
         {:ok, result} <- apply(module, :reload_components, [[:config], options]) do
      {:ok, format_reload_success(result, "config")}
    else
      {:error, :hot_reload_not_available} ->
        {:error, format_reload_error("Hot-reload service not available", :module_not_loaded)}

      {:error, reason} ->
        {:error, format_reload_error("Configuration reload failed", reason)}
    end
  end

  def execute_tool("reload.status", args) do
    Logger.info("MCP Tool: reload.status", args: args)

    with {:ok, module} <- ensure_hot_reload_available() do
      case apply(module, :status, []) do
        status when is_map(status) ->
          response = %{
            "status" => status.status,
            "reload_count" => status.reload_count,
            "last_reload" => format_datetime(status.last_reload),
            "last_duration_ms" => status.last_duration_ms,
            "components_available" => status.components_available
          }

          response =
            if Map.get(args, "include_history", false) do
              Map.put(response, "history", get_reload_history())
            else
              response
            end

          {:ok, response}

        error ->
          {:error,
           %{"code" => "STATUS_ERROR", "message" => "Failed to get status", "details" => error}}
      end
    else
      {:error, :hot_reload_not_available} ->
        {:error, format_reload_error("Hot-reload service not available", :module_not_loaded)}
    end
  end

  def execute_tool(tool_name, _args) do
    {:error,
     %{
       "code" => "UNKNOWN_TOOL",
       "message" => "Unknown reload tool: #{tool_name}",
       "available_tools" => [
         "reload.all",
         "reload.aiad",
         "reload.mcp",
         "reload.config",
         "reload.status"
       ]
     }}
  end

  # ============================================================================
  # Integration with Background MCP Service
  # ============================================================================

  @doc """
  Register reload tools with the MCP server.

  Called during MCP server startup to ensure reload functionality
  is available through the background service.
  """
  @spec register_with_mcp_server() :: :ok | {:error, term()}
  def register_with_mcp_server do
    try do
      # Register this module as a tool provider using dynamic call
      # to avoid compilation warnings when function is not yet defined
      if Code.ensure_loaded?(Prismatic.MCP.ToolRegistry) and
           function_exported?(Prismatic.MCP.ToolRegistry, :register_tool_provider, 1) do
        apply(Prismatic.MCP.ToolRegistry, :register_tool_provider, [__MODULE__])
        Logger.info("Reload tools registered with MCP server")
        :ok
      else
        # Fallback: register tools directly if tool provider not available
        Logger.debug(
          "ToolRegistry.register_tool_provider not available, skipping auto-registration"
        )

        :ok
      end
    rescue
      error ->
        Logger.error("Failed to register reload tools with MCP server", error: error)
        {:error, error}
    end
  end

  @doc """
  Broadcast reload events to MCP event stream.

  Notifies all connected MCP clients about reload status changes.
  """
  @spec broadcast_reload_event(atom(), map()) :: :ok
  def broadcast_reload_event(event_type, event_data) do
    event = %{
      type: event_type,
      data: event_data,
      timestamp: DateTime.utc_now(),
      source: "aiad_hot_reload"
    }

    # Broadcast to MCP event stream if available
    if Code.ensure_loaded?(Prismatic.MCP.PubSub) do
      Prismatic.MCP.PubSub.broadcast("mcp:system", {:mcp_event, event})
    end

    Logger.info("Reload event broadcasted", type: event_type, data: event_data)
    :ok
  end

  # ============================================================================
  # Health Check Integration
  # ============================================================================

  @doc """
  Health check for reload functionality.

  Returns status of reload system components for inclusion in
  overall MCP service health reporting.
  """
  @spec health_check() :: %{status: atom(), details: map()}
  def health_check do
    components = [
      {"AiadHotReload GenServer", check_genserver_health()},
      {"AIAD CLI availability", check_aiad_cli()},
      {"MCP integration", check_mcp_integration()},
      {"Trinity Bridge", check_trinity_bridge()}
    ]

    failed_components = Enum.filter(components, fn {_name, status} -> status != :ok end)

    overall_status = if Enum.empty?(failed_components), do: :healthy, else: :degraded

    details = %{
      components: Enum.into(components, %{}, fn {name, status} -> {name, status} end),
      failed_count: length(failed_components)
    }

    %{status: overall_status, details: details}
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp format_reload_success(result, component_type) do
    %{
      "status" => "success",
      "component_type" => component_type,
      "components_reloaded" => result.components_reloaded || [],
      "duration_ms" => result.duration_ms || 0,
      "snapshot_created" => result.snapshot_created || false,
      "verification_passed" => result.verification_passed || false,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp format_reload_error(message, reason) do
    %{
      "code" => "RELOAD_FAILED",
      "message" => message,
      "reason" => format_error_reason(reason),
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp format_error_reason(reason) when is_binary(reason), do: reason
  defp format_error_reason(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error_reason({phase, details}), do: "#{phase}: #{inspect(details)}"
  defp format_error_reason(reason), do: inspect(reason)

  defp format_datetime(nil), do: nil
  defp format_datetime(datetime), do: DateTime.to_iso8601(datetime)

  defp get_reload_history do
    # Retrieve reload history from persistent storage or ETS table
    case :ets.whereis(:prismatic_reload_history) do
      :undefined ->
        # Initialize ETS table if not exists
        :ets.new(:prismatic_reload_history, [:set, :public, :named_table])
        []

      _table ->
        # Retrieve history entries sorted by timestamp
        :ets.tab2list(:prismatic_reload_history)
        |> Enum.sort_by(fn {_key, entry} -> entry.timestamp end, :desc)
        |> Enum.take(50)
        |> Enum.map(fn {_key, entry} -> entry end)
    end
  rescue
    _error -> []
  end

  @max_reload_history 100

  @doc false
  @spec record_reload_event(atom(), map()) :: :ok
  def record_reload_event(event_type, details) do
    # Record reload event in history
    timestamp = DateTime.utc_now()
    event_id = :erlang.unique_integer([:positive, :monotonic])

    entry = %{
      id: event_id,
      type: event_type,
      timestamp: timestamp,
      details: details,
      success: Map.get(details, :success, true)
    }

    try do
      case :ets.whereis(:prismatic_reload_history) do
        :undefined ->
          :ets.new(:prismatic_reload_history, [:set, :public, :named_table])

        _table ->
          :ok
      end

      :ets.insert(:prismatic_reload_history, {event_id, entry})

      # Enforce bounded history to prevent unbounded memory growth
      enforce_history_limit()
    rescue
      _error -> :ok
    end
  end

  @doc """
  Clean up the reload history ETS table.

  Should be called during application shutdown to prevent ETS table orphaning.
  """
  @spec cleanup_reload_history() :: :ok
  def cleanup_reload_history do
    case :ets.whereis(:prismatic_reload_history) do
      :undefined -> :ok
      _table -> :ets.delete(:prismatic_reload_history)
    end

    :ok
  rescue
    ArgumentError -> :ok
  end

  defp enforce_history_limit do
    case :ets.whereis(:prismatic_reload_history) do
      :undefined ->
        :ok

      _table ->
        size = :ets.info(:prismatic_reload_history, :size)

        if size > @max_reload_history do
          # Get all entries sorted by id (monotonic, so oldest first)
          entries = :ets.tab2list(:prismatic_reload_history)
          sorted = Enum.sort_by(entries, fn {id, _entry} -> id end)
          to_remove = Enum.take(sorted, size - @max_reload_history)

          Enum.each(to_remove, fn {id, _entry} ->
            :ets.delete(:prismatic_reload_history, id)
          end)
        end
    end
  rescue
    _error -> :ok
  end

  # Helper function to safely check if hot-reload module is available
  defp ensure_hot_reload_available do
    module = PrismaticClaude.AiadHotReload

    if Code.ensure_loaded?(module) do
      {:ok, module}
    else
      {:error, :hot_reload_not_available}
    end
  end

  defp check_genserver_health do
    case ensure_hot_reload_available() do
      {:ok, module} ->
        case Process.whereis(module) do
          nil -> :not_running
          pid when is_pid(pid) -> :ok
        end

      {:error, _} ->
        :not_available
    end
  end

  defp check_aiad_cli do
    if File.exists?("./.aiad/bin/aiad") do
      :ok
    else
      :not_available
    end
  end

  defp check_mcp_integration do
    if Code.ensure_loaded?(Prismatic.MCP.ToolRegistry) do
      :ok
    else
      :not_available
    end
  end

  defp check_trinity_bridge do
    if Code.ensure_loaded?(AIAD.IndexerTrinityBridge) do
      :ok
    else
      :not_available
    end
  end
end

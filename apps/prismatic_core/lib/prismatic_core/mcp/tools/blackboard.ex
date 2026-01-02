defmodule PrismaticCore.MCP.Tools.Blackboard do
  @moduledoc """
  Production delegation wrapper for MCP Blackboard Tools.

  This module serves as an intelligent facade that delegates all Blackboard MCP tool
  operations to the production implementation in prismatic_mcp while providing
  graceful fallbacks and maintaining interface compatibility.

  ## Architecture

  This wrapper:
  - Delegates to Prismatic.MCP.Tools.Blackboard when available (production)
  - Provides minimal fallback tools when MCP is unavailable (development/testing)
  - Maintains full MCP tool schema compatibility
  - Eliminates circular dependencies between apps
  - Provides enhanced error handling and logging

  ## Tool Delegation

  All MCP tool definitions and executions are delegated to the production
  implementation. When unavailable, minimal stub tools are provided to prevent
  system failures during development or when MCP services are down.

  ## Usage

      # Get all available Blackboard tools
      tools = PrismaticCore.MCP.Tools.Blackboard.tool_definitions()

      # Execute a Blackboard operation
      {:ok, result} = PrismaticCore.MCP.Tools.Blackboard.execute_tool("blackboard.write", params)

  ## Migration from Stub

  This replaces the previous stub implementation with full production delegation.
  All tool operations now route through the unified MCP Blackboard system.
  """

  require Logger

  @production_module Prismatic.MCP.Tools.Blackboard
  @fallback_enabled Application.compile_env(:prismatic_core, :mcp_fallback_enabled, true)

  # ============================================================================
  # Public MCP Tool Interface
  # ============================================================================

  @doc """
  Returns comprehensive MCP tool definitions for Blackboard operations.

  Delegates to production implementation when available, providing full
  Blackboard tool suite. Falls back to minimal tools when MCP unavailable.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    case delegate_call(:tool_definitions, []) do
      {:ok, tools} ->
        Logger.debug("MCP Tools Blackboard: Delegated tool_definitions, #{length(tools)} tools available")
        tools

      {:error, :delegation_unavailable} ->
        Logger.debug("MCP Tools Blackboard: Using fallback tool definitions")
        fallback_tool_definitions()

      {:error, reason} ->
        Logger.warning("MCP Tools Blackboard: tool_definitions failed: #{inspect(reason)}")
        fallback_tool_definitions()
    end
  end

  @doc """
  Execute a Blackboard MCP tool operation.

  Delegates to production implementation for full functionality. Provides
  basic stub responses when MCP system is unavailable.

  ## Parameters

  - `tool_name` - Name of the tool to execute (e.g., "blackboard.write")
  - `params` - Tool parameters as defined in tool schema

  ## Returns

  - `{:ok, result}` - Tool execution successful
  - `{:error, reason}` - Tool execution failed

  ## Examples

      # Write a frame to the blackboard
      {:ok, result} = execute_tool("blackboard.write", %{
        "frame" => "user_session",
        "key" => "current_user",
        "value" => %{"user_id" => "123", "name" => "Alice"}
      })

      # Read from blackboard
      {:ok, result} = execute_tool("blackboard.read", %{
        "frame" => "user_session",
        "key" => "current_user"
      })
  """
  @spec execute_tool(String.t(), map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes tool given tool name and given params.

    iex> PrismaticCore.MCP.Tools.Blackboard.execute_tool("name_1", %{})
    result

    iex> PrismaticCore.MCP.Tools.Blackboard.execute_tool("name_2", %{})
    result

    iex> PrismaticCore.MCP.Tools.Blackboard.execute_tool("name_3", %{})
    result
  """
  def execute_tool(tool_name, params) when is_binary(tool_name) and is_map(params) do
    case delegate_call(:execute_tool, [tool_name, params]) do
      {:ok, result} ->
        Logger.debug("MCP Tools Blackboard: Delegated #{tool_name} successfully")
        {:ok, result}

      {:error, :delegation_unavailable} ->
        Logger.debug("MCP Tools Blackboard: Using fallback execution for #{tool_name}")
        fallback_execute_tool(tool_name, params)

      {:error, reason} ->
        Logger.warning("MCP Tools Blackboard: #{tool_name} failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec execute_tool(term(), term()) :: term()
  def execute_tool(tool_name, params) do
    Logger.error("MCP Tools Blackboard: Invalid parameters - tool_name: #{inspect(tool_name)}, params: #{inspect(params)}")
    {:error, %{"code" => "INVALID_PARAMS", "message" => "tool_name must be string, params must be map"}}
  end

  @doc """
  Get available tool names for Blackboard operations.

  Convenience function to extract just the tool names from tool definitions.
  """
  @spec available_tools() :: [String.t()]
  def available_tools do
    tool_definitions()
    |> Enum.map(& &1["name"])
    |> Enum.sort()
  end

  @doc """
  Check if a specific tool is available.

  ## Examples

      if PrismaticCore.MCP.Tools.Blackboard.tool_available?("blackboard.write") do
        # Use the tool
      end
  """
  @spec tool_available?(String.t()) :: boolean()
  def tool_available?(tool_name) when is_binary(tool_name) do
    tool_name in available_tools()
  end

  @doc """
  Validate tool parameters against schema.

  ## Parameters

  - `tool_name` - Name of the tool
  - `params` - Parameters to validate

  ## Returns

  - `:ok` - Parameters are valid
  - `{:error, reason}` - Parameters are invalid
  """
  @spec validate_params(String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Validates params given tool name and given params.

    iex> PrismaticCore.MCP.Tools.Blackboard.validate_params("name_1", %{})
    {:ok, validated}

    iex> PrismaticCore.MCP.Tools.Blackboard.validate_params("name_2", %{})
    {:ok, validated}

    iex> PrismaticCore.MCP.Tools.Blackboard.validate_params("name_3", %{})
    {:ok, validated}
  """
  def validate_params(tool_name, params) when is_binary(tool_name) and is_map(params) do
    case delegate_call(:validate_params, [tool_name, params]) do
      {:ok, :ok} -> :ok
      {:ok, result} -> result
      {:error, :delegation_unavailable} ->
        fallback_validate_params(tool_name, params)
      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Delegation Infrastructure
  # ============================================================================

  # Intelligent delegation with comprehensive error handling
  defp delegate_call(function_name, args) do
    if production_available?() do
      try do
        result = apply(@production_module, function_name, args)
        {:ok, result}
      rescue
        UndefinedFunctionError ->
          Logger.debug("Function #{function_name}/#{length(args)} not available in production module")
          {:error, :function_unavailable}

        error ->
          Logger.warning("Delegation to #{@production_module}.#{function_name} failed: #{inspect(error)}")
          {:error, :delegation_failed}
      catch
        :exit, reason ->
          Logger.warning("Delegation to #{@production_module}.#{function_name} exited: #{inspect(reason)}")
          {:error, :delegation_exited}
      end
    else
      {:error, :delegation_unavailable}
    end
  end

  # Check if production module is loaded and functional
  defp production_available? do
    Code.ensure_loaded?(@production_module) and
      function_exported?(@production_module, :tool_definitions, 0)
  end

  # ============================================================================
  # Fallback Implementation (Development/Testing Support)
  # ============================================================================

  # Minimal tool definitions when production system unavailable
  defp fallback_tool_definitions do
    if @fallback_enabled do
      [
        %{
          "name" => "blackboard.write",
          "description" => "Write a value to the Blackboard (fallback implementation)",
          "inputSchema" => %{
            "type" => "object",
            "properties" => %{
              "frame" => %{
                "type" => "string",
                "description" => "Blackboard frame identifier (e.g., 'agents', 'tasks', 'artifacts')"
              },
              "key" => %{
                "type" => "string",
                "description" => "Entry key within the frame"
              },
              "value" => %{
                "type" => "object",
                "description" => "Value to store (any JSON object)"
              },
              "ttl" => %{
                "type" => "integer",
                "description" => "Time-to-live in seconds (optional)",
                "minimum" => 1
              }
            },
            "required" => ["frame", "key", "value"]
          }
        },

        %{
          "name" => "blackboard.read",
          "description" => "Read a value from the Blackboard (fallback implementation)",
          "inputSchema" => %{
            "type" => "object",
            "properties" => %{
              "frame" => %{
                "type" => "string",
                "description" => "Blackboard frame identifier"
              },
              "key" => %{
                "type" => "string",
                "description" => "Entry key within the frame"
              }
            },
            "required" => ["frame", "key"]
          }
        },

        %{
          "name" => "blackboard.list",
          "description" => "List entries in a Blackboard frame (fallback implementation)",
          "inputSchema" => %{
            "type" => "object",
            "properties" => %{
              "frame" => %{
                "type" => "string",
                "description" => "Blackboard frame identifier"
              },
              "limit" => %{
                "type" => "integer",
                "description" => "Maximum number of entries to return",
                "minimum" => 1,
                "maximum" => 100,
                "default" => 20
              }
            },
            "required" => ["frame"]
          }
        },

        %{
          "name" => "blackboard.delete",
          "description" => "Delete an entry from the Blackboard (fallback implementation)",
          "inputSchema" => %{
            "type" => "object",
            "properties" => %{
              "frame" => %{
                "type" => "string",
                "description" => "Blackboard frame identifier"
              },
              "key" => %{
                "type" => "string",
                "description" => "Entry key to delete"
              }
            },
            "required" => ["frame", "key"]
          }
        },

        %{
          "name" => "blackboard.stats",
          "description" => "Get Blackboard system statistics (fallback implementation)",
          "inputSchema" => %{
            "type" => "object",
            "properties" => %{}
          }
        }
      ]
    else
      []
    end
  end

  # Fallback tool execution with stub responses
  defp fallback_execute_tool(tool_name, params) do
    if @fallback_enabled do
      Logger.debug("MCP Tools Blackboard: Executing fallback for #{tool_name}")

      case tool_name do
        "blackboard.write" ->
          {:ok, %{
            "success" => true,
            "frame" => params["frame"],
            "key" => params["key"],
            "stored" => true,
            "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            "mode" => "fallback"
          }}

        "blackboard.read" ->
          {:ok, %{
            "found" => false,
            "frame" => params["frame"],
            "key" => params["key"],
            "value" => nil,
            "message" => "Blackboard system unavailable - fallback mode",
            "mode" => "fallback"
          }}

        "blackboard.list" ->
          {:ok, %{
            "frame" => params["frame"],
            "entries" => [],
            "count" => 0,
            "message" => "Blackboard system unavailable - fallback mode",
            "mode" => "fallback"
          }}

        "blackboard.delete" ->
          {:ok, %{
            "success" => true,
            "frame" => params["frame"],
            "key" => params["key"],
            "deleted" => true,
            "message" => "Delete operation stubbed - fallback mode",
            "mode" => "fallback"
          }}

        "blackboard.stats" ->
          {:ok, %{
            "total_frames" => 0,
            "total_entries" => 0,
            "memory_usage" => 0,
            "uptime_seconds" => 0,
            "status" => "unavailable",
            "mode" => "fallback"
          }}

        _ ->
          {:error, %{
            "code" => "UNKNOWN_TOOL",
            "message" => "Unknown tool: #{tool_name}",
            "available_tools" => available_tools()
          }}
      end
    else
      {:error, %{
        "code" => "SERVICE_UNAVAILABLE",
        "message" => "Blackboard MCP service unavailable and fallback disabled"
      }}
    end
  end

  # Fallback parameter validation
  defp fallback_validate_params(tool_name, params) do
    case tool_name do
      "blackboard.write" ->
        cond do
          not is_binary(params["frame"]) -> {:error, "frame must be a string"}
          not is_binary(params["key"]) -> {:error, "key must be a string"}
          is_nil(params["value"]) -> {:error, "value is required"}
          true -> :ok
        end

      "blackboard.read" ->
        cond do
          not is_binary(params["frame"]) -> {:error, "frame must be a string"}
          not is_binary(params["key"]) -> {:error, "key must be a string"}
          true -> :ok
        end

      "blackboard.list" ->
        cond do
          not is_binary(params["frame"]) -> {:error, "frame must be a string"}
          true -> :ok
        end

      "blackboard.delete" ->
        cond do
          not is_binary(params["frame"]) -> {:error, "frame must be a string"}
          not is_binary(params["key"]) -> {:error, "key must be a string"}
          true -> :ok
        end

      "blackboard.stats" ->
        :ok

      _ ->
        {:error, "Unknown tool: #{tool_name}"}
    end
  end

  # ============================================================================
  # Development and Testing Utilities
  # ============================================================================

  @doc """
  Get delegation mode information for debugging.
  """
  @spec delegation_info() :: map()
  def delegation_info do
    %{
      production_module: @production_module,
      production_available: production_available?(),
      fallback_enabled: @fallback_enabled,
      tools_count: length(tool_definitions()),
      available_tools: available_tools()
    }
  end

  @doc """
  Force reload the production module (development utility).
  """
  @spec reload_production_module() :: :ok | {:error, term()}
  def reload_production_module do
    try do
      :code.purge(@production_module)
      :code.delete(@production_module)
      Code.ensure_loaded(@production_module)
      Logger.info("MCP Tools Blackboard: Reloaded production module #{@production_module}")
      :ok
    rescue
      error ->
        Logger.error("MCP Tools Blackboard: Failed to reload production module: #{inspect(error)}")
        {:error, error}
    end
  end
end

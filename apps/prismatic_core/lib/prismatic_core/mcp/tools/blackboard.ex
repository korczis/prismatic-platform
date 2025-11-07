defmodule Prismatic.MCP.Tools.Blackboard do
  @moduledoc """
  MCP Tools for Blackboard Operations stub.

  This module provides the interface needed by prismatic_mcp without
  creating circular dependencies. The actual implementation should be
  moved here from apps/prismatic/lib/prismatic/mcp/tools/blackboard.ex in a future
  refactoring to resolve the architectural dependency cycle.

  TODO(PLAT-2043): Move full MCP.Tools.Blackboard implementation from prismatic app
  to eliminate circular dependency (prismatic -> prismatic_mcp -> prismatic).
  """

  @doc """
  Returns MCP tool definitions for Blackboard operations.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    [
      %{
        "name" => "blackboard.get",
        "description" => "Retrieve a value from the blackboard by frame and key",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "frame" => %{
              "type" => "string",
              "description" => "Blackboard frame (e.g., 'agents', 'tasks', 'artifacts')"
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
        "name" => "blackboard.put",
        "description" => "Store a value in the blackboard",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "frame" => %{
              "type" => "string",
              "description" => "Blackboard frame"
            },
            "key" => %{
              "type" => "string",
              "description" => "Entry key"
            },
            "value" => %{
              "type" => "object",
              "description" => "Value to store (any JSON object)"
            }
          },
          "required" => ["frame", "key", "value"]
        }
      }
    ]
  end

  @doc """
  Execute a Blackboard tool.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_tool(tool_name, params) do
    require Logger
    Logger.debug("MCP.Tools.Blackboard.execute_tool: #{tool_name}")
    Logger.debug("  params: #{inspect(params)}")

    case tool_name do
      "blackboard.get" ->
        {:ok, %{"value" => nil, "found" => false}}

      "blackboard.put" ->
        {:ok, %{"stored" => true, "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()}}

      _ ->
        {:error, %{"code" => "UNKNOWN_TOOL", "message" => "Unknown tool: #{tool_name}"}}
    end
  end
end

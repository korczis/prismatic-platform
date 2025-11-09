defmodule PrismaticCore.MCP.Tools.Blackboard do
  @moduledoc """
  MCP Tools for Blackboard Operations - Core stub for prismatic_mcp delegation.

  This stub exists in prismatic_core to avoid circular dependencies. The actual
  production implementation lives in prismatic_mcp at Prismatic.MCP.Tools.Blackboard.

  ## Migration Notice

  PLAT-2043 has been completed. The production implementation is now at:
  - `apps/prismatic_mcp/lib/prismatic/mcp/tools/blackboard.ex`

  This stub remains for backward compatibility and should delegate to the
  production implementation when available.
  """

  @doc """
  Returns MCP tool definitions for Blackboard operations.

  Delegates to production implementation if available, otherwise returns minimal stub.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    if Code.ensure_loaded?(Prismatic.MCP.Tools.Blackboard) and
       function_exported?(Prismatic.MCP.Tools.Blackboard, :tool_definitions, 0) do
      apply(Prismatic.MCP.Tools.Blackboard, :tool_definitions, [])
    else
      stub_tool_definitions()
    end
  end

  @doc """
  Execute a Blackboard tool.

  Delegates to production implementation if available, otherwise uses stub.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_tool(tool_name, params) do
    if Code.ensure_loaded?(Prismatic.MCP.Tools.Blackboard) and
       function_exported?(Prismatic.MCP.Tools.Blackboard, :execute_tool, 2) do
      apply(Prismatic.MCP.Tools.Blackboard, :execute_tool, [tool_name, params])
    else
      stub_execute_tool(tool_name, params)
    end
  end

  ## Stub Implementation (fallback)

  defp stub_tool_definitions do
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

  defp stub_execute_tool(tool_name, params) do
    require Logger
    Logger.debug("MCP.Tools.Blackboard.execute_tool (STUB): #{tool_name}")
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

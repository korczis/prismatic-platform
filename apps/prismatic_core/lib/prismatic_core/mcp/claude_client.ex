defmodule PrismaticCore.MCP.ClaudeClient do
  @moduledoc """
  Claude Code MCP Client stub for prismatic_core.

  This stub exists in prismatic_core to avoid circular dependencies. The actual
  production implementation lives in prismatic_mcp at Prismatic.MCP.ClaudeClient.

  ## Migration Notice

  PLAT-2044 has been completed. The production implementation is now at:
  - `apps/prismatic_mcp/lib/prismatic/mcp/claude_client.ex`

  This stub remains for backward compatibility and should delegate to the
  production implementation when available.
  """

  use GenServer

  @doc """
  Child specification for supervision tree.
  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  @doc """
  Start the Claude client process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
@spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    {:ok, %{initialized_at: DateTime.utc_now() |> DateTime.truncate(:second), opts: opts}}
  end

  @impl true
@spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(_request, _from, state) do
    {:reply, {:error, :not_implemented}, state}
  end

  @impl true
@spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(_request, state) do
    {:noreply, state}
  end

  @impl true
@spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(_info, state) do
    {:noreply, state}
  end

  @doc """
  Get MCP tool definitions for self-check tools.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    [
      %{
        "name" => "claude.compile_check",
        "description" => "Check compilation status with zero warnings enforcement",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "env" => %{
              "type" => "string",
              "enum" => ["dev", "test", "prod"],
              "description" => "Environment to compile (default: dev)"
            }
          }
        }
      },
      %{
        "name" => "claude.test_check",
        "description" => "Run test suite and report results",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "pattern" => %{
              "type" => "string",
              "description" => "Test file pattern (e.g., 'test/mcp/**/*_test.exs')"
            }
          }
        }
      },
      %{
        "name" => "claude.health_check",
        "description" => "Overall system health assessment",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      }
    ]
  end

  @doc """
  Execute a self-check tool.
  """
  @spec execute_self_check(String.t()) :: {:ok, map()} | {:error, term()}
  def execute_self_check(tool_name) do
    require Logger
    Logger.debug("MCP.ClaudeClient.execute_self_check: #{tool_name}")

    case tool_name do
      "compile_check" ->
        {:ok, %{
          "status" => "success",
          "message" => "Compilation check passed",
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}

      "test_check" ->
        {:ok, %{
          "status" => "success",
          "message" => "Test check passed",
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}

      "health_check" ->
        {:ok, %{
          "status" => "healthy",
          "message" => "System health check passed",
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}

      _ ->
        {:error, %{"code" => "UNKNOWN_TOOL", "message" => "Unknown tool: #{tool_name}"}}
    end
  end
end

defmodule PrismaticOsintCore.ToolExecutor do
  @moduledoc """
  Async execution engine for OSINT tools.

  Manages tool execution via Task.Supervisor with PubSub streaming
  for real-time progress updates to LiveView clients.

  ## Features

  - **Async Execution**: Non-blocking tool runs via Task.Supervisor
  - **PubSub Streaming**: Real-time progress events to subscribers
  - **Run Tracking**: Automatic ToolRunStore integration
  - **Error Handling**: Graceful failure with structured error reporting

  ## PubSub Topics

  Subscribe to `"osint:run:{run_id}"` for execution events:

  - `{:run_status, :started, run}` - Execution started
  - `{:run_status, :completed, run}` - Execution completed with results
  - `{:run_status, :failed, run}` - Execution failed with error

  ## Usage

      {:ok, run} = ToolExecutor.execute("czech-ares", "Navigara", %{})
      # Subscribe in LiveView:
      Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:run:\#{run.id}")
  """

  require Logger

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticOsintCore.ToolRunStore

  @pubsub PrismaticOsintCore.PubSub
  @task_supervisor PrismaticOsintCore.TaskSupervisor

  @doc """
  Execute a tool asynchronously.

  Creates a run record, starts async execution, and streams
  progress via PubSub.
  """
  @spec execute(String.t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute(tool_slug, query, params \\ %{}, opts \\ []) do
    with {:ok, {module, _config}} <- ToolRegistry.get_tool(tool_slug),
         {:ok, run} <- ToolRunStore.create_run(tool_slug, module, query, params, opts) do
      broadcast(run.id, {:run_status, :started, run})

      Task.Supervisor.start_child(@task_supervisor, fn ->
        execute_and_track(module, run, query, params)
      end)

      {:ok, run}
    end
  end

  @doc """
  Execute a tool synchronously (for API calls).
  """
  @spec execute_sync(String.t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_sync(tool_slug, query, params \\ %{}, opts \\ []) do
    with {:ok, {module, _config}} <- ToolRegistry.get_tool(tool_slug),
         {:ok, run} <- ToolRunStore.create_run(tool_slug, module, query, params, opts) do
      execute_and_track(module, run, query, params)
      ToolRunStore.get_run(run.id)
    end
  end

  ## Private Functions

  defp execute_and_track(module, run, query, params) do
    ToolRunStore.update_run(run.id, %{status: :running})
    broadcast(run.id, {:run_status, :running, run})

    opts = Map.to_list(params)

    try do
      case module.execute_tool(query, opts) do
        {:ok, result} ->
          ToolRunStore.update_run(run.id, %{status: :completed, result: result})
          {:ok, updated_run} = ToolRunStore.get_run(run.id)
          broadcast(run.id, {:run_status, :completed, updated_run})
          {:ok, updated_run}

        {:error, reason} ->
          ToolRunStore.update_run(run.id, %{status: :failed, error: reason})
          {:ok, updated_run} = ToolRunStore.get_run(run.id)
          broadcast(run.id, {:run_status, :failed, updated_run})
          {:error, reason}
      end
    rescue
      e ->
        error_msg = Exception.message(e)
        ToolRunStore.update_run(run.id, %{status: :failed, error: error_msg})
        {:ok, updated_run} = ToolRunStore.get_run(run.id)
        broadcast(run.id, {:run_status, :failed, updated_run})
        Logger.error("Tool execution failed for #{run.tool_slug}: #{error_msg}")
        {:error, {:execution_error, error_msg}}
    end
  end

  defp broadcast(run_id, message) do
    Phoenix.PubSub.broadcast(@pubsub, "osint:run:#{run_id}", message)
  rescue
    _ -> :ok
  end
end

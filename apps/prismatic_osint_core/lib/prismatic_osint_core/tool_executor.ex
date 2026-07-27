defmodule PrismaticOsintCore.ToolExecutor do
  @moduledoc """
  Async execution engine for OSINT tools.

  Manages tool execution via Task.Supervisor with PubSub streaming
  for real-time progress updates to LiveView clients.

  ## Features

  - **Async Execution**: Non-blocking tool runs via Task.Supervisor
  - **Sync Execution**: Blocking execution with timeout support for API calls
  - **PubSub Streaming**: Real-time progress events to multiple topics
  - **Run Tracking**: Automatic ToolRunStore integration
  - **Error Handling**: Graceful failure with structured error reporting

  ## PubSub Topics

  Events are broadcast to three topics simultaneously:

  - `"osint:run:{run_id}"` - Run-specific topic for tracking individual executions
  - `"osint:execution"` - Global topic for monitoring all executions
  - `"osint:tool:{tool_slug}"` - Tool-specific topic for per-tool monitoring

  Event formats:

  - `{:run_status, :started, run}` - Execution started (status: :running)
  - `{:run_status, :completed, run}` - Execution completed with results
  - `{:run_status, :failed, run}` - Execution failed with error

  ## Usage

      {:ok, run} = ToolExecutor.execute("czech-ares", "Navigara", %{})
      # Subscribe in LiveView:
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:run:\#{run.id}")
  """

  require Logger

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticOsintCore.ToolRunStore

  @pubsub Prismatic.PubSub
  @task_supervisor PrismaticOsintCore.TaskSupervisor

  @doc """
  Execute a tool asynchronously.

  Creates a run record, starts async execution, and streams
  progress via PubSub. Returns immediately with the pending run.
  """
  @spec execute(String.t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute(tool_slug, query, params \\ %{}, opts \\ []) do
    params = normalize_params(params)

    with {:ok, {module, _config}} <- resolve_tool(tool_slug),
         {:ok, run} <- ToolRunStore.create_run(tool_slug, module, query, params, opts) do
      Task.Supervisor.start_child(@task_supervisor, fn ->
        execute_and_track(module, run, query, params)
      end)

      {:ok, run}
    end
  end

  @doc """
  Execute a tool synchronously with timeout support (for API calls).

  Blocks until execution completes or timeout is reached.
  Timeout defaults to 30 seconds, configurable via `timeout` opt.
  """
  @spec execute_sync(String.t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_sync(tool_slug, query, params \\ %{}, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    params = normalize_params(params)

    with {:ok, {module, _config}} <- resolve_tool(tool_slug),
         {:ok, run} <- ToolRunStore.create_run(tool_slug, module, query, params, opts) do
      task =
        Task.Supervisor.async_nolink(@task_supervisor, fn ->
          execute_and_track(module, run, query, params)
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, _result} ->
          ToolRunStore.get_run(run.id)

        {:exit, _reason} ->
          case ToolRunStore.get_run(run.id) do
            {:ok, %{status: :failed}} = result ->
              result

            _ ->
              ToolRunStore.update_run(run.id, %{
                status: :failed,
                error: "Task crashed unexpectedly"
              })

              ToolRunStore.get_run(run.id)
          end

        nil ->
          ToolRunStore.update_run(run.id, %{
            status: :failed,
            error: "Execution timeout after #{timeout}ms"
          })

          ToolRunStore.get_run(run.id)
      end
    end
  end

  ## Private Functions

  defp execute_and_track(module, run, query, params) do
    ToolRunStore.update_run(run.id, %{status: :running})
    {:ok, running_run} = ToolRunStore.get_run(run.id)
    broadcast(run.id, run.tool_slug, {:run_status, :started, running_run})

    try do
      case PrismaticOsintCore.Tool.default_execute(module, query, params, []) do
        {:ok, result} ->
          complete_run(run, result)

        {:error, reason} ->
          error_str = if is_binary(reason), do: reason, else: inspect(reason)
          ToolRunStore.update_run(run.id, %{status: :failed, error: error_str})
          {:ok, updated_run} = ToolRunStore.get_run(run.id)
          broadcast(run.id, run.tool_slug, {:run_status, :failed, updated_run})
          {:error, reason}
      end
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, KeyError, ErlangError] ->
        error_msg = Exception.message(e)
        ToolRunStore.update_run(run.id, %{status: :failed, error: error_msg})
        {:ok, updated_run} = ToolRunStore.get_run(run.id)
        broadcast(run.id, run.tool_slug, {:run_status, :failed, updated_run})
        Logger.error("Tool execution failed for #{run.tool_slug}: #{error_msg}")
        {:error, {:execution_error, error_msg}}
    end
  end

  # ADR-028 Workstream 1+4: a completed run is only reported as completed
  # when its provenance (artifact + tool run row) was durably recorded or
  # explicitly degraded. A failed provenance write marks the run failed -
  # never silent success.
  defp complete_run(run, result) do
    case ToolRunStore.update_run(run.id, %{status: :completed, result: result}) do
      {:ok, updated_run} ->
        broadcast(run.id, run.tool_slug, {:run_status, :completed, updated_run})
        {:ok, updated_run}

      {:error, :provenance_write_failed} ->
        ToolRunStore.update_run(run.id, %{
          status: :failed,
          error: "provenance_write_failed: run result could not be durably recorded"
        })

        failed_run =
          case ToolRunStore.get_run(run.id) do
            {:ok, current} -> current
            {:error, :not_found} -> Map.merge(run, %{status: :failed})
          end

        broadcast(run.id, run.tool_slug, {:run_status, :failed, failed_run})

        Logger.error(
          "Provenance write failed for run #{run.id} (#{run.tool_slug}); run marked failed"
        )

        {:error, :provenance_write_failed}

      {:error, reason} ->
        Logger.error(
          "Failed to record completion for run #{run.id} (#{run.tool_slug}): #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  defp broadcast(run_id, tool_slug, message) do
    Phoenix.PubSub.broadcast(@pubsub, "osint:run:#{run_id}", message)
    Phoenix.PubSub.broadcast(@pubsub, "osint:execution", message)
    Phoenix.PubSub.broadcast(@pubsub, "osint:tool:#{tool_slug}", message)
  rescue
    _e in [ArgumentError, UndefinedFunctionError] -> :ok
  end

  defp resolve_tool(nil), do: {:error, :tool_not_found}
  defp resolve_tool(""), do: {:error, :tool_not_found}

  defp resolve_tool(slug) when is_binary(slug) do
    case ToolRegistry.get_tool(slug) do
      {:ok, result} -> {:ok, result}
      {:error, :not_found} -> {:error, :tool_not_found}
      error -> error
    end
  end

  defp resolve_tool(_), do: {:error, :tool_not_found}

  defp normalize_params(nil), do: %{}
  defp normalize_params(params) when is_map(params), do: params
  defp normalize_params(_), do: %{}
end

defmodule Prismatic.Audit.CommandExecutionRouter do
  @moduledoc """
  Central Command Execution Router (CER) - Unified entry point for all command
  execution across the platform with comprehensive audit trail integration.

  Normalizes command execution from multiple entry points:
  - Mix tasks
  - REST API calls
  - AIAD commands
  - LiveView actions
  - MCP operations

  Provides:
  - Unified audit trail through UCEAT
  - Pre/post execution hooks
  - Error handling and recovery
  - Performance monitoring
  - Compliance enforcement
  """

  require Logger
  alias Prismatic.Audit.{ExecutionContext, UnifiedCommandExecutionAuditTrail}
  alias Phoenix.PubSub

  @type execution_result :: {:ok, term()} | {:error, term()}
  @type hook_result :: :ok | {:error, term()}

  @pubsub_topic "command_execution"

  # Public API

  @doc """
  Execute a command through the centralized router with full audit trail.

  ## Parameters
  - context: ExecutionContext struct
  - handler: Function or module+function to execute
  - opts: Execution options

  ## Options
  - timeout: Execution timeout in ms (default: 30_000)
  - retry: Retry configuration
  - hooks: Additional pre/post hooks
  - compliance_frameworks: List of applicable compliance frameworks

  ## Examples
      # Mix task execution
      context = ExecutionContext.new(:mix_task, "mix quality.gates")
      CommandExecutionRouter.execute(context, fn -> Mix.Task.run("quality.gates") end)

      # REST API execution
      context = ExecutionContext.new(:rest_api, "/api/v1/agents/search", %{
        user_id: "user_123",
        params: %{query: "security"}
      })
      CommandExecutionRouter.execute(context, {MyModule, :search_agents, [params]})

      # AIAD command execution
      context = ExecutionContext.new(:aiad, "/orchestrate", %{
        user_id: "user_789",
        session_id: "session_abc",
        params: %{action: "proceed"}
      })
      CommandExecutionRouter.execute(context, fn -> AIAD.orchestrate(params) end)
  """
  @spec execute(ExecutionContext.t(), function() | {module(), atom(), list()}, keyword()) ::
          execution_result()
  def execute(context, handler, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with :ok <- validate_execution_context(context),
         :ok <- record_start_event(context, opts),
         :ok <- run_pre_execution_hooks(context, opts),
         {:ok, result} <- execute_with_monitoring(context, handler, opts),
         :ok <- run_post_execution_hooks(context, result, opts),
         :ok <- record_complete_event(context, result, start_time) do
      broadcast_completion(context, result)
      {:ok, result}
    else
      {:error, reason} = error ->
        record_error_event(context, reason, start_time)
        broadcast_error(context, reason)
        error
    end
  end

  @doc """
  Execute a command asynchronously with audit trail.

  Returns immediately with execution_id, execution continues in background.
  """
  @spec execute_async(ExecutionContext.t(), function() | {module(), atom(), list()}, keyword()) ::
          {:ok, String.t()}
  def execute_async(context, handler, opts \\ []) do
    execution_id = context.execution_id

    Task.start(fn ->
      case execute(context, handler, opts) do
        {:ok, result} ->
          Logger.info("[CER] Async execution completed: #{execution_id}")
          {:ok, result}

        {:error, reason} ->
          Logger.error(
            "[CER] Async execution failed: #{execution_id}, reason: #{inspect(reason)}"
          )

          {:error, reason}
      end
    end)

    {:ok, execution_id}
  end

  @doc """
  Register a global pre-execution hook.

  Hook function receives ExecutionContext and should return :ok or {:error, reason}.
  """
  @spec register_pre_hook(atom(), function()) :: :ok
  def register_pre_hook(name, hook_fn) when is_atom(name) and is_function(hook_fn, 1) do
    hooks = Application.get_env(:prismatic, :command_execution_pre_hooks, [])
    new_hooks = Keyword.put(hooks, name, hook_fn)
    Application.put_env(:prismatic, :command_execution_pre_hooks, new_hooks)
    :ok
  end

  @doc """
  Register a global post-execution hook.

  Hook function receives ExecutionContext, result, and should return :ok or {:error, reason}.
  """
  @spec register_post_hook(atom(), function()) :: :ok
  def register_post_hook(name, hook_fn) when is_atom(name) and is_function(hook_fn, 2) do
    hooks = Application.get_env(:prismatic, :command_execution_post_hooks, [])
    new_hooks = Keyword.put(hooks, name, hook_fn)
    Application.put_env(:prismatic, :command_execution_post_hooks, new_hooks)
    :ok
  end

  @doc """
  Get execution status for an execution_id.
  """
  @spec get_execution_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_execution_status(execution_id) do
    UnifiedCommandExecutionAuditTrail.get_execution_trail(execution_id)
    |> case do
      {:ok, []} ->
        {:error, :not_found}

      {:ok, records} ->
        status = determine_execution_status(records)
        {:ok, build_status_summary(records, status)}

      error ->
        error
    end
  end

  @doc """
  Cancel a running execution if possible.
  """
  @spec cancel_execution(String.t(), String.t()) :: :ok | {:error, term()}
  def cancel_execution(execution_id, reason \\ "cancelled_by_user") do
    # This is a simplified implementation - full cancellation would require
    # task tracking and coordination with the actual execution process
    context = %ExecutionContext{
      execution_id: execution_id,
      initiator: :internal,
      command: "cancel_execution",
      timestamp: DateTime.utc_now()
    }

    record_error_event(context, reason, 0)
    broadcast_cancellation(execution_id, reason)
    :ok
  end

  # Integration helpers for different entry points

  @doc """
  Helper for Mix task integration.
  """
  @spec execute_mix_task(String.t(), list(), keyword()) :: execution_result()
  def execute_mix_task(task_name, args \\ [], opts \\ []) do
    context =
      ExecutionContext.new(:mix_task, "mix #{task_name}", %{
        params: %{args: args},
        metadata: %{task_module: "Mix.Tasks.#{Macro.camelize(task_name)}"}
      })

    handler = fn ->
      Mix.Task.run(task_name, args)
    end

    execute(context, handler, opts)
  end

  @doc """
  Helper for REST API integration.
  """
  @spec execute_api_call(String.t(), map(), keyword()) :: execution_result()
  def execute_api_call(endpoint, request_data, opts \\ []) do
    context =
      ExecutionContext.new(:rest_api, endpoint, %{
        user_id: Map.get(request_data, :user_id),
        session_id: Map.get(request_data, :session_id),
        params: Map.get(request_data, :params, %{}),
        metadata: %{
          method: Map.get(request_data, :method, "GET"),
          ip_address: Map.get(request_data, :ip_address)
        }
      })

    # Extract handler from opts or default
    handler = Keyword.get(opts, :handler) || fn -> {:ok, "api_call_executed"} end

    execute(context, handler, opts)
  end

  @doc """
  Helper for AIAD command integration.
  """
  @spec execute_aiad_command(String.t(), map(), keyword()) :: execution_result()
  def execute_aiad_command(command_name, command_data, opts \\ []) do
    context =
      ExecutionContext.new(:aiad, command_name, %{
        user_id: Map.get(command_data, :user_id),
        session_id: Map.get(command_data, :session_id),
        params: Map.get(command_data, :params, %{}),
        metadata: %{
          gitlab_issue_id: Map.get(command_data, :gitlab_issue_id),
          complexity: Map.get(command_data, :complexity),
          estimated_duration: Map.get(command_data, :estimated_duration)
        }
      })

    # AIAD commands need special handling for GitLab integration
    opts = Keyword.put(opts, :compliance_frameworks, [:gitlab_integration])

    handler = Keyword.get(opts, :handler) || fn -> {:ok, "aiad_command_executed"} end

    execute(context, handler, opts)
  end

  @doc """
  Helper for LiveView action integration.
  """
  @spec execute_liveview_action(String.t(), map(), keyword()) :: execution_result()
  def execute_liveview_action(action_name, action_data, opts \\ []) do
    context =
      ExecutionContext.new(:liveview, action_name, %{
        user_id: Map.get(action_data, :user_id),
        session_id: Map.get(action_data, :session_id),
        params: Map.get(action_data, :params, %{}),
        metadata: %{
          live_view_module: Map.get(action_data, :live_view_module),
          socket_id: Map.get(action_data, :socket_id)
        }
      })

    handler = Keyword.get(opts, :handler) || fn -> {:ok, "liveview_action_executed"} end

    execute(context, handler, opts)
  end

  # Private Implementation

  defp validate_execution_context(context) do
    ExecutionContext.validate_for_audit(context)
  end

  defp record_start_event(context, opts) do
    event_data = %{
      timeout: Keyword.get(opts, :timeout, 30_000),
      compliance_frameworks: Keyword.get(opts, :compliance_frameworks, []),
      estimated_duration_ms: estimate_duration(context),
      complexity: determine_complexity(context)
    }

    UnifiedCommandExecutionAuditTrail.record_event(context, :start, event_data)
  end

  defp record_complete_event(context, result, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    event_data = %{
      duration_ms: duration_ms,
      result_type: determine_result_type(result),
      success: true,
      memory_usage_mb: get_memory_usage(),
      cpu_usage_percent: get_cpu_usage()
    }

    UnifiedCommandExecutionAuditTrail.record_event(context, :complete, event_data)
  end

  defp record_error_event(context, reason, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = if start_time > 0, do: end_time - start_time, else: 0

    event_data = %{
      duration_ms: duration_ms,
      error: inspect(reason),
      success: false,
      memory_usage_mb: get_memory_usage(),
      cpu_usage_percent: get_cpu_usage()
    }

    UnifiedCommandExecutionAuditTrail.record_event(context, :error, event_data)
  end

  defp run_pre_execution_hooks(context, opts) do
    global_hooks = Application.get_env(:prismatic, :command_execution_pre_hooks, [])
    local_hooks = Keyword.get(opts, :pre_hooks, [])
    all_hooks = global_hooks ++ local_hooks

    run_hooks(all_hooks, [context])
  end

  defp run_post_execution_hooks(context, result, opts) do
    global_hooks = Application.get_env(:prismatic, :command_execution_post_hooks, [])
    local_hooks = Keyword.get(opts, :post_hooks, [])
    all_hooks = global_hooks ++ local_hooks

    run_hooks(all_hooks, [context, result])
  end

  defp run_hooks(hooks, args) do
    Enum.reduce_while(hooks, :ok, fn {name, hook_fn}, _acc ->
      case apply_hook(hook_fn, args) do
        :ok ->
          {:cont, :ok}

        {:error, reason} ->
          Logger.warning("[CER] Hook #{name} failed: #{inspect(reason)}")
          {:halt, {:error, {:hook_failed, name, reason}}}
      end
    end)
  end

  defp apply_hook(hook_fn, args) when is_function(hook_fn) do
    try do
      apply(hook_fn, args)
    rescue
      error ->
        {:error, {:hook_exception, error}}
    end
  end

  defp execute_with_monitoring(context, handler, _opts) do
    try do
      case handler do
        {module, function, args} ->
          apply(module, function, args)

        fun when is_function(fun, 0) ->
          fun.()

        fun when is_function(fun, 1) ->
          fun.(context)

        _ ->
          {:error, :invalid_handler}
      end
    rescue
      error ->
        {:error, {:execution_exception, error}}
    catch
      :exit, reason ->
        {:error, {:execution_exit, reason}}
    end
  end

  defp broadcast_completion(context, result) do
    message = {:command_completed, context.execution_id, result}
    PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, message)
  end

  defp broadcast_error(context, reason) do
    message = {:command_failed, context.execution_id, reason}
    PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, message)
  end

  defp broadcast_cancellation(execution_id, reason) do
    message = {:command_cancelled, execution_id, reason}
    PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, message)
  end

  defp determine_execution_status(records) do
    phases = MapSet.new(records, & &1.phase)

    cond do
      MapSet.member?(phases, :error) -> :failed
      MapSet.member?(phases, :complete) -> :completed
      MapSet.member?(phases, :start) -> :running
      true -> :unknown
    end
  end

  defp build_status_summary(records, status) do
    start_record = Enum.find(records, &(&1.phase == :start))
    latest_record = Enum.max_by(records, & &1.timestamp, DateTime)

    duration =
      if start_record do
        case status do
          :completed ->
            complete_record = Enum.find(records, &(&1.phase == :complete))

            if complete_record and complete_record.event_data do
              complete_record.event_data["duration_ms"]
            end

          :failed ->
            error_record = Enum.find(records, &(&1.phase == :error))

            if error_record and error_record.event_data do
              error_record.event_data["duration_ms"]
            end

          :running ->
            DateTime.diff(DateTime.utc_now(), start_record.timestamp, :millisecond)

          _ ->
            nil
        end
      end

    %{
      execution_id: start_record.execution_id,
      status: status,
      command: start_record.command,
      initiator: start_record.initiator,
      started_at: start_record.timestamp,
      duration_ms: duration,
      phase_count: length(records),
      latest_phase: latest_record.phase,
      latest_update: latest_record.timestamp
    }
  end

  defp estimate_duration(%ExecutionContext{command: command, initiator: initiator}) do
    # Simple heuristic-based duration estimation
    base_estimate =
      case initiator do
        # Mix tasks typically 5s
        :mix_task -> 5_000
        # API calls typically 1s
        :rest_api -> 1_000
        # AIAD commands typically 30s
        :aiad -> 30_000
        # LiveView actions typically 100ms
        :liveview -> 100
        # MCP operations typically 2s
        :mcp -> 2_000
        _ -> 1_000
      end

    # Adjust based on command patterns
    multiplier =
      cond do
        String.contains?(command, "orchestrate") -> 5.0
        String.contains?(command, "test") -> 3.0
        String.contains?(command, "deploy") -> 4.0
        String.contains?(command, "search") -> 0.5
        String.contains?(command, "health") -> 0.1
        true -> 1.0
      end

    trunc(base_estimate * multiplier)
  end

  defp determine_complexity(%ExecutionContext{command: command, params: params}) do
    param_complexity = if map_size(params) > 10, do: 1, else: 0

    command_complexity =
      cond do
        String.contains?(command, ["orchestrate", "architect", "analyze"]) -> 3
        String.contains?(command, ["deploy", "migrate", "refactor"]) -> 2
        String.contains?(command, ["test", "search", "validate"]) -> 1
        true -> 0
      end

    total = param_complexity + command_complexity

    cond do
      total == 0 -> :simple
      total == 1 -> :medium
      total in 2..3 -> :complex
      true -> :ultra
    end
  end

  defp determine_result_type(result) do
    case result do
      {:ok, _} -> :success
      {:error, _} -> :error
      :ok -> :success
      nil -> :void
      _ -> :value
    end
  end

  defp get_memory_usage do
    try do
      memory = :erlang.memory(:total)
      # Convert to MB
      memory / 1_048_576
    rescue
      _ -> nil
    end
  end

  defp get_cpu_usage do
    try do
      # Convert to percentage
      :cpu_sup.avg1() / 256 * 100
    rescue
      _ -> nil
    end
  end
end

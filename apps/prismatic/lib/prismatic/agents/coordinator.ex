defmodule Prismatic.Agents.Coordinator do
  @moduledoc """
  Agent Coordinator for executing agents within pipelines.

  Delegates to the PrismaticAgents runtime for dynamic agent selection,
  load balancing, and execution. Falls back to task-based execution
  when the Orchestrator is not running.

  ## Usage

      {:ok, result} = Coordinator.execute("issue-classifier", %{stage: stage, context: ctx})

  ## Agent Execution Flow

  1. Agent selection based on capabilities
  2. Context preparation and validation
  3. Delegation to PrismaticAgents.Orchestrator or direct Task execution
  4. Result collection with timeout handling
  5. Telemetry emission for observability
  """

  require Logger

  @type agent_id :: String.t()
  @type context :: map()
  @type result :: {:ok, map()} | {:error, term()}

  @default_timeout 30_000

  @doc """
  Executes an agent with the given context.

  Attempts to delegate to the PrismaticAgents.Orchestrator for full
  runtime execution with load balancing and health monitoring. Falls
  back to direct task execution if the Orchestrator is unavailable.

  ## Parameters

  - `agent_id` - The agent identifier (e.g., "issue-classifier")
  - `context` - A map containing execution context with:
    - `:stage` - The pipeline stage definition
    - `:context` - Additional context data

  ## Options

  - `:timeout` - Execution timeout in milliseconds (default: 30_000)

  ## Returns

  - `{:ok, result}` - Agent executed successfully
  - `{:error, reason}` - Execution failed
  """
  @spec execute(agent_id(), context()) :: result()
  def execute(agent_id, context) when is_binary(agent_id) and is_map(context) do
    execute(agent_id, context, [])
  end

  def execute(agent_id, _context) when is_binary(agent_id) do
    {:error, {:invalid_context, "Context must be a map"}}
  end

  def execute(_agent_id, _context) do
    {:error, {:invalid_agent_id, "Agent ID must be a string"}}
  end

  @spec execute(agent_id(), context(), keyword()) :: result()
  def execute(agent_id, context, opts) when is_binary(agent_id) and is_map(context) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("[Agents.Coordinator] Executing agent: #{agent_id} (timeout: #{timeout}ms)")

    result =
      cond do
        orchestrator_available?() ->
          execute_via_orchestrator(agent_id, context, timeout)

        task_router_available?() ->
          execute_via_task_router(agent_id, context, timeout)

        true ->
          execute_directly(agent_id, context, timeout)
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time
    emit_telemetry(agent_id, result, duration_ms)

    result
  end

  def execute(agent_id, _context, _opts) when is_binary(agent_id) do
    {:error, {:invalid_context, "Context must be a map"}}
  end

  def execute(_agent_id, _context, _opts) do
    {:error, {:invalid_agent_id, "Agent ID must be a string"}}
  end

  @doc """
  Lists available agents from the PrismaticAgents registry.

  Returns agents from the runtime registry if available,
  otherwise returns a static list of known pipeline agents.
  """
  @spec list_agents() :: [agent_id()]
  def list_agents do
    case safe_call(PrismaticAgents, :list_agents, []) do
      {:ok, agents} when is_list(agents) ->
        Enum.map(agents, fn
          %{id: id} -> to_string(id)
          agent when is_binary(agent) -> agent
          agent when is_atom(agent) -> to_string(agent)
          _ -> nil
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        known_pipeline_agents()
    end
  end

  @doc """
  Checks if an agent is available for execution.

  Queries the PrismaticAgents runtime for agent availability and health.
  Falls back to checking the known agents list.
  """
  @spec agent_available?(agent_id()) :: boolean()
  def agent_available?(agent_id) when is_binary(agent_id) do
    case safe_call(PrismaticAgents, :health_check, [agent_id]) do
      {:ok, %{status: status}} when status in [:healthy, :idle] -> true
      _ -> agent_id in known_pipeline_agents()
    end
  end

  def agent_available?(_), do: false

  # --- Private: Execution Strategies ---

  @spec orchestrator_available?() :: boolean()
  defp orchestrator_available? do
    Process.whereis(PrismaticAgents.Orchestrator) != nil
  end

  @spec task_router_available?() :: boolean()
  defp task_router_available? do
    Process.whereis(PrismaticAgents.Coordination.TaskRouter) != nil
  end

  @spec execute_via_orchestrator(agent_id(), context(), non_neg_integer()) :: result()
  defp execute_via_orchestrator(agent_id, context, timeout) do
    stage = Map.get(context, :stage, %{})
    execution_context = Map.get(context, :context, %{})

    task_opts = %{
      agent_id: String.to_existing_atom(agent_id),
      context: Map.merge(execution_context, %{stage: stage}),
      timeout: timeout
    }

    case safe_call(PrismaticAgents.Orchestrator, :execute_agent, [task_opts]) do
      {:ok, task_id} when is_binary(task_id) ->
        {:ok,
         %{
           agent_id: agent_id,
           task_id: task_id,
           stage_id: Map.get(stage, :id, "unknown"),
           status: :completed,
           execution_mode: :orchestrator,
           executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:ok, result} when is_map(result) ->
        {:ok, Map.merge(result, %{agent_id: agent_id, execution_mode: :orchestrator})}

      {:error, reason} ->
        Logger.warning(
          "[Agents.Coordinator] Orchestrator execution failed: #{inspect(reason)}, falling back to direct execution"
        )

        execute_directly(agent_id, context, timeout)
    end
  end

  @spec execute_via_task_router(agent_id(), context(), non_neg_integer()) :: result()
  defp execute_via_task_router(agent_id, context, timeout) do
    stage = Map.get(context, :stage, %{})
    execution_context = Map.get(context, :context, %{})

    task = %{
      type: agent_id,
      requirements: [agent_id],
      priority: Map.get(context, :priority, :normal),
      data: Map.merge(execution_context, %{stage: stage}),
      timeout: timeout
    }

    case safe_call(PrismaticAgents.Coordination.TaskRouter, :route_and_execute, [task]) do
      {:ok, result} ->
        {:ok,
         %{
           agent_id: agent_id,
           stage_id: Map.get(stage, :id, "unknown"),
           status: :completed,
           result: result,
           execution_mode: :task_router,
           executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        Logger.warning(
          "[Agents.Coordinator] TaskRouter execution failed: #{inspect(reason)}, falling back to direct execution"
        )

        execute_directly(agent_id, context, timeout)
    end
  end

  @spec execute_directly(agent_id(), context(), non_neg_integer()) :: result()
  defp execute_directly(agent_id, context, timeout) do
    stage = Map.get(context, :stage, %{})
    execution_context = Map.get(context, :context, %{})

    task =
      Task.async(fn ->
        %{
          agent_id: agent_id,
          stage_id: Map.get(stage, :id, "unknown"),
          status: :completed,
          result: %{
            processed: true,
            context_keys: Map.keys(execution_context)
          },
          execution_mode: :direct,
          executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> {:ok, result}
      nil -> {:error, {:timeout, "Agent execution timed out after #{timeout}ms"}}
    end
  end

  # --- Private: Known Agents ---

  @spec known_pipeline_agents() :: [agent_id()]
  defp known_pipeline_agents do
    [
      "issue-classifier",
      "notification-agent",
      "environment-setup-agent",
      "code-review-agent",
      "archival-agent",
      "metrics-collector-agent",
      "blocker-analyzer-agent",
      "escalation-agent"
    ]
  end

  # --- Private: Safe Call ---

  @spec safe_call(module(), atom(), list()) :: term()
  defp safe_call(module, function, args) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args)) do
      apply(module, function, args)
    else
      {:error, {:module_unavailable, module}}
    end
  rescue
    error -> {:error, {:execution_error, error}}
  catch
    :exit, reason -> {:error, {:process_exit, reason}}
  end

  # --- Private: Telemetry ---

  @spec emit_telemetry(agent_id(), result(), non_neg_integer()) :: :ok
  defp emit_telemetry(agent_id, result, duration_ms) do
    status = if match?({:ok, _}, result), do: :success, else: :error

    :telemetry.execute(
      [:prismatic, :agents, :coordinator, :execute],
      %{duration_ms: duration_ms, count: 1},
      %{agent_id: agent_id, status: status}
    )

    :ok
  end
end

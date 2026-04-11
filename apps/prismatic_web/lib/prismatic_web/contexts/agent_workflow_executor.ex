defmodule PrismaticWeb.Contexts.AgentWorkflowExecutor do
  @moduledoc """
  Orchestrates multi-agent workflow execution for Due Diligence investigations.

  Coordinates sequential and parallel agent execution based on workflow definitions
  from `AgentDiscovery.get_agent_workflows/1`. Each workflow contains an `agent_sequence`
  and optional `parallel_groups` that determine execution waves.

  ## Execution Model

  Workflows execute as a series of **waves**:
  - Agents in a `parallel_group` run concurrently within one wave
  - Agents not in any parallel group run sequentially as individual waves
  - Waves execute in the order determined by `agent_sequence`

  ## PubSub Events

  Broadcasts on `investigation:{id}:workflows`:
  - `{:workflow_started, workflow_id, execution_id, meta}`
  - `{:workflow_agent_started, workflow_id, execution_id, agent_id}`
  - `{:workflow_agent_completed, workflow_id, execution_id, agent_id, findings_count}`
  - `{:workflow_agent_failed, workflow_id, execution_id, agent_id, error}`
  - `{:workflow_progress, workflow_id, execution_id, percent, agent_statuses}`
  - `{:workflow_completed, workflow_id, execution_id, total_findings, duration_ms}`
  - `{:workflow_failed, workflow_id, execution_id, failed_agent, error}`

  ## Usage

      iex> case_data = %{subject: "TechCorp s.r.o.", subject_type: :organization}
      iex> {:ok, exec_id} = AgentWorkflowExecutor.execute_workflow("inv-123", "comprehensive_dd", case_data)
      iex> {:ok, status} = AgentWorkflowExecutor.get_workflow_status(exec_id)
  """

  use GenServer

  alias PrismaticWeb.AgentDiscovery
  alias PrismaticWeb.Contexts.AgentExecutionTracker

  require Logger

  @table :agent_workflow_executions

  @type execution_id :: String.t()
  @type workflow_id :: String.t()
  @type wave :: {:parallel, list(String.t())} | {:sequential, list(String.t())}

  @type workflow_status :: %{
          execution_id: execution_id(),
          workflow_id: workflow_id(),
          investigation_id: String.t(),
          status: :pending | :running | :completed | :failed | :cancelled,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          total_agents: non_neg_integer(),
          completed_agents: non_neg_integer(),
          failed_agents: non_neg_integer(),
          agent_statuses: %{String.t() => :pending | :running | :completed | :failed},
          findings_count: non_neg_integer(),
          error: String.t() | nil,
          execution_plan: list(wave())
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the AgentWorkflowExecutor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a workflow for an investigation.

  Looks up the workflow definition from `AgentDiscovery`, computes execution waves,
  and spawns a background task to run agents in the correct order.

  Returns `{:ok, execution_id}` on success or `{:error, reason}` on failure.
  """
  @spec execute_workflow(String.t(), workflow_id(), map()) ::
          {:ok, execution_id()} | {:error, String.t()}
  def execute_workflow(investigation_id, workflow_id, case_data) do
    GenServer.call(__MODULE__, {:execute_workflow, investigation_id, workflow_id, case_data}, 15_000)
  end

  @doc """
  Cancels a running workflow execution.
  """
  @spec cancel_workflow(execution_id()) :: :ok | {:error, :not_found}
  def cancel_workflow(execution_id) do
    GenServer.call(__MODULE__, {:cancel_workflow, execution_id}, 15_000)
  end

  @doc """
  Gets the current status of a workflow execution.
  """
  @spec get_workflow_status(execution_id()) :: {:ok, workflow_status()} | {:error, :not_found}
  def get_workflow_status(execution_id) do
    GenServer.call(__MODULE__, {:get_workflow_status, execution_id}, 15_000)
  end

  @doc """
  Computes the execution plan (wave sequence) from a workflow definition.

  This is a pure function exposed for testing. Given an `agent_sequence` and
  `parallel_groups`, it produces an ordered list of waves.

  ## Examples

      iex> workflow = %{
      ...>   agent_sequence: ["a", "b", "c", "d", "e"],
      ...>   parallel_groups: [["a", "b"], ["c", "d"]]
      ...> }
      iex> AgentWorkflowExecutor.compute_execution_plan(workflow)
      [{:parallel, ["a", "b"]}, {:parallel, ["c", "d"]}, {:sequential, ["e"]}]
  """
  @spec compute_execution_plan(map()) :: list(wave())
  def compute_execution_plan(%{agent_sequence: sequence, parallel_groups: parallel_groups}) do
    compute_waves(sequence, parallel_groups)
  end

  def compute_execution_plan(%{agent_sequence: sequence}) do
    compute_waves(sequence, [])
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    table = :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    {:ok, %{table: table, tasks: %{}}}
  end

  @impl true
  def handle_call({:execute_workflow, investigation_id, workflow_id, case_data}, _from, state) do
    cond do
      is_nil(investigation_id) or investigation_id == "" ->
        {:reply, {:error, "Missing investigation ID"}, state}

      is_nil(workflow_id) or workflow_id == "" ->
        {:reply, {:error, "Missing workflow ID"}, state}

      true ->
        case find_workflow(investigation_id, workflow_id, case_data) do
          {:ok, workflow} ->
            execution_id = "wf_exec_#{System.unique_integer([:positive])}"
            execution_plan = compute_execution_plan(workflow)
            total_agents = count_agents_in_plan(execution_plan)

            agent_statuses =
              execution_plan
              |> Enum.flat_map(fn
                {:parallel, agents} -> agents
                {:sequential, agents} -> agents
              end)
              |> Map.new(fn agent_id -> {agent_id, :pending} end)

            now = DateTime.truncate(DateTime.utc_now(), :second)

            status = %{
              execution_id: execution_id,
              workflow_id: workflow_id,
              workflow_name: workflow.name,
              investigation_id: investigation_id,
              status: :running,
              started_at: now,
              completed_at: nil,
              duration_ms: nil,
              total_agents: total_agents,
              completed_agents: 0,
              failed_agents: 0,
              agent_statuses: agent_statuses,
              findings_count: 0,
              error: nil,
              execution_plan: execution_plan
            }

            :ets.insert(state.table, {execution_id, status})

            # Broadcast workflow started
            broadcast(
              investigation_id,
              {:workflow_started, workflow_id, execution_id,
               %{
                 workflow_name: workflow.name,
                 total_agents: total_agents,
                 execution_plan: execution_plan
               }}
            )

            # Spawn the execution task
            executor_pid = self()

            task_pid =
              spawn_workflow_task(
                executor_pid,
                execution_id,
                investigation_id,
                workflow_id,
                execution_plan,
                case_data
              )

            updated_tasks = Map.put(state.tasks, execution_id, task_pid)
            {:reply, {:ok, execution_id}, %{state | tasks: updated_tasks}}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:cancel_workflow, execution_id}, _from, state) do
    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] ->
        if status.status == :running do
          # Kill the task if still running
          case Map.get(state.tasks, execution_id) do
            pid when is_pid(pid) -> Process.exit(pid, :kill)
            _ -> :ok
          end

          now = DateTime.truncate(DateTime.utc_now(), :second)
          duration_ms = DateTime.diff(now, status.started_at, :millisecond)

          updated = %{status | status: :cancelled, completed_at: now, duration_ms: duration_ms}

          :ets.insert(state.table, {execution_id, updated})
          updated_tasks = Map.delete(state.tasks, execution_id)
          {:reply, :ok, %{state | tasks: updated_tasks}}
        else
          {:reply, :ok, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_workflow_status, execution_id}, _from, state) do
    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] -> {:reply, {:ok, status}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_info({:workflow_agent_completed, execution_id, agent_id, findings_count}, state) do
    update_agent_status(state.table, execution_id, agent_id, :completed, findings_count)
    {:noreply, state}
  end

  @impl true
  def handle_info({:workflow_agent_failed, execution_id, agent_id, error}, state) do
    update_agent_status(state.table, execution_id, agent_id, :failed, 0)

    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] ->
        broadcast(
          status.investigation_id,
          {:workflow_agent_failed, status.workflow_id, execution_id, agent_id, error}
        )

      _ ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:workflow_agent_started, execution_id, agent_id}, state) do
    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] ->
        updated_statuses = Map.put(status.agent_statuses, agent_id, :running)
        updated = %{status | agent_statuses: updated_statuses}
        :ets.insert(state.table, {execution_id, updated})

        broadcast(
          status.investigation_id,
          {:workflow_agent_started, status.workflow_id, execution_id, agent_id}
        )

      _ ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:workflow_completed, execution_id, total_findings}, state) do
    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] ->
        now = DateTime.truncate(DateTime.utc_now(), :second)
        duration_ms = DateTime.diff(now, status.started_at, :millisecond)

        updated = %{
          status
          | status: :completed,
            completed_at: now,
            duration_ms: duration_ms,
            findings_count: total_findings
        }

        :ets.insert(state.table, {execution_id, updated})
        updated_tasks = Map.delete(state.tasks, execution_id)

        broadcast(
          status.investigation_id,
          {:workflow_completed, status.workflow_id, execution_id, total_findings, duration_ms}
        )

        {:noreply, %{state | tasks: updated_tasks}}

      _ ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:workflow_failed, execution_id, failed_agent, error}, state) do
    case :ets.lookup(state.table, execution_id) do
      [{^execution_id, status}] ->
        now = DateTime.truncate(DateTime.utc_now(), :second)
        duration_ms = DateTime.diff(now, status.started_at, :millisecond)

        updated = %{
          status
          | status: :failed,
            completed_at: now,
            duration_ms: duration_ms,
            error: "Agent #{failed_agent} failed: #{error}"
        }

        :ets.insert(state.table, {execution_id, updated})
        updated_tasks = Map.delete(state.tasks, execution_id)

        broadcast(
          status.investigation_id,
          {:workflow_failed, status.workflow_id, execution_id, failed_agent, error}
        )

        {:noreply, %{state | tasks: updated_tasks}}

      _ ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Wave Computation (Pure Functions)
  # ============================================================================

  @doc false
  @spec compute_waves(list(String.t()), list(list(String.t()))) :: list(wave())
  def compute_waves(sequence, parallel_groups) do
    # Build a set of all agents that belong to parallel groups
    parallel_members =
      parallel_groups
      |> List.flatten()
      |> MapSet.new()

    # Walk the sequence and build waves
    {waves, current_sequential} =
      Enum.reduce(sequence, {[], []}, fn agent_id, {waves, seq_buffer} ->
        # Check if this agent starts a parallel group
        case find_parallel_group(agent_id, parallel_groups) do
          nil ->
            # Sequential agent - buffer it
            {waves, seq_buffer ++ [agent_id]}

          group ->
            # This agent is part of a parallel group.
            # Only process the group when we encounter its first member in the sequence.
            first_in_group = hd(group)

            if agent_id == first_in_group do
              # Flush any buffered sequential agents first
              # Filter out any agents that are in parallel groups
              waves =
                if seq_buffer == [] do
                  waves
                else
                  pure_seq = Enum.reject(seq_buffer, &MapSet.member?(parallel_members, &1))
                  if pure_seq == [], do: waves, else: waves ++ [{:sequential, pure_seq}]
                end

              # Add the parallel wave
              {waves ++ [{:parallel, group}], []}
            else
              # Skip - already processed as part of its group
              {waves, seq_buffer}
            end
        end
      end)

    # Flush remaining sequential buffer
    if current_sequential == [] do
      waves
    else
      pure_seq = Enum.reject(current_sequential, &MapSet.member?(parallel_members, &1))
      if pure_seq == [], do: waves, else: waves ++ [{:sequential, pure_seq}]
    end
  end

  defp find_parallel_group(agent_id, parallel_groups) do
    Enum.find(parallel_groups, fn group -> agent_id in group end)
  end

  defp count_agents_in_plan(plan) do
    Enum.reduce(plan, 0, fn
      {:parallel, agents}, acc -> acc + length(agents)
      {:sequential, agents}, acc -> acc + length(agents)
    end)
  end

  # ============================================================================
  # Workflow Execution
  # ============================================================================

  defp spawn_workflow_task(executor_pid, execution_id, investigation_id, workflow_id, execution_plan, case_data) do
    spawn(fn ->
      run_workflow(executor_pid, execution_id, investigation_id, workflow_id, execution_plan, case_data)
    end)
  end

  defp run_workflow(executor_pid, execution_id, investigation_id, _workflow_id, execution_plan, case_data) do
    topic = "investigation:#{investigation_id}:agents"
    total_agents = count_agents_in_plan(execution_plan)
    completed_count = :counters.new(1, [:atomics])
    findings_acc = :counters.new(1, [:atomics])

    try do
      Enum.each(execution_plan, fn wave ->
        # Check if cancelled before each wave
        case get_workflow_status(execution_id) do
          {:ok, %{status: :cancelled}} ->
            throw(:cancelled)

          _ ->
            :ok
        end

        run_wave(
          executor_pid,
          execution_id,
          investigation_id,
          wave,
          case_data,
          topic,
          total_agents,
          completed_count,
          findings_acc
        )
      end)

      total_findings = :counters.get(findings_acc, 1)
      send(executor_pid, {:workflow_completed, execution_id, total_findings})
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError, ErlangError] ->
        error_msg = Exception.message(error)
        Logger.error("Workflow #{execution_id} failed: #{error_msg}")
        send(executor_pid, {:workflow_failed, execution_id, "unknown", error_msg})
    catch
      :throw, :cancelled ->
        Logger.info("Workflow #{execution_id} was cancelled")

      :throw, {:agent_failed, agent_id, error} ->
        send(executor_pid, {:workflow_failed, execution_id, agent_id, error})
    end
  end

  defp run_wave(
         executor_pid,
         execution_id,
         investigation_id,
         wave,
         case_data,
         _topic,
         total_agents,
         completed_count,
         findings_acc
       ) do
    case wave do
      {:parallel, agent_ids} ->
        run_parallel_agents(
          executor_pid,
          execution_id,
          investigation_id,
          agent_ids,
          case_data,
          total_agents,
          completed_count,
          findings_acc
        )

      {:sequential, agent_ids} ->
        Enum.each(agent_ids, fn agent_id ->
          run_single_agent(
            executor_pid,
            execution_id,
            investigation_id,
            agent_id,
            case_data,
            total_agents,
            completed_count,
            findings_acc
          )
        end)
    end
  end

  defp run_parallel_agents(
         executor_pid,
         execution_id,
         investigation_id,
         agent_ids,
         case_data,
         total_agents,
         completed_count,
         findings_acc
       ) do
    # Notify all agents started
    Enum.each(agent_ids, fn agent_id ->
      send(executor_pid, {:workflow_agent_started, execution_id, agent_id})
    end)

    # Run all agents in parallel and collect results
    results =
      agent_ids
      |> Task.async_stream(
        fn agent_id ->
          run_agent_and_wait(investigation_id, agent_id, case_data)
        end,
        timeout: 300_000,
        max_concurrency: length(agent_ids),
        ordered: false
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, "Task exited: #{inspect(reason)}"}
      end)

    # Process results
    agent_ids
    |> Enum.zip(results)
    |> Enum.each(fn {agent_id, result} ->
      case result do
        {:ok, findings_count} ->
          :counters.add(completed_count, 1, 1)
          :counters.add(findings_acc, 1, findings_count)
          send(executor_pid, {:workflow_agent_completed, execution_id, agent_id, findings_count})

          # Broadcast progress
          completed = :counters.get(completed_count, 1)
          percent = round(completed / total_agents * 100)

          broadcast(
            investigation_id,
            {:workflow_progress, nil, execution_id, percent, %{}}
          )

        {:error, error} ->
          send(executor_pid, {:workflow_agent_failed, execution_id, agent_id, error})
          throw({:agent_failed, agent_id, error})
      end
    end)
  end

  defp run_single_agent(
         executor_pid,
         execution_id,
         investigation_id,
         agent_id,
         case_data,
         total_agents,
         completed_count,
         findings_acc
       ) do
    send(executor_pid, {:workflow_agent_started, execution_id, agent_id})

    case run_agent_and_wait(investigation_id, agent_id, case_data) do
      {:ok, findings_count} ->
        :counters.add(completed_count, 1, 1)
        :counters.add(findings_acc, 1, findings_count)
        send(executor_pid, {:workflow_agent_completed, execution_id, agent_id, findings_count})

        # Broadcast progress
        completed = :counters.get(completed_count, 1)
        percent = round(completed / total_agents * 100)

        broadcast(
          investigation_id,
          {:workflow_progress, nil, execution_id, percent, %{}}
        )

      {:error, error} ->
        send(executor_pid, {:workflow_agent_failed, execution_id, agent_id, error})
        throw({:agent_failed, agent_id, error})
    end
  end

  defp run_agent_and_wait(investigation_id, agent_id, case_data) do
    # Subscribe to agent completion events
    topic = "investigation:#{investigation_id}:agents"
    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

    case AgentExecutionTracker.execute(investigation_id, agent_id, case_data) do
      {:ok, _exec_id} ->
        # Wait for agent completion via PubSub
        wait_for_agent_completion(agent_id, topic)

      {:error, reason} ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
        {:error, reason}
    end
  end

  defp wait_for_agent_completion(agent_id, topic) do
    receive do
      {:agent_completed, ^agent_id, %{findings_count: count}} ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
        {:ok, count}

      {:agent_failed, ^agent_id, %{error: error}} ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
        {:error, error}

      # Ignore other agents' messages and retry
      {:agent_completed, _other, _} ->
        wait_for_agent_completion(agent_id, topic)

      {:agent_failed, _other, _} ->
        wait_for_agent_completion(agent_id, topic)

      {:agent_progress, _other, _progress, _msg} ->
        wait_for_agent_completion(agent_id, topic)

      {:agent_log, _other, _log} ->
        wait_for_agent_completion(agent_id, topic)
    after
      300_000 ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
        {:error, "Agent #{agent_id} timed out after 300s"}
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp find_workflow(investigation_id, workflow_id, case_data) do
    investigation = Map.put(case_data, :investigation_id, investigation_id)
    workflows = AgentDiscovery.get_agent_workflows(investigation)

    case Enum.find(workflows, fn wf -> wf.workflow_id == workflow_id end) do
      nil -> {:error, "Workflow '#{workflow_id}' not found"}
      workflow -> {:ok, workflow}
    end
  end

  defp update_agent_status(table, execution_id, agent_id, new_status, findings_count) do
    case :ets.lookup(table, execution_id) do
      [{^execution_id, status}] ->
        updated_statuses = Map.put(status.agent_statuses, agent_id, new_status)

        completed =
          Enum.count(updated_statuses, fn {_id, s} -> s == :completed end)

        failed =
          Enum.count(updated_statuses, fn {_id, s} -> s == :failed end)

        updated = %{
          status
          | agent_statuses: updated_statuses,
            completed_agents: completed,
            failed_agents: failed,
            findings_count: status.findings_count + findings_count
        }

        :ets.insert(table, {execution_id, updated})

        broadcast(
          status.investigation_id,
          {:workflow_agent_completed, status.workflow_id, execution_id, agent_id, findings_count}
        )

      _ ->
        :ok
    end
  end

  defp broadcast(investigation_id, message) do
    topic = "investigation:#{investigation_id}:workflows"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      message
    )
  end
end

# TACH:EXEMPT - requires full OTP supervision tree with DynamicSupervisor + Registry
defmodule PrismaticBrowserOrchestrator.TaskRuntime do
  @moduledoc """
  GenServer executing a browser task through the plan-validate-execute loop.

  Each task runs as a separate GenServer under a DynamicSupervisor.
  The runtime orchestrates:

  1. Initialize browser session via adapter
  2. Navigate to start URL
  3. Loop:
     a. Build planner context from current state
     b. Call planner for next action
     c. Validate planner output
     d. Evaluate action through PolicyGuard
     e. If approval required, block and wait
     f. Execute action through adapter
     g. Capture post-action snapshot
     h. Persist artifacts
     i. Check terminal conditions (done/blocked/timeout/max_steps)
  4. Close session and return result
  """

  use GenServer

  require Logger

  alias PrismaticBrowser.Types.{Action, Snapshot, Step}
  alias PrismaticBrowser.{Adapter, ArtifactStore}
  alias PrismaticBrowserOrchestrator.Types.TaskState
  alias PrismaticBrowserOrchestrator.{ApprovalGate, Planner, PolicyGuard}

  @registry PrismaticBrowserOrchestrator.TaskRegistry
  @supervisor PrismaticBrowserOrchestrator.TaskSupervisor
  @pubsub_topic_prefix "browser:task:"

  @doc """
  Start a new browser task.
  """
  @spec start_task(keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_task(opts) do
    case TaskState.new(opts) do
      {:ok, state} ->
        case DynamicSupervisor.start_child(@supervisor, {__MODULE__, state}) do
          {:ok, _pid} -> {:ok, state.id}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get task state by ID.
  """
  @spec get_task(String.t()) :: {:ok, TaskState.t()} | {:error, :not_found}
  def get_task(task_id) do
    case Registry.lookup(@registry, task_id) do
      [{pid, _}] -> {:ok, GenServer.call(pid, :get_state, 5_000)}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all tasks.
  """
  @spec list_tasks(keyword()) :: [TaskState.t()]
  def list_tasks(opts \\ []) do
    status_filter = Keyword.get(opts, :status)

    Registry.select(@registry, [{{:_, :"$1", :_}, [], [:"$1"]}])
    |> Enum.map(fn pid ->
      try do
        GenServer.call(pid, :get_state, 5_000)
      catch
        :exit, _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> then(fn tasks ->
      if status_filter, do: Enum.filter(tasks, &(&1.status == status_filter)), else: tasks
    end)
  end

  @spec start_link(TaskState.t()) :: GenServer.on_start()
  def start_link(%TaskState{} = state) do
    GenServer.start_link(__MODULE__, state, name: via(state.id))
  end

  # Server implementation

  @impl true
  def init(%TaskState{} = state) do
    Logger.info("Browser task started: #{state.id} - #{state.goal}")

    :telemetry.execute(
      [:prismatic_browser, :task, :start],
      %{system_time: System.system_time()},
      %{task_id: state.id, goal: state.goal, start_url: state.start_url}
    )

    send(self(), :run)
    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info(:run, state) do
    adapter = get_adapter()
    planner = get_planner()

    final_state = run_task(state, adapter, planner)

    :telemetry.execute(
      [:prismatic_browser, :task, :stop],
      %{duration_ms: task_duration_ms(final_state)},
      %{task_id: final_state.id, status: final_state.status, steps: length(final_state.steps)}
    )

    broadcast(final_state.id, {:task_completed, final_state})

    {:noreply, final_state}
  end

  # Main task loop

  defp run_task(state, adapter, planner) do
    case Adapter.execute_action(adapter, nil, %Action{type: :goto, reason: "navigate to start URL", value: state.start_url}) do
      {:ok, _} -> :ok
      _ -> :ok
    end

    with {:ok, session_ref} <- adapter.new_session(headless: true) do
      state = %{state | status: :executing}

      case adapter.goto(session_ref, state.start_url) do
        {:ok, snapshot} ->
          state = TaskState.update_snapshot(state, snapshot)
          state = execute_loop(state, adapter, planner, session_ref)
          adapter.close_session(session_ref)
          state

        {:error, reason} ->
          adapter.close_session(session_ref)
          TaskState.complete(TaskState.add_error(state, "failed to navigate to start URL: #{inspect(reason)}"), :failed)
      end
    else
      {:error, reason} ->
        TaskState.complete(TaskState.add_error(state, "failed to start browser session: #{inspect(reason)}"), :failed)
    end
  end

  defp execute_loop(state, adapter, planner, session_ref) do
    cond do
      TaskState.timed_out?(state) ->
        Logger.warning("Task #{state.id} timed out")
        TaskState.complete(state, :blocked)

      TaskState.max_steps_reached?(state) ->
        Logger.warning("Task #{state.id} reached max steps")
        TaskState.complete(state, :blocked)

      true ->
        context = Planner.build_context(state)

        case planner.plan(context) do
          {:ok, action} ->
            execute_step(state, adapter, planner, session_ref, action)

          {:error, reason} ->
            blocked_action = %Action{type: :blocked, reason: "planner error: #{inspect(reason)}", risk: :low, confidence: 0.0}
            state = TaskState.add_error(state, "planner failed: #{inspect(reason)}")
            state = TaskState.add_step(state, Step.new(state.step_index, blocked_action) |> Step.mark_failed("planner error"))
            TaskState.complete(state, :failed)
        end
    end
  end

  defp execute_step(state, adapter, planner, session_ref, action) do
    if Action.terminal?(action) do
      step = Step.new(state.step_index, action) |> Step.mark_completed(state.current_snapshot)
      state = TaskState.add_step(state, step)
      final_status = if action.type == :done, do: :completed, else: :blocked
      TaskState.complete(state, final_status)
    else
      step = Step.new(state.step_index, action) |> Step.mark_running()
      step = %{step | snapshot_before: state.current_snapshot}

      decision = PolicyGuard.evaluate(action, state, state.current_snapshot)

      persist_policy_decision(state.id, decision)

      case decision.verdict do
        :deny ->
          step = Step.mark_skipped(step, "policy denied: #{decision.reason}")
          state = TaskState.add_step(state, step)
          state = TaskState.add_error(state, "policy denied: #{decision.reason}")
          broadcast(state.id, {:step_completed, step})

          if decision.risk_score >= 0.8 do
            TaskState.complete(state, :blocked)
          else
            execute_loop(state, adapter, planner, session_ref)
          end

        :require_approval ->
          state = %{state | status: :awaiting_approval}
          broadcast(state.id, {:awaiting_approval, action, decision})

          case handle_approval(state.id, action, decision) do
            {:ok, :approved} ->
              state = %{state | status: :executing}
              do_execute(state, adapter, planner, session_ref, action, step)

            {:ok, :denied, reason} ->
              step = Step.mark_skipped(step, "approval denied: #{reason}")
              state = TaskState.add_step(state, step)
              state = %{state | status: :executing}
              broadcast(state.id, {:step_completed, step})
              execute_loop(state, adapter, planner, session_ref)

            {:error, :timeout} ->
              step = Step.mark_skipped(step, "approval timed out")
              state = TaskState.add_step(state, step)
              state = %{state | status: :executing}
              broadcast(state.id, {:step_completed, step})
              execute_loop(state, adapter, planner, session_ref)
          end

        :allow ->
          do_execute(state, adapter, planner, session_ref, action, step)
      end
    end
  end

  defp do_execute(state, adapter, planner, session_ref, action, step) do
    start_time = System.monotonic_time(:millisecond)

    case Adapter.execute_action(adapter, session_ref, action) do
      {:ok, %Snapshot{} = snapshot} ->
        step = Step.mark_completed(step, snapshot)
        state = TaskState.add_step(state, step)
        state = TaskState.update_snapshot(state, snapshot)
        persist_step_artifacts(state.id, step, snapshot)
        broadcast(state.id, {:step_completed, step})
        execute_loop(state, adapter, planner, session_ref)

      {:ok, extracted} when is_map(extracted) ->
        step = Step.mark_completed(step, state.current_snapshot, extracted)
        state = TaskState.add_step(state, step)
        persist_extraction(state.id, step, extracted)
        broadcast(state.id, {:step_completed, step})
        execute_loop(state, adapter, planner, session_ref)

      {:ok, screenshot_binary} when is_binary(screenshot_binary) ->
        persist_screenshot(state.id, screenshot_binary)
        step = Step.mark_completed(step, state.current_snapshot)
        state = TaskState.add_step(state, step)
        broadcast(state.id, {:step_completed, step})
        execute_loop(state, adapter, planner, session_ref)

      {:error, reason} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        step = Step.mark_failed(step, inspect(reason))
        state = TaskState.add_step(state, step)
        state = TaskState.add_error(state, "step #{state.step_index} failed: #{inspect(reason)}")
        broadcast(state.id, {:step_failed, step})

        Logger.warning("Task #{state.id} step #{step.index} failed after #{duration_ms}ms: #{inspect(reason)}")

        execute_loop(state, adapter, planner, session_ref)
    end
  end

  # Approval handling

  defp handle_approval(task_id, action, decision) do
    {:ok, approval_id} = ApprovalGate.request_approval(task_id, action, decision)
    ApprovalGate.await(approval_id)
  end

  # Artifact persistence

  defp persist_step_artifacts(task_id, step, snapshot) do
    ArtifactStore.store(task_id, :snapshot, %{
      step_index: step.index,
      action_type: step.action.type,
      url: snapshot.url,
      title: snapshot.title,
      timestamp: DateTime.utc_now()
    })
  end

  defp persist_policy_decision(task_id, decision) do
    ArtifactStore.store(task_id, :policy_decision, %{
      action_type: decision.action.type,
      verdict: decision.verdict,
      reason: decision.reason,
      risk_score: decision.risk_score,
      risk_factors: decision.risk_factors,
      timestamp: DateTime.utc_now()
    })
  end

  defp persist_extraction(task_id, step, extracted) do
    ArtifactStore.store(task_id, :extraction, %{
      step_index: step.index,
      data: extracted,
      timestamp: DateTime.utc_now()
    })
  end

  defp persist_screenshot(task_id, binary) do
    ArtifactStore.store(task_id, :screenshot, binary)
  end

  # Helpers

  defp via(task_id), do: {:via, Registry, {@registry, task_id}}

  defp get_adapter do
    Application.get_env(:prismatic_browser, :adapter, PrismaticBrowser.Adapters.Test)
  end

  defp get_planner do
    Application.get_env(:prismatic_browser_orchestrator, :planner, PrismaticBrowserOrchestrator.Planners.Static)
  end

  defp task_duration_ms(%TaskState{started_at: nil}), do: 0

  defp task_duration_ms(%TaskState{started_at: started_at}) do
    DateTime.diff(DateTime.utc_now(), started_at, :millisecond)
  end

  defp broadcast(task_id, message) do
    Phoenix.PubSub.broadcast(PrismaticCore.PubSub, @pubsub_topic_prefix <> task_id, message)
  rescue
    _ -> :ok
  end
end

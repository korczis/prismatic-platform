# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Investigation.Orchestrator do
  @moduledoc """
  Central GenServer managing investigation lifecycle.

  Coordinates investigation state transitions from planning through completion,
  dispatching tasks to agents, tracking progress, and generating reports.

  ## Responsibilities

  - Investigation creation and lifecycle management
  - Agent task dispatch and monitoring
  - Progress tracking and status reporting
  - Result aggregation and report generation
  - Investigation cancellation and cleanup
  """

  use GenServer

  require Logger

  @type investigation_id :: String.t()

  # --- Client API ---

  @doc """
  Starts the Investigation Orchestrator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a new investigation with the given specification.

  ## Parameters

  - `spec` - Investigation specification with `:target`, optional `:type`, `:priority`, `:domains`

  ## Returns

  - `{:ok, investigation_id}` on success
  - `{:error, reason}` on failure
  """
  @spec start_investigation(map()) :: {:ok, investigation_id()} | {:error, term()}
  def start_investigation(spec) do
    GenServer.call(__MODULE__, {:start_investigation, spec}, 5_000)
  end

  @doc """
  Gets the current status of an investigation.
  """
  @spec get_investigation_status(investigation_id()) :: {:ok, map()} | {:error, :not_found}
  def get_investigation_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_status, investigation_id}, 5_000)
  end

  @doc """
  Gets the final report for a completed investigation.
  """
  @spec get_investigation_report(investigation_id()) :: {:ok, map()} | {:error, term()}
  def get_investigation_report(investigation_id) do
    GenServer.call(__MODULE__, {:get_report, investigation_id}, 5_000)
  end

  @doc """
  Cancels a running investigation.
  """
  @spec cancel_investigation(investigation_id()) :: :ok | {:error, term()}
  def cancel_investigation(investigation_id) do
    GenServer.call(__MODULE__, {:cancel, investigation_id}, 5_000)
  end

  @doc """
  Lists all investigations, optionally filtered by status.
  """
  @spec list_investigations(keyword()) :: {:ok, [map()]}
  def list_investigations(opts \\ []) do
    GenServer.call(__MODULE__, {:list, opts}, 5_000)
  end

  @doc """
  Gets metrics for the investigation system.
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  # --- Server Callbacks ---

  @impl true
  def init(_opts) do
    state = %{
      investigations: %{},
      metrics: %{
        total_started: 0,
        total_completed: 0,
        total_failed: 0,
        total_cancelled: 0,
        started_at: DateTime.utc_now()
      }
    }

    Logger.info("Investigation Orchestrator started")
    {:ok, state}
  end

  @impl true
  def handle_call({:start_investigation, spec}, _from, state) do
    investigation_id = generate_investigation_id()

    investigation = %{
      id: investigation_id,
      target: Map.fetch!(spec, :target),
      type: Map.get(spec, :type, :standard),
      priority: Map.get(spec, :priority, :normal),
      domains: Map.get(spec, :domains, [:osint]),
      timeout_ms: Map.get(spec, :timeout_ms, 600_000),
      max_agents: Map.get(spec, :max_agents, 50),
      metadata: Map.get(spec, :metadata, %{}),
      status: :planning,
      progress: 0.0,
      agents_active: 0,
      tasks_complete: 0,
      tasks_total: 0,
      findings: [],
      findings_count: 0,
      started_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      completed_at: nil
    }

    new_investigations = Map.put(state.investigations, investigation_id, investigation)
    new_metrics = Map.update!(state.metrics, :total_started, &(&1 + 1))

    emit_telemetry(:investigation_started, %{investigation_id: investigation_id, target: spec.target})

    schedule_investigation_execution(investigation_id)

    {:reply, {:ok, investigation_id}, %{state | investigations: new_investigations, metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_status, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      investigation ->
        status = %{
          id: investigation.id,
          target: investigation.target,
          type: investigation.type,
          status: investigation.status,
          progress: investigation.progress,
          agents_active: investigation.agents_active,
          tasks_complete: investigation.tasks_complete,
          tasks_total: investigation.tasks_total,
          findings_count: investigation.findings_count,
          elapsed_ms: elapsed_ms(investigation.started_at),
          started_at: investigation.started_at,
          updated_at: investigation.updated_at
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:get_report, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{status: status} when status not in [:complete, :failed, :cancelled] ->
        {:reply, {:error, {:not_complete, status}}, state}

      investigation ->
        report = build_report(investigation)
        {:reply, {:ok, report}, state}
    end
  end

  @impl true
  def handle_call({:cancel, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{status: status} when status in [:complete, :failed, :cancelled] ->
        {:reply, {:error, {:already_terminal, status}}, state}

      investigation ->
        updated = %{
          investigation
          | status: :cancelled,
            updated_at: DateTime.utc_now(),
            completed_at: DateTime.utc_now(),
            agents_active: 0
        }

        new_investigations = Map.put(state.investigations, investigation_id, updated)
        new_metrics = Map.update!(state.metrics, :total_cancelled, &(&1 + 1))

        emit_telemetry(:investigation_cancelled, %{investigation_id: investigation_id})

        {:reply, :ok, %{state | investigations: new_investigations, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:list, opts}, _from, state) do
    status_filter = Keyword.get(opts, :status)

    investigations =
      state.investigations
      |> Map.values()
      |> maybe_filter_by_status(status_filter)
      |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
      |> Enum.map(&summarize_investigation/1)

    {:reply, {:ok, investigations}, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    uptime_seconds = elapsed_ms(state.metrics.started_at) / 1000

    active_count =
      state.investigations
      |> Map.values()
      |> Enum.count(&(&1.status not in [:complete, :failed, :cancelled]))

    metrics = %{
      total_started: state.metrics.total_started,
      total_completed: state.metrics.total_completed,
      total_failed: state.metrics.total_failed,
      total_cancelled: state.metrics.total_cancelled,
      active_investigations: active_count,
      uptime_seconds: round(uptime_seconds),
      success_rate: success_rate(state.metrics)
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_info({:execute_investigation, investigation_id}, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:noreply, state}

      %{status: :cancelled} ->
        {:noreply, state}

      investigation ->
        updated = simulate_investigation_progress(investigation)
        new_investigations = Map.put(state.investigations, investigation_id, updated)

        new_metrics =
          if updated.status == :complete do
            Map.update!(state.metrics, :total_completed, &(&1 + 1))
          else
            state.metrics
          end

        if updated.status != :complete do
          schedule_investigation_execution(investigation_id)
        end

        {:noreply, %{state | investigations: new_investigations, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # --- Private Functions ---

  defp generate_investigation_id do
    "inv-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp schedule_investigation_execution(investigation_id) do
    Process.send_after(self(), {:execute_investigation, investigation_id}, 1_000)
  end

  defp simulate_investigation_progress(investigation) do # REAL:DEMO_OK - demo/simulation data generator
    new_progress = min(investigation.progress + 0.15 + :rand.uniform() * 0.1, 1.0)

    tasks_total = max(investigation.tasks_total, length(investigation.domains) * 5)
    tasks_complete = round(new_progress * tasks_total)

    new_status =
      cond do
        new_progress >= 1.0 -> :complete
        new_progress >= 0.8 -> :aggregating
        new_progress >= 0.2 -> :executing
        new_progress >= 0.05 -> :dispatching
        true -> :planning
      end

    agents_active =
      case new_status do
        :complete -> 0
        :aggregating -> max(1, round(length(investigation.domains) * 0.3))
        :executing -> length(investigation.domains) * 3
        :dispatching -> length(investigation.domains)
        :planning -> 0
      end

    completed_at = if new_status == :complete, do: DateTime.utc_now(), else: nil

    %{
      investigation
      | status: new_status,
        progress: new_progress,
        tasks_total: tasks_total,
        tasks_complete: tasks_complete,
        agents_active: agents_active,
        findings_count: round(new_progress * length(investigation.domains) * 2),
        updated_at: DateTime.utc_now(),
        completed_at: completed_at
    }
  end

  defp build_report(investigation) do
    %{
      id: investigation.id,
      target: investigation.target,
      type: investigation.type,
      status: investigation.status,
      domains: investigation.domains,
      findings_count: investigation.findings_count,
      findings: investigation.findings,
      duration_ms: elapsed_ms(investigation.started_at, investigation.completed_at),
      started_at: investigation.started_at,
      completed_at: investigation.completed_at,
      metadata: investigation.metadata
    }
  end

  defp summarize_investigation(investigation) do
    %{
      id: investigation.id,
      target: investigation.target,
      type: investigation.type,
      status: investigation.status,
      progress: investigation.progress,
      findings_count: investigation.findings_count,
      started_at: investigation.started_at
    }
  end

  defp maybe_filter_by_status(investigations, nil), do: investigations

  defp maybe_filter_by_status(investigations, status) do
    Enum.filter(investigations, &(&1.status == status))
  end

  defp elapsed_ms(started_at, nil), do: elapsed_ms(started_at)

  defp elapsed_ms(started_at, completed_at) do
    DateTime.diff(completed_at, started_at, :millisecond)
  end

  defp elapsed_ms(started_at) do
    DateTime.diff(DateTime.utc_now(), started_at, :millisecond)
  end

  defp success_rate(%{total_completed: 0, total_started: 0}), do: 0.0

  defp success_rate(%{total_completed: completed, total_started: started}) when started > 0 do
    completed / started
  end

  defp success_rate(_metrics), do: 0.0

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_agents, :investigation, event],
      %{count: 1, system_time: System.system_time()},
      metadata
    )
  rescue
    _ -> :ok
  end
end

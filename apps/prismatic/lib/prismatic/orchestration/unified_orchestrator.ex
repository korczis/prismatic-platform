defmodule Prismatic.Orchestration.UnifiedOrchestrator do
  @moduledoc """
  # Unified Orchestrator - Strategic Command Interface

  Central orchestration interface for complex multi-domain operations requiring
  coordinated strategic-tactical execution across agent teams.

  ## Overview

  The Unified Orchestrator provides enterprise-grade multi-agent orchestration
  with military precision, implementing hierarchical command structures and
  coordinated squad-based execution patterns.

  ## Architecture

  ```
  USER REQUEST (Complex Mission)
      ↓
  MISSION ANALYSIS → Complexity Assessment → Command Structure Selection
      ↓
  STRATEGIC PLANNING → Intelligence → Architecture → Solution Design
      ↓
  TACTICAL PLANNING → Squad Assignment → Task Decomposition → Sequencing
      ↓
  UNIFIED EXECUTION → Strategic Phase → Tactical Phase → Quality Gates
      ↓
  MISSION COMPLETION → Validation → Deliverables → After-Action Review
  ```

  ## Command Hierarchy

  - **Supreme Command**: Platform-wide missions (supreme-commander)
  - **Strategic Command**: Cross-domain planning (strategic-command)
  - **Tactical Command**: Execution coordination (tactical-command)
  - **Squad Teams**: Alpha/Bravo/Charlie/Delta + Specialists
  - **QA Team**: Mandatory quality assurance (qa-review-specialist, qa-testing-specialist)

  ## Features

  - **Mission Complexity Analysis**: Automatic scope, domain, and risk assessment
  - **Hierarchical Discovery**: Auto-discover required agents based on mission
  - **Strategic-Tactical Planning**: Two-phase planning with interactive validation
  - **Parallel Execution**: Squad-based concurrent operations
  - **Real-time Dashboard**: Live mission progress tracking
  - **Quality Gates**: Comprehensive validation checkpoints
  - **Comprehensive Deliverables**: Strategic docs, tactical results, QA reports

  ## Usage

      # Start orchestration
      {:ok, mission_id} = UnifiedOrchestrator.orchestrate(
        "Implement OSINT investigation platform",
        user_id: "user-123",
        priority: :high
      )

      # Check mission status
      {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)

      # Get real-time dashboard
      {:ok, dashboard} = UnifiedOrchestrator.get_dashboard(mission_id)
  """

  use GenServer
  require Logger

  alias Prismatic.Orchestration.UnifiedOrchestrator.{
    MissionAnalyzer,
    StrategicPlanner,
    TacticalPlanner,
    ExecutionEngine,
    DashboardManager
  }

  @typedoc "Mission scope classification"
  @type mission_scope :: :single_domain | :cross_domain | :platform_wide

  @typedoc "Risk level assessment"
  @type risk_level :: :low | :medium | :high | :critical

  @typedoc "Mission phase"
  @type mission_phase ::
          :analysis
          | :strategic_planning
          | :tactical_planning
          | :validation
          | :execution
          | :complete
          | :failed

  @typedoc "Mission priority"
  @type priority :: :low | :normal | :high | :critical

  defstruct [
    :mission_id,
    :description,
    :user_id,
    :priority,
    :phase,
    :scope,
    :risk_level,
    :domains,
    :command_structure,
    :strategic_plan,
    :tactical_plan,
    :execution_state,
    :dashboard,
    :started_at,
    :completed_at,
    :result
  ]

  @type t :: %__MODULE__{
          mission_id: String.t(),
          description: String.t(),
          user_id: String.t(),
          priority: priority(),
          phase: mission_phase(),
          scope: mission_scope(),
          risk_level: risk_level(),
          domains: [atom()],
          command_structure: map(),
          strategic_plan: map() | nil,
          tactical_plan: map() | nil,
          execution_state: map() | nil,
          dashboard: map() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          result: map() | nil
        }

  ## Public API

  @doc """
  Start the Unified Orchestrator supervisor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Orchestrate a complex multi-domain mission.

  ## Parameters

  - `description`: Mission description (natural language)
  - `opts`: Options including:
    - `:user_id` - User initiating the mission
    - `:priority` - Mission priority (:low, :normal, :high, :critical)
    - `:timeout` - Maximum mission duration (ms)
    - `:interactive` - Enable interactive validation (default: true)

  ## Returns

  - `{:ok, mission_id}` - Mission started successfully
  - `{:error, reason}` - Failed to start mission

  ## Examples

      {:ok, mission_id} = UnifiedOrchestrator.orchestrate(
        "Implement unified storage system with real-time analytics",
        user_id: "user-123",
        priority: :high
      )
  """
  @spec orchestrate(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def orchestrate(description, opts \\ []) do
    # Use 20-minute timeout for complex orchestration tasks
    GenServer.call(__MODULE__, {:orchestrate, description, opts}, 1_200_000)
  end

  @doc """
  Get current mission status.

  ## Examples

      {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)
      # => %{
      #   phase: :execution,
      #   progress: 67,
      #   strategic_complete: true,
      #   tactical_progress: %{...},
      #   active_squads: ["alpha", "bravo"],
      #   ...
      # }
  """
  @spec get_mission_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_mission_status(mission_id) do
    GenServer.call(__MODULE__, {:get_mission_status, mission_id}, 30_000)
  end

  @doc """
  Get real-time mission dashboard.

  ## Examples

      {:ok, dashboard} = UnifiedOrchestrator.get_dashboard(mission_id)
  """
  @spec get_dashboard(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_dashboard(mission_id) do
    GenServer.call(__MODULE__, {:get_dashboard, mission_id}, 30_000)
  end

  @doc """
  List all active missions.
  """
  @spec list_missions(keyword()) :: {:ok, [map()]}
  def list_missions(opts \\ []) do
    GenServer.call(__MODULE__, {:list_missions, opts}, 30_000)
  end

  @doc """
  Cancel a running mission.
  """
  @spec cancel_mission(String.t()) :: :ok | {:error, term()}
  def cancel_mission(mission_id) do
    GenServer.call(__MODULE__, {:cancel_mission, mission_id}, 30_000)
  end

  @doc """
  Get mission deliverables.
  """
  @spec get_deliverables(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_deliverables(mission_id) do
    GenServer.call(__MODULE__, {:get_deliverables, mission_id}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    state = %{
      # Active missions
      missions: %{},
      # Mission queue
      queue: :queue.new(),
      # Metrics
      metrics: %{
        total_missions: 0,
        successful_missions: 0,
        failed_missions: 0,
        average_duration: 0
      },
      # Configuration
      config: load_config()
    }

    Logger.info("🎯 Unified Orchestrator started - Strategic command ready")

    {:ok, state}
  end

  @impl true
  def handle_call({:orchestrate, description, opts}, from, state) do
    mission_id = generate_mission_id()
    user_id = Keyword.get(opts, :user_id, "system")
    priority = Keyword.get(opts, :priority, :normal)

    Logger.info("🎯 Starting orchestration: #{mission_id}")
    Logger.info("   Description: #{description}")
    Logger.info("   Priority: #{priority}")

    # Create mission structure
    mission = %__MODULE__{
      mission_id: mission_id,
      description: description,
      user_id: user_id,
      priority: priority,
      phase: :analysis,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Add to missions
    updated_missions = Map.put(state.missions, mission_id, mission)
    new_state = %{state | missions: updated_missions}

    # Start async orchestration workflow
    spawn_link(fn -> execute_orchestration_workflow(mission, from) end)

    {:reply, {:ok, mission_id}, new_state}
  end

  @impl true
  def handle_call({:get_mission_status, mission_id}, _from, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      mission ->
        status = format_mission_status(mission)
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:get_dashboard, mission_id}, _from, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      mission ->
        dashboard = mission.dashboard || build_dashboard(mission)
        {:reply, {:ok, dashboard}, state}
    end
  end

  @impl true
  def handle_call({:list_missions, opts}, _from, state) do
    missions =
      state.missions
      |> Map.values()
      |> filter_missions(opts)
      |> Enum.map(&format_mission_summary/1)

    {:reply, {:ok, missions}, state}
  end

  @impl true
  def handle_call({:cancel_mission, mission_id}, _from, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      mission ->
        # Mark mission as cancelled
        updated_mission = %{
          mission
          | phase: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            result: %{status: :cancelled}
        }

        updated_missions = Map.put(state.missions, mission_id, updated_mission)
        new_state = %{state | missions: updated_missions}

        Logger.warning("🚫 Mission cancelled: #{mission_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:get_deliverables, mission_id}, _from, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{result: nil} ->
        {:reply, {:error, :not_ready}, state}

      mission ->
        deliverables = extract_deliverables(mission)
        {:reply, {:ok, deliverables}, state}
    end
  end

  @impl true
  def handle_info({:mission_update, mission_id, updates}, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:noreply, state}

      mission ->
        updated_mission = Map.merge(mission, updates)
        updated_missions = Map.put(state.missions, mission_id, updated_mission)
        new_state = %{state | missions: updated_missions}

        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_info({:mission_complete, mission_id, result}, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:noreply, state}

      mission ->
        updated_mission = %{
          mission
          | phase: :complete,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            result: result
        }

        updated_missions = Map.put(state.missions, mission_id, updated_mission)

        # Update metrics
        duration = DateTime.diff(updated_mission.completed_at, mission.started_at, :millisecond)
        updated_metrics = update_success_metrics(state.metrics, duration)

        new_state = %{state | missions: updated_missions, metrics: updated_metrics}

        Logger.info("✅ Mission complete: #{mission_id} (#{duration}ms)")

        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_info({:mission_failed, mission_id, error}, state) do
    case Map.get(state.missions, mission_id) do
      nil ->
        {:noreply, state}

      mission ->
        updated_mission = %{
          mission
          | phase: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            result: %{status: :failed, error: error}
        }

        updated_missions = Map.put(state.missions, mission_id, updated_mission)
        updated_metrics = update_failure_metrics(state.metrics)

        new_state = %{state | missions: updated_missions, metrics: updated_metrics}

        Logger.error("❌ Mission failed: #{mission_id} - #{inspect(error)}")

        {:noreply, new_state}
    end
  end

  ## Private Functions

  defp load_config do
    %{
      max_concurrent_missions: 5,
      # 1 hour
      default_timeout: 3_600_000,
      enable_dashboard: true,
      enable_telemetry: true
    }
  end

  defp generate_mission_id do
    "mission-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp execute_orchestration_workflow(mission, from) do
    try do
      # Phase 1: Mission Analysis
      {:ok, analysis} = analyze_mission(mission)
      notify_phase_update(mission.mission_id, :analysis, analysis)

      # Phase 2: Strategic Planning
      {:ok, strategic_plan} = create_strategic_plan(mission, analysis)
      notify_phase_update(mission.mission_id, :strategic_planning, strategic_plan)

      # Phase 3: Tactical Planning
      {:ok, tactical_plan} = create_tactical_plan(mission, analysis, strategic_plan)
      notify_phase_update(mission.mission_id, :tactical_planning, tactical_plan)

      # Phase 4: Interactive Validation (if enabled)
      # For now, auto-approve
      notify_phase_update(mission.mission_id, :validation, %{approved: true})

      # Phase 5: Unified Execution
      {:ok, execution_result} = execute_mission(mission, strategic_plan, tactical_plan)
      notify_phase_update(mission.mission_id, :execution, execution_result)

      # Phase 6: Mission Completion
      result = compile_mission_result(mission, execution_result)
      send(__MODULE__, {:mission_complete, mission.mission_id, result})

      # Reply to original caller
      GenServer.reply(from, {:ok, mission.mission_id})
    rescue
      error ->
        Logger.error("Orchestration workflow failed: #{inspect(error)}")
        send(__MODULE__, {:mission_failed, mission.mission_id, error})
        GenServer.reply(from, {:error, error})
    end
  end

  defp analyze_mission(mission) do
    # Delegate to MissionAnalyzer
    MissionAnalyzer.analyze(mission.description)
  end

  defp create_strategic_plan(_mission, analysis) do
    # Delegate to StrategicPlanner
    StrategicPlanner.plan(analysis)
  end

  defp create_tactical_plan(_mission, analysis, strategic_plan) do
    # Delegate to TacticalPlanner
    TacticalPlanner.plan(analysis, strategic_plan)
  end

  defp execute_mission(_mission, strategic_plan, tactical_plan) do
    # Delegate to ExecutionEngine
    ExecutionEngine.execute(strategic_plan, tactical_plan)
  end

  defp compile_mission_result(_mission, execution_result) do
    %{
      status: :success,
      execution: execution_result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp notify_phase_update(mission_id, phase, data) do
    send(
      __MODULE__,
      {:mission_update, mission_id,
       %{
         phase: phase,
         "#{phase}_data": data
       }}
    )
  end

  defp format_mission_status(mission) do
    %{
      mission_id: mission.mission_id,
      description: mission.description,
      phase: mission.phase,
      priority: mission.priority,
      scope: mission.scope,
      risk_level: mission.risk_level,
      started_at: mission.started_at,
      completed_at: mission.completed_at,
      result: mission.result
    }
  end

  defp format_mission_summary(mission) do
    %{
      mission_id: mission.mission_id,
      description: String.slice(mission.description, 0, 100),
      phase: mission.phase,
      priority: mission.priority,
      started_at: mission.started_at
    }
  end

  defp filter_missions(missions, opts) do
    Enum.filter(missions, fn mission ->
      Enum.all?(opts, fn {key, value} ->
        Map.get(mission, key) == value
      end)
    end)
  end

  defp build_dashboard(mission) do
    DashboardManager.build(mission)
  end

  defp extract_deliverables(mission) do
    %{
      mission_id: mission.mission_id,
      strategic: mission.strategic_plan,
      tactical: mission.tactical_plan,
      result: mission.result
    }
  end

  defp update_success_metrics(metrics, duration) do
    total = metrics.total_missions + 1
    successful = metrics.successful_missions + 1
    new_avg = (metrics.average_duration * metrics.total_missions + duration) / total

    %{metrics | total_missions: total, successful_missions: successful, average_duration: new_avg}
  end

  defp update_failure_metrics(metrics) do
    %{
      metrics
      | total_missions: metrics.total_missions + 1,
        failed_missions: metrics.failed_missions + 1
    }
  end
end

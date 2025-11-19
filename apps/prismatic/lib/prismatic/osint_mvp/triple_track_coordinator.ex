defmodule Prismatic.OsintMvp.TripleTrackCoordinator do
  @moduledoc """
  Triple-Track Mission Coordination for OSINT MVP (M1-M6, 21 days).

  Provides centralized MCP Blackboard coordination for three concurrent squads:
  - **Alpha Squad**: M5 Advanced Analytics (7 days, Days 8-14)
  - **Bravo Squad**: M6 LiveView UI/UX (7 days, Days 8-14)
  - **Delta Squad**: Quality Debt Sprint (21 days, Days 1-21, parallel)

  ## Coordination Architecture

  ```
  TripleTrackCoordinator (GenServer)
       ↓
  MCP Blackboard Namespaces:
       ├── osint_mvp:coordination (master control)
       ├── alpha_squad:m5_analytics
       ├── bravo_squad:m6_ui_ux
       ├── delta_squad:quality_sprint
       ├── mission_control:gates (quality gates 1-4)
       └── cross_squad:integration (dependencies)
  ```

  ## Mission Timeline

  **Phase 1 (Days 1-7)**: M1-M4 Foundation
  **Phase 2 (Days 8-14)**: M5+M6 Parallel (Alpha+Bravo) + Delta
  **Phase 3 (Days 15-17)**: Integration + Testing
  **Phase 4 (Days 18-21)**: Production Hardening + Gate 4

  ## Quality Gates

  - **Gate 1 (Day 5)**: Foundation integration checkpoint
  - **Gate 2 (Day 10)**: Core capabilities operational
  - **Gate 3 (Day 15)**: Advanced features complete
  - **Gate 4 (Day 18-21)**: Production readiness

  ## Usage

      # Start coordinator
      {:ok, _pid} = TripleTrackCoordinator.start_link([])

      # Report squad progress
      TripleTrackCoordinator.report_progress("alpha", %{
        phase: 1,
        day: 8,
        progress: 15,
        current_task: "Pattern Recognition Engine - Signal Analysis",
        deliverables: ["Pattern schema POC"]
      })

      # Check quality gate status
      {:ok, gate_status} = TripleTrackCoordinator.check_gate_status(1)

      # Report cross-squad dependency
      TripleTrackCoordinator.report_dependency(%{
        from_squad: "alpha",
        to_squad: "bravo",
        dependency: "Pattern recognition APIs",
        required_by: "2025-11-30"
      })

      # Get full coordination state
      {:ok, state} = TripleTrackCoordinator.get_coordination_state()
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Blackboard

  @vsn "1.0.0"

  # Namespaces
  @master_namespace "osint_mvp:coordination"
  @alpha_namespace "alpha_squad:m5_analytics"
  @bravo_namespace "bravo_squad:m6_ui_ux"
  @delta_namespace "delta_squad:quality_sprint"
  @gates_namespace "mission_control:gates"
  @integration_namespace "cross_squad:integration"

  # Mission configuration
  @mission_duration_days 21
  @quality_gates [
    %{gate: 1, day: 5, name: "Foundation Integration"},
    %{gate: 2, day: 10, name: "Core Capabilities"},
    %{gate: 3, day: 15, name: "Advanced Features"},
    %{gate: 4, day: 18, name: "Production Readiness"}
  ]

  # State
  defstruct [
    :mission_start_date,
    :squads,
    :gates,
    :dependencies,
    :started_at
  ]

  ## Client API

  @doc """
  Start the Triple Track Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize mission with start date.
  """
  @spec initialize_mission(Date.t()) :: :ok | {:error, term()}
  def initialize_mission(start_date \\ Date.utc_today()) do
    GenServer.call(__MODULE__, {:initialize_mission, start_date})
  end

  @doc """
  Report squad progress.

  ## Parameters

  - `squad` - Squad identifier: "alpha", "bravo", or "delta"
  - `progress_data` - Map with progress information:
    - `:phase` - Current phase number
    - `:day` - Mission day (1-21)
    - `:progress` - Completion percentage (0-100)
    - `:current_task` - Current task description
    - `:deliverables` - List of completed deliverables
    - `:blockers` - List of current blockers
    - `:next_checkpoint` - Next milestone date
  """
  @spec report_progress(String.t(), map()) :: :ok | {:error, term()}
  def report_progress(squad, progress_data) do
    GenServer.call(__MODULE__, {:report_progress, squad, progress_data})
  end

  @doc """
  Update quality gate status.
  """
  @spec update_gate_status(integer(), map()) :: :ok | {:error, term()}
  def update_gate_status(gate_number, gate_data) do
    GenServer.call(__MODULE__, {:update_gate_status, gate_number, gate_data})
  end

  @doc """
  Check quality gate status.
  """
  @spec check_gate_status(integer()) :: {:ok, map()} | {:error, term()}
  def check_gate_status(gate_number) do
    GenServer.call(__MODULE__, {:check_gate_status, gate_number})
  end

  @doc """
  Report cross-squad dependency.
  """
  @spec report_dependency(map()) :: :ok | {:error, term()}
  def report_dependency(dependency_data) do
    GenServer.call(__MODULE__, {:report_dependency, dependency_data})
  end

  @doc """
  Get all squad progress.
  """
  @spec get_all_progress() :: {:ok, map()} | {:error, term()}
  def get_all_progress do
    GenServer.call(__MODULE__, :get_all_progress)
  end

  @doc """
  Get coordination state (full mission status).
  """
  @spec get_coordination_state() :: {:ok, map()} | {:error, term()}
  def get_coordination_state do
    GenServer.call(__MODULE__, :get_coordination_state)
  end

  @doc """
  Get squad-specific progress.
  """
  @spec get_squad_progress(String.t()) :: {:ok, map()} | {:error, term()}
  def get_squad_progress(squad) do
    GenServer.call(__MODULE__, {:get_squad_progress, squad})
  end

  @doc """
  List all dependencies.
  """
  @spec list_dependencies() :: {:ok, [map()]} | {:error, term()}
  def list_dependencies do
    GenServer.call(__MODULE__, :list_dependencies)
  end

  @doc """
  Get mission timeline with milestones.
  """
  @spec get_mission_timeline() :: {:ok, map()} | {:error, term()}
  def get_mission_timeline do
    GenServer.call(__MODULE__, :get_mission_timeline)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      mission_start_date: nil,
      squads: %{},
      gates: %{},
      dependencies: [],
      started_at: DateTime.utc_now()
    }

    Logger.info("[TripleTrackCoordinator] Started successfully")

    {:ok, state}
  end

  @impl true
  def handle_call({:initialize_mission, start_date}, _from, state) do
    # Initialize master coordination namespace
    master_state = %{
      mission_name: "OSINT MVP Triple-Track",
      start_date: Date.to_iso8601(start_date),
      duration_days: @mission_duration_days,
      end_date: Date.to_iso8601(Date.add(start_date, @mission_duration_days)),
      squads: ["alpha", "bravo", "delta"],
      gates: @quality_gates,
      status: :active,
      initialized_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    case Blackboard.put(@master_namespace, "mission_state", master_state) do
      {:ok, _} ->
        # Initialize squad namespaces
        initialize_squad_namespaces(start_date)

        # Initialize quality gates
        initialize_quality_gates(start_date)

        new_state = %{state | mission_start_date: start_date}

        Logger.info("[TripleTrackCoordinator] Mission initialized",
          start_date: Date.to_iso8601(start_date),
          duration: @mission_duration_days
        )

        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("[TripleTrackCoordinator] Failed to initialize mission: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:report_progress, squad, progress_data}, _from, state) do
    namespace = get_squad_namespace(squad)

    progress_record =
      Map.merge(progress_data, %{
        squad: squad,
        reported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        mission_day: progress_data[:day] || calculate_mission_day(state)
      })

    case Blackboard.put(namespace, "current_progress", progress_record) do
      {:ok, _} ->
        # Also update historical progress
        progress_key = "day_#{progress_record.mission_day}_progress"
        Blackboard.put(namespace, progress_key, progress_record)

        Logger.info("[TripleTrackCoordinator] Progress reported",
          squad: squad,
          day: progress_record.mission_day,
          progress: progress_data[:progress]
        )

        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_gate_status, gate_number, gate_data}, _from, state) do
    gate_key = "gate_#{gate_number}"

    gate_record =
      Map.merge(gate_data, %{
        gate: gate_number,
        updated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    case Blackboard.put(@gates_namespace, gate_key, gate_record) do
      {:ok, _} ->
        Logger.info("[TripleTrackCoordinator] Gate #{gate_number} updated",
          status: gate_data[:status]
        )

        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:check_gate_status, gate_number}, _from, state) do
    gate_key = "gate_#{gate_number}"

    case Blackboard.get(@gates_namespace, gate_key) do
      {:ok, entry} -> {:reply, {:ok, entry.value}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:report_dependency, dependency_data}, _from, state) do
    dependency_id = "dep_#{:erlang.unique_integer([:positive])}"

    dependency_record =
      Map.merge(dependency_data, %{
        id: dependency_id,
        reported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: Map.get(dependency_data, :status, "pending")
      })

    case Blackboard.put(@integration_namespace, dependency_id, dependency_record) do
      {:ok, _} ->
        Logger.info("[TripleTrackCoordinator] Dependency reported",
          from: dependency_data[:from_squad],
          to: dependency_data[:to_squad]
        )

        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_all_progress, _from, state) do
    alpha_progress = get_namespace_progress(@alpha_namespace)
    bravo_progress = get_namespace_progress(@bravo_namespace)
    delta_progress = get_namespace_progress(@delta_namespace)

    all_progress = %{
      alpha: alpha_progress,
      bravo: bravo_progress,
      delta: delta_progress,
      retrieved_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    {:reply, {:ok, all_progress}, state}
  end

  @impl true
  def handle_call(:get_coordination_state, _from, state) do
    case Blackboard.get(@master_namespace, "mission_state") do
      {:ok, master_entry} ->
        # Get progress data directly
        all_progress = %{
          alpha: get_namespace_progress(@alpha_namespace),
          bravo: get_namespace_progress(@bravo_namespace),
          delta: get_namespace_progress(@delta_namespace)
        }

        # Get dependencies directly
        dependencies =
          case Blackboard.query(@integration_namespace) do
            {:ok, entries} -> Enum.map(entries, fn entry -> entry.value end)
            {:error, _} -> []
          end

        coordination_state = %{
          mission: master_entry.value,
          progress: all_progress,
          dependencies: dependencies,
          gates: get_all_gate_statuses(),
          retrieved_at: DateTime.utc_now() |> DateTime.to_iso8601()
        }

        {:reply, {:ok, coordination_state}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_squad_progress, squad}, _from, state) do
    namespace = get_squad_namespace(squad)

    case Blackboard.get(namespace, "current_progress") do
      {:ok, entry} -> {:reply, {:ok, entry.value}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_dependencies, _from, state) do
    case Blackboard.query(@integration_namespace) do
      {:ok, entries} ->
        dependencies = Enum.map(entries, fn entry -> entry.value end)
        {:reply, {:ok, dependencies}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_mission_timeline, _from, state) do
    case Blackboard.get(@master_namespace, "mission_state") do
      {:ok, entry} ->
        mission = entry.value
        start_date = Date.from_iso8601!(mission.start_date)

        timeline = %{
          start_date: mission.start_date,
          end_date: mission.end_date,
          duration_days: @mission_duration_days,
          current_day: calculate_mission_day(state),
          phases: [
            %{
              phase: 1,
              name: "Foundation (M1-M4)",
              days: "1-7",
              start_date: Date.to_iso8601(start_date),
              end_date: Date.to_iso8601(Date.add(start_date, 7))
            },
            %{
              phase: 2,
              name: "Parallel Tracks (M5+M6)",
              days: "8-14",
              start_date: Date.to_iso8601(Date.add(start_date, 7)),
              end_date: Date.to_iso8601(Date.add(start_date, 14))
            },
            %{
              phase: 3,
              name: "Integration",
              days: "15-17",
              start_date: Date.to_iso8601(Date.add(start_date, 14)),
              end_date: Date.to_iso8601(Date.add(start_date, 17))
            },
            %{
              phase: 4,
              name: "Production Hardening",
              days: "18-21",
              start_date: Date.to_iso8601(Date.add(start_date, 17)),
              end_date: Date.to_iso8601(Date.add(start_date, 21))
            }
          ],
          gates: @quality_gates
        }

        {:reply, {:ok, timeline}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  ## Private Helpers

  defp initialize_squad_namespaces(start_date) do
    squads = [
      {@alpha_namespace, "alpha", "M5 Advanced Analytics", Date.add(start_date, 7), 7},
      {@bravo_namespace, "bravo", "M6 LiveView UI/UX", Date.add(start_date, 7), 7},
      {@delta_namespace, "delta", "Quality Debt Sprint", start_date, 21}
    ]

    Enum.each(squads, fn {namespace, id, name, squad_start, duration} ->
      squad_state = %{
        squad_id: id,
        squad_name: name,
        start_date: Date.to_iso8601(squad_start),
        duration_days: duration,
        end_date: Date.to_iso8601(Date.add(squad_start, duration)),
        status: :pending,
        progress: 0,
        initialized_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      Blackboard.put(namespace, "squad_config", squad_state)
    end)
  end

  defp initialize_quality_gates(start_date) do
    Enum.each(@quality_gates, fn gate_config ->
      gate_date = Date.add(start_date, gate_config.day)

      gate_state = %{
        gate: gate_config.gate,
        name: gate_config.name,
        scheduled_date: Date.to_iso8601(gate_date),
        scheduled_day: gate_config.day,
        status: :pending,
        criteria: [],
        initialized_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      Blackboard.put(@gates_namespace, "gate_#{gate_config.gate}", gate_state)
    end)
  end

  defp get_squad_namespace("alpha"), do: @alpha_namespace
  defp get_squad_namespace("bravo"), do: @bravo_namespace
  defp get_squad_namespace("delta"), do: @delta_namespace
  defp get_squad_namespace(_), do: @master_namespace

  defp get_namespace_progress(namespace) do
    case Blackboard.get(namespace, "current_progress") do
      {:ok, entry} -> entry.value
      {:error, _} -> %{status: :no_data}
    end
  end

  defp get_all_gate_statuses do
    case Blackboard.query(@gates_namespace) do
      {:ok, entries} ->
        entries
        |> Enum.map(fn entry -> entry.value end)
        |> Enum.sort_by(fn gate -> gate.gate end)

      {:error, _} ->
        []
    end
  end

  defp calculate_mission_day(%{mission_start_date: nil}), do: 0

  defp calculate_mission_day(%{mission_start_date: start_date}) do
    Date.diff(Date.utc_today(), start_date) + 1
  end
end

defmodule Prismatic.Blitzkrieg.LaneRouter do
  @moduledoc """
  # Blitzkrieg LaneRouter - Intent-Based Execution Lane Routing

  Routes user intents to appropriate execution lanes within the Blitzkrieg Perfecta
  architecture. Implements the "single throat" pattern where all execution flows
  through `/orchestrate` via the UnifiedOrchestrator.

  ## Architecture

  ```
  USER INTENT (Natural Language)
      |
      v
  LANE ROUTER (Intent Parsing)
      |
      +-- Parse intent pattern
      +-- Match to registered lane
      +-- Validate prerequisites
      |
      v
  LANE DEFINITION
      |
      +-- Agent sequence
      +-- Execution parameters
      +-- Quality gates
      |
      v
  UNIFIED ORCHESTRATOR (Single Throat)
      |
      v
  EXECUTION ENGINE
  ```

  ## Supported Lanes (MVP)

  - **ARCHER_FAST_INVESTIGATE** - Rapid OSINT investigation (2-5 min)
    - Trigger: "FAST_INVESTIGATE <target>" or "investigate <target> quickly"
    - Agents: osint-engines, email-intelligence, risk-assessment

  ## Features

  - **Intent Parsing**: Natural language + structured command patterns
  - **Lane Registration**: Dynamic lane discovery and registration
  - **Telemetry Integration**: Full observability via `:telemetry`
  - **ETS-Based Registry**: High-performance lane lookup
  - **Graceful Degradation**: Fallback to general orchestration

  ## Usage

      # Start the router (typically via Application supervisor)
      {:ok, _pid} = LaneRouter.start_link()

      # Route an intent
      {:ok, result} = LaneRouter.route("FAST_INVESTIGATE user@example.com")

      # Register a custom lane
      :ok = LaneRouter.register_lane(:my_lane, %{
        pattern: ~r/^MY_COMMAND (.+)$/i,
        agents: ["agent-1", "agent-2"],
        timeout_ms: 60_000
      })

      # List available lanes
      lanes = LaneRouter.list_lanes()

  ## Telemetry Events

  - `[:prismatic, :blitzkrieg, :lane_router, :route, :start]` - Routing initiated
  - `[:prismatic, :blitzkrieg, :lane_router, :route, :stop]` - Routing completed
  - `[:prismatic, :blitzkrieg, :lane_router, :route, :exception]` - Routing failed
  - `[:prismatic, :blitzkrieg, :lane_router, :lane_matched]` - Lane match found
  - `[:prismatic, :blitzkrieg, :lane_router, :lane_registered]` - New lane registered
  """

  use GenServer
  require Logger

  alias Prismatic.Orchestration.UnifiedOrchestrator

  # ETS table for lane registry
  @lane_registry_table :blitzkrieg_lane_registry

  # Telemetry event prefix
  @telemetry_prefix [:prismatic, :blitzkrieg, :lane_router]

  ## Type Definitions

  @typedoc "Lane identifier"
  @type lane_id :: atom()

  @typedoc "Execution priority level"
  @type priority :: :critical | :high | :normal | :low

  @typedoc "Lane execution status"
  @type lane_status :: :available | :degraded | :unavailable

  @typedoc "Parsed intent result"
  @type parsed_intent :: %{
          lane_id: lane_id(),
          target: String.t(),
          parameters: map(),
          raw_intent: String.t()
        }

  @typedoc "Lane definition structure"
  @type lane_definition :: %{
          id: lane_id(),
          name: String.t(),
          description: String.t(),
          pattern: Regex.t(),
          agents: [String.t()],
          timeout_ms: pos_integer(),
          priority: priority(),
          quality_gates: [atom()],
          prerequisites: [atom()],
          status: lane_status()
        }

  @typedoc "Routing result"
  @type route_result :: %{
          lane_id: lane_id(),
          mission_id: String.t(),
          status: :started | :queued | :failed,
          target: String.t(),
          estimated_duration_ms: pos_integer()
        }

  @typedoc "Router state"
  @type state :: %{
          lanes: %{lane_id() => lane_definition()},
          active_routes: %{String.t() => map()},
          metrics: %{
            total_routes: non_neg_integer(),
            successful_routes: non_neg_integer(),
            failed_routes: non_neg_integer(),
            average_latency_ms: float()
          },
          config: map()
        }

  ## Public API

  @doc """
  Start the LaneRouter GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - `:register_default_lanes` - Register built-in lanes on start (default: true)

  ## Examples

      {:ok, pid} = LaneRouter.start_link()
      {:ok, pid} = LaneRouter.start_link(name: :my_router)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Route an intent to the appropriate execution lane.

  Parses the intent, matches it against registered lanes, and delegates
  execution to the UnifiedOrchestrator (single throat pattern).

  ## Parameters

  - `intent` - Natural language or structured command intent
  - `opts` - Routing options:
    - `:user_id` - User initiating the request
    - `:priority` - Override default lane priority
    - `:timeout` - Custom timeout (ms)
    - `:async` - Return immediately with mission_id (default: false)

  ## Returns

  - `{:ok, route_result}` - Successfully routed
  - `{:error, :no_matching_lane}` - No lane matched the intent
  - `{:error, :lane_unavailable}` - Matched lane is not available
  - `{:error, reason}` - Other routing error

  ## Examples

      # Fast investigation
      {:ok, result} = LaneRouter.route("FAST_INVESTIGATE user@example.com")

      # With options
      {:ok, result} = LaneRouter.route(
        "investigate company.cz quickly",
        user_id: "user-123",
        priority: :high
      )
  """
  @spec route(String.t(), keyword()) :: {:ok, route_result()} | {:error, term()}
  def route(intent, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 300_000)
    GenServer.call(__MODULE__, {:route, intent, opts}, timeout)
  end

  @doc """
  Route an intent asynchronously.

  Returns immediately with mission_id for later status checking.

  ## Examples

      {:ok, %{mission_id: id}} = LaneRouter.route_async("FAST_INVESTIGATE target")
      # Later...
      {:ok, status} = UnifiedOrchestrator.get_mission_status(id)
  """
  @spec route_async(String.t(), keyword()) :: {:ok, %{mission_id: String.t()}} | {:error, term()}
  def route_async(intent, opts \\ []) do
    route(intent, Keyword.put(opts, :async, true))
  end

  @doc """
  Register a new execution lane.

  ## Parameters

  - `lane_id` - Unique lane identifier (atom)
  - `definition` - Lane definition map with:
    - `:pattern` - Regex pattern to match intents
    - `:agents` - List of agent IDs to execute
    - `:timeout_ms` - Execution timeout (default: 300_000)
    - `:priority` - Default priority (default: :normal)
    - `:quality_gates` - Required quality checks (default: [])
    - `:prerequisites` - Required system prerequisites (default: [])

  ## Examples

      :ok = LaneRouter.register_lane(:my_lane, %{
        pattern: ~r/^MY_COMMAND (.+)$/i,
        agents: ["agent-1", "agent-2"],
        timeout_ms: 60_000
      })
  """
  @spec register_lane(lane_id(), map()) :: :ok | {:error, term()}
  def register_lane(lane_id, definition) when is_atom(lane_id) and is_map(definition) do
    GenServer.call(__MODULE__, {:register_lane, lane_id, definition}, 5_000)
  end

  @doc """
  Unregister an execution lane.

  ## Examples

      :ok = LaneRouter.unregister_lane(:my_lane)
  """
  @spec unregister_lane(lane_id()) :: :ok | {:error, :not_found}
  def unregister_lane(lane_id) when is_atom(lane_id) do
    GenServer.call(__MODULE__, {:unregister_lane, lane_id}, 5_000)
  end

  @doc """
  List all registered lanes.

  ## Options

  - `:status` - Filter by status (:available, :degraded, :unavailable)
  - `:priority` - Filter by priority

  ## Examples

      lanes = LaneRouter.list_lanes()
      available_lanes = LaneRouter.list_lanes(status: :available)
  """
  @spec list_lanes(keyword()) :: [lane_definition()]
  def list_lanes(opts \\ []) do
    GenServer.call(__MODULE__, {:list_lanes, opts}, 5_000)
  end

  @doc """
  Get a specific lane definition.

  ## Examples

      {:ok, lane} = LaneRouter.get_lane(:archer_fast_investigate)
  """
  @spec get_lane(lane_id()) :: {:ok, lane_definition()} | {:error, :not_found}
  def get_lane(lane_id) when is_atom(lane_id) do
    GenServer.call(__MODULE__, {:get_lane, lane_id}, 5_000)
  end

  @doc """
  Parse an intent without routing.

  Useful for intent preview and validation.

  ## Examples

      {:ok, parsed} = LaneRouter.parse_intent("FAST_INVESTIGATE user@example.com")
      # => %{lane_id: :archer_fast_investigate, target: "user@example.com", ...}
  """
  @spec parse_intent(String.t()) :: {:ok, parsed_intent()} | {:error, :no_match}
  def parse_intent(intent) when is_binary(intent) do
    GenServer.call(__MODULE__, {:parse_intent, intent}, 5_000)
  end

  @doc """
  Get router metrics and statistics.

  ## Examples

      {:ok, metrics} = LaneRouter.get_metrics()
      # => %{total_routes: 42, successful_routes: 40, ...}
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Check router health status.

  ## Examples

      :healthy = LaneRouter.health_check()
  """
  @spec health_check() :: :healthy | :degraded | :unhealthy
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Initialize ETS table for lane registry
    ensure_ets_table()

    state = %{
      lanes: %{},
      active_routes: %{},
      metrics: %{
        total_routes: 0,
        successful_routes: 0,
        failed_routes: 0,
        average_latency_ms: 0.0
      },
      config: %{
        register_default_lanes: Keyword.get(opts, :register_default_lanes, true),
        max_concurrent_routes: Keyword.get(opts, :max_concurrent_routes, 100),
        default_timeout_ms: Keyword.get(opts, :default_timeout_ms, 300_000)
      }
    }

    # Register default lanes if enabled
    state =
      if state.config.register_default_lanes do
        register_default_lanes(state)
      else
        state
      end

    Logger.info("[LaneRouter] Started - #{map_size(state.lanes)} lanes registered")

    {:ok, state}
  end

  @impl true
  def handle_call({:route, intent, opts}, _from, state) do
    start_time = System.monotonic_time()

    # Emit telemetry start event
    :telemetry.execute(
      @telemetry_prefix ++ [:route, :start],
      %{system_time: System.system_time()},
      %{intent: intent, opts: opts}
    )

    result = execute_routing(intent, opts, state)

    # Calculate duration and update metrics
    duration = System.monotonic_time() - start_time
    duration_ms = System.convert_time_unit(duration, :native, :millisecond)

    {reply, new_state} =
      case result do
        {:ok, route_result} ->
          # Emit success telemetry
          :telemetry.execute(
            @telemetry_prefix ++ [:route, :stop],
            %{duration: duration, duration_ms: duration_ms},
            %{intent: intent, lane_id: route_result.lane_id, success: true}
          )

          updated_metrics = update_success_metrics(state.metrics, duration_ms)
          {{:ok, route_result}, %{state | metrics: updated_metrics}}

        {:error, reason} = error ->
          # Emit failure telemetry
          :telemetry.execute(
            @telemetry_prefix ++ [:route, :exception],
            %{duration: duration, duration_ms: duration_ms},
            %{intent: intent, reason: reason}
          )

          updated_metrics = update_failure_metrics(state.metrics)
          {error, %{state | metrics: updated_metrics}}
      end

    {:reply, reply, new_state}
  end

  @impl true
  def handle_call({:register_lane, lane_id, definition}, _from, state) do
    case validate_lane_definition(definition) do
      :ok ->
        lane = build_lane_definition(lane_id, definition)

        # Store in ETS for fast lookup
        :ets.insert(@lane_registry_table, {lane_id, lane})

        # Emit telemetry
        :telemetry.execute(
          @telemetry_prefix ++ [:lane_registered],
          %{system_time: System.system_time()},
          %{lane_id: lane_id, agents: lane.agents}
        )

        Logger.info("[LaneRouter] Registered lane: #{lane_id}")

        updated_lanes = Map.put(state.lanes, lane_id, lane)
        {:reply, :ok, %{state | lanes: updated_lanes}}

      {:error, reason} = error ->
        Logger.warning("[LaneRouter] Failed to register lane #{lane_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:unregister_lane, lane_id}, _from, state) do
    case Map.has_key?(state.lanes, lane_id) do
      true ->
        :ets.delete(@lane_registry_table, lane_id)
        updated_lanes = Map.delete(state.lanes, lane_id)
        Logger.info("[LaneRouter] Unregistered lane: #{lane_id}")
        {:reply, :ok, %{state | lanes: updated_lanes}}

      false ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_lanes, opts}, _from, state) do
    lanes =
      state.lanes
      |> Map.values()
      |> filter_lanes(opts)

    {:reply, lanes, state}
  end

  @impl true
  def handle_call({:get_lane, lane_id}, _from, state) do
    case Map.get(state.lanes, lane_id) do
      nil -> {:reply, {:error, :not_found}, state}
      lane -> {:reply, {:ok, lane}, state}
    end
  end

  @impl true
  def handle_call({:parse_intent, intent}, _from, state) do
    result = do_parse_intent(intent, state.lanes)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, {:ok, state.metrics}, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    health =
      cond do
        state.lanes == %{} -> :unhealthy
        state.metrics.failed_routes > state.metrics.successful_routes -> :degraded
        true -> :healthy
      end

    {:reply, health, state}
  end

  @impl true
  def handle_info({:route_complete, mission_id, _result}, state) do
    # Remove from active routes
    updated_routes = Map.delete(state.active_routes, mission_id)
    Logger.debug("[LaneRouter] Route complete: #{mission_id}")
    {:noreply, %{state | active_routes: updated_routes}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[LaneRouter] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Functions - Core Routing Logic

  defp execute_routing(intent, opts, state) do
    with {:ok, parsed} <- do_parse_intent(intent, state.lanes),
         {:ok, lane} <- get_lane_for_routing(parsed.lane_id, state),
         :ok <- validate_lane_available(lane),
         :ok <- validate_prerequisites(lane),
         {:ok, mission_result} <- delegate_to_orchestrator(parsed, lane, opts) do
      # Emit lane matched telemetry
      :telemetry.execute(
        @telemetry_prefix ++ [:lane_matched],
        %{system_time: System.system_time()},
        %{lane_id: lane.id, target: parsed.target}
      )

      {:ok,
       %{
         lane_id: lane.id,
         mission_id: mission_result.mission_id,
         status: :started,
         target: parsed.target,
         estimated_duration_ms: lane.timeout_ms
       }}
    end
  end

  defp do_parse_intent(intent, lanes) do
    intent_normalized = String.trim(intent)

    # Try each lane's pattern
    match_result =
      lanes
      |> Enum.find_value(fn {lane_id, lane} ->
        case Regex.run(lane.pattern, intent_normalized, capture: :all) do
          [_full | captures] ->
            target = List.first(captures) || ""

            {:match,
             %{
               lane_id: lane_id,
               target: String.trim(target),
               parameters: extract_parameters(intent_normalized, lane),
               raw_intent: intent
             }}

          nil ->
            nil
        end
      end)

    case match_result do
      {:match, parsed} -> {:ok, parsed}
      nil -> {:error, :no_matching_lane}
    end
  end

  defp extract_parameters(intent, _lane) do
    # Extract common parameters from intent
    %{
      urgent: String.contains?(String.downcase(intent), ["urgent", "asap", "quickly", "fast"]),
      detailed: String.contains?(String.downcase(intent), ["detailed", "comprehensive", "full"]),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_lane_for_routing(lane_id, state) do
    case Map.get(state.lanes, lane_id) do
      nil -> {:error, :lane_not_found}
      lane -> {:ok, lane}
    end
  end

  defp validate_lane_available(%{status: :available}), do: :ok
  defp validate_lane_available(%{status: :degraded}), do: :ok
  defp validate_lane_available(%{status: :unavailable}), do: {:error, :lane_unavailable}

  defp validate_prerequisites(%{prerequisites: []}), do: :ok

  defp validate_prerequisites(%{prerequisites: prerequisites}) do
    # Check each prerequisite
    failed =
      Enum.find(prerequisites, fn prereq ->
        not prerequisite_met?(prereq)
      end)

    case failed do
      nil -> :ok
      prereq -> {:error, {:prerequisite_not_met, prereq}}
    end
  end

  defp prerequisite_met?(:orchestrator_available) do
    case Process.whereis(UnifiedOrchestrator) do
      nil -> false
      _pid -> true
    end
  end

  defp prerequisite_met?(_other), do: true

  defp delegate_to_orchestrator(parsed, lane, opts) do
    # Build mission description for UnifiedOrchestrator
    description = build_mission_description(parsed, lane)

    # Merge lane defaults with user options
    orchestrator_opts =
      opts
      |> Keyword.put_new(:priority, lane.priority)
      |> Keyword.put_new(:timeout, lane.timeout_ms)
      |> Keyword.put(:lane_id, lane.id)
      |> Keyword.put(:agents, lane.agents)

    # Delegate to UnifiedOrchestrator (single throat pattern)
    case UnifiedOrchestrator.orchestrate(description, orchestrator_opts) do
      {:ok, mission_id} ->
        {:ok, %{mission_id: mission_id, status: :started}}

      {:error, reason} ->
        {:error, {:orchestration_failed, reason}}
    end
  end

  defp build_mission_description(parsed, lane) do
    """
    [BLITZKRIEG LANE: #{lane.id}]
    Target: #{parsed.target}
    Lane: #{lane.name}
    Agents: #{Enum.join(lane.agents, ", ")}
    Priority: #{lane.priority}
    """
  end

  ## Private Functions - Lane Management

  defp register_default_lanes(state) do
    default_lanes = [
      build_archer_fast_investigate_lane()
    ]

    Enum.reduce(default_lanes, state, fn lane, acc_state ->
      :ets.insert(@lane_registry_table, {lane.id, lane})
      %{acc_state | lanes: Map.put(acc_state.lanes, lane.id, lane)}
    end)
  end

  defp build_archer_fast_investigate_lane do
    %{
      id: :archer_fast_investigate,
      name: "ARCHER Fast Investigation",
      description: "Rapid OSINT investigation with 2-5 minute execution time",
      pattern:
        ~r/^(?:FAST_INVESTIGATE|fast.?investigate|investigate\s+.+\s+(?:quickly|fast|rapid))\s+(.+)$/i,
      agents: [
        "osint-engines-specialist",
        "email-intelligence-specialist",
        "risk-intelligence-commander"
      ],
      # 5 minutes
      timeout_ms: 300_000,
      priority: :high,
      quality_gates: [:basic_validation],
      prerequisites: [:orchestrator_available],
      status: :available
    }
  end

  defp validate_lane_definition(definition) do
    required_keys = [:pattern, :agents]

    missing =
      Enum.filter(required_keys, fn key ->
        not Map.has_key?(definition, key)
      end)

    cond do
      not Enum.empty?(missing) ->
        {:error, {:missing_required_keys, missing}}

      not is_struct(definition.pattern, Regex) ->
        {:error, :pattern_must_be_regex}

      not is_list(definition.agents) or Enum.empty?(definition.agents) ->
        {:error, :agents_must_be_non_empty_list}

      true ->
        :ok
    end
  end

  defp build_lane_definition(lane_id, definition) do
    %{
      id: lane_id,
      name: Map.get(definition, :name, Atom.to_string(lane_id)),
      description: Map.get(definition, :description, ""),
      pattern: definition.pattern,
      agents: definition.agents,
      timeout_ms: Map.get(definition, :timeout_ms, 300_000),
      priority: Map.get(definition, :priority, :normal),
      quality_gates: Map.get(definition, :quality_gates, []),
      prerequisites: Map.get(definition, :prerequisites, []),
      status: Map.get(definition, :status, :available)
    }
  end

  defp filter_lanes(lanes, opts) do
    lanes
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_priority(Keyword.get(opts, :priority))
  end

  defp filter_by_status(lanes, nil), do: lanes

  defp filter_by_status(lanes, status) do
    Enum.filter(lanes, fn lane -> lane.status == status end)
  end

  defp filter_by_priority(lanes, nil), do: lanes

  defp filter_by_priority(lanes, priority) do
    Enum.filter(lanes, fn lane -> lane.priority == priority end)
  end

  ## Private Functions - Metrics

  defp update_success_metrics(metrics, duration_ms) do
    total = metrics.total_routes + 1
    successful = metrics.successful_routes + 1

    new_avg =
      (metrics.average_latency_ms * metrics.total_routes + duration_ms) / total

    %{
      metrics
      | total_routes: total,
        successful_routes: successful,
        average_latency_ms: new_avg
    }
  end

  defp update_failure_metrics(metrics) do
    %{
      metrics
      | total_routes: metrics.total_routes + 1,
        failed_routes: metrics.failed_routes + 1
    }
  end

  ## Private Functions - ETS Management

  defp ensure_ets_table do
    case :ets.info(@lane_registry_table) do
      :undefined ->
        :ets.new(@lane_registry_table, [
          :named_table,
          :set,
          :public,
          read_concurrency: true
        ])

        :ok

      _info ->
        :ok
    end
  rescue
    ArgumentError ->
      # Table already exists (race condition)
      :ok
  end
end

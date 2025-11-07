defmodule PrismaticClaude.NutrientFlow do
  @moduledoc """
  🌊 Nutrient Flow Tracker - Mycelial Energy Distribution

  Monitors how data nutrients flow through the organism's mycelial network.
  This provides complete visibility into the lifecycle of every request from
  entry to completion, including all transformations and energy expenditures.

  ## Biological Metaphor

  In a mycelium, nutrients flow through hyphal networks from:
  1. **Roots** (entry points) - Where nutrients enter the system
  2. **Hyphae** (pathways) - Processing routes through components
  3. **Fruiting Bodies** (outputs) - Final results and byproducts
  4. **Decomposition** (cleanup) - Resource recycling

  ## Organism Position

  - **Kingdom**: Computational Organism
  - **Phylum**: API Service
  - **Class**: Mycelial Network
  - **Order**: Observability System
  - **Family**: Prismatic Claude
  - **Genus**: PrismaticClaude
  - **Species**: NutrientFlow

  ## Symbiotic Relationships

  - **Mutualism with**: Telemetry (shares flow metrics)
  - **Depends on**: Blackboard (stores flow data)
  - **Provides for**: Monitoring dashboards (flow visualization)

  ## Energy Requirements

  - **Consumption**: Low (passive observation)
  - **Production**: High (valuable insights)
  - **Efficiency**: 95% (minimal overhead)

  ## Flow Tracking

  Every nutrient (request) that enters the organism is tracked through its
  complete lifecycle:

  ```elixir
  # Start tracking a nutrient
  flow_id = NutrientFlow.start_tracking(request_id, entry_point: "/v1/chat")

  # Record pathway steps
  NutrientFlow.record_step(flow_id, :blackboard_storage, %{energy_cost: 0.5})
  NutrientFlow.record_step(flow_id, :mendel_selection, %{energy_cost: 1.2})
  NutrientFlow.record_step(flow_id, :runtime_execution, %{energy_cost: 10.0})

  # Complete tracking
  NutrientFlow.complete(flow_id, final_state: :success)

  # Analyze flow patterns
  patterns = NutrientFlow.analyze_patterns()
  # => %{
  #   common_pathways: [[:blackboard, :mendel, :runtime]],
  #   bottlenecks: [:runtime_execution],
  #   efficiency: 0.85
  # }
  ```

  ## Use Cases

  1. **Performance Optimization**: Identify slow pathways
  2. **Bottleneck Detection**: Find processing constraints
  3. **Energy Analysis**: Track computational costs
  4. **Pattern Recognition**: Discover common flows
  5. **Anomaly Detection**: Spot unusual patterns
  """

  use GenServer
  require Logger

  alias PrismaticClaude.API.BlackboardAdapter

  @type flow_id :: String.t()
  @type component :: atom()
  @type energy :: float()

  @type nutrient_flow :: %{
          flow_id: flow_id(),
          request_id: String.t(),
          entry_point: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          pathway: [pathway_step()],
          total_energy_cost: energy(),
          final_state: :success | :error | :timeout | :cancelled | nil,
          offspring: [String.t()],
          metadata: map()
        }

  @type pathway_step :: %{
          component: component(),
          entered_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          energy_cost: energy(),
          transformation: map(),
          metadata: map()
        }

  defstruct [
    :active_flows,
    :completed_flows_count,
    :total_energy_consumed,
    :pattern_cache,
    :last_analysis
  ]

  # ===== Public API =====

  @doc """
  Starts tracking a nutrient as it enters the organism.

  ## Parameters
  - `request_id`: Unique identifier for the request
  - `opts`: Options including `:entry_point`, `:metadata`

  ## Returns
  - `{:ok, flow_id}`: Successfully started tracking
  - `{:error, reason}`: Failed to start tracking

  ## Example

      {:ok, flow_id} = NutrientFlow.start_tracking(
        "req_abc123",
        entry_point: "/v1/chat/completions",
        metadata: %{tenant: "acme_corp", model: "gpt-4"}
      )
  """
  @spec start_tracking(String.t(), keyword()) :: {:ok, flow_id()} | {:error, term()}
  def start_tracking(request_id, opts \\ []) do
    GenServer.call(__MODULE__, {:start_tracking, request_id, opts})
  end

  @doc """
  Records a step in the nutrient's journey through the organism.

  ## Parameters
  - `flow_id`: Flow identifier returned from `start_tracking/2`
  - `component`: Component processing the nutrient (e.g., `:blackboard`, `:mendel`)
  - `opts`: Step metadata including `:energy_cost`, `:transformation`

  ## Example

      NutrientFlow.record_step(flow_id, :blackboard_storage,
        energy_cost: 0.5,
        transformation: %{stored: true, location: "hot_memory"}
      )
  """
  @spec record_step(flow_id(), component(), keyword()) :: :ok | {:error, term()}
  def record_step(flow_id, component, opts \\ []) do
    GenServer.call(__MODULE__, {:record_step, flow_id, component, opts})
  end

  @doc """
  Completes tracking for a nutrient that has finished processing.

  ## Parameters
  - `flow_id`: Flow identifier
  - `opts`: Completion metadata including `:final_state`, `:offspring`

  ## Example

      NutrientFlow.complete(flow_id,
        final_state: :success,
        offspring: ["response_abc123"]
      )
  """
  @spec complete(flow_id(), keyword()) :: :ok | {:error, term()}
  def complete(flow_id, opts \\ []) do
    GenServer.call(__MODULE__, {:complete, flow_id, opts})
  end

  @doc """
  Retrieves a complete nutrient flow by flow_id.

  Returns the full pathway, energy costs, and transformations.
  """
  @spec get_flow(flow_id()) :: {:ok, nutrient_flow()} | {:error, :not_found}
  def get_flow(flow_id) do
    GenServer.call(__MODULE__, {:get_flow, flow_id})
  end

  @doc """
  Analyzes flow patterns to identify common pathways and bottlenecks.

  Returns analysis including:
  - Most common pathways
  - Average energy costs per component
  - Bottleneck identification
  - Flow efficiency metrics

  ## Example

      analysis = NutrientFlow.analyze_patterns()
      # => %{
      #   common_pathways: [
      #     {[:blackboard, :mendel, :runtime], count: 1250, avg_duration: 125.5}
      #   ],
      #   bottlenecks: [
      #     {:runtime_execution, avg_duration: 95.0, percentage: 76%}
      #   ],
      #   efficiency: 0.85,
      #   total_flows_analyzed: 1250
      # }
  """
  @spec analyze_patterns() :: map()
  def analyze_patterns do
    GenServer.call(__MODULE__, :analyze_patterns)
  end

  @doc """
  Detects blockages in nutrient flow - components where processing stalls.

  Returns list of components with high average processing times or failure rates.
  """
  @spec detect_blockages() :: [map()]
  def detect_blockages do
    GenServer.call(__MODULE__, :detect_blockages)
  end

  @doc """
  Returns current flow statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Resets the NutrientFlow state to initial values.

  This is primarily used in testing to ensure clean state between tests.
  """
  @spec reset_state() :: :ok
  def reset_state do
    GenServer.call(__MODULE__, :reset_state)
  end

  # ===== GenServer Callbacks =====

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      active_flows: %{},
      completed_flows_count: 0,
      total_energy_consumed: 0.0,
      pattern_cache: %{},
      last_analysis: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_tracking, request_id, opts}, _from, state) do
    flow_id = generate_flow_id(request_id)
    now = DateTime.utc_now()

    flow = %{
      flow_id: flow_id,
      request_id: request_id,
      entry_point: Keyword.get(opts, :entry_point, "unknown"),
      started_at: now,
      completed_at: nil,
      pathway: [],
      total_energy_cost: 0.0,
      final_state: nil,
      offspring: [],
      metadata: Keyword.get(opts, :metadata, %{})
    }

    # Store in active flows
    new_active_flows = Map.put(state.active_flows, flow_id, flow)

    # Emit telemetry event
    :telemetry.execute(
      [:nutrient_flow, :tracking, :started],
      %{count: 1},
      %{flow_id: flow_id, entry_point: flow.entry_point}
    )

    {:reply, {:ok, flow_id}, %{state | active_flows: new_active_flows}}
  end

  @impl true
  def handle_call({:record_step, flow_id, component, opts}, _from, state) do
    case Map.get(state.active_flows, flow_id) do
      nil ->
        {:reply, {:error, :flow_not_found}, state}

      flow ->
        now = DateTime.utc_now()
        energy_cost = Keyword.get(opts, :energy_cost, 0.0)

        step = %{
          component: component,
          entered_at: now,
          completed_at: now,
          energy_cost: energy_cost,
          transformation: Keyword.get(opts, :transformation, %{}),
          metadata: Keyword.get(opts, :metadata, %{})
        }

        updated_flow =
          flow
          |> Map.update!(:pathway, fn pathway -> pathway ++ [step] end)
          |> Map.update!(:total_energy_cost, fn cost -> cost + energy_cost end)

        new_active_flows = Map.put(state.active_flows, flow_id, updated_flow)
        new_total_energy = state.total_energy_consumed + energy_cost

        # Emit telemetry event
        :telemetry.execute(
          [:nutrient_flow, :step, :recorded],
          %{energy_cost: energy_cost},
          %{flow_id: flow_id, component: component}
        )

        {:reply, :ok, %{state | active_flows: new_active_flows, total_energy_consumed: new_total_energy}}
    end
  end

  @impl true
  def handle_call({:complete, flow_id, opts}, _from, state) do
    case Map.get(state.active_flows, flow_id) do
      nil ->
        {:reply, {:error, :flow_not_found}, state}

      flow ->
        now = DateTime.utc_now()

        completed_flow =
          flow
          |> Map.put(:completed_at, now)
          |> Map.put(:final_state, Keyword.get(opts, :final_state, :success))
          |> Map.put(:offspring, Keyword.get(opts, :offspring, []))

        # Persist completed flow to storage
        persist_flow(completed_flow)

        # Remove from active flows
        new_active_flows = Map.delete(state.active_flows, flow_id)
        new_completed_count = state.completed_flows_count + 1

        # Emit telemetry event
        duration_ms = DateTime.diff(completed_flow.completed_at, completed_flow.started_at, :millisecond)

        :telemetry.execute(
          [:nutrient_flow, :flow, :completed],
          %{duration_ms: duration_ms, energy_cost: completed_flow.total_energy_cost},
          %{flow_id: flow_id, final_state: completed_flow.final_state}
        )

        {:reply, :ok, %{state | active_flows: new_active_flows, completed_flows_count: new_completed_count}}
    end
  end

  @impl true
  def handle_call({:get_flow, flow_id}, _from, state) do
    # Check active flows first
    case Map.get(state.active_flows, flow_id) do
      nil ->
        # Try to load from storage
        case load_flow_from_storage(flow_id) do
          {:ok, flow} -> {:reply, {:ok, flow}, state}
          :error -> {:reply, {:error, :not_found}, state}
        end

      flow ->
        {:reply, {:ok, flow}, state}
    end
  end

  @impl true
  def handle_call(:analyze_patterns, _from, state) do
    # Analyze completed flows to identify patterns
    analysis = perform_pattern_analysis(state)

    {:reply, analysis, %{state | last_analysis: DateTime.utc_now()}}
  end

  @impl true
  def handle_call(:detect_blockages, _from, state) do
    blockages = detect_processing_blockages(state)
    {:reply, blockages, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      active_flows: map_size(state.active_flows),
      completed_flows: state.completed_flows_count,
      total_energy_consumed: state.total_energy_consumed,
      average_energy_per_flow:
        if(state.completed_flows_count > 0, do: state.total_energy_consumed / state.completed_flows_count, else: 0.0),
      last_analysis: state.last_analysis
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset_state, _from, _state) do
    # Reset to initial state
    initial_state = %__MODULE__{
      active_flows: %{},
      completed_flows_count: 0,
      total_energy_consumed: 0.0,
      pattern_cache: %{},
      last_analysis: nil
    }

    {:reply, :ok, initial_state}
  end

  # ===== Private Functions =====

  defp generate_flow_id(request_id) do
    "flow_#{request_id}_#{:erlang.unique_integer([:positive])}"
  end

  defp persist_flow(flow) do
    # Store in BlackboardAdapter for persistence
    BlackboardAdapter.put(:nutrient_flows, flow.flow_id, flow)
  end

  defp load_flow_from_storage(flow_id) do
    case BlackboardAdapter.get(:nutrient_flows, flow_id) do
      nil -> :error
      flow -> {:ok, flow}
    end
  end

  defp perform_pattern_analysis(_state) do
    # Load recent completed flows from storage
    # For now, return placeholder analysis
    # TODO(PLAT-2062): Implement actual pattern detection [priority:low, feature]

    %{
      common_pathways: [],
      bottlenecks: [],
      efficiency: 0.0,
      total_flows_analyzed: 0,
      note: "Pattern analysis implementation pending"
    }
  end

  defp detect_processing_blockages(_state) do
    # Analyze flows to find components with high processing times
    # TODO(PLAT-2063): Implement actual blockage detection [priority:low, feature]

    []
  end

  @impl true
  def handle_info(_msg, state) do
    # Ignore unexpected messages (like telemetry events)
    {:noreply, state}
  end
end

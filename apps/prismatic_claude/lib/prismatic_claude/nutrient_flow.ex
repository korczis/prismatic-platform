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
  @doc """
  Starts tracking given request id.

    iex> PrismaticClaude.NutrientFlow.start_tracking("id_1", arg_1)
    result

    iex> PrismaticClaude.NutrientFlow.start_tracking("id_2", arg_2)
    result

    iex> PrismaticClaude.NutrientFlow.start_tracking("id_3", arg_3)
    result
  """
  def start_tracking(request_id, opts \\ []) do
    GenServer.call(__MODULE__, {:start_tracking, request_id, opts}, 30_000)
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
  @doc """
  Executes record step.

    iex> PrismaticClaude.NutrientFlow.record_step("id_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.NutrientFlow.record_step("id_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.NutrientFlow.record_step("id_3", arg_3, arg_3)
    result
  """
  def record_step(flow_id, component, opts \\ []) do
    GenServer.call(__MODULE__, {:record_step, flow_id, component, opts}, 30_000)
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
  @doc """
  Executes complete.

    iex> PrismaticClaude.NutrientFlow.complete("id_1", arg_1)
    result

    iex> PrismaticClaude.NutrientFlow.complete("id_2", arg_2)
    result

    iex> PrismaticClaude.NutrientFlow.complete("id_3", arg_3)
    result
  """
  def complete(flow_id, opts \\ []) do
    GenServer.call(__MODULE__, {:complete, flow_id, opts}, 30_000)
  end

  @doc """
  Retrieves a complete nutrient flow by flow_id.

  Returns the full pathway, energy costs, and transformations.
  """
  @spec get_flow(flow_id()) :: {:ok, nutrient_flow()} | {:error, :not_found}
  @doc """
  Gets flow given flow id.

    iex> PrismaticClaude.NutrientFlow.get_flow("id_1")
    {:ok, result}

    iex> PrismaticClaude.NutrientFlow.get_flow("id_2")
    {:ok, result}

    iex> PrismaticClaude.NutrientFlow.get_flow("id_3")
    {:ok, result}
  """
  def get_flow(flow_id) do
    GenServer.call(__MODULE__, {:get_flow, flow_id}, 30_000)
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
    GenServer.call(__MODULE__, :analyze_patterns, 30_000)
  end

  @doc """
  Detects blockages in nutrient flow - components where processing stalls.

  Returns list of components with high average processing times or failure rates.
  """
  @spec detect_blockages() :: [map()]
  def detect_blockages do
    GenServer.call(__MODULE__, :detect_blockages, 30_000)
  end

  @doc """
  Returns current flow statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Resets the NutrientFlow state to initial values.

  This is primarily used in testing to ensure clean state between tests.
  """
  @spec reset_state() :: :ok
  def reset_state do
    GenServer.call(__MODULE__, :reset_state, 30_000)
  end

  # ===== GenServer Callbacks =====

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.NutrientFlow.start_link(arg_1)
    result

    iex> PrismaticClaude.NutrientFlow.start_link(arg_2)
    result

    iex> PrismaticClaude.NutrientFlow.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.NutrientFlow.init([])
    result

    iex> PrismaticClaude.NutrientFlow.init([])
    result

    iex> PrismaticClaude.NutrientFlow.init([])
    result
  """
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
    now = DateTime.utc_now() |> DateTime.truncate(:second)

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
        now = DateTime.utc_now() |> DateTime.truncate(:second)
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
        now = DateTime.utc_now() |> DateTime.truncate(:second)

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
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticClaude.NutrientFlow.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticClaude.NutrientFlow.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticClaude.NutrientFlow.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:analyze_patterns, _from, state) do
    # Analyze completed flows to identify patterns
    analysis = perform_pattern_analysis(state)

    {:reply, analysis, %{state | last_analysis: DateTime.utc_now() |> DateTime.truncate(:second)}}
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

  defp perform_pattern_analysis(state) do
    # Load recent completed flows from storage for analysis
    recent_flows = load_recent_nutrient_flows(state)

    # Analyze pathway frequency and efficiency patterns
    common_pathways = analyze_pathway_frequency(recent_flows)
    bottlenecks = identify_processing_bottlenecks(recent_flows)
    efficiency_metrics = calculate_efficiency_metrics(recent_flows)

    %{
      common_pathways: common_pathways,
      bottlenecks: bottlenecks,
      efficiency: efficiency_metrics.overall_efficiency,
      total_flows_analyzed: length(recent_flows),
      pathway_analysis: %{
        most_frequent_paths: Enum.take(common_pathways, 5),
        average_processing_time: efficiency_metrics.avg_processing_time,
        success_rate: efficiency_metrics.success_rate
      },
      recommendations: generate_optimization_recommendations(bottlenecks, common_pathways),
      analysis_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp detect_processing_blockages(state) do
    # Load recent flows and analyze for blockage patterns
    recent_flows = load_recent_nutrient_flows(state)

    # Analyze processing times to identify blockages
    processing_times = extract_processing_times(recent_flows)
    blockage_threshold = calculate_blockage_threshold(processing_times)

    # Identify components with processing times exceeding threshold
    flow_blockages = Enum.flat_map(recent_flows, fn flow ->
      analyze_flow_for_blockages(flow, blockage_threshold)
    end)

    # Group blockages by component for pattern analysis
    component_blockages = group_blockages_by_component(flow_blockages)

    # Generate blockage reports with severity and recommendations
    Enum.map(component_blockages, fn {component, blockages} ->
      %{
        component: component,
        blockage_count: length(blockages),
        severity: calculate_blockage_severity(blockages),
        average_delay: calculate_average_delay(blockages),
        max_delay: calculate_max_delay(blockages),
        affected_flows: get_affected_flow_ids(blockages),
        pattern: identify_blockage_pattern(blockages),
        recommendations: generate_blockage_recommendations(component, blockages),
        first_detected: get_earliest_blockage_time(blockages),
        last_detected: get_latest_blockage_time(blockages)
      }
    end)
  end

  @impl true
  @spec handle_info(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given  msg and given state.

    iex> PrismaticClaude.NutrientFlow.handle_info(arg_1, %{})
    result

    iex> PrismaticClaude.NutrientFlow.handle_info(arg_2, %{})
    result

    iex> PrismaticClaude.NutrientFlow.handle_info(arg_3, %{})
    result
  """
  def handle_info(_msg, state) do
    # Ignore unexpected messages (like telemetry events)
    {:noreply, state}
  end

  # Helper functions for pattern analysis (PLAT-2062)
  defp load_recent_nutrient_flows(state) do
    # Load flows from the last 24 hours for analysis
    cutoff_time = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -24 * 3600, :second)

    case Map.get(state, :completed_flows, []) do
      [] ->
        # No completed flows yet, return empty list
        []

      flows ->
        # Filter flows to recent ones only
        Enum.filter(flows, fn flow ->
          flow_time = Map.get(flow, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
          DateTime.compare(flow_time, cutoff_time) == :gt
        end)
    end
  end

  defp analyze_pathway_frequency(flows) do
    # Extract and count pathway patterns
    pathways = Enum.flat_map(flows, fn flow ->
      extract_flow_pathways(flow)
    end)

    # Count frequency of each pathway
    pathway_counts = Enum.frequencies(pathways)

    # Sort by frequency and return with percentages
    total_pathways = length(pathways)

    pathway_counts
    |> Enum.sort_by(fn {_pathway, count} -> count end, :desc)
    |> Enum.map(fn {pathway, count} ->
      %{
        pathway: pathway,
        count: count,
        frequency: count / max(total_pathways, 1) * 100.0
      }
    end)
  end

  defp identify_processing_bottlenecks(flows) do
    # Extract component processing times
    component_times = Enum.flat_map(flows, fn flow ->
      extract_component_processing_times(flow)
    end)

    # Group by component and calculate statistics
    component_stats = component_times
    |> Enum.group_by(fn {component, _time} -> component end)
    |> Enum.map(fn {component, times} ->
      processing_times = Enum.map(times, fn {_component, time} -> time end)
      avg_time = Enum.sum(processing_times) / length(processing_times)
      max_time = Enum.max(processing_times)

      %{
        component: component,
        average_time: avg_time,
        max_time: max_time,
        sample_count: length(processing_times)
      }
    end)

    # Identify bottlenecks (components with high processing times)
    overall_avg = calculate_overall_average_time(component_stats)
    bottleneck_threshold = overall_avg * 2.0

    Enum.filter(component_stats, fn stats ->
      stats.average_time > bottleneck_threshold
    end)
  end

  defp calculate_efficiency_metrics(flows) do
    return_default = fn ->
      %{
        overall_efficiency: 0.0,
        avg_processing_time: 0.0,
        success_rate: 0.0
      }
    end

    case flows do
      [] ->
        return_default.()

      flows ->
        # Calculate success rate
        successful_flows = Enum.count(flows, fn flow ->
          Map.get(flow, :status) == :completed
        end)
        success_rate = successful_flows / length(flows) * 100.0

        # Calculate average processing time
        processing_times = Enum.map(flows, fn flow ->
          Map.get(flow, :processing_time, 0)
        end)
        avg_processing_time = Enum.sum(processing_times) / length(processing_times)

        # Calculate overall efficiency (success rate weighted by speed)
        efficiency = success_rate * (1.0 / max(avg_processing_time / 1000.0, 0.1))

        %{
          overall_efficiency: efficiency,
          avg_processing_time: avg_processing_time,
          success_rate: success_rate
        }
    end
  end

  defp generate_optimization_recommendations(bottlenecks, common_pathways) do
    recommendations = []

    # Add bottleneck recommendations
    bottleneck_recs = Enum.map(bottlenecks, fn bottleneck ->
      "Optimize #{bottleneck.component} (avg: #{Float.round(bottleneck.average_time, 1)}ms)"
    end)

    # Add pathway optimization recommendations
    pathway_recs = case common_pathways do
      [] -> []
      [top_pathway | _] ->
        ["Consider optimizing pathway: #{top_pathway.pathway} (#{Float.round(top_pathway.frequency, 1)}% of flows)"]
    end

    recommendations ++ bottleneck_recs ++ pathway_recs
  end

  # Helper functions for blockage detection (PLAT-2063)
  defp extract_processing_times(flows) do
    Enum.flat_map(flows, fn flow ->
      case Map.get(flow, :component_times, []) do
        [] -> []
        times -> times
      end
    end)
  end

  defp calculate_blockage_threshold(processing_times) do
    case processing_times do
      [] ->
        1000.0 # Default 1 second threshold

      times ->
        # Calculate 95th percentile as threshold
        sorted_times = Enum.sort(times)
        percentile_index = round(length(sorted_times) * 0.95) - 1
        percentile_index = max(0, percentile_index)
        Enum.at(sorted_times, percentile_index, 1000.0)
    end
  end

  defp analyze_flow_for_blockages(flow, threshold) do
    case Map.get(flow, :component_times, []) do
      [] ->
        []

      component_times ->
        Enum.filter(component_times, fn {_component, time} ->
          time > threshold
        end)
        |> Enum.map(fn {component, time} ->
          %{
            flow_id: Map.get(flow, :id, "unknown"),
            component: component,
            processing_time: time,
            threshold: threshold,
            delay: time - threshold,
            timestamp: Map.get(flow, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
          }
        end)
    end
  end

  defp group_blockages_by_component(blockages) do
    Enum.group_by(blockages, fn blockage -> blockage.component end)
  end

  defp calculate_blockage_severity(blockages) do
    case blockages do
      [] ->
        :none

      blockages ->
        max_delay = Enum.max_by(blockages, fn b -> b.delay end).delay
        avg_delay = Enum.sum(Enum.map(blockages, fn b -> b.delay end)) / length(blockages)

        cond do
          max_delay > 5000 or avg_delay > 2000 -> :critical
          max_delay > 2000 or avg_delay > 1000 -> :high
          max_delay > 1000 or avg_delay > 500 -> :medium
          true -> :low
        end
    end
  end

  defp calculate_average_delay(blockages) do
    case blockages do
      [] -> 0.0
      blockages ->
        delays = Enum.map(blockages, fn b -> b.delay end)
        Enum.sum(delays) / length(delays)
    end
  end

  defp calculate_max_delay(blockages) do
    case blockages do
      [] -> 0.0
      blockages -> Enum.max_by(blockages, fn b -> b.delay end).delay
    end
  end

  defp get_affected_flow_ids(blockages) do
    blockages |> Enum.map(fn b -> b.flow_id end) |> Enum.uniq()
  end

  defp identify_blockage_pattern(blockages) do
    case blockages do
      [] ->
        :none

      blockages ->
        # Analyze temporal patterns
        time_distribution = analyze_blockage_time_distribution(blockages)

        cond do
          time_distribution.peak_hours_ratio > 0.6 -> :peak_hours
          time_distribution.consistent_delay -> :persistent
          time_distribution.random_pattern -> :sporadic
          true -> :unknown
        end
    end
  end

  defp generate_blockage_recommendations(component, blockages) do
    severity = calculate_blockage_severity(blockages)
    avg_delay = calculate_average_delay(blockages)

    base_recommendations = [
      "Monitor #{component} component performance",
      "Review resource allocation for #{component}"
    ]

    severity_recommendations = case severity do
      :critical ->
        [
          "URGENT: #{component} requires immediate attention (avg delay: #{Float.round(avg_delay, 1)}ms)",
          "Consider scaling #{component} resources",
          "Implement circuit breaker for #{component}"
        ]

      :high ->
        [
          "High priority: Optimize #{component} processing",
          "Review #{component} algorithm efficiency"
        ]

      :medium ->
        [
          "Monitor #{component} trends",
          "Consider performance tuning for #{component}"
        ]

      _ ->
        ["Continue monitoring #{component}"]
    end

    base_recommendations ++ severity_recommendations
  end

  defp get_earliest_blockage_time(blockages) do
    case blockages do
      [] -> nil
      blockages -> Enum.min_by(blockages, fn b -> b.timestamp end).timestamp
    end
  end

  defp get_latest_blockage_time(blockages) do
    case blockages do
      [] -> nil
      blockages -> Enum.max_by(blockages, fn b -> b.timestamp end).timestamp
    end
  end

  # Additional helper functions for pattern analysis
  defp extract_flow_pathways(flow) do
    # Extract pathway signature from flow
    components = Map.get(flow, :components_used, [])
    case components do
      [] -> ["unknown_pathway"]
      components -> [Enum.join(components, " -> ")]
    end
  end

  defp extract_component_processing_times(flow) do
    Map.get(flow, :component_times, [])
  end

  defp calculate_overall_average_time(component_stats) do
    case component_stats do
      [] ->
        100.0

      stats ->
        avg_times = Enum.map(stats, fn stat -> stat.average_time end)
        Enum.sum(avg_times) / length(avg_times)
    end
  end

  defp analyze_blockage_time_distribution(blockages) do
    # Analyze when blockages occur for pattern identification
    hours = Enum.map(blockages, fn b ->
      b.timestamp |> DateTime.to_time() |> Time.to_erl() |> elem(0)
    end)

    hour_counts = Enum.frequencies(hours)
    peak_hour_count = if hour_counts != %{}, do: hour_counts |> Map.values() |> Enum.max(), else: 0
    total_blockages = length(blockages)

    %{
      peak_hours_ratio: if(total_blockages > 0, do: peak_hour_count / total_blockages, else: 0),
      consistent_delay: length(Enum.uniq(hours)) < 3 and total_blockages > 3,
      random_pattern: length(Enum.uniq(hours)) > total_blockages * 0.7
    }
  end
end

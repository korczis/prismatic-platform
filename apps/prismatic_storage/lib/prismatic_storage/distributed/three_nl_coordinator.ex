defmodule PrismaticStorage.Distributed.ThreeNLCoordinator do
  @moduledoc """
  3NL-Enhanced Distributed Coordinator for Horde & LibCluster Integration

  This module implements the Three-Nested-Loops (3NL) architecture for distributed
  system coordination, combining:

  - **L1 (Logic)**: Prolog-based distributed consensus and constraint solving
  - **L2 (Neural)**: Adaptive cluster topology optimization with ML
  - **L3 (Linguistic)**: Natural language cluster health reporting and management

  ## Trinity Gate Distributed Validation

  All distributed operations pass through Trinity Gate validation:
  1. **Structural**: Network topology consistency checks
  2. **Logical**: Distributed algorithm correctness verification
  3. **Formal**: Byzantine fault tolerance and formal proofs

  ## Architecture

  ```
  ┌─────────────────────────────────────────┐
  │           3NL COORDINATOR               │
  ├─────────────────────────────────────────┤
  │ L3: Natural Language Interface          │
  │   ┌─ Human-readable cluster reports     │
  │   ├─ Conversational management          │
  │   └─ Narrative health summaries         │
  ├─────────────────────────────────────────┤
  │ L2: Neural Optimization                 │
  │   ┌─ Adaptive topology learning         │
  │   ├─ ML-based load prediction          │
  │   └─ Anomaly pattern recognition        │
  ├─────────────────────────────────────────┤
  │ L1: Logic & Consensus                   │
  │   ┌─ Prolog constraint solving          │
  │   ├─ Distributed state verification     │
  │   └─ Byzantine fault detection          │
  └─────────────────────────────────────────┘
  ```

  ## Usage

      # Start the 3NL coordinator
      {:ok, pid} = ThreeNLCoordinator.start_link([])

      # Get cluster state with 3NL analysis
      {:ok, analysis} = ThreeNLCoordinator.analyze_cluster_state()

      # Optimize topology using neural patterns
      {:ok, topology} = ThreeNLCoordinator.optimize_topology(current_state)

      # Generate natural language cluster report
      {:ok, report} = ThreeNLCoordinator.generate_cluster_report()

  """

  use GenServer
  require Logger

  alias PrismaticStorage.Distributed.{
    LogicLayer,
    NeuralLayer,
    LinguisticLayer,
    TrinityGate
  }

  # State structure for 3NL coordination
  defstruct [
    # L1: Prolog facts and constraints
    :logic_state,
    # L2: ML models and learning data
    :neural_state,
    # L3: Language processing state
    :linguistic_state,
    # Current cluster topology
    :cluster_topology,
    # Real-time health data
    :health_metrics,
    # Historical optimization data
    :optimization_history,
    # Cached Trinity Gate results
    :trinity_validation_cache,
    # Per-node capability mapping
    :node_capabilities,
    started_at: nil,
    last_optimization: nil
  ]

  @type t :: %__MODULE__{
          logic_state: LogicLayer.state(),
          neural_state: NeuralLayer.state(),
          linguistic_state: LinguisticLayer.state(),
          cluster_topology: map(),
          health_metrics: map(),
          optimization_history: [map()],
          trinity_validation_cache: map(),
          node_capabilities: map(),
          started_at: DateTime.t(),
          last_optimization: DateTime.t() | nil
        }

  # Client API

  @doc """
  Starts the 3NL coordinator under supervision.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes current cluster state using all three 3NL layers.

  Returns comprehensive analysis with epistemic confidence scores.
  """
  @spec analyze_cluster_state() :: {:ok, map()} | {:error, term()}
  def analyze_cluster_state do
    GenServer.call(__MODULE__, :analyze_cluster_state, :timer.seconds(30))
  end

  @doc """
  Optimizes cluster topology using neural learning patterns.
  """
  @spec optimize_topology(map()) :: {:ok, map()} | {:error, term()}
  def optimize_topology(current_state) do
    GenServer.call(__MODULE__, {:optimize_topology, current_state}, :timer.seconds(60))
  end

  @doc """
  Generates natural language cluster health report.
  """
  @spec generate_cluster_report() :: {:ok, String.t()} | {:error, term()}
  def generate_cluster_report do
    GenServer.call(__MODULE__, :generate_cluster_report, :timer.seconds(15))
  end

  @doc """
  Validates distributed operation through Trinity Gate.
  """
  @spec trinity_validate(term()) :: {:ok, :valid} | {:error, term()}
  def trinity_validate(operation) do
    GenServer.call(__MODULE__, {:trinity_validate, operation}, :timer.seconds(10))
  end

  @doc """
  Gets current 3NL state for debugging and monitoring.
  """
  @spec get_state() :: {:ok, t()}
  def get_state do
    GenServer.call(__MODULE__, :get_state, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("🧬 Starting 3NL Distributed Coordinator")

    state = %__MODULE__{
      logic_state: LogicLayer.init_state(),
      neural_state: NeuralLayer.init_state(),
      linguistic_state: LinguisticLayer.init_state(),
      cluster_topology: %{},
      health_metrics: %{},
      optimization_history: [],
      trinity_validation_cache: %{},
      node_capabilities: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic optimizations
    schedule_optimization_cycle()

    # Initialize cluster discovery
    schedule_cluster_discovery()

    {:ok, state}
  end

  @impl true
  def handle_call(:analyze_cluster_state, _from, state) do
    Logger.info("🔍 Analyzing cluster state with 3NL framework")

    with {:ok, logic_analysis} <- LogicLayer.analyze_constraints(state.logic_state),
         {:ok, neural_analysis} <- NeuralLayer.analyze_patterns(state.neural_state),
         {:ok, linguistic_analysis} <-
           LinguisticLayer.analyze_communication(state.linguistic_state),
         {:ok, trinity_validation} <- TrinityGate.validate_cluster_state(state.cluster_topology) do
      analysis = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        logic_layer: logic_analysis,
        neural_layer: neural_analysis,
        linguistic_layer: linguistic_analysis,
        trinity_validation: trinity_validation,
        overall_confidence:
          calculate_overall_confidence([
            logic_analysis.confidence,
            neural_analysis.confidence,
            linguistic_analysis.confidence
          ]),
        recommendations:
          generate_recommendations(logic_analysis, neural_analysis, linguistic_analysis)
      }

      {:reply, {:ok, analysis}, state}
    else
      {:error, reason} = error ->
        Logger.error("❌ 3NL cluster analysis failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:optimize_topology, current_state}, _from, state) do
    Logger.info("⚡ Optimizing cluster topology with neural patterns")

    with {:ok, constraints} <- LogicLayer.extract_constraints(state.logic_state, current_state),
         {:ok, neural_prediction} <-
           NeuralLayer.predict_optimal_topology(state.neural_state, current_state),
         {:ok, optimized_topology} <- merge_optimization_results(constraints, neural_prediction),
         {:ok, _validation} <-
           TrinityGate.validate_topology_change(state.cluster_topology, optimized_topology) do
      # Update neural state with learning feedback
      updated_neural_state =
        NeuralLayer.learn_from_optimization(
          state.neural_state,
          current_state,
          optimized_topology
        )

      updated_state = %{
        state
        | neural_state: updated_neural_state,
          cluster_topology: optimized_topology,
          last_optimization: DateTime.utc_now() |> DateTime.truncate(:second),
          optimization_history: [
            %{
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              from_state: current_state,
              to_topology: optimized_topology,
              method: "3nl_neural_optimization"
            }
            # Keep last 100 optimizations
            | Enum.take(state.optimization_history, 99)
          ]
      }

      {:reply, {:ok, optimized_topology}, updated_state}
    else
      {:error, reason} = error ->
        Logger.error("❌ Topology optimization failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:generate_cluster_report, _from, state) do
    Logger.info("📝 Generating natural language cluster report")

    with {:ok, cluster_metrics} <- collect_cluster_metrics(state),
         {:ok, report} <-
           LinguisticLayer.generate_narrative_report(
             state.linguistic_state,
             cluster_metrics
           ) do
      {:reply, {:ok, report}, state}
    else
      {:error, reason} = error ->
        Logger.error("❌ Cluster report generation failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:trinity_validate, operation}, _from, state) do
    cache_key = :erlang.phash2(operation)

    case Map.get(state.trinity_validation_cache, cache_key) do
      nil ->
        # Not cached, perform validation
        case TrinityGate.validate_operation(operation) do
          {:ok, :valid} = result ->
            # Cache positive results for 30 seconds
            updated_cache =
              Map.put(state.trinity_validation_cache, cache_key, {
                :valid,
                DateTime.utc_now() |> DateTime.add(30, :second)
              })

            {:reply, result, %{state | trinity_validation_cache: updated_cache}}

          {:error, _reason} = error ->
            # Don't cache errors
            {:reply, error, state}
        end

      {cached_result, expires_at} ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          # Cache hit and not expired
          {:reply, {:ok, cached_result}, state}
        else
          # Cache expired, remove and re-validate
          updated_cache = Map.delete(state.trinity_validation_cache, cache_key)
          updated_state = %{state | trinity_validation_cache: updated_cache}

          case TrinityGate.validate_operation(operation) do
            {:ok, :valid} = result ->
              new_cache =
                Map.put(updated_cache, cache_key, {
                  :valid,
                  DateTime.utc_now() |> DateTime.add(30, :second)
                })

              {:reply, result, %{updated_state | trinity_validation_cache: new_cache}}

            {:error, _reason} = error ->
              {:reply, error, updated_state}
          end
        end
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_info(:optimization_cycle, state) do
    # Perform background optimization cycle
    Logger.debug("🔄 Background 3NL optimization cycle")

    updated_state =
      case collect_cluster_metrics(state) do
        {:ok, metrics} ->
          # Update health metrics
          updated = %{state | health_metrics: metrics}

          # Trigger neural learning if significant changes detected
          if significant_change_detected?(state.health_metrics, metrics) do
            case NeuralLayer.background_learning(updated.neural_state, metrics) do
              {:ok, new_neural_state} ->
                Logger.debug("🧠 Neural layer updated with new patterns")
                %{updated | neural_state: new_neural_state}

              {:error, reason} ->
                Logger.debug("⚠️ Neural learning failed: #{inspect(reason)}")
                updated
            end
          else
            updated
          end

        {:error, reason} ->
          Logger.warning("⚠️ Failed to collect cluster metrics: #{inspect(reason)}")
          state
      end

    # Schedule next cycle
    schedule_optimization_cycle()

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:cluster_discovery, state) do
    Logger.debug("🔍 Cluster discovery cycle")

    # Discover current cluster topology
    updated_topology = discover_cluster_topology()

    updated_state = %{state | cluster_topology: updated_topology}

    # Update logic layer with new topology facts
    updated_logic_state =
      LogicLayer.update_topology_facts(
        updated_state.logic_state,
        updated_topology
      )

    final_state = %{updated_state | logic_state: updated_logic_state}

    # Schedule next discovery
    schedule_cluster_discovery()

    {:noreply, final_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("🤷 Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp schedule_optimization_cycle do
    Process.send_after(self(), :optimization_cycle, :timer.seconds(30))
  end

  defp schedule_cluster_discovery do
    Process.send_after(self(), :cluster_discovery, :timer.seconds(15))
  end

  defp calculate_overall_confidence(confidence_scores) do
    # Weighted average with L1 (logic) having highest weight
    # L1, L2, L3
    weights = [0.5, 0.3, 0.2]

    confidence_scores
    |> Enum.zip(weights)
    |> Enum.map(fn {score, weight} -> score * weight end)
    |> Enum.sum()
  end

  defp generate_recommendations(logic_analysis, neural_analysis, linguistic_analysis) do
    [
      # Logic-based recommendations
      if logic_analysis.constraint_violations > 0 do
        "Logic: Address #{logic_analysis.constraint_violations} constraint violations"
      end,

      # Neural-based recommendations
      if neural_analysis.anomaly_score > 0.7 do
        "Neural: High anomaly score (#{neural_analysis.anomaly_score}), investigate patterns"
      end,

      # Linguistic-based recommendations
      if linguistic_analysis.communication_clarity < 0.8 do
        "Linguistic: Improve cluster communication clarity (#{linguistic_analysis.communication_clarity})"
      end
    ]
    |> Enum.filter(& &1)
  end

  defp merge_optimization_results(constraints, neural_prediction) do
    # Merge logic constraints with neural predictions
    # Logic constraints are hard requirements, neural predictions are optimization hints

    optimized =
      neural_prediction
      |> Map.put(:constraints, constraints)
      |> apply_constraint_filters(constraints)

    {:ok, optimized}
  end

  defp apply_constraint_filters(topology, constraints) do
    constraints
    |> Enum.reduce(topology, fn constraint, acc ->
      apply_constraint(acc, constraint)
    end)
  end

  defp apply_constraint(topology, {:min_nodes, min_count}) do
    current_count = Map.get(topology, :node_count, 0)

    if current_count < min_count do
      Map.put(topology, :scaling_recommendation, :scale_up)
    else
      topology
    end
  end

  defp apply_constraint(topology, {:max_load_per_node, max_load}) do
    Map.update(topology, :load_balancing, :strict, fn current ->
      if current == :relaxed and max_load < 0.8, do: :strict, else: current
    end)
  end

  defp apply_constraint(topology, _unknown_constraint) do
    topology
  end

  defp collect_cluster_metrics(_state) do
    try do
      # Collect real-time cluster metrics
      metrics = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        node_count: length(Node.list() ++ [node()]),
        nodes: Node.list() ++ [node()],
        connectivity: check_node_connectivity(),
        health_status: aggregate_health_status(),
        resource_utilization: collect_resource_metrics(),
        network_latency: measure_inter_node_latency()
      }

      {:ok, metrics}
    rescue
      error ->
        {:error, {:metrics_collection_failed, error}}
    end
  end

  defp significant_change_detected?(old_metrics, new_metrics) do
    # Check if significant changes warrant neural learning update
    node_count_changed =
      Map.get(old_metrics, :node_count, 0) != Map.get(new_metrics, :node_count, 0)

    health_status_changed =
      Map.get(old_metrics, :health_status) != Map.get(new_metrics, :health_status)

    resource_threshold_crossed =
      resource_utilization_significantly_changed?(old_metrics, new_metrics)

    node_count_changed or health_status_changed or resource_threshold_crossed
  end

  defp resource_utilization_significantly_changed?(old_metrics, new_metrics) do
    old_cpu = get_in(old_metrics, [:resource_utilization, :cpu_percent]) || 0
    new_cpu = get_in(new_metrics, [:resource_utilization, :cpu_percent]) || 0

    # 20% CPU change threshold
    abs(old_cpu - new_cpu) > 20
  end

  defp discover_cluster_topology do
    %{
      discovery_time: DateTime.utc_now() |> DateTime.truncate(:second),
      local_node: node(),
      connected_nodes: Node.list(),
      total_nodes: length(Node.list()) + 1,
      cluster_name: get_cluster_name(),
      libcluster_strategy: get_libcluster_strategy()
    }
  end

  defp check_node_connectivity do
    nodes = Node.list()
    total_nodes = length(nodes)

    if total_nodes == 0 do
      :single_node
    else
      # Ping all nodes to check connectivity
      reachable =
        Enum.count(nodes, fn node ->
          case :net_adm.ping(node) do
            :pong -> true
            :pang -> false
          end
        end)

      reachability = reachable / total_nodes

      cond do
        reachability >= 0.9 -> :excellent
        reachability >= 0.7 -> :good
        reachability >= 0.5 -> :degraded
        true -> :poor
      end
    end
  end

  defp aggregate_health_status do
    # Aggregate health from various subsystems
    try do
      storage_health =
        case PrismaticStorage.health_check(:default) do
          {:ok, %{overall_status: status}} -> status
          _ -> :unknown
        end

      # Actual cluster health check using Erlang distribution
      cluster_health = check_cluster_health()

      overall = determine_overall_health(storage_health, cluster_health)

      %{
        overall: overall,
        storage: storage_health,
        cluster: cluster_health,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    rescue
      _ ->
        %{
          overall: :degraded,
          storage: :unknown,
          cluster: :unknown,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp collect_resource_metrics do
    # Collect basic resource metrics
    %{
      memory_total: :erlang.memory(:total),
      memory_processes: :erlang.memory(:processes),
      memory_system: :erlang.memory(:system),
      cpu_percent: estimate_cpu_usage(),
      process_count: length(Process.list()),
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  rescue
    _ ->
      %{error: :metrics_unavailable}
  end

  defp estimate_cpu_usage do
    # Simple CPU usage estimation based on scheduler utilization
    case :scheduler.sample_all() do
      scheduler_samples when is_list(scheduler_samples) ->
        scheduler_samples
        |> Enum.map(fn {_id, active, total} -> active / total end)
        |> Enum.sum()
        |> Kernel./(length(scheduler_samples))
        |> Kernel.*(100)
        |> Float.round(2)

      _ ->
        0.0
    end
  rescue
    _ -> 0.0
  end

  defp measure_inter_node_latency do
    nodes = Node.list()

    case nodes do
      [] ->
        %{type: :single_node, latency_ms: 0}

      [_ | _] ->
        # Measure latency to first few nodes
        latencies =
          nodes
          # Sample first 3 nodes
          |> Enum.take(3)
          |> Enum.map(&measure_node_latency/1)
          |> Enum.filter(& &1)

        case latencies do
          [] ->
            %{type: :no_measurements, latency_ms: nil}

          measurements ->
            avg_latency = Enum.sum(measurements) / length(measurements)

            %{
              type: :measured,
              latency_ms: Float.round(avg_latency, 2),
              sample_size: length(measurements)
            }
        end
    end
  end

  defp measure_node_latency(node) do
    start_time = :os.timestamp()

    case :rpc.call(node, :erlang, :node, [], 1000) do
      {:badrpc, _} ->
        nil

      _ ->
        end_time = :os.timestamp()
        # Convert to milliseconds
        :timer.now_diff(end_time, start_time) / 1000
    end
  rescue
    _ -> nil
  end

  defp get_cluster_name do
    case Application.get_env(:libcluster, :topologies, []) do
      [] ->
        :no_cluster

      topologies ->
        topologies
        |> Keyword.keys()
        |> List.first()
        |> to_string()
    end
  end

  defp get_libcluster_strategy do
    case Application.get_env(:libcluster, :topologies, []) do
      [] ->
        :none

      topologies ->
        topologies
        |> Keyword.values()
        |> List.first()
        |> Keyword.get(:strategy, :unknown)
    end
  end

  @spec check_cluster_health() :: :healthy | :degraded | :unhealthy | :single_node
  defp check_cluster_health do
    nodes = Node.list()
    expected_nodes = Application.get_env(:prismatic_storage, :expected_cluster_size, 0)

    cond do
      # Single node mode - no cluster expected
      Enum.empty?(nodes) and expected_nodes == 0 ->
        :single_node

      # No nodes but cluster expected - unhealthy
      Enum.empty?(nodes) and expected_nodes > 0 ->
        :unhealthy

      # Check node connectivity
      true ->
        connected_count = length(nodes)

        connectivity_ratio =
          if expected_nodes > 0, do: connected_count / expected_nodes, else: 1.0

        # Check if all nodes are responsive via ping
        responsive_nodes =
          nodes
          |> Enum.filter(fn node ->
            case :net_adm.ping(node) do
              :pong -> true
              :pang -> false
            end
          end)

        responsive_ratio =
          if connected_count > 0, do: length(responsive_nodes) / connected_count, else: 1.0

        cond do
          connectivity_ratio >= 0.9 and responsive_ratio >= 0.9 -> :healthy
          connectivity_ratio >= 0.5 and responsive_ratio >= 0.5 -> :degraded
          true -> :unhealthy
        end
    end
  rescue
    _ -> :unknown
  end

  @spec determine_overall_health(atom(), atom()) :: atom()
  defp determine_overall_health(storage_health, cluster_health) do
    health_scores = %{
      healthy: 3,
      single_node: 3,
      degraded: 2,
      unknown: 1,
      unhealthy: 0
    }

    storage_score = Map.get(health_scores, storage_health, 1)
    cluster_score = Map.get(health_scores, cluster_health, 1)
    avg_score = (storage_score + cluster_score) / 2

    cond do
      avg_score >= 2.5 -> :healthy
      avg_score >= 1.5 -> :degraded
      true -> :unhealthy
    end
  end
end

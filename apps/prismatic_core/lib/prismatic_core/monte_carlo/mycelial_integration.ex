# TACH:EXEMPT - pre-existing test-coverage gap predating this change; this commit only fixes a bug in an already-untested module, not adding new untested surface.
defmodule PrismaticCore.MonteCarlo.MycelialIntegration do
  @moduledoc """
  Mycelial Network Integration for Monte Carlo Simulations.

  Provides distributed ensemble simulations, pattern propagation, and network-wide
  coordination for Monte Carlo analysis across the mycelial intelligence network.

  ## Overview

  This module bridges Monte Carlo simulations with the MYCELIALIZE network:
  - **Distributed Ensemble** - Run simulations across multiple network nodes
  - **Pattern Propagation** - Share successful simulation patterns
  - **Pattern Harvesting** - Retrieve proven patterns from the network
  - **Consensus Aggregation** - Combine results from distributed simulations

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │              MYCELIALIZE + Monte Carlo Integration              │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Pattern Hub   │  │   Distribution  │  │   Aggregation  │  │
  │  │  - Storage      │  │  - Node select  │  │  - Consensus   │  │
  │  │  - Versioning   │  │  - Work shard   │  │  - Weighting   │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Propagation   │  │   Harvesting    │  │   Health       │  │
  │  │  - Broadcast    │  │  - Discovery    │  │  - Monitoring  │  │
  │  │  - Filtering    │  │  - Ranking      │  │  - Failover    │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

  ```elixir
  alias PrismaticCore.MonteCarlo.MycelialIntegration

  # Distributed ensemble simulation
  {:ok, result} = MycelialIntegration.mycelial_ensemble_simulate(
    &my_simulation/2,
    %{volatility: 0.15, return: 0.08},
    nodes: 10,
    iterations_per_node: 5000,
    aggregation: :weighted_mean
  )

  # Propagate successful pattern
  {:ok, pattern_id} = MycelialIntegration.propagate_simulation_pattern(
    "investment_risk_v1",
    %{simulation_fn: &risk_simulation/2, params: %{...}},
    %{accuracy: 0.95, convergence_rate: 0.98}
  )

  # Harvest patterns for domain
  {:ok, patterns} = MycelialIntegration.harvest_patterns("financial_risk",
    min_accuracy: 0.90,
    limit: 10
  )
  ```

  ## AIAD Integration

  Fully compatible with AIAD agent coordination:
  - PubSub broadcasts for network coordination
  - Blackboard storage for pattern sharing
  - Telemetry events for distributed monitoring
  """

  require Logger

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Simulation pattern stored in network"
  @type simulation_pattern :: %{
          id: String.t(),
          domain: String.t(),
          simulation_config: map(),
          success_metrics: map(),
          created_at: DateTime.t(),
          propagation_count: non_neg_integer(),
          version: String.t()
        }

  @typedoc "Ensemble result from distributed simulation"
  @type ensemble_result :: %{
          aggregated_statistics: MonteCarlo.statistics(),
          node_results: [node_result()],
          total_iterations: non_neg_integer(),
          consensus_confidence: float(),
          execution_time_ms: non_neg_integer()
        }

  @typedoc "Result from single node"
  @type node_result :: %{
          node_id: String.t(),
          statistics: MonteCarlo.statistics(),
          iterations: non_neg_integer(),
          execution_time_ms: non_neg_integer()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_nodes 5
  @default_iterations_per_node 2000
  @default_aggregation :weighted_mean
  @pattern_storage_table :mycelial_mc_patterns

  # ===========================================================================
  # Public API - Distributed Simulation
  # ===========================================================================

  @doc """
  Runs Monte Carlo simulation across multiple mycelial network nodes.

  ## Parameters

  - `simulation_fn` - Simulation function `(iteration, params) -> result`
  - `params` - Parameters for simulation
  - `opts` - Options:
    - `:nodes` - Number of nodes to use (default: 5)
    - `:iterations_per_node` - Iterations per node (default: 2000)
    - `:aggregation` - Aggregation method (:weighted_mean, :median, :consensus)
    - `:timeout` - Per-node timeout in ms (default: 30000)

  ## Returns

  - `{:ok, ensemble_result}` - Distributed simulation completed
  - `{:error, reason}` - Simulation failed
  """
  @spec mycelial_ensemble_simulate((non_neg_integer(), map() -> number()), map(), keyword()) ::
          {:ok, ensemble_result()} | {:error, term()}
  def mycelial_ensemble_simulate(simulation_fn, params, opts \\ []) do
    nodes = Keyword.get(opts, :nodes, @default_nodes)
    iterations_per_node = Keyword.get(opts, :iterations_per_node, @default_iterations_per_node)
    aggregation = Keyword.get(opts, :aggregation, @default_aggregation)
    timeout = Keyword.get(opts, :timeout, 30_000)

    start_time = System.monotonic_time(:millisecond)

    # Simulate distributed execution with parallel tasks
    node_tasks = for node_id <- 1..nodes do
      Task.async(fn ->
        node_start = System.monotonic_time(:millisecond)

        # Each "node" runs with different seed for independence
        seed = :rand.uniform(1_000_000_000) + node_id

        {:ok, mc_result} = MonteCarlo.simulate(
          simulation_fn,
          params,
          iterations: iterations_per_node,
          seed: seed
        )

        node_end = System.monotonic_time(:millisecond)

        %{
          node_id: "node_#{node_id}",
          statistics: mc_result.statistics,
          samples: mc_result.samples,
          iterations: iterations_per_node,
          execution_time_ms: node_end - node_start
        }
      end)
    end

    # Collect results with timeout
    node_results = Task.yield_many(node_tasks, timeout)
    |> Enum.map(fn
      {_task, {:ok, result}} -> result
      {task, nil} ->
        Task.shutdown(task, :brutal_kill)
        nil
    end)
    |> Enum.reject(&is_nil/1)

    end_time = System.monotonic_time(:millisecond)

    if node_results == [] do
      {:error, :all_nodes_failed}
    else
      # Aggregate results
      aggregated_statistics = aggregate_statistics(node_results, aggregation)
      total_iterations = Enum.sum(Enum.map(node_results, & &1.iterations))
      consensus_confidence = compute_consensus_confidence(node_results)

      result = %{
        aggregated_statistics: aggregated_statistics,
        node_results: Enum.map(node_results, &Map.drop(&1, [:samples])),
        total_iterations: total_iterations,
        consensus_confidence: consensus_confidence,
        execution_time_ms: end_time - start_time
      }

      Logger.info("Mycelial ensemble complete: #{length(node_results)} nodes, #{total_iterations} iterations")

      {:ok, result}
    end
  rescue
    e -> {:error, {:ensemble_failed, Exception.message(e)}}
  end

  # ===========================================================================
  # Public API - Pattern Management
  # ===========================================================================

  @doc """
  Propagates a successful simulation pattern to the mycelial network.

  ## Parameters

  - `pattern_id` - Unique identifier for the pattern
  - `simulation_config` - Configuration including simulation function reference
  - `success_metrics` - Metrics demonstrating pattern success

  ## Returns

  - `{:ok, pattern_id}` - Pattern propagated successfully
  - `{:error, reason}` - Propagation failed
  """
  @spec propagate_simulation_pattern(String.t(), map(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def propagate_simulation_pattern(pattern_id, simulation_config, success_metrics) do
    ensure_pattern_storage()

    pattern = %{
      id: pattern_id,
      domain: Map.get(simulation_config, :domain, "general"),
      simulation_config: simulation_config,
      success_metrics: success_metrics,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagation_count: 0,
      version: "1.0.0"
    }

    # Store in ETS (in production, would broadcast to network)
    :ets.insert(@pattern_storage_table, {pattern_id, pattern})

    # Broadcast to PubSub if available
    broadcast_pattern_event(:pattern_propagated, pattern)

    Logger.info("Propagated Monte Carlo pattern: #{pattern_id}")

    {:ok, pattern_id}
  rescue
    e -> {:error, {:propagation_failed, Exception.message(e)}}
  end

  @doc """
  Harvests simulation patterns from the mycelial network.

  ## Parameters

  - `domain` - Domain to search for patterns
  - `criteria` - Filter criteria:
    - `:min_accuracy` - Minimum accuracy metric
    - `:min_propagation_count` - Minimum propagation count
    - `:limit` - Maximum patterns to return

  ## Returns

  - `{:ok, patterns}` - List of matching patterns
  - `{:error, reason}` - Harvesting failed
  """
  @spec harvest_patterns(String.t(), keyword()) ::
          {:ok, [simulation_pattern()]} | {:error, term()}
  def harvest_patterns(domain, criteria \\ []) do
    ensure_pattern_storage()

    min_accuracy = Keyword.get(criteria, :min_accuracy, 0.0)
    min_propagation = Keyword.get(criteria, :min_propagation_count, 0)
    limit = Keyword.get(criteria, :limit, 100)

    patterns = :ets.tab2list(@pattern_storage_table)
    |> Enum.map(fn {_id, pattern} -> pattern end)
    |> Enum.filter(fn pattern ->
      pattern.domain == domain and
      Map.get(pattern.success_metrics, :accuracy, 0) >= min_accuracy and
      pattern.propagation_count >= min_propagation
    end)
    |> Enum.sort_by(fn p -> Map.get(p.success_metrics, :accuracy, 0) end, :desc)
    |> Enum.take(limit)

    {:ok, patterns}
  rescue
    e -> {:error, {:harvest_failed, Exception.message(e)}}
  end

  @doc """
  Applies a harvested pattern to run a simulation.

  ## Parameters

  - `pattern_id` - ID of pattern to apply
  - `custom_params` - Custom parameters to override pattern defaults
  - `opts` - Simulation options

  ## Returns

  - `{:ok, simulation_result}` - Simulation completed
  - `{:error, reason}` - Application failed
  """
  @spec apply_pattern(String.t(), map(), keyword()) ::
          {:ok, MonteCarlo.simulation_result()} | {:error, term()}
  def apply_pattern(pattern_id, custom_params \\ %{}, opts \\ []) do
    ensure_pattern_storage()

    case :ets.lookup(@pattern_storage_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        # Merge custom params with pattern config
        merged_params = Map.merge(
          Map.get(pattern.simulation_config, :params, %{}),
          custom_params
        )

        # Get simulation function or use default
        simulation_fn = Map.get(pattern.simulation_config, :simulation_fn) ||
                        fn _iter, params -> MonteCarlo.sample(:normal, mean: Map.get(params, :mean, 0), std: Map.get(params, :std, 1)) end

        # Run simulation
        result = MonteCarlo.simulate(simulation_fn, merged_params, opts)

        # Update propagation count
        updated_pattern = %{pattern | propagation_count: pattern.propagation_count + 1}
        :ets.insert(@pattern_storage_table, {pattern_id, updated_pattern})

        result

      [] ->
        {:error, :pattern_not_found}
    end
  end

  @doc """
  Gets network status for Monte Carlo patterns.
  """
  @spec network_status() :: map()
  def network_status do
    ensure_pattern_storage()

    patterns = :ets.tab2list(@pattern_storage_table)
    |> Enum.map(fn {_id, pattern} -> pattern end)

    domains = Enum.group_by(patterns, & &1.domain)

    %{
      total_patterns: length(patterns),
      domains: Map.keys(domains),
      patterns_by_domain: Enum.map(domains, fn {domain, ps} -> {domain, length(ps)} end) |> Map.new(),
      total_propagations: Enum.sum(Enum.map(patterns, & &1.propagation_count)),
      avg_accuracy:
        case patterns do
          [_ | _] ->
            Enum.sum(Enum.map(patterns, &Map.get(&1.success_metrics, :accuracy, 0))) / length(patterns)

          [] ->
            0
        end
    }
  end

  # ===========================================================================
  # Private - Aggregation
  # ===========================================================================

  defp aggregate_statistics(node_results, :weighted_mean) do
    total_iterations = Enum.sum(Enum.map(node_results, & &1.iterations))

    # Weight by number of iterations
    weighted_mean = node_results
    |> Enum.map(fn r -> r.statistics.mean * r.iterations end)
    |> Enum.sum()
    |> Kernel./(total_iterations)

    weighted_variance = node_results
    |> Enum.map(fn r -> r.statistics.variance * r.iterations end)
    |> Enum.sum()
    |> Kernel./(total_iterations)

    # Combine all samples for percentiles
    all_samples = Enum.flat_map(node_results, &Map.get(&1, :samples, []))
    combined_stats = if all_samples == [], do: MonteCarlo.compute_statistics([0]), else: MonteCarlo.compute_statistics(all_samples)

    %{combined_stats |
      mean: Float.round(weighted_mean, 6),
      variance: Float.round(weighted_variance, 6),
      std_dev: Float.round(:math.sqrt(weighted_variance), 6)
    }
  end

  defp aggregate_statistics(node_results, :median) do
    all_samples = Enum.flat_map(node_results, &Map.get(&1, :samples, []))
    MonteCarlo.compute_statistics(all_samples)
  end

  defp aggregate_statistics(node_results, :consensus) do
    # Use median of node means for consensus
    means = Enum.map(node_results, & &1.statistics.mean) |> Enum.sort()
    median_idx = div(length(means), 2)
    consensus_mean = Enum.at(means, median_idx, 0)

    all_samples = Enum.flat_map(node_results, &Map.get(&1, :samples, []))
    stats = MonteCarlo.compute_statistics(all_samples)
    %{stats | mean: consensus_mean}
  end

  defp compute_consensus_confidence(node_results) when length(node_results) < 2, do: 0.5

  defp compute_consensus_confidence(node_results) do
    means = Enum.map(node_results, & &1.statistics.mean)
    avg_mean = Enum.sum(means) / length(means)

    # Coefficient of variation (lower = higher consensus)
    std_dev = :math.sqrt(
      Enum.reduce(means, 0, fn m, acc -> acc + (m - avg_mean) * (m - avg_mean) end) / length(means)
    )

    cv = if avg_mean == 0, do: 1.0, else: abs(std_dev / avg_mean)

    # Convert to confidence (inverse of CV, bounded 0-1)
    # Force float: max/min return an integer operand when it numerically
    # ties with the other (e.g. min(1, 1.0) == 1), and Float.round/2 requires
    # a float argument.
    confidence = max(0, min(1, 1 - cv)) * 1.0
    Float.round(confidence, 4)
  end

  # ===========================================================================
  # Private - Storage
  # ===========================================================================

  defp ensure_pattern_storage do
    case :ets.whereis(@pattern_storage_table) do
      :undefined ->
        :ets.new(@pattern_storage_table, [:set, :named_table, :public, read_concurrency: true])
      _ ->
        :ok
    end
  end

  defp broadcast_pattern_event(event_type, pattern) do
    # Broadcast to Phoenix.PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      topic = "mycelial:monte_carlo"
      message = %{event: event_type, pattern: pattern, timestamp: DateTime.utc_now()}

      case Process.whereis(Prismatic.PubSub) do
        nil -> :ok
        _pid -> Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
      end
    end
  rescue
    _ -> :ok
  end
end

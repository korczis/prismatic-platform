defmodule Prismatic.EvoStats.Evaluators do
  @moduledoc """
  Domain-specific fitness evaluators for different problem domains.

  Provides specialized evaluators for:
  - OSINT operations (data quality, accuracy, coverage)
  - Risk assessment (Sharpe ratio, VaR, CVaR)
  - Performance optimization (throughput, latency, memory)
  - Multi-objective composite evaluation

  ## Architecture

  Each evaluator implements the Evaluator behaviour and can be combined
  using weighted aggregation or Pareto optimization.
  """

  @type evaluation_result :: %{
          fitness: float(),
          objectives: %{atom() => float()},
          metadata: map()
        }

  @type evaluator_config :: %{
          objectives: [objective()],
          weights: %{atom() => float()},
          constraints: %{atom() => {float(), float()}}
        }

  @type objective :: %{
          name: atom(),
          weight: float(),
          minimize: boolean(),
          normalizer: (float() -> float()) | nil
        }

  # =============================================================================
  # Evaluator Behaviour
  # =============================================================================

  defmodule Behaviour do
    @moduledoc """
    Behaviour for domain-specific fitness evaluators.
    """

    @type evaluation_result :: %{
            fitness: float(),
            objectives: %{atom() => float()},
            metadata: map()
          }

    @type objective :: %{
            name: atom(),
            weight: float(),
            minimize: boolean(),
            normalizer: (float() -> float()) | nil
          }

    @callback evaluate(params :: map(), opts :: keyword()) ::
                {:ok, evaluation_result()} | {:error, term()}

    @callback get_objectives() :: [objective()]

    @callback validate_params(params :: map()) :: :ok | {:error, String.t()}
  end

  # =============================================================================
  # OSINT Evaluator
  # =============================================================================

  defmodule OSINTEvaluator do
    @moduledoc """
    Evaluator for OSINT operations focusing on data quality, accuracy, and coverage.

    Objectives:
    - Data Quality Score (0-1): Completeness and consistency
    - Accuracy Score (0-1): Precision of information
    - Coverage Score (0-1): Breadth of information gathered
    - Speed Score (0-1): Time efficiency (inverse of duration)
    """

    @behaviour Behaviour

    @impl Behaviour
    def evaluate(params, opts \\ []) do
      with :ok <- validate_params(params) do
        simulation_fn = Keyword.get(opts, :simulation_fn)
        mc_iterations = Keyword.get(opts, :mc_iterations, 1000)

        # Run Monte Carlo evaluation
        results = run_mc_simulation(params, simulation_fn, mc_iterations)

        objectives = %{
          data_quality: calculate_data_quality(results),
          accuracy: calculate_accuracy(results),
          coverage: calculate_coverage(results),
          speed: calculate_speed(results)
        }

        # Weighted aggregate for single fitness
        fitness =
          objectives.data_quality * 0.3 +
            objectives.accuracy * 0.4 +
            objectives.coverage * 0.2 +
            objectives.speed * 0.1

        {:ok,
         %{
           fitness: fitness,
           objectives: objectives,
           metadata: %{
             sample_size: length(results),
             confidence_interval: calculate_confidence_interval(results)
           }
         }}
      end
    end

    @impl Behaviour
    def get_objectives do
      [
        %{name: :data_quality, weight: 0.3, minimize: false, normalizer: &min(1.0, &1)},
        %{name: :accuracy, weight: 0.4, minimize: false, normalizer: &min(1.0, &1)},
        %{name: :coverage, weight: 0.2, minimize: false, normalizer: &min(1.0, &1)},
        %{name: :speed, weight: 0.1, minimize: false, normalizer: &min(1.0, &1)}
      ]
    end

    @impl Behaviour
    def validate_params(params) do
      required = [:query_complexity, :source_count, :timeout_ms]

      missing = required -- Map.keys(params)

      case missing do
        [] -> :ok
        [_ | _] -> {:error, "Missing required parameters: #{Enum.join(missing, ", ")}"}
      end
    end

    defp run_mc_simulation(params, simulation_fn, iterations) do
      for _ <- 1..iterations do
        try do
          case simulation_fn.(params, []) do
            result when is_map(result) -> result
            result when is_number(result) -> %{score: result}
            _ -> %{score: 0.0}
          end
        rescue
          _ -> %{score: 0.0}
        end
      end
    end

    defp calculate_data_quality(results) do
      # Mock calculation - in practice would analyze completeness
      scores = Enum.map(results, fn r -> Map.get(r, :data_quality, Map.get(r, :score, 0)) end)

      case scores do
        [] -> 0.0
        [_ | _] -> Enum.sum(scores) / length(scores)
      end
    end

    defp calculate_accuracy(results) do
      # Mock calculation - in practice would compare against ground truth
      scores = Enum.map(results, fn r -> Map.get(r, :accuracy, Map.get(r, :score, 0) * 0.85) end)

      case scores do
        [] -> 0.0
        [_ | _] -> Enum.sum(scores) / length(scores)
      end
    end

    defp calculate_coverage(results) do
      # Mock calculation - in practice would measure information breadth
      scores = Enum.map(results, fn r -> Map.get(r, :coverage, Map.get(r, :score, 0) * 0.75) end)

      case scores do
        [] -> 0.0
        [_ | _] -> Enum.sum(scores) / length(scores)
      end
    end

    defp calculate_speed(results) do
      # Mock calculation - in practice would use actual timing data
      scores = Enum.map(results, fn r -> Map.get(r, :speed, :rand.uniform()) end)

      case scores do
        [] -> 0.0
        [_ | _] -> Enum.sum(scores) / length(scores)
      end
    end

    defp calculate_confidence_interval(results) do
      scores = Enum.map(results, fn r -> Map.get(r, :score, 0) end)

      if length(scores) < 2 do
        {0.0, 0.0}
      else
        mean = Enum.sum(scores) / length(scores)

        variance =
          Enum.sum(Enum.map(scores, fn s -> (s - mean) * (s - mean) end)) / length(scores)

        std_dev = :math.sqrt(variance)
        margin = 1.96 * std_dev / :math.sqrt(length(scores))

        {mean - margin, mean + margin}
      end
    end
  end

  # =============================================================================
  # Risk Evaluator
  # =============================================================================

  defmodule RiskEvaluator do
    @moduledoc """
    Evaluator for financial risk metrics.

    Objectives:
    - Sharpe Ratio: Risk-adjusted returns
    - VaR (Value at Risk): Maximum expected loss
    - CVaR (Conditional VaR): Expected tail loss
    - Maximum Drawdown: Peak-to-trough decline
    """

    @behaviour Behaviour

    @impl Behaviour
    def evaluate(params, opts \\ []) do
      with :ok <- validate_params(params) do
        simulation_fn = Keyword.get(opts, :simulation_fn)
        mc_iterations = Keyword.get(opts, :mc_iterations, 10_000)

        # Generate returns using Monte Carlo
        returns = run_mc_simulation(params, simulation_fn, mc_iterations)

        objectives = %{
          sharpe_ratio: calculate_sharpe_ratio(returns),
          var_95: calculate_var(returns, 0.05),
          cvar_95: calculate_cvar(returns, 0.05),
          max_drawdown: calculate_max_drawdown(returns)
        }

        # Risk-adjusted fitness (higher is better)
        fitness =
          objectives.sharpe_ratio * 0.4 +
            (1.0 - abs(objectives.var_95)) * 0.3 +
            (1.0 - abs(objectives.cvar_95)) * 0.2 +
            (1.0 - abs(objectives.max_drawdown)) * 0.1

        {:ok,
         %{
           fitness: fitness,
           objectives: objectives,
           metadata: %{
             sample_size: length(returns),
             mean_return: Enum.sum(returns) / length(returns),
             volatility: calculate_volatility(returns)
           }
         }}
      end
    end

    @impl Behaviour
    def get_objectives do
      [
        %{
          name: :sharpe_ratio,
          weight: 0.4,
          minimize: false,
          normalizer: &max(-3.0, min(3.0, &1))
        },
        %{name: :var_95, weight: 0.3, minimize: true, normalizer: &max(-1.0, min(0.0, &1))},
        %{name: :cvar_95, weight: 0.2, minimize: true, normalizer: &max(-1.0, min(0.0, &1))},
        %{name: :max_drawdown, weight: 0.1, minimize: true, normalizer: &max(-1.0, min(0.0, &1))}
      ]
    end

    @impl Behaviour
    def validate_params(params) do
      required = [:expected_return, :volatility, :correlation]

      missing = required -- Map.keys(params)

      case missing do
        [] -> :ok
        [_ | _] -> {:error, "Missing required parameters: #{Enum.join(missing, ", ")}"}
      end
    end

    defp run_mc_simulation(params, simulation_fn, iterations) do
      for _ <- 1..iterations do
        try do
          case simulation_fn.(params, []) do
            result when is_number(result) -> result
            result when is_map(result) -> Map.get(result, :return, 0.0)
            _ -> 0.0
          end
        rescue
          _ -> 0.0
        end
      end
    end

    defp calculate_sharpe_ratio(returns) do
      mean_return = Enum.sum(returns) / length(returns)
      volatility = calculate_volatility(returns)

      if volatility > 0 do
        mean_return / volatility
      else
        0.0
      end
    end

    defp calculate_volatility(returns) do
      if length(returns) < 2 do
        0.0
      else
        mean = Enum.sum(returns) / length(returns)

        variance =
          Enum.sum(Enum.map(returns, fn r -> (r - mean) * (r - mean) end)) / length(returns)

        :math.sqrt(variance)
      end
    end

    defp calculate_var(returns, confidence_level) do
      sorted = Enum.sort(returns)
      index = trunc(length(sorted) * confidence_level)
      Enum.at(sorted, index, 0.0)
    end

    defp calculate_cvar(returns, confidence_level) do
      var = calculate_var(returns, confidence_level)
      tail_losses = Enum.filter(returns, fn r -> r <= var end)

      case tail_losses do
        [] -> 0.0
        [_ | _] -> Enum.sum(tail_losses) / length(tail_losses)
      end
    end

    defp calculate_max_drawdown(returns) do
      # Convert returns to cumulative wealth
      cumulative =
        returns
        |> Enum.scan(1.0, fn r, acc -> acc * (1 + r) end)

      # Calculate running maximum
      max_so_far = Enum.scan(cumulative, &max/2)

      # Calculate drawdowns
      drawdowns =
        Enum.zip(cumulative, max_so_far)
        |> Enum.map(fn {current, peak} -> (current - peak) / peak end)

      Enum.min(drawdowns, fn -> 0.0 end)
    end
  end

  # =============================================================================
  # Performance Evaluator
  # =============================================================================

  defmodule PerformanceEvaluator do
    @moduledoc """
    Evaluator for system performance optimization.

    Objectives:
    - Throughput (ops/sec): Operations per second
    - Latency (ms): Response time (minimize)
    - Memory Usage (MB): Memory consumption (minimize)
    - CPU Utilization (%): CPU usage (minimize)
    """

    @behaviour Behaviour

    @impl Behaviour
    def evaluate(params, opts \\ []) do
      with :ok <- validate_params(params) do
        simulation_fn = Keyword.get(opts, :simulation_fn)
        mc_iterations = Keyword.get(opts, :mc_iterations, 1000)

        # Run performance simulation
        metrics = run_mc_simulation(params, simulation_fn, mc_iterations)

        objectives = %{
          throughput: calculate_throughput(metrics),
          latency: calculate_latency(metrics),
          memory_usage: calculate_memory_usage(metrics),
          cpu_utilization: calculate_cpu_utilization(metrics)
        }

        # Performance fitness (higher is better)
        # Normalize throughput
        # Inverse latency
        # Inverse memory
        # Inverse CPU
        fitness =
          objectives.throughput / 1000.0 * 0.4 +
            1.0 / max(0.001, objectives.latency / 100.0) * 0.3 +
            (1.0 - objectives.memory_usage / 1000.0) * 0.2 +
            (1.0 - objectives.cpu_utilization / 100.0) * 0.1

        {:ok,
         %{
           fitness: fitness,
           objectives: objectives,
           metadata: %{
             sample_size: length(metrics),
             confidence_intervals: calculate_performance_intervals(metrics)
           }
         }}
      end
    end

    @impl Behaviour
    def get_objectives do
      [
        %{name: :throughput, weight: 0.4, minimize: false, normalizer: &max(0.0, &1)},
        %{name: :latency, weight: 0.3, minimize: true, normalizer: &max(0.0, &1)},
        %{name: :memory_usage, weight: 0.2, minimize: true, normalizer: &max(0.0, &1)},
        %{
          name: :cpu_utilization,
          weight: 0.1,
          minimize: true,
          normalizer: &max(0.0, min(100.0, &1))
        }
      ]
    end

    @impl Behaviour
    def validate_params(params) do
      required = [:batch_size, :concurrency, :cache_size]

      missing = required -- Map.keys(params)

      case missing do
        [] -> :ok
        [_ | _] -> {:error, "Missing required parameters: #{Enum.join(missing, ", ")}"}
      end
    end

    defp run_mc_simulation(params, simulation_fn, iterations) do
      for _ <- 1..iterations do
        try do
          case simulation_fn.(params, []) do
            result when is_map(result) -> result
            result when is_number(result) -> %{throughput: result}
            _ -> %{throughput: 0.0}
          end
        rescue
          _ -> %{throughput: 0.0}
        end
      end
    end

    defp calculate_throughput(metrics) do
      throughputs = Enum.map(metrics, fn m -> Map.get(m, :throughput, 0.0) end)

      case throughputs do
        [] -> 0.0
        [_ | _] -> Enum.sum(throughputs) / length(throughputs)
      end
    end

    defp calculate_latency(metrics) do
      latencies = Enum.map(metrics, fn m -> Map.get(m, :latency, 100.0) end)

      case latencies do
        [] -> 100.0
        [_ | _] -> Enum.sum(latencies) / length(latencies)
      end
    end

    defp calculate_memory_usage(metrics) do
      memories = Enum.map(metrics, fn m -> Map.get(m, :memory_mb, 100.0) end)

      case memories do
        [] -> 100.0
        [_ | _] -> Enum.sum(memories) / length(memories)
      end
    end

    defp calculate_cpu_utilization(metrics) do
      cpus = Enum.map(metrics, fn m -> Map.get(m, :cpu_percent, 50.0) end)

      case cpus do
        [] -> 50.0
        [_ | _] -> Enum.sum(cpus) / length(cpus)
      end
    end

    defp calculate_performance_intervals(metrics) do
      %{
        throughput: percentile_interval(metrics, :throughput, 95),
        latency: percentile_interval(metrics, :latency, 95),
        memory: percentile_interval(metrics, :memory_mb, 95)
      }
    end

    defp percentile_interval(metrics, key, percentile) do
      values = Enum.map(metrics, fn m -> Map.get(m, key, 0.0) end) |> Enum.sort()

      case values do
        [] ->
          {0.0, 0.0}

        [_ | _] ->
          lower_idx = trunc(length(values) * (100 - percentile) / 200)
          upper_idx = trunc(length(values) * (100 + percentile) / 200) - 1

          {Enum.at(values, lower_idx, 0.0), Enum.at(values, upper_idx, 0.0)}
      end
    end
  end

  # =============================================================================
  # Composite Evaluator
  # =============================================================================

  defmodule CompositeEvaluator do
    @moduledoc """
    Combines multiple evaluators for multi-domain optimization.

    Supports both weighted aggregation and Pareto optimization.
    """

    @behaviour Behaviour

    @type evaluator_spec :: {module(), keyword(), float()}

    @spec new([evaluator_spec()]) :: %{evaluators: [evaluator_spec()]}
    def new(evaluator_specs) do
      %{evaluators: evaluator_specs}
    end

    @impl Behaviour
    def evaluate(params, opts \\ []) do
      evaluators = Keyword.get(opts, :evaluators, [])
      mode = Keyword.get(opts, :mode, :weighted)

      results =
        Enum.map(evaluators, fn {module, eval_opts, weight} ->
          case module.evaluate(params, eval_opts) do
            {:ok, result} -> {:ok, result, weight}
            {:error, reason} -> {:error, reason}
          end
        end)

      # Check for errors
      case Enum.find(results, fn
             {:error, _} -> true
             _ -> false
           end) do
        {:error, reason} -> {:error, reason}
        nil -> combine_results(results, mode)
      end
    end

    @impl Behaviour
    def get_objectives do
      # Return combined objectives from all evaluators
      # This would be configured based on the specific evaluators used
      [
        %{
          name: :combined_fitness,
          weight: 1.0,
          minimize: false,
          normalizer: &min(1.0, max(0.0, &1))
        }
      ]
    end

    @impl Behaviour
    def validate_params(_params) do
      # Validation would depend on the specific evaluators
      :ok
    end

    defp combine_results(results, :weighted) do
      # Weighted combination
      total_weight = Enum.sum(Enum.map(results, fn {:ok, _, weight} -> weight end))

      weighted_fitness =
        Enum.reduce(results, 0.0, fn {:ok, result, weight}, acc ->
          acc + result.fitness * weight / total_weight
        end)

      # Combine all objectives
      all_objectives =
        Enum.reduce(results, %{}, fn {:ok, result, _weight}, acc ->
          Map.merge(acc, result.objectives)
        end)

      # Combine metadata
      all_metadata =
        Enum.reduce(results, %{}, fn {:ok, result, _weight}, acc ->
          Map.merge(acc, result.metadata)
        end)

      {:ok,
       %{
         fitness: weighted_fitness,
         objectives: all_objectives,
         metadata: Map.put(all_metadata, :combination_mode, :weighted)
       }}
    end

    defp combine_results(results, :pareto) do
      # For Pareto mode, return all objectives for multi-objective optimization
      all_objectives =
        Enum.reduce(results, %{}, fn {:ok, result, _weight}, acc ->
          Map.merge(acc, result.objectives)
        end)

      # Use average fitness for single-objective compatibility
      fitnesses = Enum.map(results, fn {:ok, result, _weight} -> result.fitness end)

      avg_fitness =
        case fitnesses do
          [] -> 0.0
          [_ | _] -> Enum.sum(fitnesses) / length(fitnesses)
        end

      all_metadata =
        Enum.reduce(results, %{}, fn {:ok, result, _weight}, acc ->
          Map.merge(acc, result.metadata)
        end)

      {:ok,
       %{
         fitness: avg_fitness,
         objectives: all_objectives,
         metadata: Map.put(all_metadata, :combination_mode, :pareto)
       }}
    end
  end

  # =============================================================================
  # Registry
  # =============================================================================

  @doc """
  Registry of available evaluators.
  """
  @spec get_evaluator(atom()) :: module() | nil
  def get_evaluator(:osint), do: OSINTEvaluator
  def get_evaluator(:risk), do: RiskEvaluator
  def get_evaluator(:performance), do: PerformanceEvaluator
  def get_evaluator(:composite), do: CompositeEvaluator
  def get_evaluator(_), do: nil

  @doc """
  List all available evaluators.
  """
  @spec list_evaluators() :: [atom()]
  def list_evaluators do
    [:osint, :risk, :performance, :composite]
  end
end

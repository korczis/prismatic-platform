defmodule Darwinization.Mendel.FitnessEvaluator do
  @moduledoc """
  Advanced Fitness Evaluator for MENDEL Genetic Evolution of IR/PVM Cases.

  Provides comprehensive fitness evaluation for IR cases in the genetic evolution
  pipeline, with multi-objective optimization, pareto ranking, and adaptive
  fitness landscape analysis.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    MENDEL FITNESS EVALUATOR                                 │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                             │
  │  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
  │  │  IR Structure   │    │  Execution      │    │  Quality        │        │
  │  │  Analysis       │    │  Performance    │    │  Metrics        │        │
  │  └────────┬────────┘    └────────┬────────┘    └────────┬────────┘        │
  │           │                      │                      │                  │
  │           └──────────────────────┼──────────────────────┘                  │
  │                                  │                                         │
  │                                  ▼                                         │
  │                    ┌─────────────────────────┐                             │
  │                    │   Multi-Objective       │                             │
  │                    │   Fitness Function      │                             │
  │                    └─────────────────────────┘                             │
  │                                  │                                         │
  │           ┌──────────────────────┼──────────────────────┐                  │
  │           ▼                      ▼                      ▼                  │
  │  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
  │  │  Pareto         │    │  Adaptive       │    │  Diversity      │        │
  │  │  Ranking        │    │  Weighting      │    │  Bonus          │        │
  │  └─────────────────┘    └─────────────────┘    └─────────────────┘        │
  │                                  │                                         │
  │                                  ▼                                         │
  │                    ┌─────────────────────────┐                             │
  │                    │   Final Fitness Score   │                             │
  │                    │        (0.0 - 1.0)      │                             │
  │                    └─────────────────────────┘                             │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Fitness Components

  ### 1. IR Structure Fitness (25% default weight)
  - Node efficiency (optimal node count for task)
  - Edge connectivity (proper data flow)
  - DAG complexity (balanced structure)
  - Constraint satisfaction

  ### 2. Execution Performance Fitness (30% default weight)
  - Execution time (lower is better)
  - Resource utilization (memory, CPU)
  - Parallelization factor
  - Throughput rate

  ### 3. Quality Metrics Fitness (25% default weight)
  - Validation pass rate
  - Error handling coverage
  - Lint compliance
  - Type safety

  ### 4. Cost Efficiency Fitness (20% default weight)
  - LLM token usage
  - API call count
  - Resource cost
  - Time-to-result ratio

  ## Usage

  ```elixir
  # Evaluate single IR case
  {:ok, fitness} = FitnessEvaluator.evaluate(ir_case, task_type)

  # Evaluate with custom weights
  {:ok, fitness} = FitnessEvaluator.evaluate(ir_case, task_type,
    weights: %{structure: 0.3, performance: 0.3, quality: 0.2, cost: 0.2}
  )

  # Multi-objective evaluation
  {:ok, objectives} = FitnessEvaluator.evaluate_objectives(ir_case, task_type)

  # Pareto ranking of population
  {:ok, ranked} = FitnessEvaluator.pareto_rank(population)

  # Evaluate with execution history
  {:ok, fitness} = FitnessEvaluator.evaluate_with_history(ir_case, execution_history)
  ```

  ## Adaptive Fitness Landscape

  The evaluator adapts weights based on population dynamics:
  - If convergence is detected, diversity bonus increases
  - If quality violations increase, quality weight increases
  - If performance stagnates, exploration bonus increases

  ## Events

  Emits telemetry events:
  - `[:mendel, :fitness, :evaluate, :start]`
  - `[:mendel, :fitness, :evaluate, :complete]`
  - `[:mendel, :fitness, :pareto, :rank]`
  - `[:mendel, :fitness, :landscape, :adapt]`
  """

  require Logger

  alias Darwinization.Fitness, as: BaseFitness
  alias Darwinization.FitnessStats
  alias IR.Case, as: IRCase
  alias IR.Validator

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type fitness_score :: float()

  @type fitness_weights :: %{
          structure: float(),
          performance: float(),
          quality: float(),
          cost: float()
        }

  @type fitness_result :: %{
          total_fitness: fitness_score(),
          components: %{
            structure: fitness_score(),
            performance: fitness_score(),
            quality: fitness_score(),
            cost: fitness_score()
          },
          pareto_rank: non_neg_integer() | nil,
          diversity_bonus: float(),
          penalties: [map()],
          metadata: map()
        }

  @type objective_vector :: %{
          execution_time: float(),
          resource_usage: float(),
          quality_score: float(),
          cost_efficiency: float(),
          complexity: float()
        }

  @type evaluation_context :: %{
          task_type: atom(),
          generation: non_neg_integer(),
          population_size: non_neg_integer(),
          history: [map()],
          adaptive_weights: fitness_weights()
        }

  # ============================================================================
  # Default Configuration
  # ============================================================================

  @default_weights %{
    structure: 0.25,
    performance: 0.30,
    quality: 0.25,
    cost: 0.20
  }

  @default_structure_params %{
    optimal_node_count: %{
      osint_investigation: 8,
      risk_assessment: 6,
      entity_resolution: 5,
      compliance_check: 7,
      email_investigation: 6,
      general_investigation: 6
    },
    max_edge_ratio: 2.5,
    complexity_threshold: 0.7
  }

  @default_performance_params %{
    target_execution_time_ms: 30_000,
    max_execution_time_ms: 300_000,
    target_parallelization: 0.6
  }

  @default_quality_params %{
    min_validation_pass_rate: 0.95,
    lint_error_penalty: 0.15,
    lint_warning_penalty: 0.03
  }

  @default_cost_params %{
    target_token_usage: 10_000,
    max_token_usage: 100_000,
    target_api_calls: 5,
    max_api_calls: 50
  }

  # Diversity bonus parameters
  @diversity_decay_factor 0.1
  @max_diversity_bonus 0.1

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Evaluates fitness of an IR case for a given task type.

  ## Parameters

  - `ir_case` - The IR.Case to evaluate
  - `task_type` - Type of task (e.g., :osint_investigation)
  - `opts` - Evaluation options

  ## Options

  - `:weights` - Custom weight distribution
  - `:execution_history` - Past execution results
  - `:context` - Additional evaluation context

  ## Returns

  - `{:ok, fitness_result()}` - Successful evaluation
  - `{:error, reason}` - Evaluation failed

  ## Examples

      {:ok, result} = FitnessEvaluator.evaluate(ir_case, :osint_investigation)
      # => %{total_fitness: 0.82, components: %{...}, ...}
  """
  @spec evaluate(IRCase.t(), atom(), keyword()) :: {:ok, fitness_result()} | {:error, any()}
  @doc """
  Executes evaluate.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate(match_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate(match_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate(match_3, arg_3, arg_3)
    result
  """
  def evaluate(%IRCase{} = ir_case, task_type, opts \\ []) do
    emit_telemetry(:start, %{task_type: task_type, case_id: ir_case.case_id})

    weights = Keyword.get(opts, :weights, @default_weights)
    history = Keyword.get(opts, :execution_history, [])
    context = Keyword.get(opts, :context, %{})

    try do
      # Calculate component scores
      structure_score = evaluate_structure(ir_case, task_type)
      performance_score = evaluate_performance(ir_case, history)
      quality_score = evaluate_quality(ir_case)
      cost_score = evaluate_cost(ir_case, history)

      # Calculate penalties
      penalties = calculate_penalties(ir_case)
      total_penalty = Enum.reduce(penalties, 0.0, fn p, acc -> acc + Map.get(p, :value, 0.0) end)

      # Calculate diversity bonus
      diversity_bonus = calculate_diversity_bonus(ir_case, context)

      # Weighted combination
      raw_fitness =
        structure_score * weights.structure +
          performance_score * weights.performance +
          quality_score * weights.quality +
          cost_score * weights.cost

      # Apply penalties and bonus
      total_fitness =
        (raw_fitness - total_penalty + diversity_bonus)
        |> clamp(0.0, 1.0)

      result = %{
        total_fitness: total_fitness,
        components: %{
          structure: structure_score,
          performance: performance_score,
          quality: quality_score,
          cost: cost_score
        },
        pareto_rank: nil,
        diversity_bonus: diversity_bonus,
        penalties: penalties,
        metadata: %{
          task_type: task_type,
          weights: weights,
          evaluated_at: DateTime.utc_now(),
          case_id: ir_case.case_id
        }
      }

      emit_telemetry(:complete, %{
        task_type: task_type,
        fitness: total_fitness
      })

      {:ok, result}
    rescue
      error ->
        Logger.error("[FitnessEvaluator] Evaluation error: #{inspect(error)}")
        {:error, {:evaluation_failed, error}}
    end
  end

  @doc """
  Evaluates multiple objectives for multi-objective optimization.

  Returns a vector of objective values for Pareto-based selection.

  ## Parameters

  - `ir_case` - The IR.Case to evaluate
  - `task_type` - Type of task

  ## Returns

  - `{:ok, objective_vector()}` - Vector of objective values
  - `{:error, reason}` - Evaluation failed
  """
  @spec evaluate_objectives(IRCase.t(), atom()) :: {:ok, objective_vector()} | {:error, any()}
  @doc """
  Executes evaluate objectives.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_objectives(match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_objectives(match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_objectives(match_3, arg_3)
    result
  """
  def evaluate_objectives(%IRCase{} = ir_case, task_type) do
    try do
      objectives = %{
        execution_time: estimate_execution_time(ir_case),
        resource_usage: estimate_resource_usage(ir_case),
        quality_score: evaluate_quality(ir_case),
        cost_efficiency: evaluate_cost_efficiency(ir_case),
        complexity: calculate_complexity(ir_case, task_type)
      }

      {:ok, objectives}
    rescue
      error ->
        {:error, {:objective_evaluation_failed, error}}
    end
  end

  @doc """
  Ranks a population using Pareto dominance.

  Implements NSGA-II style non-dominated sorting.

  ## Parameters

  - `population` - List of IR cases with fitness data
  - `opts` - Ranking options

  ## Returns

  - `{:ok, ranked_population}` - Population with Pareto ranks assigned
  """
  @spec pareto_rank([{IRCase.t(), map()}], keyword()) :: {:ok, [{IRCase.t(), map()}]}
  @doc """
  Executes pareto rank.

    iex> Darwinization.Mendel.FitnessEvaluator.pareto_rank(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.pareto_rank(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.pareto_rank(arg_3, arg_3)
    result
  """
  def pareto_rank(population, opts \\ []) when is_list(population) do
    objectives = Keyword.get(opts, :objectives, [:execution_time, :quality_score, :cost_efficiency])

    # Calculate objective vectors for all individuals
    population_with_objectives =
      Enum.map(population, fn {ir_case, metadata} ->
        {:ok, obj_vector} = evaluate_objectives(ir_case, Map.get(metadata, :task_type, :general))
        {ir_case, Map.put(metadata, :objectives, obj_vector)}
      end)

    # Non-dominated sorting
    ranked = non_dominated_sort(population_with_objectives, objectives)

    emit_telemetry(:pareto_rank, %{
      population_size: length(population),
      front_count: count_fronts(ranked)
    })

    {:ok, ranked}
  end

  @doc """
  Evaluates fitness using execution history for temporal analysis.

  ## Parameters

  - `ir_case` - The IR.Case to evaluate
  - `execution_history` - List of past execution results

  ## Returns

  - `{:ok, fitness_result()}` - Fitness with historical context
  """
  @spec evaluate_with_history(IRCase.t(), [map()]) :: {:ok, fitness_result()} | {:error, any()}
  @doc """
  Executes evaluate with history.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_with_history(match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_with_history(match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_with_history(match_3, arg_3)
    result
  """
  def evaluate_with_history(%IRCase{} = ir_case, execution_history) when is_list(execution_history) do
    # Build FitnessStats from history
    stats = build_fitness_stats(execution_history)

    # Get base fitness from Darwinization.Fitness
    base_fitness = BaseFitness.compute_score(stats)
    components = BaseFitness.score_components(stats)

    # Calculate trend bonus/penalty
    trend = calculate_trend(execution_history)
    trend_adjustment = trend * 0.05

    result = %{
      total_fitness: clamp(base_fitness + trend_adjustment, 0.0, 1.0),
      components: %{
        structure: evaluate_structure(ir_case, :general),
        performance: components.performance,
        quality: components.quality,
        cost: components.cost
      },
      pareto_rank: nil,
      diversity_bonus: 0.0,
      penalties: [],
      metadata: %{
        history_size: length(execution_history),
        trend: trend,
        base_fitness: base_fitness
      }
    }

    {:ok, result}
  end

  @doc """
  Creates adaptive weights based on population state.

  ## Parameters

  - `population_stats` - Statistics about current population
  - `generation` - Current generation number

  ## Returns

  - `fitness_weights()` - Adapted weight distribution
  """
  @spec adapt_weights(map(), non_neg_integer()) :: fitness_weights()
  @doc """
  Executes adapt weights.

    iex> Darwinization.Mendel.FitnessEvaluator.adapt_weights(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.adapt_weights(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.adapt_weights(arg_3, arg_3)
    result
  """
  def adapt_weights(population_stats, _generation) do
    base_weights = @default_weights

    # Increase diversity focus if converging
    convergence_factor = Map.get(population_stats, :convergence_factor, 0.0)

    # Increase quality focus if violations detected
    violation_rate = Map.get(population_stats, :violation_rate, 0.0)

    # Adjust weights
    structure_adj = if convergence_factor > 0.8, do: 0.05, else: 0.0
    quality_adj = if violation_rate > 0.1, do: 0.05, else: 0.0
    performance_adj = -structure_adj - quality_adj

    adapted = %{
      structure: clamp(base_weights.structure + structure_adj, 0.1, 0.4),
      performance: clamp(base_weights.performance + performance_adj, 0.1, 0.4),
      quality: clamp(base_weights.quality + quality_adj, 0.1, 0.4),
      cost: base_weights.cost
    }

    # Normalize to sum to 1.0
    normalize_weights(adapted)
  end

  @doc """
  Gets the fitness function for a specific task type.

  Returns a function that can be used directly in genetic algorithms.

  ## Parameters

  - `task_type` - Type of task

  ## Returns

  - Function `(IR.Case.t() -> float())`
  """
  @spec get_fitness_function(atom()) :: (IRCase.t() -> float())
  @doc """
  Gets fitness function given task type.

    iex> Darwinization.Mendel.FitnessEvaluator.get_fitness_function(arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.FitnessEvaluator.get_fitness_function(arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.FitnessEvaluator.get_fitness_function(arg_3)
    {:ok, result}
  """
  def get_fitness_function(task_type) do
    fn ir_case ->
      case evaluate(ir_case, task_type) do
        {:ok, result} -> result.total_fitness
        {:error, _} -> 0.0
      end
    end
  end

  @doc """
  Compares two IR cases and returns the fitter one.

  ## Parameters

  - `case1` - First IR case
  - `case2` - Second IR case
  - `task_type` - Task type for evaluation

  ## Returns

  - `{:first, fitness1}` or `{:second, fitness2}`
  """
  @spec compare(IRCase.t(), IRCase.t(), atom()) :: {:first | :second, float()}
  @doc """
  Executes compare.

    iex> Darwinization.Mendel.FitnessEvaluator.compare(match_1, match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.compare(match_2, match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.compare(match_3, match_3, arg_3)
    result
  """
  def compare(%IRCase{} = case1, %IRCase{} = case2, task_type) do
    {:ok, result1} = evaluate(case1, task_type)
    {:ok, result2} = evaluate(case2, task_type)

    if result1.total_fitness >= result2.total_fitness do
      {:first, result1.total_fitness}
    else
      {:second, result2.total_fitness}
    end
  end

  # ============================================================================
  # Component Evaluation Functions
  # ============================================================================

  @doc """
  Evaluates IR structure fitness.
  """
  @spec evaluate_structure(IRCase.t(), atom()) :: fitness_score()
  @doc """
  Executes evaluate structure.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_structure(match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_structure(match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_structure(match_3, arg_3)
    result
  """
  def evaluate_structure(%IRCase{} = ir_case, task_type) do
    params = @default_structure_params
    optimal_nodes = Map.get(params.optimal_node_count, task_type, 6)

    node_count = length(ir_case.nodes)
    edge_count = length(ir_case.edges)

    # Node efficiency (closer to optimal is better)
    node_deviation = abs(node_count - optimal_nodes) / optimal_nodes
    node_score = clamp(1.0 - node_deviation, 0.0, 1.0)

    # Edge connectivity (should be reasonable ratio to nodes)
    edge_ratio = if node_count > 0, do: edge_count / node_count, else: 0.0
    edge_score =
      cond do
        edge_ratio < 1.0 -> edge_ratio
        edge_ratio > params.max_edge_ratio -> clamp(1.0 - (edge_ratio - params.max_edge_ratio) / 2, 0.0, 1.0)
        true -> 1.0
      end

    # DAG complexity
    complexity_score = calculate_dag_complexity_score(ir_case)

    # Constraint satisfaction
    constraint_score = calculate_constraint_score(ir_case)

    # Weighted combination
    (node_score * 0.3 + edge_score * 0.2 + complexity_score * 0.25 + constraint_score * 0.25)
    |> clamp(0.0, 1.0)
  end

  @doc """
  Evaluates execution performance fitness.
  """
  @spec evaluate_performance(IRCase.t(), [map()]) :: fitness_score()
  @doc """
  Executes evaluate performance.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_performance(match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_performance(match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_performance(match_3, arg_3)
    result
  """
  def evaluate_performance(%IRCase{} = ir_case, history) when is_list(history) do
    params = @default_performance_params

    if history == [] do
      # Estimate based on structure
      estimate_performance_from_structure(ir_case, params)
    else
      # Calculate from actual execution history
      avg_time =
        history
        |> Enum.map(&Map.get(&1, :execution_time_ms, params.target_execution_time_ms))
        |> Enum.sum()
        |> Kernel./(length(history))

      # Time score (exponential decay)
      time_score = :math.exp(-avg_time / params.target_execution_time_ms)

      # Parallelization factor from structure
      parallel_score = estimate_parallelization_factor(ir_case)

      # Success rate from history
      success_count = Enum.count(history, &Map.get(&1, :success, false))
      success_rate = success_count / length(history)

      (time_score * 0.4 + parallel_score * 0.3 + success_rate * 0.3)
      |> clamp(0.0, 1.0)
    end
  end

  @doc """
  Evaluates quality metrics fitness.
  """
  @spec evaluate_quality(IRCase.t()) :: fitness_score()
  @doc """
  Executes evaluate quality.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_quality(match_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_quality(match_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_quality(match_3)
    result
  """
  def evaluate_quality(%IRCase{} = ir_case) do
    params = @default_quality_params

    # Validation pass rate
    validation_result = Validator.validate(ir_case)
    validation_score =
      case validation_result do
        :ok -> 1.0
        {:error, errors} -> clamp(1.0 - length(errors) * 0.1, 0.0, 1.0)
      end

    # Lint compliance (simulated - check node/edge structure)
    lint_errors = count_lint_errors(ir_case)
    lint_warnings = count_lint_warnings(ir_case)

    lint_score =
      (1.0 - lint_errors * params.lint_error_penalty - lint_warnings * params.lint_warning_penalty)
      |> clamp(0.0, 1.0)

    # Type safety score
    type_score = calculate_type_safety_score(ir_case)

    # Error handling coverage
    error_handling_score = calculate_error_handling_coverage(ir_case)

    (validation_score * 0.3 + lint_score * 0.3 + type_score * 0.2 + error_handling_score * 0.2)
    |> clamp(0.0, 1.0)
  end

  @doc """
  Evaluates cost efficiency fitness.
  """
  @spec evaluate_cost(IRCase.t(), [map()]) :: fitness_score()
  @doc """
  Executes evaluate cost.

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_cost(match_1, arg_1)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_cost(match_2, arg_2)
    result

    iex> Darwinization.Mendel.FitnessEvaluator.evaluate_cost(match_3, arg_3)
    result
  """
  def evaluate_cost(%IRCase{} = ir_case, history) when is_list(history) do
    params = @default_cost_params

    if history == [] do
      # Estimate based on structure
      estimate_cost_from_structure(ir_case, params)
    else
      # Calculate from actual history
      avg_tokens =
        history
        |> Enum.map(&Map.get(&1, :token_usage, params.target_token_usage))
        |> Enum.sum()
        |> Kernel./(length(history))

      avg_api_calls =
        history
        |> Enum.map(&Map.get(&1, :api_calls, params.target_api_calls))
        |> Enum.sum()
        |> Kernel./(length(history))

      # Token efficiency score
      token_score = :math.exp(-avg_tokens / params.target_token_usage)

      # API call efficiency
      api_score = :math.exp(-avg_api_calls / params.target_api_calls)

      (token_score * 0.5 + api_score * 0.5)
      |> clamp(0.0, 1.0)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp calculate_penalties(%IRCase{} = ir_case) do
    penalties = []

    # Missing outputs penalty
    penalties =
      if ir_case.outputs == [] do
        [%{type: :missing_outputs, value: 0.1, description: "No outputs defined"} | penalties]
      else
        penalties
      end

    # Disconnected nodes penalty
    connected_nodes = get_connected_nodes(ir_case)
    all_nodes = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    disconnected = MapSet.difference(all_nodes, connected_nodes)

    penalties =
      if MapSet.size(disconnected) > 0 do
        [
          %{
            type: :disconnected_nodes,
            value: MapSet.size(disconnected) * 0.05,
            description: "#{MapSet.size(disconnected)} disconnected nodes"
          }
          | penalties
        ]
      else
        penalties
      end

    # Cyclic dependency penalty (should never happen in valid DAG)
    penalties =
      if has_cycles?(ir_case) do
        [%{type: :cyclic_dependency, value: 0.5, description: "Cyclic dependencies detected"} | penalties]
      else
        penalties
      end

    penalties
  end

  defp calculate_diversity_bonus(%IRCase{} = ir_case, context) do
    population_hashes = Map.get(context, :population_hashes, [])

    if population_hashes == [] do
      0.0
    else
      case_hash = hash_ir_structure(ir_case)

      # Calculate minimum distance to any other case
      min_distance =
        population_hashes
        |> Enum.map(&hamming_distance(&1, case_hash))
        |> Enum.min(fn -> 0 end)

      # Convert to bonus (higher distance = higher bonus)
      bonus = min_distance * @diversity_decay_factor
      min(bonus, @max_diversity_bonus)
    end
  end

  defp calculate_dag_complexity_score(%IRCase{} = ir_case) do
    node_count = length(ir_case.nodes)
    _edge_count = length(ir_case.edges)

    if node_count == 0 do
      0.0
    else
      # Calculate depth (longest path)
      depth = calculate_dag_depth(ir_case)

      # Optimal depth is sqrt(node_count)
      optimal_depth = :math.sqrt(node_count)
      depth_score = 1.0 - abs(depth - optimal_depth) / max(depth, optimal_depth)

      # Breadth balance
      breadth_score = if depth > 0, do: node_count / depth / node_count, else: 0.5

      (depth_score * 0.6 + breadth_score * 0.4)
      |> clamp(0.0, 1.0)
    end
  end

  defp calculate_constraint_score(%IRCase{} = ir_case) do
    # Check all nodes have required fields
    nodes_valid =
      Enum.all?(ir_case.nodes, fn node ->
        Map.has_key?(node, :id) and Map.has_key?(node, :operation)
      end)

    # Check all edges reference valid nodes
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    edges_valid =
      Enum.all?(ir_case.edges, fn edge ->
        MapSet.member?(node_ids, edge.source) and MapSet.member?(node_ids, edge.target)
      end)

    # Check outputs reference valid nodes
    outputs_valid =
      Enum.all?(ir_case.outputs, fn output ->
        MapSet.member?(node_ids, output.from)
      end)

    cond do
      not nodes_valid -> 0.3
      not edges_valid -> 0.5
      not outputs_valid -> 0.7
      true -> 1.0
    end
  end

  defp estimate_performance_from_structure(%IRCase{} = ir_case, params) do
    node_count = length(ir_case.nodes)

    # Estimate based on node count
    estimated_time = node_count * 5000
    time_score = :math.exp(-estimated_time / params.target_execution_time_ms)

    # Parallelization potential
    parallel_score = estimate_parallelization_factor(ir_case)

    (time_score * 0.5 + parallel_score * 0.5)
    |> clamp(0.0, 1.0)
  end

  defp estimate_parallelization_factor(%IRCase{} = ir_case) do
    node_count = length(ir_case.nodes)
    edge_count = length(ir_case.edges)

    if node_count <= 1 do
      1.0
    else
      # Fewer edges relative to nodes = more parallelization potential
      serial_ratio = edge_count / (node_count - 1)
      (1.0 - serial_ratio / 2)
      |> clamp(0.0, 1.0)
    end
  end

  defp estimate_cost_from_structure(%IRCase{} = ir_case, params) do
    node_count = length(ir_case.nodes)

    # Estimate tokens based on node count
    estimated_tokens = node_count * 2000
    token_score = :math.exp(-estimated_tokens / params.target_token_usage)

    # Estimate API calls
    estimated_calls = node_count
    api_score = :math.exp(-estimated_calls / params.target_api_calls)

    (token_score * 0.5 + api_score * 0.5)
    |> clamp(0.0, 1.0)
  end

  defp evaluate_cost_efficiency(%IRCase{} = ir_case) do
    evaluate_cost(ir_case, [])
  end

  defp calculate_complexity(%IRCase{} = ir_case, _task_type) do
    node_count = length(ir_case.nodes)
    edge_count = length(ir_case.edges)

    # Normalized complexity score (higher = more complex)
    base_complexity = :math.log(node_count + 1) / :math.log(20)
    edge_complexity = :math.log(edge_count + 1) / :math.log(50)

    ((base_complexity + edge_complexity) / 2)
    |> clamp(0.0, 1.0)
  end

  defp estimate_execution_time(%IRCase{} = ir_case) do
    # Estimate execution time in normalized form (0-1, lower is better)
    node_count = length(ir_case.nodes)
    estimated_ms = node_count * 5000

    # Normalize to 0-1 scale (300s max)
    (estimated_ms / 300_000)
    |> clamp(0.0, 1.0)
  end

  defp estimate_resource_usage(%IRCase{} = ir_case) do
    # Estimate resource usage (0-1, lower is better)
    node_count = length(ir_case.nodes)

    # Simple estimate based on node count
    (node_count / 20)
    |> clamp(0.0, 1.0)
  end

  defp count_lint_errors(%IRCase{} = ir_case) do
    # Count structural issues that would be lint errors
    errors = 0

    # Missing operation in nodes
    errors =
      errors +
        Enum.count(ir_case.nodes, fn node ->
          not Map.has_key?(node, :operation) or is_nil(node.operation)
        end)

    # Invalid edge references
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    errors =
      errors +
        Enum.count(ir_case.edges, fn edge ->
          not MapSet.member?(node_ids, edge.source) or
            not MapSet.member?(node_ids, edge.target)
        end)

    errors
  end

  defp count_lint_warnings(%IRCase{} = ir_case) do
    warnings = 0

    # Nodes without descriptions (minor warning)
    warnings =
      warnings +
        Enum.count(ir_case.nodes, fn node ->
          not Map.has_key?(node, :description) or is_nil(node.description)
        end)

    warnings
  end

  defp calculate_type_safety_score(%IRCase{} = ir_case) do
    total_nodes = length(ir_case.nodes)

    if total_nodes == 0 do
      1.0
    else
      # Check for typed inputs/outputs on nodes
      typed_count =
        Enum.count(ir_case.nodes, fn node ->
          has_typed_io?(node)
        end)

      typed_count / total_nodes
    end
  end

  defp has_typed_io?(node) do
    inputs = Map.get(node, :inputs, [])
    outputs = Map.get(node, :outputs, [])

    inputs_typed = Enum.all?(inputs, &Map.has_key?(&1, :type))
    outputs_typed = Enum.all?(outputs, &Map.has_key?(&1, :type))

    inputs_typed and outputs_typed
  end

  defp calculate_error_handling_coverage(%IRCase{} = ir_case) do
    # Check for error handling patterns in nodes
    total_nodes = length(ir_case.nodes)

    if total_nodes == 0 do
      1.0
    else
      handled_count =
        Enum.count(ir_case.nodes, fn node ->
          Map.has_key?(node, :error_handler) or Map.has_key?(node, :fallback)
        end)

      # At least 50% of nodes should have error handling for perfect score
      min(handled_count / (total_nodes * 0.5), 1.0)
    end
  end

  defp get_connected_nodes(%IRCase{} = ir_case) do
    # Get all nodes that are connected via edges
    sources = MapSet.new(Enum.map(ir_case.edges, & &1.source))
    targets = MapSet.new(Enum.map(ir_case.edges, & &1.target))
    MapSet.union(sources, targets)
  end

  defp has_cycles?(%IRCase{} = ir_case) do
    # Build adjacency list
    adj =
      Enum.reduce(ir_case.edges, %{}, fn edge, acc ->
        Map.update(acc, edge.source, [edge.target], &[edge.target | &1])
      end)

    node_ids = Enum.map(ir_case.nodes, & &1.id)

    # DFS to detect cycles
    Enum.any?(node_ids, fn start ->
      dfs_has_cycle(start, adj, MapSet.new(), MapSet.new())
    end)
  end

  defp dfs_has_cycle(node, adj, visited, rec_stack) do
    if MapSet.member?(rec_stack, node) do
      true
    else
      if MapSet.member?(visited, node) do
        false
      else
        visited = MapSet.put(visited, node)
        rec_stack = MapSet.put(rec_stack, node)

        neighbors = Map.get(adj, node, [])

        has_cycle =
          Enum.any?(neighbors, fn neighbor ->
            dfs_has_cycle(neighbor, adj, visited, rec_stack)
          end)

        has_cycle
      end
    end
  end

  defp calculate_dag_depth(%IRCase{} = ir_case) do
    # Build adjacency list
    adj =
      Enum.reduce(ir_case.edges, %{}, fn edge, acc ->
        Map.update(acc, edge.source, [edge.target], &[edge.target | &1])
      end)

    # Find root nodes (no incoming edges)
    targets = MapSet.new(Enum.map(ir_case.edges, & &1.target))
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    roots = MapSet.difference(node_ids, targets)

    if MapSet.size(roots) == 0 do
      0
    else
      # BFS from roots to find max depth
      roots
      |> MapSet.to_list()
      |> Enum.map(&calculate_depth_from(&1, adj, 0))
      |> Enum.max(fn -> 0 end)
    end
  end

  defp calculate_depth_from(node, adj, current_depth) do
    neighbors = Map.get(adj, node, [])

    if neighbors == [] do
      current_depth
    else
      neighbors
      |> Enum.map(&calculate_depth_from(&1, adj, current_depth + 1))
      |> Enum.max()
    end
  end

  defp hash_ir_structure(%IRCase{} = ir_case) do
    # Create a hash representing the IR structure
    node_hash = length(ir_case.nodes) * 1000

    edge_hash =
      ir_case.edges
      |> Enum.map(fn e -> :erlang.phash2({e.source, e.target}) end)
      |> Enum.sum()

    node_hash + rem(edge_hash, 1000)
  end

  defp hamming_distance(hash1, hash2) do
    # Simple distance metric between hashes
    abs(hash1 - hash2) / max(hash1, hash2)
  end

  defp build_fitness_stats(history) do
    success_count = Enum.count(history, &Map.get(&1, :success, false))
    failure_count = length(history) - success_count

    avg_latency =
      history
      |> Enum.map(&Map.get(&1, :execution_time_ms, 1000.0))
      |> Enum.sum()
      |> Kernel./(max(length(history), 1))

    avg_cost =
      history
      |> Enum.map(&Map.get(&1, :cost_units, 100.0))
      |> Enum.sum()
      |> Kernel./(max(length(history), 1))

    %FitnessStats{
      success_count: success_count,
      failure_count: failure_count,
      average_latency_ms: avg_latency,
      average_cost_units: avg_cost,
      ir_lint_error_count: 0,
      ir_lint_warning_count: 0,
      sample_count: length(history),
      last_updated: DateTime.utc_now()
    }
  end

  defp calculate_trend(history) when length(history) < 2, do: 0.0

  defp calculate_trend(history) do
    # Calculate fitness trend from history
    recent = Enum.take(history, 5)
    older = Enum.drop(history, 5) |> Enum.take(5)

    recent_success_rate =
      if recent == [],
        do: 0.0,
        else: Enum.count(recent, &Map.get(&1, :success, false)) / length(recent)

    older_success_rate =
      if older == [],
        do: recent_success_rate,
        else: Enum.count(older, &Map.get(&1, :success, false)) / length(older)

    recent_success_rate - older_success_rate
  end

  defp non_dominated_sort(population, objectives) do
    # Simple non-dominated sorting
    Enum.map(population, fn {ir_case, metadata} ->
      rank = calculate_pareto_rank({ir_case, metadata}, population, objectives)
      {ir_case, Map.put(metadata, :pareto_rank, rank)}
    end)
    |> Enum.sort_by(fn {_, m} -> Map.get(m, :pareto_rank, 999) end)
  end

  defp calculate_pareto_rank({_ir_case, metadata}, population, objectives) do
    obj = Map.get(metadata, :objectives, %{})

    dominated_by_count =
      Enum.count(population, fn {_, other_meta} ->
        other_obj = Map.get(other_meta, :objectives, %{})
        dominates?(other_obj, obj, objectives)
      end)

    dominated_by_count
  end

  defp dominates?(obj1, obj2, objectives) do
    # obj1 dominates obj2 if it's better or equal in all objectives
    # and strictly better in at least one
    at_least_one_better = false
    all_at_least_equal = true

    {at_least_one_better, all_at_least_equal} =
      Enum.reduce(objectives, {at_least_one_better, all_at_least_equal}, fn obj_name, {better, equal} ->
        v1 = Map.get(obj1, obj_name, 0.0)
        v2 = Map.get(obj2, obj_name, 0.0)

        # For most objectives, lower is better (except quality_score)
        {v1, v2} = if obj_name == :quality_score, do: {-v1, -v2}, else: {v1, v2}

        {better or v1 < v2, equal and v1 <= v2}
      end)

    at_least_one_better and all_at_least_equal
  end

  defp count_fronts(ranked_population) do
    ranked_population
    |> Enum.map(fn {_, m} -> Map.get(m, :pareto_rank, 0) end)
    |> Enum.uniq()
    |> length()
  end

  defp normalize_weights(weights) do
    total = weights.structure + weights.performance + weights.quality + weights.cost

    if total == 0 do
      @default_weights
    else
      %{
        structure: weights.structure / total,
        performance: weights.performance / total,
        quality: weights.quality / total,
        cost: weights.cost / total
      }
    end
  end

  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:mendel, :fitness, event],
      measurements,
      %{timestamp: DateTime.utc_now()}
    )
  rescue
    _ -> :ok
  end
end

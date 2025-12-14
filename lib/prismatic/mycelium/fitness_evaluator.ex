defmodule Prismatic.Mycelium.FitnessEvaluator do
  @moduledoc """
  Pattern fitness evaluation for mycelial propagation selection.

  This module implements sophisticated fitness scoring algorithms to determine
  which patterns should propagate across domains. Only patterns with fitness
  scores above 0.7 are eligible for propagation, and patterns above 0.8 are
  automatically persisted to the AIAD manifest.

  ## Fitness Scoring Algorithm

  Pattern fitness is calculated using a multi-dimensional scoring system:

      Fitness = (
        0.4 * Performance Score +
        0.3 * Reliability Score +
        0.2 * Efficiency Score +
        0.1 * Novelty Score
      )

  ### Performance Score (0.4 weight)
  - **Accuracy**: Primary success metric (0.6 weight)
  - **Speed**: Processing time efficiency (0.2 weight)
  - **Completeness**: Result coverage (0.2 weight)

  ### Reliability Score (0.3 weight)
  - **Consistency**: Reproducible results across executions
  - **Error Rate**: Low failure rate in similar contexts
  - **Context Stability**: Works across varied input conditions

  ### Efficiency Score (0.2 weight)
  - **Resource Usage**: CPU, memory, network optimization
  - **Scalability**: Performance under increased load
  - **Cost Effectiveness**: Results per resource unit

  ### Novelty Score (0.1 weight)
  - **Uniqueness**: Different from existing patterns
  - **Innovation**: Represents new optimization discovery
  - **Cross-Domain Value**: Applicable across multiple domains

  ## Fitness Categories

  - **0.9-1.0**: Exceptional patterns (auto-propagate + AIAD persist)
  - **0.8-0.9**: Excellent patterns (auto-propagate + persist)
  - **0.7-0.8**: Good patterns (propagation eligible)
  - **0.5-0.7**: Acceptable patterns (local use only)
  - **0.0-0.5**: Poor patterns (cleanup candidates)

  ## Domain-Specific Evaluation

  Each domain has specialized fitness criteria:

  ### OSINT Domain
  - Data quality and source reliability
  - Investigation completeness and accuracy
  - Query optimization and efficiency

  ### Nabla Domain
  - Mathematical convergence and stability
  - Computational efficiency and scalability
  - Algorithm innovation and optimization

  ### CATCH Domain
  - Threat detection accuracy and recall
  - False positive/negative rates
  - Response time and resource efficiency

  ### Societies Domain
  - Consensus quality and speed
  - Resource allocation fairness
  - Coordination pattern effectiveness

  ## Usage

      # Evaluate encoded pattern fitness
      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          accuracy: 0.95,
          speed: 1200,
          completeness: 0.88,
          efficiency: 0.82
        },
        context: %{investigation_type: :email_breach, ...}
      }

      {:ok, fitness_score} = FitnessEvaluator.evaluate_fitness(pattern)
      # => {:ok, 0.847}

      # Get detailed fitness breakdown
      {:ok, breakdown} = FitnessEvaluator.evaluate_with_breakdown(pattern)
      # => {
      #   :ok,
      #   %{
      #     fitness_score: 0.847,
      #     performance_score: 0.91,
      #     reliability_score: 0.85,
      #     efficiency_score: 0.82,
      #     novelty_score: 0.65,
      #     category: :excellent,
      #     propagation_eligible: true,
      #     persistence_eligible: true
      #   }
      # }
  """

  require Logger

  # Fitness scoring weights
  @performance_weight 0.4
  @reliability_weight 0.3
  @efficiency_weight 0.2
  @novelty_weight 0.1

  # Performance sub-weights
  @accuracy_weight 0.6
  @speed_weight 0.2
  @completeness_weight 0.2

  # Fitness thresholds
  @propagation_threshold 0.7
  @persistence_threshold 0.8
  @exceptional_threshold 0.9

  # Speed benchmarks (milliseconds)
  @excellent_speed 500
  @good_speed 2000
  @acceptable_speed 5000

  @type fitness_score :: float()
  @type fitness_category :: :exceptional | :excellent | :good | :acceptable | :poor

  @type fitness_breakdown :: %{
          fitness_score: fitness_score(),
          performance_score: float(),
          reliability_score: float(),
          efficiency_score: float(),
          novelty_score: float(),
          category: fitness_category(),
          propagation_eligible: boolean(),
          persistence_eligible: boolean(),
          breakdown_details: map()
        }

  @doc """
  Evaluates pattern fitness score.

  ## Parameters

  - `pattern` - Encoded pattern with success metrics and context

  ## Returns

  - `{:ok, fitness_score}` - Fitness score (0.0-1.0)
  - `{:error, reason}` - Evaluation failed

  ## Examples

      pattern = %{
        domain: :osint,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.82},
        context: %{investigation_type: :email_breach}
      }

      {:ok, 0.847} = evaluate_fitness(pattern)
  """
  @spec evaluate_fitness(map()) :: {:ok, fitness_score()} | {:error, term()}
  def evaluate_fitness(pattern) do
    case evaluate_with_breakdown(pattern) do
      {:ok, breakdown} ->
        {:ok, breakdown.fitness_score}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Evaluates pattern fitness with detailed breakdown.

  Returns comprehensive analysis including individual component scores,
  category classification, and eligibility flags.

  ## Parameters

  - `pattern` - Encoded pattern with success metrics and context

  ## Returns

  - `{:ok, breakdown}` - Detailed fitness analysis
  - `{:error, reason}` - Evaluation failed
  """
  @spec evaluate_with_breakdown(map()) :: {:ok, fitness_breakdown()} | {:error, term()}
  def evaluate_with_breakdown(pattern) do
    with {:ok, performance_score} <- evaluate_performance(pattern),
         {:ok, reliability_score} <- evaluate_reliability(pattern),
         {:ok, efficiency_score} <- evaluate_efficiency(pattern),
         {:ok, novelty_score} <- evaluate_novelty(pattern) do
      # Calculate weighted fitness score
      fitness_score =
        @performance_weight * performance_score +
        @reliability_weight * reliability_score +
        @efficiency_weight * efficiency_score +
        @novelty_weight * novelty_score

      # Determine category and eligibility
      category = classify_fitness(fitness_score)
      propagation_eligible = fitness_score >= @propagation_threshold
      persistence_eligible = fitness_score >= @persistence_threshold

      breakdown = %{
        fitness_score: Float.round(fitness_score, 3),
        performance_score: Float.round(performance_score, 3),
        reliability_score: Float.round(reliability_score, 3),
        efficiency_score: Float.round(efficiency_score, 3),
        novelty_score: Float.round(novelty_score, 3),
        category: category,
        propagation_eligible: propagation_eligible,
        persistence_eligible: persistence_eligible,
        breakdown_details: %{
          weights: %{
            performance: @performance_weight,
            reliability: @reliability_weight,
            efficiency: @efficiency_weight,
            novelty: @novelty_weight
          },
          thresholds: %{
            propagation: @propagation_threshold,
            persistence: @persistence_threshold,
            exceptional: @exceptional_threshold
          }
        }
      }

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :mycelium, :fitness, :evaluated],
        %{
          fitness_score: fitness_score,
          performance_score: performance_score,
          reliability_score: reliability_score,
          efficiency_score: efficiency_score,
          novelty_score: novelty_score
        },
        %{
          domain: pattern[:domain],
          agent_id: pattern[:agent_id],
          category: category,
          propagation_eligible: propagation_eligible
        }
      )

      {:ok, breakdown}
    end
  end

  @doc """
  Compares two patterns and returns relative fitness difference.

  ## Parameters

  - `pattern_a` - First pattern
  - `pattern_b` - Second pattern

  ## Returns

  - `{:ok, comparison}` - Comparison result with fitness difference
  - `{:error, reason}` - Comparison failed
  """
  @spec compare_patterns(map(), map()) :: {:ok, map()} | {:error, term()}
  def compare_patterns(pattern_a, pattern_b) do
    with {:ok, fitness_a} <- evaluate_fitness(pattern_a),
         {:ok, fitness_b} <- evaluate_fitness(pattern_b) do
      comparison = %{
        pattern_a_fitness: fitness_a,
        pattern_b_fitness: fitness_b,
        difference: Float.round(fitness_a - fitness_b, 3),
        winner: if(fitness_a > fitness_b, do: :pattern_a, else: :pattern_b),
        significant_difference: abs(fitness_a - fitness_b) > 0.1
      }

      {:ok, comparison}
    end
  end

  @doc """
  Evaluates fitness trends over time for a pattern.

  ## Parameters

  - `pattern_history` - List of pattern evaluations over time

  ## Returns

  - `{:ok, trend_analysis}` - Trend analysis including slope and stability
  - `{:error, reason}` - Analysis failed
  """
  @spec analyze_fitness_trend([map()]) :: {:ok, map()} | {:error, term()}
  def analyze_fitness_trend(pattern_history) when length(pattern_history) >= 3 do
    fitness_scores = Enum.map(pattern_history, fn entry ->
      case evaluate_fitness(entry.pattern) do
        {:ok, score} -> score
        {:error, _} -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))

    if length(fitness_scores) >= 3 do
      # Calculate simple linear regression for trend
      {slope, stability} = calculate_fitness_trend(fitness_scores)

      trend_analysis = %{
        sample_count: length(fitness_scores),
        current_fitness: List.last(fitness_scores),
        trend_slope: Float.round(slope, 4),
        stability_score: Float.round(stability, 3),
        trend_direction: classify_trend(slope),
        recommendation: recommend_based_on_trend(slope, stability)
      }

      {:ok, trend_analysis}
    else
      {:error, :insufficient_valid_data}
    end
  end

  def analyze_fitness_trend(_), do: {:error, :insufficient_data}

  ## Private Functions

  defp evaluate_performance(pattern) do
    metrics = pattern[:success_metrics]

    if metrics do
      accuracy = Map.get(metrics, :accuracy, 0.5)
      speed = Map.get(metrics, :speed, 2000)
      completeness = Map.get(metrics, :completeness, 0.7)

      # Normalize speed (lower is better)
      speed_score = cond do
        speed <= @excellent_speed -> 1.0
        speed <= @good_speed -> 0.8 - (speed - @excellent_speed) / (@good_speed - @excellent_speed) * 0.3
        speed <= @acceptable_speed -> 0.5 - (speed - @good_speed) / (@acceptable_speed - @good_speed) * 0.3
        true -> 0.2
      end

      # Calculate weighted performance score
      performance_score =
        @accuracy_weight * accuracy +
        @speed_weight * speed_score +
        @completeness_weight * completeness

      {:ok, performance_score}
    else
      {:error, :missing_success_metrics}
    end
  end

  defp evaluate_reliability(pattern) do
    # Reliability based on pattern consistency and context quality
    metrics = pattern[:success_metrics] || %{}
    context = pattern[:context] || %{}
    domain = pattern[:domain]

    # Base reliability from accuracy consistency
    base_reliability = Map.get(metrics, :accuracy, 0.5)

    # Domain-specific reliability factors
    domain_factor = case domain do
      :osint ->
        # OSINT reliability: data source quality, investigation depth
        source_quality = evaluate_osint_source_reliability(context)
        (base_reliability + source_quality) / 2.0

      :nabla ->
        # Nabla reliability: mathematical convergence, algorithmic stability
        convergence_quality = evaluate_nabla_convergence(context)
        (base_reliability + convergence_quality) / 2.0

      :catch ->
        # CATCH reliability: detection consistency, false positive rate
        detection_quality = evaluate_catch_detection_quality(context)
        (base_reliability + detection_quality) / 2.0

      :societies ->
        # Societies reliability: consensus stability, coordination success
        consensus_quality = evaluate_societies_consensus(context)
        (base_reliability + consensus_quality) / 2.0

      _ ->
        base_reliability
    end

    # Context richness factor (richer context = higher reliability)
    context_richness = min(1.0, map_size(context) / 5.0)

    # Efficiency consistency factor
    efficiency_consistency = Map.get(metrics, :efficiency, 0.6)

    # Weighted reliability score
    reliability_score = (
      0.6 * domain_factor +
      0.2 * context_richness +
      0.2 * efficiency_consistency
    )

    {:ok, min(1.0, reliability_score)}
  end

  defp evaluate_efficiency(pattern) do
    metrics = pattern[:success_metrics] || %{}

    # Base efficiency from metrics
    base_efficiency = Map.get(metrics, :efficiency, 0.6)

    # Speed efficiency (faster = more efficient)
    speed = Map.get(metrics, :speed, 2000)

    speed_efficiency = cond do
      speed <= @excellent_speed -> 1.0
      speed <= @good_speed -> 0.8
      speed <= @acceptable_speed -> 0.6
      true -> 0.3
    end

    # Resource efficiency (assumed from context)
    context = pattern[:context] || %{}

    resource_efficiency = case pattern[:domain] do
      :osint ->
        # Fewer data sources for same result = more efficient
        source_count = length(Map.get(context, :data_sources, []))
        max(0.3, 1.0 - (source_count - 1) * 0.1)

      :nabla ->
        # Fewer iterations for convergence = more efficient
        iteration_count = Map.get(context, :iteration_count, 100)
        max(0.3, 1.0 - (iteration_count - 10) / 100.0)

      :catch ->
        # Lower resource usage = more efficient
        severity = Map.get(context, :severity_level, :medium)
        case severity do
          :low -> 0.9
          :medium -> 0.7
          :high -> 0.5
          _ -> 0.6
        end

      :societies ->
        # Fewer coordination rounds = more efficient
        agent_count = Map.get(context, :agent_count, 5)
        max(0.3, 1.0 - (agent_count - 1) * 0.05)

      _ ->
        0.6
    end

    # Weighted efficiency score
    efficiency_score = (
      0.5 * base_efficiency +
      0.3 * speed_efficiency +
      0.2 * resource_efficiency
    )

    {:ok, min(1.0, efficiency_score)}
  end

  defp evaluate_novelty(pattern) do
    # Novelty evaluation (simplified for MVP)
    # In production, this would compare against pattern repository

    domain = pattern[:domain]
    agent_id = pattern[:agent_id] || ""
    context = pattern[:context] || %{}

    # Base novelty from pattern uniqueness
    base_novelty = 0.5  # Neutral starting point

    # Domain-specific novelty factors
    domain_novelty = case domain do
      :osint ->
        # Novel investigation approaches or data sources
        investigation_type = Map.get(context, :investigation_type, :general)
        data_sources = Map.get(context, :data_sources, [])

        case investigation_type do
          :email_breach when length(data_sources) > 3 -> 0.8
          :domain_intelligence -> 0.7
          :ip_analysis -> 0.6
          _ -> 0.5
        end

      :nabla ->
        # Novel algorithms or optimization approaches
        algorithm = Map.get(context, :algorithm, "unknown")

        if String.contains?(algorithm, ["genetic", "neural", "quantum"]) do
          0.8
        else
          0.5
        end

      :catch ->
        # Novel detection methods or threat patterns
        detection_method = Map.get(context, :detection_method, "heuristic")

        case detection_method do
          "ml_enhanced" -> 0.9
          "behavioral_analysis" -> 0.8
          "signature_based" -> 0.4
          _ -> 0.5
        end

      :societies ->
        # Novel coordination or consensus mechanisms
        coordination_type = Map.get(context, :coordination_type, :consensus)
        consensus_mechanism = Map.get(context, :consensus_mechanism, :majority)

        case {coordination_type, consensus_mechanism} do
          {:distributed, :byzantine} -> 0.9
          {:hierarchical, :weighted} -> 0.7
          {:flat, :unanimous} -> 0.6
          _ -> 0.5
        end

      _ ->
        base_novelty
    end

    # Agent specialization novelty
    agent_novelty = if String.contains?(agent_id, ["specialist", "commander", "supreme"]) do
      0.7  # Specialized agents bring more novelty
    else
      0.5  # General agents less novel
    end

    # Context complexity novelty (more complex = potentially more novel)
    complexity_novelty = min(1.0, map_size(context) / 8.0)

    # Weighted novelty score
    novelty_score = (
      0.5 * domain_novelty +
      0.3 * agent_novelty +
      0.2 * complexity_novelty
    )

    {:ok, min(1.0, novelty_score)}
  end

  # Domain-specific reliability evaluation helpers

  defp evaluate_osint_source_reliability(context) do
    data_sources = Map.get(context, :data_sources, [])
    confidence_threshold = Map.get(context, :confidence_threshold, 0.7)

    # Well-known reliable sources
    reliable_sources = ["haveibeenpwned", "shodan", "virustotal", "censys"]

    reliable_count = Enum.count(data_sources, fn source ->
      Enum.any?(reliable_sources, &String.contains?(source, &1))
    end)

    source_reliability = case {length(data_sources), reliable_count} do
      {0, _} -> 0.3
      {total, reliable} -> min(1.0, reliable / total + 0.3)
    end

    # Confidence threshold factor
    threshold_factor = confidence_threshold

    (source_reliability + threshold_factor) / 2.0
  end

  defp evaluate_nabla_convergence(context) do
    algorithm = Map.get(context, :algorithm, "unknown")
    convergence_criteria = Map.get(context, :convergence_criteria, %{})

    # Algorithm reliability
    algorithm_reliability = case algorithm do
      "gradient_descent" -> 0.8
      "newton_method" -> 0.9
      "genetic_algorithm" -> 0.7
      "simulated_annealing" -> 0.6
      _ -> 0.5
    end

    # Convergence criteria quality
    criteria_quality = if map_size(convergence_criteria) > 2 do
      0.8
    else
      0.5
    end

    (algorithm_reliability + criteria_quality) / 2.0
  end

  defp evaluate_catch_detection_quality(context) do
    detection_method = Map.get(context, :detection_method, "heuristic")
    severity_level = Map.get(context, :severity_level, :medium)
    indicators = Map.get(context, :indicators, [])

    # Detection method quality
    method_quality = case detection_method do
      "ml_enhanced" -> 0.9
      "behavioral_analysis" -> 0.8
      "signature_based" -> 0.7
      "heuristic" -> 0.6
      _ -> 0.5
    end

    # Severity-based reliability
    severity_factor = case severity_level do
      :critical -> 0.9
      :high -> 0.8
      :medium -> 0.7
      :low -> 0.6
      _ -> 0.5
    end

    # Indicator richness
    indicator_factor = min(1.0, length(indicators) / 5.0 + 0.3)

    (method_quality + severity_factor + indicator_factor) / 3.0
  end

  defp evaluate_societies_consensus(context) do
    consensus_mechanism = Map.get(context, :consensus_mechanism, :majority)
    agent_count = Map.get(context, :agent_count, 1)
    coordination_type = Map.get(context, :coordination_type, :consensus)

    # Consensus mechanism quality
    mechanism_quality = case consensus_mechanism do
      :byzantine -> 0.9
      :weighted -> 0.8
      :unanimous -> 0.7
      :majority -> 0.6
      _ -> 0.5
    end

    # Agent count factor (more agents = more reliable consensus)
    count_factor = min(1.0, agent_count / 10.0 + 0.3)

    # Coordination type factor
    coordination_factor = case coordination_type do
      :distributed -> 0.9
      :hierarchical -> 0.8
      :flat -> 0.7
      _ -> 0.6
    end

    (mechanism_quality + count_factor + coordination_factor) / 3.0
  end

  defp classify_fitness(fitness_score) when fitness_score >= @exceptional_threshold, do: :exceptional
  defp classify_fitness(fitness_score) when fitness_score >= @persistence_threshold, do: :excellent
  defp classify_fitness(fitness_score) when fitness_score >= @propagation_threshold, do: :good
  defp classify_fitness(fitness_score) when fitness_score >= 0.5, do: :acceptable
  defp classify_fitness(_), do: :poor

  defp calculate_fitness_trend(scores) do
    n = length(scores)
    indexed_scores = Enum.with_index(scores, 1)

    # Calculate means
    x_mean = (n + 1) / 2.0
    y_mean = Enum.sum(scores) / n

    # Calculate slope using least squares
    numerator = Enum.reduce(indexed_scores, 0, fn {y, x}, acc ->
      acc + (x - x_mean) * (y - y_mean)
    end)

    denominator = Enum.reduce(1..n, 0, fn x, acc ->
      acc + (x - x_mean) * (x - x_mean)
    end)

    slope = if denominator != 0, do: numerator / denominator, else: 0.0

    # Calculate stability (inverse of variance)
    variance = Enum.reduce(scores, 0, fn score, acc ->
      acc + (score - y_mean) * (score - y_mean)
    end) / n

    stability = max(0.0, 1.0 - variance)

    {slope, stability}
  end

  defp classify_trend(slope) when slope > 0.05, do: :improving
  defp classify_trend(slope) when slope < -0.05, do: :declining
  defp classify_trend(_), do: :stable

  defp recommend_based_on_trend(slope, stability) do
    cond do
      slope > 0.05 and stability > 0.7 -> :promote_pattern
      slope > 0.02 and stability > 0.8 -> :monitor_closely
      slope < -0.05 and stability > 0.6 -> :investigate_decline
      stability < 0.3 -> :pattern_unstable
      true -> :continue_monitoring
    end
  end
end

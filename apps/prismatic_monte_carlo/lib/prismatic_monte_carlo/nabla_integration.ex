defmodule PrismaticMonteCarlo.NablaIntegration do
  @moduledoc """
  # Monte Carlo Integration with NABLA-Infinity Epistemic Architecture

  Deep integration between Monte Carlo simulation and the NABLA-Infinity 14-level
  cognitive processing hierarchy. Provides statistical foundation for epistemic
  reasoning, uncertainty quantification, and belief management.

  ## NABLA-Infinity Level Mappings

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    NABLA-INFINITY ↔ MONTE CARLO MAPPING                     │
  ├─────────┬───────────────────────────┬───────────────────────────────────────┤
  │ Level   │ NABLA Function            │ Monte Carlo Application               │
  ├─────────┼───────────────────────────┼───────────────────────────────────────┤
  │ 0       │ Raw Perception            │ Signal noise modeling                 │
  │ 1       │ Belief Formation          │ Prior distribution estimation         │
  │ 2       │ Uncertainty Quantification│ Confidence interval calculation       │
  │ 3       │ Counterfactual Reasoning  │ Alternative scenario simulation       │
  │ 4       │ Contradiction Detection   │ Consistency probability testing       │
  │ 5       │ Belief Revision           │ Posterior convergence validation      │
  │ 6       │ Meta-Cognition            │ Self-model uncertainty estimation     │
  │ 7       │ Paradox Mapping           │ Contradiction probability estimation  │
  │ 8       │ Value Alignment           │ Decision utility simulation           │
  │ 9       │ Identity Integration      │ Coherence probability testing         │
  │ 10      │ Belief Decomposition      │ Crisis scenario modeling              │
  │ 11-13   │ Reserved                  │ Future expansion                      │
  │ ∞       │ Recursive Convergence     │ Fixed-point convergence detection     │
  └─────────┴───────────────────────────┴───────────────────────────────────────┘
  ```

  ## Key Integration Points

  1. **Uncertainty Quantification (Level 2)**: Monte Carlo provides confidence
     intervals and error bounds for epistemic state assessments.

  2. **Counterfactual Analysis (Level 3)**: Simulates alternative scenarios to
     evaluate hypothesis robustness under different conditions.

  3. **Belief Revision (Level 5)**: Validates that Bayesian updates converge
     to stable posteriors through statistical testing.

  4. **Paradox Mapping (Level 7)**: Estimates probability of contradictions
     and paradox emergence in belief networks.

  5. **Recursive Convergence (Level ∞)**: Detects fixed-point convergence for
     self-referential epistemic processes.

  ## Usage

      alias PrismaticMonteCarlo.NablaIntegration

      # Quantify uncertainty for epistemic state
      {:ok, result} = NablaIntegration.quantify_uncertainty(epistemic_state)

      # Simulate counterfactual scenarios
      {:ok, scenarios} = NablaIntegration.counterfactual_analysis(
        belief,
        %{alternative_evidence: [...]}
      )

      # Test belief revision convergence
      {:ok, result} = NablaIntegration.belief_revision_convergence(
        prior,
        evidence_stream
      )
  """

  alias PrismaticMonteCarlo

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Epistemic state structure"
  @type epistemic_state :: %{
          beliefs: map(),
          contradictions: [map()],
          uncertainties: map(),
          level: non_neg_integer()
        }

  @typedoc "Belief structure"
  @type belief :: %{
          subject: String.t(),
          predicate: String.t(),
          confidence: float(),
          evidence: [map()]
        }

  @typedoc "Nabla verification result"
  @type nabla_result :: %{
          level: non_neg_integer(),
          status: :passed | :failed | :inconclusive,
          monte_carlo_confidence: float(),
          statistics: map(),
          recommendations: [String.t()]
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_iterations 10_000
  @convergence_threshold 0.01
  @min_confidence 0.5

  # ===========================================================================
  # Level 2: Uncertainty Quantification
  # ===========================================================================

  @doc """
  Quantifies uncertainty in an epistemic state using Monte Carlo methods.

  Computes confidence intervals, entropy estimates, and uncertainty bounds
  for all beliefs in the epistemic state.

  ## Parameters

  - `epistemic_state` - Current epistemic state from NABLA processing
  - `opts` - Quantification options

  ## Returns

  Detailed uncertainty analysis with confidence bounds.

  ## Examples

      {:ok, result} = NablaIntegration.quantify_uncertainty(%{
        beliefs: %{
          "claim_1" => %{confidence: 0.8, evidence_count: 5},
          "claim_2" => %{confidence: 0.6, evidence_count: 3}
        }
      })
  """
  @spec quantify_uncertainty(epistemic_state(), keyword()) :: {:ok, nabla_result()}
  @doc """
  Executes quantify uncertainty.

    iex> PrismaticMonteCarlo.NablaIntegration.quantify_uncertainty(%{}, arg_1)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.quantify_uncertainty(%{}, arg_2)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.quantify_uncertainty(%{}, arg_3)
    result
  """
  def quantify_uncertainty(epistemic_state, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    beliefs = Map.get(epistemic_state, :beliefs, %{})

    # Simulate uncertainty for each belief
    belief_uncertainties =
      Enum.map(beliefs, fn {key, belief} ->
        confidence = Map.get(belief, :confidence, 0.5)
        evidence_count = Map.get(belief, :evidence_count, 1)

        # Use Beta distribution to model confidence uncertainty
        # More evidence = tighter bounds
        alpha = confidence * evidence_count + 1
        beta_param = (1 - confidence) * evidence_count + 1

        samples = PrismaticMonteCarlo.sample_n(:beta, iterations, alpha: alpha, beta: beta_param)
        stats = PrismaticMonteCarlo.compute_statistics(samples)

        {key,
         %{
           point_estimate: confidence,
           mean: stats.mean,
           std_dev: stats.std_dev,
           confidence_interval_95: stats.confidence_interval_95,
           effective_sample_size: evidence_count,
           entropy_estimate: estimate_entropy(samples)
         }}
      end)
      |> Map.new()

    # Compute aggregate uncertainty
    all_confidences = Enum.map(belief_uncertainties, fn {_, u} -> u.mean end)
    aggregate_stats = PrismaticMonteCarlo.compute_statistics(all_confidences)

    status =
      cond do
        aggregate_stats.mean >= 0.7 and aggregate_stats.std_dev < 0.15 -> :passed
        aggregate_stats.mean >= @min_confidence -> :inconclusive
        true -> :failed
      end

    {:ok,
     %{
       level: 2,
       status: status,
       monte_carlo_confidence: aggregate_stats.mean,
       statistics: %{
         belief_uncertainties: belief_uncertainties,
         aggregate: %{
           mean_confidence: aggregate_stats.mean,
           confidence_variance: aggregate_stats.variance,
           total_entropy:
             Enum.sum(Enum.map(belief_uncertainties, fn {_, u} -> u.entropy_estimate end))
         },
         iterations: iterations
       },
       recommendations: generate_uncertainty_recommendations(belief_uncertainties, status)
     }}
  end

  # ===========================================================================
  # Level 3: Counterfactual Reasoning
  # ===========================================================================

  @doc """
  Performs Monte Carlo counterfactual analysis for a belief.

  Simulates alternative scenarios where different evidence or conditions
  existed to evaluate belief robustness.

  ## Parameters

  - `belief` - The belief to analyze
  - `alternative_scenarios` - Map of alternative conditions to simulate
  - `opts` - Analysis options

  ## Examples

      {:ok, result} = NablaIntegration.counterfactual_analysis(
        %{subject: "entity_match", confidence: 0.8},
        %{
          without_social_media: %{evidence_weight: 0.3},
          with_additional_document: %{evidence_weight: 0.9}
        }
      )
  """
  @spec counterfactual_analysis(belief(), map(), keyword()) :: {:ok, nabla_result()}
  @doc """
  Executes counterfactual analysis.

    iex> PrismaticMonteCarlo.NablaIntegration.counterfactual_analysis(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.counterfactual_analysis(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.counterfactual_analysis(arg_3, arg_3, arg_3)
    result
  """
  def counterfactual_analysis(belief, alternative_scenarios, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    base_confidence = Map.get(belief, :confidence, 0.5)

    # Simulate each alternative scenario
    scenario_results =
      Enum.map(alternative_scenarios, fn {scenario_name, scenario_params} ->
        evidence_weight = Map.get(scenario_params, :evidence_weight, 0.5)

        # Simulate how belief would change under alternative evidence
        simulation_fn = fn _i, _params ->
          # Add noise to represent epistemic uncertainty
          noise = PrismaticMonteCarlo.sample(:normal, mean: 0, std: 0.1)
          # Bayesian-like update simulation
          updated = base_confidence * (1 - 0.3) + evidence_weight * 0.3 + noise
          max(0, min(1, updated))
        end

        {:ok, result} = PrismaticMonteCarlo.simulate(simulation_fn, %{}, iterations: iterations)

        {scenario_name,
         %{
           mean_confidence: result.statistics.mean,
           confidence_interval: result.statistics.confidence_interval_95,
           change_from_base: result.statistics.mean - base_confidence,
           variance: result.statistics.variance
         }}
      end)
      |> Map.new()

    # Compute robustness score
    changes = Enum.map(scenario_results, fn {_, r} -> abs(r.change_from_base) end)
    avg_change = if changes == [], do: 0, else: Enum.sum(changes) / length(changes)
    robustness = 1 - min(1, avg_change * 2)

    status =
      cond do
        robustness >= 0.7 -> :passed
        robustness >= 0.5 -> :inconclusive
        true -> :failed
      end

    {:ok,
     %{
       level: 3,
       status: status,
       monte_carlo_confidence: robustness,
       statistics: %{
         base_confidence: base_confidence,
         scenario_results: scenario_results,
         robustness_score: robustness,
         average_sensitivity: avg_change,
         scenarios_tested: map_size(alternative_scenarios)
       },
       recommendations: generate_counterfactual_recommendations(robustness, scenario_results)
     }}
  end

  # ===========================================================================
  # Level 5: Belief Revision Convergence
  # ===========================================================================

  @doc """
  Tests that belief revision converges to a stable posterior.

  Uses Monte Carlo methods to verify that Bayesian updates on an evidence
  stream converge to a stable belief state.

  ## Parameters

  - `prior` - Initial belief distribution
  - `evidence_stream` - List of evidence items to process
  - `opts` - Convergence options

  ## Examples

      {:ok, result} = NablaIntegration.belief_revision_convergence(
        %{distribution: :beta, alpha: 2, beta: 2},
        [
          %{type: :supporting, strength: 0.8},
          %{type: :contradicting, strength: 0.3},
          %{type: :supporting, strength: 0.7}
        ]
      )
  """
  @spec belief_revision_convergence(map(), [map()], keyword()) :: {:ok, nabla_result()}
  @doc """
  Executes belief revision convergence.

    iex> PrismaticMonteCarlo.NablaIntegration.belief_revision_convergence(arg_1, "id_1", arg_1)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.belief_revision_convergence(arg_2, "id_2", arg_2)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.belief_revision_convergence(arg_3, "id_3", arg_3)
    result
  """
  def belief_revision_convergence(prior, evidence_stream, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    threshold = Keyword.get(opts, :threshold, @convergence_threshold)

    # Initial parameters from prior
    alpha = Map.get(prior, :alpha, 2.0)
    beta_param = Map.get(prior, :beta, 2.0)

    # Simulate belief revision process
    simulation_fn = fn _i, params ->
      # Start with prior
      current_alpha = params.alpha
      current_beta = params.beta

      # Process evidence stream with Bayesian updates
      {final_alpha, final_beta} =
        Enum.reduce(evidence_stream, {current_alpha, current_beta}, fn evidence, {a, b} ->
          strength = Map.get(evidence, :strength, 0.5)
          noise = PrismaticMonteCarlo.sample(:normal, mean: 0, std: 0.05)

          case Map.get(evidence, :type, :neutral) do
            :supporting ->
              {a + (strength + noise) * 2, b + (1 - strength + noise) * 0.5}

            :contradicting ->
              {a + (1 - strength + noise) * 0.5, b + (strength + noise) * 2}

            _ ->
              {a, b}
          end
        end)

      # Sample from final posterior
      PrismaticMonteCarlo.sample(:beta, alpha: max(1, final_alpha), beta: max(1, final_beta))
    end

    {:ok, result} =
      PrismaticMonteCarlo.simulate_until_converged(
        simulation_fn,
        %{alpha: alpha, beta: beta_param},
        convergence_threshold: threshold,
        min_iterations: 1000,
        max_iterations: iterations
      )

    status = if result.converged, do: :passed, else: :failed

    {:ok,
     %{
       level: 5,
       status: status,
       monte_carlo_confidence: if(result.converged, do: 0.95, else: 0.0),
       statistics: %{
         converged: result.converged,
         iterations_to_converge: result.iterations,
         posterior_mean: result.statistics.mean,
         posterior_std: result.statistics.std_dev,
         prior_alpha: alpha,
         prior_beta: beta_param,
         evidence_count: length(evidence_stream)
       },
       recommendations: generate_convergence_recommendations(result.converged, result)
     }}
  end

  # ===========================================================================
  # Level 7: Paradox Probability Estimation
  # ===========================================================================

  @doc """
  Estimates the probability of paradox or contradiction in belief networks.

  Uses Monte Carlo methods to sample possible belief configurations and
  detect potential contradictions.

  ## Parameters

  - `beliefs` - List of beliefs with their relationships
  - `constraints` - Logical constraints between beliefs
  - `opts` - Estimation options

  ## Examples

      {:ok, result} = NablaIntegration.paradox_probability(
        [
          %{id: "A", confidence: 0.8},
          %{id: "B", confidence: 0.7},
          %{id: "C", confidence: 0.6}
        ],
        [
          %{type: :implication, from: "A", to: "B"},
          %{type: :contradiction, between: ["B", "C"]}
        ]
      )
  """
  @spec paradox_probability([map()], [map()], keyword()) :: {:ok, nabla_result()}
  @doc """
  Executes paradox probability.

    iex> PrismaticMonteCarlo.NablaIntegration.paradox_probability(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.paradox_probability(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.paradox_probability(arg_3, arg_3, arg_3)
    result
  """
  def paradox_probability(beliefs, constraints, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    # Build belief map for quick lookup
    belief_map = Map.new(beliefs, fn b -> {b.id, b} end)

    # Simulate belief configurations
    contradiction_count =
      Enum.reduce(1..iterations, 0, fn _i, count ->
        # Sample belief states based on confidence
        sampled_states =
          Map.new(beliefs, fn b ->
            # Use Bernoulli sampling based on confidence
            state = PrismaticMonteCarlo.sample(:bernoulli, p: Map.get(b, :confidence, 0.5))
            {b.id, state == 1.0}
          end)

        # Check constraints
        has_contradiction =
          Enum.any?(constraints, fn constraint ->
            check_constraint_violation(constraint, sampled_states, belief_map)
          end)

        if has_contradiction, do: count + 1, else: count
      end)

    paradox_prob = contradiction_count / iterations
    {ci_lower, ci_upper} = wilson_ci(contradiction_count, iterations)

    status =
      cond do
        ci_upper < 0.05 -> :passed
        ci_lower > 0.2 -> :failed
        true -> :inconclusive
      end

    {:ok,
     %{
       level: 7,
       status: status,
       monte_carlo_confidence: 1 - paradox_prob,
       statistics: %{
         paradox_probability: paradox_prob,
         confidence_interval: {ci_lower, ci_upper},
         contradiction_count: contradiction_count,
         total_samples: iterations,
         constraints_checked: length(constraints),
         beliefs_evaluated: length(beliefs)
       },
       recommendations: generate_paradox_recommendations(paradox_prob, constraints)
     }}
  end

  # ===========================================================================
  # Level ∞: Recursive Convergence Detection
  # ===========================================================================

  @doc """
  Detects fixed-point convergence for self-referential epistemic processes.

  Used for infinite recursion handling in NABLA's Level ∞ processing.

  ## Parameters

  - `recursive_fn` - Self-referential function `(state, depth) -> new_state`
  - `initial_state` - Starting state
  - `opts` - Detection options

  ## Examples

      {:ok, result} = NablaIntegration.recursive_convergence(
        fn state, _depth ->
          # Self-referential update
          %{state | confidence: state.confidence * 0.95 + 0.05}
        end,
        %{confidence: 0.5}
      )
  """
  @spec recursive_convergence((map(), non_neg_integer() -> map()), map(), keyword()) ::
          {:ok, nabla_result()}
  def recursive_convergence(recursive_fn, initial_state, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 1000)
    threshold = Keyword.get(opts, :threshold, @convergence_threshold)

    # Run recursive process until convergence or max depth
    {final_state, converged, depth} =
      run_recursive_convergence(recursive_fn, initial_state, 0, nil, max_depth, threshold)

    # Extract numeric value for statistics
    confidence =
      cond do
        is_map(final_state) and Map.has_key?(final_state, :confidence) ->
          final_state.confidence

        is_number(final_state) ->
          final_state

        true ->
          0.5
      end

    status =
      cond do
        converged and depth < max_depth * 0.5 -> :passed
        converged -> :inconclusive
        true -> :failed
      end

    {:ok,
     %{
       level: :infinity,
       status: status,
       monte_carlo_confidence: if(converged, do: 0.95, else: 0.0),
       statistics: %{
         converged: converged,
         depth_reached: depth,
         max_depth: max_depth,
         final_confidence: confidence,
         convergence_threshold: threshold
       },
       recommendations: generate_recursion_recommendations(converged, depth, max_depth)
     }}
  end

  # ===========================================================================
  # Full NABLA Verification Pipeline
  # ===========================================================================

  @doc """
  Runs complete Monte Carlo verification across all relevant NABLA levels.

  Comprehensive verification combining uncertainty quantification, counterfactual
  analysis, convergence testing, and paradox detection.

  ## Parameters

  - `epistemic_state` - Full epistemic state to verify
  - `opts` - Verification options

  ## Returns

  Complete verification report with per-level results and aggregate assessment.
  """
  @spec full_nabla_verification(epistemic_state(), keyword()) :: {:ok, map()}
  @doc """
  Executes full nabla verification.

    iex> PrismaticMonteCarlo.NablaIntegration.full_nabla_verification(%{}, arg_1)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.full_nabla_verification(%{}, arg_2)
    result

    iex> PrismaticMonteCarlo.NablaIntegration.full_nabla_verification(%{}, arg_3)
    result
  """
  def full_nabla_verification(epistemic_state, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, div(@default_iterations, 4))

    start_time = System.monotonic_time(:millisecond)

    # Level 2: Uncertainty Quantification
    {:ok, uncertainty_result} = quantify_uncertainty(epistemic_state, iterations: iterations)

    # Level 3: Counterfactual (if beliefs exist)
    counterfactual_result =
      case Map.get(epistemic_state, :beliefs, %{}) do
        beliefs when map_size(beliefs) > 0 ->
          {_key, first_belief} = Enum.at(beliefs, 0)

          {:ok, result} =
            counterfactual_analysis(
              first_belief,
              %{
                reduced_evidence: %{evidence_weight: 0.3},
                increased_evidence: %{evidence_weight: 0.9}
              },
              iterations: iterations
            )

          result

        _ ->
          %{level: 3, status: :skipped}
      end

    # Level 5: Belief Revision
    revision_result =
      case Map.get(epistemic_state, :evidence_stream) do
        [_ | _] = stream ->
          {:ok, result} =
            belief_revision_convergence(
              %{alpha: 2, beta: 2},
              stream,
              iterations: iterations
            )

          result

        _ ->
          %{level: 5, status: :skipped}
      end

    # Level 7: Paradox Detection
    paradox_result =
      case {Map.get(epistemic_state, :beliefs, %{}), Map.get(epistemic_state, :constraints, [])} do
        {beliefs, constraints} when map_size(beliefs) > 0 ->
          belief_list =
            Enum.map(beliefs, fn {k, v} ->
              %{id: k, confidence: Map.get(v, :confidence, 0.5)}
            end)

          {:ok, result} = paradox_probability(belief_list, constraints, iterations: iterations)
          result

        _ ->
          %{level: 7, status: :skipped}
      end

    end_time = System.monotonic_time(:millisecond)

    # Aggregate results
    results = [uncertainty_result, counterfactual_result, revision_result, paradox_result]

    passed_count =
      Enum.count(results, fn r ->
        Map.get(r, :status) in [:passed, :skipped]
      end)

    failed_count = Enum.count(results, fn r -> Map.get(r, :status) == :failed end)

    overall_status =
      cond do
        failed_count > 1 -> :failed
        failed_count == 1 -> :inconclusive
        passed_count >= 3 -> :passed
        true -> :inconclusive
      end

    {:ok,
     %{
       overall_status: overall_status,
       levels_verified: 4,
       levels_passed: passed_count,
       levels_failed: failed_count,
       execution_time_ms: end_time - start_time,
       level_results: %{
         level_2_uncertainty: uncertainty_result,
         level_3_counterfactual: counterfactual_result,
         level_5_revision: revision_result,
         level_7_paradox: paradox_result
       },
       aggregate_confidence:
         Enum.sum(Enum.map(results, fn r -> Map.get(r, :monte_carlo_confidence, 0) end)) /
           max(1, length(results))
     }}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp estimate_entropy(samples) do
    # Simplified entropy estimation using histogram
    bins = PrismaticMonteCarlo.histogram(samples, 20)
    n = length(samples)

    -Enum.reduce(bins, 0.0, fn bin, acc ->
      p = bin.count / n

      if p > 0 do
        acc + p * :math.log2(p)
      else
        acc
      end
    end)
  end

  defp wilson_ci(successes, total, confidence \\ 0.95) do
    if total == 0 do
      {0.0, 1.0}
    else
      z = if confidence >= 0.99, do: 2.576, else: 1.96
      p = successes / total
      denominator = 1 + z * z / total
      centre = (p + z * z / (2 * total)) / denominator

      width =
        z * :math.sqrt(p * (1 - p) / total + z * z / (4 * total * total)) /
          denominator

      {Float.round(max(0.0, centre - width), 4), Float.round(min(1.0, centre + width), 4)}
    end
  end

  defp check_constraint_violation(constraint, sampled_states, _belief_map) do
    case Map.get(constraint, :type) do
      :implication ->
        from_state = Map.get(sampled_states, constraint.from, false)
        to_state = Map.get(sampled_states, constraint.to, false)
        # A -> B violated when A is true but B is false
        from_state and not to_state

      :contradiction ->
        [b1, b2] = Map.get(constraint, :between, ["", ""])
        # Both being true is a contradiction
        Map.get(sampled_states, b1, false) and Map.get(sampled_states, b2, false)

      :equivalence ->
        [b1, b2] = Map.get(constraint, :between, ["", ""])
        # Must have same state
        Map.get(sampled_states, b1, false) != Map.get(sampled_states, b2, false)

      _ ->
        false
    end
  end

  defp run_recursive_convergence(_fn, state, depth, _prev_state, max_depth, _threshold)
       when depth >= max_depth do
    {state, false, depth}
  end

  defp run_recursive_convergence(recursive_fn, state, depth, prev_state, max_depth, threshold) do
    new_state = recursive_fn.(state, depth)

    # Check convergence
    converged =
      if prev_state != nil do
        diff = state_difference(new_state, prev_state)
        diff < threshold
      else
        false
      end

    if converged do
      {new_state, true, depth}
    else
      run_recursive_convergence(recursive_fn, new_state, depth + 1, state, max_depth, threshold)
    end
  end

  defp state_difference(state1, state2) when is_map(state1) and is_map(state2) do
    keys = MapSet.union(MapSet.new(Map.keys(state1)), MapSet.new(Map.keys(state2)))

    diffs =
      Enum.map(keys, fn k ->
        v1 = Map.get(state1, k, 0)
        v2 = Map.get(state2, k, 0)

        if is_number(v1) and is_number(v2) do
          abs(v1 - v2)
        else
          0
        end
      end)

    if diffs == [], do: 0, else: Enum.sum(diffs) / length(diffs)
  end

  defp state_difference(state1, state2) when is_number(state1) and is_number(state2) do
    abs(state1 - state2)
  end

  defp state_difference(_, _), do: 1.0

  # Recommendation generators
  defp generate_uncertainty_recommendations(uncertainties, status) do
    recs = []

    recs =
      if status == :failed do
        ["Collect more evidence to reduce uncertainty" | recs]
      else
        recs
      end

    high_uncertainty =
      Enum.filter(uncertainties, fn {_, u} ->
        Map.get(u, :std_dev, 0) > 0.2
      end)

    recs =
      if high_uncertainty != [] do
        keys = Enum.map(high_uncertainty, fn {k, _} -> k end) |> Enum.take(3)
        ["High uncertainty in beliefs: #{inspect(keys)}" | recs]
      else
        recs
      end

    Enum.reverse(recs)
  end

  defp generate_counterfactual_recommendations(robustness, _scenario_results) do
    cond do
      robustness >= 0.8 ->
        ["Belief is highly robust to alternative scenarios"]

      robustness >= 0.5 ->
        ["Consider gathering additional corroborating evidence", "Review high-impact scenarios"]

      true ->
        [
          "Belief is fragile - highly sensitive to alternative evidence",
          "Recommend multi-source verification",
          "Consider reducing confidence score"
        ]
    end
  end

  defp generate_convergence_recommendations(converged, result) do
    if converged do
      ["Belief revision converges successfully in #{result.iterations} iterations"]
    else
      [
        "Belief revision did not converge - possible oscillation",
        "Check for conflicting evidence sources",
        "Consider increasing evidence weight for consistent sources"
      ]
    end
  end

  defp generate_paradox_recommendations(prob, constraints) do
    cond do
      prob < 0.05 ->
        ["Low paradox probability - belief network is consistent"]

      prob < 0.2 ->
        [
          "Moderate paradox probability detected",
          "Review constraints: #{length(constraints)} rules",
          "Consider adding disambiguation evidence"
        ]

      true ->
        [
          "High paradox probability - belief network may be inconsistent",
          "Recommend belief decomposition (Level 10)",
          "Identify and resolve contradictory evidence sources"
        ]
    end
  end

  defp generate_recursion_recommendations(converged, depth, max_depth) do
    cond do
      converged and depth < max_depth * 0.3 ->
        ["Fast convergence achieved at depth #{depth}"]

      converged ->
        [
          "Convergence achieved but required #{depth} iterations",
          "Consider simplifying recursive structure"
        ]

      true ->
        [
          "Failed to converge within #{max_depth} iterations",
          "Possible infinite recursion detected",
          "Apply convergence forcing or depth limiting"
        ]
    end
  end
end

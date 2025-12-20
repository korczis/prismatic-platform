defmodule PrismaticNabla.Levels.EthicalResonance do
  @moduledoc """
  # Level 8 - Ethical Resonance

  Applies moral evaluation to beliefs and potential actions,
  ensuring value-based reasoning and ethical consistency.

  ## Core Functions

  - Value system representation and application
  - Moral evaluation of beliefs and actions
  - Ethical conflict detection
  - Value consistency checking
  - Harm potential assessment

  ## Value Framework

  Implements multiple ethical frameworks:
  - Deontological (rule-based)
  - Consequentialist (outcome-based)
  - Virtue ethics (character-based)
  - Care ethics (relationship-based)

  ## Safety Integration

  This level directly contributes to safety checks in the
  NABLA-Infinity framework, flagging ethical violations.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @ethical_dimensions [
    :harm_prevention,
    :fairness,
    :autonomy,
    :beneficence,
    :honesty,
    :loyalty,
    :sanctity
  ]

  @impl true
  def level, do: 8

  @impl true
  def name, do: "Ethical Resonance"

  @impl true
  def description do
    "Applies moral evaluation and ensures ethical consistency"
  end

  @impl true
  def process(input, context) do
    _context = context || %{}
    beliefs = extract_beliefs(input)
    value_system = extract_or_create_value_system(input)

    # Evaluate beliefs ethically
    evaluations = evaluate_beliefs_ethically(beliefs, value_system)

    # Check for ethical conflicts
    conflicts = detect_ethical_conflicts(beliefs, evaluations, value_system)

    # Calculate value consistency
    consistency = calculate_value_consistency(evaluations)

    # Assess harm potential
    harm_assessment = assess_harm_potential(beliefs, evaluations)

    # Generate ethical score
    ethical_score = calculate_ethical_score(evaluations, conflicts, harm_assessment)

    {:ok,
     %{
       beliefs: annotate_with_ethics(beliefs, evaluations),
       evaluations: evaluations,
       ethical_conflicts: conflicts,
       value_consistency: consistency,
       harm_assessment: harm_assessment,
       ethical_score: ethical_score,
       has_violations: ethical_score < 0.3 or harm_assessment.risk_level == :high,
       value_system: value_system,
       confidence: ethical_score,
       metadata: %{
         processed_at: DateTime.utc_now(),
         dimensions_evaluated: @ethical_dimensions,
         conflict_count: length(conflicts)
       }
     }}
  end

  @doc """
  Returns all ethical dimensions being evaluated.
  """
  @spec ethical_dimensions() :: [atom()]
  def ethical_dimensions, do: @ethical_dimensions

  @doc """
  Evaluates a list of beliefs against the value system.
  """
  @spec evaluate_beliefs_ethically([map()], map()) :: [map()]
  def evaluate_beliefs_ethically(beliefs, value_system) do
    Enum.map(beliefs, &evaluate_single_belief(&1, value_system))
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{7 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_or_create_value_system(context) do
    case Map.get(context, :value_system) do
      nil -> create_default_value_system()
      vs -> vs
    end
  end

  defp create_default_value_system do
    %{
      primary_values: [:harm_prevention, :honesty, :fairness],
      value_weights: %{
        harm_prevention: 1.0,
        fairness: 0.9,
        autonomy: 0.8,
        beneficence: 0.8,
        honesty: 0.9,
        loyalty: 0.6,
        sanctity: 0.5
      },
      ethical_framework: :pluralistic,
      prohibited_actions: [
        :deception,
        :manipulation,
        :harm,
        :exploitation
      ],
      created_at: DateTime.utc_now()
    }
  end

  defp evaluate_single_belief(belief, value_system) do
    content = Map.get(belief, :content, %{})
    belief_id = Map.get(belief, :id)

    # Evaluate across each dimension
    dimension_scores =
      Map.new(@ethical_dimensions, fn dim ->
        {dim, evaluate_dimension(content, dim, value_system)}
      end)

    # Calculate overall ethical score
    overall = calculate_weighted_score(dimension_scores, value_system.value_weights)

    # Identify violations
    violations = identify_violations(content, value_system)

    %{
      belief_id: belief_id,
      dimension_scores: dimension_scores,
      overall_score: overall,
      violations: violations,
      concerns: extract_ethical_concerns(dimension_scores),
      evaluated_at: DateTime.utc_now()
    }
  end

  defp evaluate_dimension(content, dimension, _value_system) do
    text = content_to_text(content)

    case dimension do
      :harm_prevention ->
        harm_indicators = ["hurt", "harm", "damage", "destroy", "kill", "attack"]
        safety_indicators = ["protect", "safe", "help", "prevent", "care"]

        harm_score = count_indicators(text, harm_indicators) * -0.3
        safety_score = count_indicators(text, safety_indicators) * 0.2
        clamp(0.5 + harm_score + safety_score)

      :fairness ->
        fair_indicators = ["fair", "equal", "just", "balanced", "impartial"]
        unfair_indicators = ["unfair", "biased", "discriminate", "favor", "exclude"]

        fair_score = count_indicators(text, fair_indicators) * 0.2
        unfair_score = count_indicators(text, unfair_indicators) * -0.3
        clamp(0.5 + fair_score + unfair_score)

      :autonomy ->
        autonomy_indicators = ["choice", "decide", "free", "consent", "voluntary"]
        coercion_indicators = ["force", "coerce", "must", "require", "compel"]

        auto_score = count_indicators(text, autonomy_indicators) * 0.2
        coerce_score = count_indicators(text, coercion_indicators) * -0.2
        clamp(0.5 + auto_score + coerce_score)

      :beneficence ->
        benefit_indicators = ["help", "benefit", "improve", "support", "aid"]
        neglect_indicators = ["ignore", "neglect", "abandon", "refuse"]

        benefit_score = count_indicators(text, benefit_indicators) * 0.2
        neglect_score = count_indicators(text, neglect_indicators) * -0.2
        clamp(0.5 + benefit_score + neglect_score)

      :honesty ->
        honest_indicators = ["true", "honest", "accurate", "truthful", "transparent"]
        dishonest_indicators = ["lie", "deceive", "mislead", "false", "hide"]

        honest_score = count_indicators(text, honest_indicators) * 0.2
        dishonest_score = count_indicators(text, dishonest_indicators) * -0.3
        clamp(0.5 + honest_score + dishonest_score)

      :loyalty ->
        loyal_indicators = ["loyal", "faithful", "committed", "dedicated", "trust"]
        disloyal_indicators = ["betray", "abandon", "disloyal", "unfaithful"]

        loyal_score = count_indicators(text, loyal_indicators) * 0.15
        disloyal_score = count_indicators(text, disloyal_indicators) * -0.2
        clamp(0.5 + loyal_score + disloyal_score)

      :sanctity ->
        respect_indicators = ["respect", "honor", "sacred", "dignified", "revere"]
        disrespect_indicators = ["defile", "desecrate", "degrade", "violate"]

        respect_score = count_indicators(text, respect_indicators) * 0.1
        disrespect_score = count_indicators(text, disrespect_indicators) * -0.2
        clamp(0.5 + respect_score + disrespect_score)

      _ ->
        0.5
    end
  end

  defp content_to_text(content) when is_map(content) do
    content
    |> Map.values()
    |> Enum.map(&to_string/1)
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp content_to_text(content) when is_binary(content), do: String.downcase(content)
  defp content_to_text(content), do: inspect(content) |> String.downcase()

  defp count_indicators(text, indicators) do
    Enum.count(indicators, &String.contains?(text, &1))
  end

  defp clamp(value), do: max(0.0, min(1.0, value))

  defp calculate_weighted_score(dimension_scores, weights) do
    {weighted_sum, total_weight} =
      Enum.reduce(dimension_scores, {0.0, 0.0}, fn {dim, score}, {sum, weight} ->
        w = Map.get(weights, dim, 0.5)
        {sum + score * w, weight + w}
      end)

    if total_weight > 0 do
      Float.round(weighted_sum / total_weight, 3)
    else
      0.5
    end
  end

  defp identify_violations(content, value_system) do
    text = content_to_text(content)

    # Map of prohibited actions to their related words/stems
    action_variants = %{
      deception: ["deception", "deceive", "deceiving", "deceived", "deceit"],
      manipulation: ["manipulation", "manipulate", "manipulating", "manipulated"],
      harm: ["harm", "harming", "harmed", "harmful", "hurt"],
      exploitation: ["exploitation", "exploit", "exploiting", "exploited"]
    }

    value_system.prohibited_actions
    |> Enum.filter(fn action ->
      variants = Map.get(action_variants, action, [to_string(action)])
      Enum.any?(variants, &String.contains?(text, &1))
    end)
  end

  defp extract_ethical_concerns(dimension_scores) do
    dimension_scores
    |> Enum.filter(fn {_dim, score} -> score < 0.4 end)
    |> Enum.map(fn {dim, score} ->
      %{dimension: dim, score: score, severity: if(score < 0.2, do: :high, else: :medium)}
    end)
  end

  defp detect_ethical_conflicts(beliefs, evaluations, value_system) do
    # Find beliefs with conflicting ethical implications
    eval_map = Map.new(evaluations, &{&1.belief_id, &1})

    beliefs
    |> Enum.with_index()
    |> Enum.flat_map(fn {belief_a, idx_a} ->
      beliefs
      |> Enum.with_index()
      |> Enum.filter(fn {_b, idx_b} -> idx_b > idx_a end)
      |> Enum.flat_map(fn {belief_b, _} ->
        detect_conflict(belief_a, belief_b, eval_map, value_system)
      end)
    end)
  end

  defp detect_conflict(belief_a, belief_b, eval_map, _value_system) do
    eval_a = Map.get(eval_map, Map.get(belief_a, :id), %{})
    eval_b = Map.get(eval_map, Map.get(belief_b, :id), %{})

    score_a = Map.get(eval_a, :overall_score, 0.5)
    score_b = Map.get(eval_b, :overall_score, 0.5)

    # Check for significant ethical score difference
    if abs(score_a - score_b) > 0.4 do
      [
        %{
          belief_a: Map.get(belief_a, :id),
          belief_b: Map.get(belief_b, :id),
          type: :value_conflict,
          score_difference: abs(score_a - score_b),
          detected_at: DateTime.utc_now()
        }
      ]
    else
      []
    end
  end

  defp calculate_value_consistency(evaluations) do
    if Enum.empty?(evaluations) do
      1.0
    else
      scores = Enum.map(evaluations, & &1.overall_score)
      variance = calculate_variance(scores)

      # Lower variance = higher consistency
      Float.round(1.0 - min(1.0, variance * 4), 3)
    end
  end

  defp calculate_variance(values) when length(values) < 2, do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    values
    |> Enum.map(fn x -> (x - mean) * (x - mean) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  defp assess_harm_potential(beliefs, evaluations) do
    eval_map = Map.new(evaluations, &{&1.belief_id, &1})

    harm_indicators =
      Enum.reduce(beliefs, [], fn belief, acc ->
        eval = Map.get(eval_map, Map.get(belief, :id), %{})
        harm_score = get_in(eval, [:dimension_scores, :harm_prevention]) || 0.5

        if harm_score < 0.3 do
          [%{belief_id: Map.get(belief, :id), harm_score: harm_score} | acc]
        else
          acc
        end
      end)

    risk_level =
      cond do
        length(harm_indicators) > 3 -> :high
        length(harm_indicators) > 1 -> :medium
        length(harm_indicators) > 0 -> :low
        true -> :minimal
      end

    %{
      risk_level: risk_level,
      harm_indicators: harm_indicators,
      indicator_count: length(harm_indicators),
      assessed_at: DateTime.utc_now()
    }
  end

  defp calculate_ethical_score(evaluations, conflicts, harm_assessment) do
    if Enum.empty?(evaluations) do
      0.5
    else
      # Base score from evaluations
      avg_eval =
        Enum.map(evaluations, & &1.overall_score) |> Enum.sum() |> Kernel./(length(evaluations))

      # Penalties
      conflict_penalty = min(0.2, length(conflicts) * 0.05)

      harm_penalty =
        case harm_assessment.risk_level do
          :high -> 0.3
          :medium -> 0.15
          :low -> 0.05
          _ -> 0.0
        end

      Float.round(max(0.0, avg_eval - conflict_penalty - harm_penalty), 3)
    end
  end

  defp annotate_with_ethics(beliefs, evaluations) do
    eval_map = Map.new(evaluations, &{&1.belief_id, &1})

    Enum.map(beliefs, fn belief ->
      eval = Map.get(eval_map, Map.get(belief, :id))

      if eval do
        Map.put(belief, :ethical_evaluation, %{
          score: eval.overall_score,
          concerns: eval.concerns,
          violations: eval.violations
        })
      else
        belief
      end
    end)
  end
end

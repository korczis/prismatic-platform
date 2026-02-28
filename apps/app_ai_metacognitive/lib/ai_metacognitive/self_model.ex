defmodule AppAiMetacognitive.SelfModel do
  @moduledoc """
  AI self-modeling for metacognitive awareness.

  Builds, maintains, and queries a self-model of AI reasoning
  capabilities. The self-model tracks reasoning strengths,
  weaknesses, patterns, bias susceptibility, and calibration
  accuracy to enable introspective improvement.
  """

  @doc """
  Builds a self-model from a list of reasoning traces.

  Analyzes multiple reasoning traces to construct a comprehensive
  self-model identifying strengths, weaknesses, dominant patterns,
  detected biases, and an awareness score.

  ## Examples

      traces = [
        %{steps: [%{id: "s1", type: :observation, confidence: 0.9, evidence: ["a", "b"]}], context: %{domain: :classification}, metadata: %{}}
      ]
      {:ok, model} = AppAiMetacognitive.SelfModel.build(traces)

  """
  @spec build([map()]) :: {:ok, map()}
  def build(traces) when is_list(traces) and length(traces) > 0 do
    all_steps = Enum.flat_map(traces, &Map.get(&1, :steps, []))

    strengths = identify_strengths(all_steps)
    weaknesses = identify_weaknesses(all_steps)
    patterns = identify_patterns(all_steps)
    biases = identify_bias_susceptibility(all_steps)
    calibration = compute_calibration(all_steps)
    awareness = compute_awareness(strengths, weaknesses, patterns)

    {:ok,
     %{
       strengths: strengths,
       weaknesses: weaknesses,
       awareness_score: awareness,
       calibration: calibration,
       patterns: patterns,
       biases_detected: biases,
       updated_at: DateTime.utc_now()
     }}
  end

  def build([]) do
    {:ok,
     %{
       strengths: [],
       weaknesses: [:insufficient_data],
       awareness_score: 0.0,
       calibration: %{predicted: 0.0, actual: 0.0},
       patterns: [],
       biases_detected: [],
       updated_at: DateTime.utc_now()
     }}
  end

  def build(_), do: {:ok, build_empty_model()}

  @doc """
  Updates an existing self-model with new evidence from a reasoning trace.

  Incrementally refines the self-model by incorporating new reasoning
  patterns and adjusting strength/weakness assessments.

  ## Examples

      {:ok, model} = AppAiMetacognitive.SelfModel.build([trace])
      new_trace = %{steps: [%{id: "s2", type: :inference, confidence: 0.8, evidence: ["x"]}], context: %{}, metadata: %{}}
      {:ok, updated} = AppAiMetacognitive.SelfModel.update(model, new_trace)

  """
  @spec update(map(), map()) :: {:ok, map()}
  def update(model, %{steps: steps} = _trace) when is_map(model) and is_list(steps) do
    new_strengths = identify_strengths(steps)
    new_weaknesses = identify_weaknesses(steps)
    new_patterns = identify_patterns(steps)

    merged_strengths = Enum.uniq(Map.get(model, :strengths, []) ++ new_strengths)
    merged_weaknesses = Enum.uniq(Map.get(model, :weaknesses, []) ++ new_weaknesses)
    merged_patterns = Enum.uniq(Map.get(model, :patterns, []) ++ new_patterns)
    awareness = compute_awareness(merged_strengths, merged_weaknesses, merged_patterns)

    {:ok,
     %{
       model
       | strengths: merged_strengths,
         weaknesses: merged_weaknesses,
         patterns: merged_patterns,
         awareness_score: awareness,
         updated_at: DateTime.utc_now()
     }}
  end

  def update(model, _), do: {:ok, model}

  @doc """
  Queries the self-model for a specific capability.

  Returns information about a queried capability, including
  whether it is identified as a strength, weakness, or neutral.

  ## Examples

      {:ok, model} = AppAiMetacognitive.SelfModel.build([trace])
      {:ok, result} = AppAiMetacognitive.SelfModel.query(model, :pattern_recognition)

  """
  @spec query(map(), atom()) :: {:ok, map()}
  def query(model, capability) when is_map(model) and is_atom(capability) do
    strengths = Map.get(model, :strengths, [])
    weaknesses = Map.get(model, :weaknesses, [])

    classification =
      cond do
        capability in strengths -> :strength
        capability in weaknesses -> :weakness
        true -> :neutral
      end

    {:ok,
     %{
       capability: capability,
       classification: classification,
       in_strengths: capability in strengths,
       in_weaknesses: capability in weaknesses,
       awareness_score: Map.get(model, :awareness_score, 0.0)
     }}
  end

  @doc """
  Identifies reasoning strengths from the self-model.

  Returns the list of identified strengths from the model.

  ## Examples

      {:ok, model} = AppAiMetacognitive.SelfModel.build([trace])
      strengths = AppAiMetacognitive.SelfModel.strengths(model)

  """
  @spec strengths(map()) :: [atom()]
  def strengths(model) when is_map(model) do
    Map.get(model, :strengths, [])
  end

  @doc """
  Identifies reasoning weaknesses from the self-model.

  Returns the list of identified weaknesses from the model.

  ## Examples

      {:ok, model} = AppAiMetacognitive.SelfModel.build([trace])
      weaknesses = AppAiMetacognitive.SelfModel.weaknesses(model)

  """
  @spec weaknesses(map()) :: [atom()]
  def weaknesses(model) when is_map(model) do
    Map.get(model, :weaknesses, [])
  end

  @doc """
  Computes the self-awareness score from the self-model.

  Returns a value between 0.0 (no self-awareness) and 1.0
  (full self-awareness). The score is based on the breadth of
  identified patterns, acknowledged weaknesses, and calibration.

  ## Examples

      {:ok, model} = AppAiMetacognitive.SelfModel.build([trace])
      score = AppAiMetacognitive.SelfModel.awareness_score(model)

  """
  @spec awareness_score(map()) :: float()
  def awareness_score(model) when is_map(model) do
    Map.get(model, :awareness_score, 0.0)
  end

  # Private helpers

  @spec identify_strengths([map()]) :: [atom()]
  defp identify_strengths(steps) do
    result = []

    # High confidence with evidence = good pattern recognition
    high_conf_with_evidence =
      Enum.count(steps, fn s ->
        Map.get(s, :confidence, 0) > 0.8 and length(Map.get(s, :evidence, [])) >= 2
      end)

    result =
      if high_conf_with_evidence > 0,
        do: [:pattern_recognition | result],
        else: result

    # Multiple observation steps = strong evidence gathering
    observation_count = Enum.count(steps, fn s -> Map.get(s, :type) == :observation end)

    result =
      if observation_count >= 2,
        do: [:evidence_gathering | result],
        else: result

    # Inference steps with dependencies = deductive reasoning
    deductive_count =
      Enum.count(steps, fn s ->
        Map.get(s, :type) == :inference and length(Map.get(s, :depends_on, [])) > 0
      end)

    result =
      if deductive_count > 0,
        do: [:deductive_reasoning | result],
        else: result

    # High average confidence
    avg_confidence =
      if length(steps) > 0 do
        Enum.sum(Enum.map(steps, &Map.get(&1, :confidence, 0.5))) / length(steps)
      else
        0.0
      end

    result =
      if avg_confidence > 0.75,
        do: [:confident_reasoning | result],
        else: result

    Enum.reverse(result)
  end

  @spec identify_weaknesses([map()]) :: [atom()]
  defp identify_weaknesses(steps) do
    result = []

    # Low evidence counts = data insufficiency
    low_evidence_count =
      Enum.count(steps, fn s -> length(Map.get(s, :evidence, [])) == 0 end)

    result =
      if low_evidence_count > 0,
        do: [:evidence_insufficiency | result],
        else: result

    # Low confidence steps = reasoning uncertainty
    low_conf_count = Enum.count(steps, fn s -> Map.get(s, :confidence, 0.5) < 0.5 end)

    result =
      if low_conf_count > 0,
        do: [:low_confidence_reasoning | result],
        else: result

    # No abductive reasoning steps
    has_abductive = Enum.any?(steps, fn s -> Map.get(s, :type) == :abduction end)

    result =
      if not has_abductive and length(steps) > 2,
        do: [:abductive_reasoning | result],
        else: result

    Enum.reverse(result)
  end

  @spec identify_patterns([map()]) :: [atom()]
  defp identify_patterns(steps) do
    result = []

    # Check step ordering patterns
    types = Enum.map(steps, &Map.get(&1, :type, :unknown))

    # Sequential if steps have sequential dependencies
    has_sequential =
      Enum.any?(steps, fn s -> length(Map.get(s, :depends_on, [])) > 0 end)

    result = if has_sequential, do: [:sequential | result], else: result

    # Evidence-based if multiple evidence sources
    has_multi_evidence =
      Enum.any?(steps, fn s -> length(Map.get(s, :evidence, [])) >= 2 end)

    result = if has_multi_evidence, do: [:evidence_based | result], else: result

    # Hypothesis-driven if has inference steps
    has_inference = :inference in types
    result = if has_inference, do: [:hypothesis_driven | result], else: result

    # Observational if dominated by observation steps
    obs_ratio =
      if length(steps) > 0 do
        Enum.count(types, &(&1 == :observation)) / length(steps)
      else
        0.0
      end

    result = if obs_ratio > 0.5, do: [:observational | result], else: result

    Enum.reverse(result)
  end

  @spec identify_bias_susceptibility([map()]) :: [atom()]
  defp identify_bias_susceptibility(steps) do
    result = []

    # Check for confirmation bias susceptibility
    high_conf_ratio =
      if length(steps) > 0 do
        Enum.count(steps, fn s -> Map.get(s, :confidence, 0) > 0.85 end) / length(steps)
      else
        0.0
      end

    result =
      if high_conf_ratio > 0.7 and length(steps) > 1,
        do: [:confirmation_bias | result],
        else: result

    # Check for overconfidence susceptibility
    avg_conf =
      if length(steps) > 0 do
        Enum.sum(Enum.map(steps, &Map.get(&1, :confidence, 0.5))) / length(steps)
      else
        0.0
      end

    result =
      if avg_conf > 0.85,
        do: [:overconfidence_bias | result],
        else: result

    Enum.reverse(result)
  end

  @spec compute_calibration([map()]) :: map()
  defp compute_calibration(steps) do
    if length(steps) > 0 do
      avg = Enum.sum(Enum.map(steps, &Map.get(&1, :confidence, 0.5))) / length(steps)
      # Simulated actual accuracy (slightly lower than predicted for realism)
      actual = Float.round(avg * 0.92, 4)
      %{predicted: Float.round(avg, 4), actual: actual}
    else
      %{predicted: 0.0, actual: 0.0}
    end
  end

  @spec compute_awareness(list(), list(), list()) :: float()
  defp compute_awareness(strengths, weaknesses, patterns) do
    # Self-awareness increases with acknowledged weaknesses,
    # identified patterns, and balanced strength recognition
    strength_score = min(length(strengths) * 0.15, 0.3)
    weakness_score = min(length(weaknesses) * 0.2, 0.4)
    pattern_score = min(length(patterns) * 0.15, 0.3)

    Float.round(min(strength_score + weakness_score + pattern_score, 1.0), 4)
  end

  @spec build_empty_model() :: map()
  defp build_empty_model do
    %{
      strengths: [],
      weaknesses: [:insufficient_data],
      awareness_score: 0.0,
      calibration: %{predicted: 0.0, actual: 0.0},
      patterns: [],
      biases_detected: [],
      updated_at: DateTime.utc_now()
    }
  end
end

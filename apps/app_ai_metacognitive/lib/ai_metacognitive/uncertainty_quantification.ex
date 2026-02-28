defmodule AppAiMetacognitive.UncertaintyQuantification do
  @moduledoc """
  Uncertainty analysis and quantification for AI reasoning.

  Separates and quantifies epistemic uncertainty (reducible with more
  data) and aleatoric uncertainty (inherent randomness). Supports
  confidence calibration, uncertainty source identification, and
  total uncertainty computation.
  """

  @doc """
  Quantifies total uncertainty in a reasoning trace.

  Returns a map containing total uncertainty, epistemic and aleatoric
  components, and identified uncertainty sources.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.9, evidence: ["src1", "src2"]},
          %{id: "s2", type: :inference, confidence: 0.7, evidence: ["s1"]}
        ],
        context: %{domain: :classification},
        metadata: %{}
      }
      {:ok, result} = AppAiMetacognitive.UncertaintyQuantification.quantify(trace)

  """
  @spec quantify(map()) :: {:ok, map()}
  def quantify(%{steps: steps} = trace) when is_list(steps) do
    {:ok, epistemic_val} = epistemic(trace)
    {:ok, aleatoric_val} = aleatoric(trace)
    {:ok, source_list} = sources(trace)

    total = Float.round(min(epistemic_val + aleatoric_val, 1.0), 4)

    {:ok,
     %{
       total: total,
       epistemic: epistemic_val,
       aleatoric: aleatoric_val,
       sources: source_list,
       timestamp: DateTime.utc_now()
     }}
  end

  def quantify(_) do
    {:ok,
     %{
       total: 1.0,
       epistemic: 0.5,
       aleatoric: 0.5,
       sources: [:insufficient_data],
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Extracts epistemic uncertainty from a reasoning trace.

  Epistemic uncertainty is reducible by gathering more data. It
  is estimated from evidence scarcity, low-confidence steps,
  and dependency chain weakness.

  ## Examples

      trace = %{steps: [%{id: "s1", confidence: 0.6, evidence: ["a"]}], context: %{}, metadata: %{}}
      {:ok, value} = AppAiMetacognitive.UncertaintyQuantification.epistemic(trace)

  """
  @spec epistemic(map()) :: {:ok, float()}
  def epistemic(%{steps: steps}) when is_list(steps) and length(steps) > 0 do
    # Evidence scarcity contributes to epistemic uncertainty
    avg_evidence_count =
      Enum.sum(Enum.map(steps, fn s -> length(Map.get(s, :evidence, [])) end)) / length(steps)

    evidence_scarcity = max(1.0 - avg_evidence_count / 3.0, 0.0)

    # Low-confidence steps indicate knowledge gaps
    avg_confidence =
      Enum.sum(Enum.map(steps, &Map.get(&1, :confidence, 0.5))) / length(steps)

    knowledge_gap = max(1.0 - avg_confidence, 0.0)

    # Combine: epistemic uncertainty is primarily from data insufficiency
    epistemic_val = Float.round(evidence_scarcity * 0.6 + knowledge_gap * 0.4, 4)
    {:ok, min(epistemic_val, 1.0)}
  end

  def epistemic(_), do: {:ok, 0.5}

  @doc """
  Extracts aleatoric uncertainty from a reasoning trace.

  Aleatoric uncertainty is inherent randomness that cannot be reduced
  by gathering more data. It is estimated from confidence variance
  and the inherent stochasticity of the reasoning domain.

  ## Examples

      trace = %{steps: [%{id: "s1", confidence: 0.9, evidence: ["a", "b"]}], context: %{}, metadata: %{}}
      {:ok, value} = AppAiMetacognitive.UncertaintyQuantification.aleatoric(trace)

  """
  @spec aleatoric(map()) :: {:ok, float()}
  def aleatoric(%{steps: steps}) when is_list(steps) and length(steps) > 0 do
    confidences = Enum.map(steps, &Map.get(&1, :confidence, 0.5))
    avg = Enum.sum(confidences) / length(confidences)

    # Variance in confidence indicates inherent randomness
    variance =
      Enum.reduce(confidences, 0.0, fn c, acc -> acc + (c - avg) * (c - avg) end) /
        length(confidences)

    # Aleatoric uncertainty comes from inherent variance
    aleatoric_val = Float.round(min(:math.sqrt(variance) * 2.0, 1.0), 4)
    {:ok, aleatoric_val}
  end

  def aleatoric(_), do: {:ok, 0.5}

  @doc """
  Calibrates predicted confidence against actual accuracy.

  Compares predicted confidence levels against known actual outcomes
  to produce a calibration report. A well-calibrated system has
  predicted confidence close to actual accuracy.

  ## Parameters

    - `predictions` - List of `%{predicted: float, actual: float}` maps
    - `opts` - Options (currently unused)

  ## Examples

      predictions = [
        %{predicted: 0.9, actual: 0.85},
        %{predicted: 0.8, actual: 0.82}
      ]
      {:ok, calibration} = AppAiMetacognitive.UncertaintyQuantification.calibrate(predictions, [])

  """
  @spec calibrate([map()], keyword()) :: {:ok, map()}
  def calibrate(predictions, _opts \\ []) when is_list(predictions) do
    if Enum.empty?(predictions) do
      {:ok,
       %{
         calibration_error: 0.0,
         overconfidence: 0.0,
         underconfidence: 0.0,
         sample_size: 0,
         well_calibrated: true
       }}
    else
      errors =
        Enum.map(predictions, fn p ->
          predicted = Map.get(p, :predicted, 0.5)
          actual = Map.get(p, :actual, 0.5)
          predicted - actual
        end)

      abs_errors = Enum.map(errors, &abs/1)
      mean_error = Enum.sum(abs_errors) / length(abs_errors)

      overconfidence_sum =
        errors
        |> Enum.filter(&(&1 > 0))
        |> Enum.sum()

      underconfidence_sum =
        errors
        |> Enum.filter(&(&1 < 0))
        |> Enum.map(&abs/1)
        |> Enum.sum()

      overconfidence = Float.round(overconfidence_sum / length(predictions), 4)
      underconfidence = Float.round(underconfidence_sum / length(predictions), 4)

      {:ok,
       %{
         calibration_error: Float.round(mean_error, 4),
         overconfidence: overconfidence,
         underconfidence: underconfidence,
         sample_size: length(predictions),
         well_calibrated: mean_error < 0.1
       }}
    end
  end

  @doc """
  Identifies sources of uncertainty in a reasoning trace.

  Categorizes uncertainty sources into evidence gaps, confidence
  drops, dependency weaknesses, and domain-specific factors.

  ## Examples

      trace = %{steps: [%{id: "s1", confidence: 0.5, evidence: []}], context: %{}, metadata: %{}}
      {:ok, srcs} = AppAiMetacognitive.UncertaintyQuantification.sources(trace)

  """
  @spec sources(map()) :: {:ok, [atom()]}
  def sources(%{steps: steps}) when is_list(steps) do
    result = []

    # Check for evidence gaps
    has_evidence_gaps =
      Enum.any?(steps, fn s -> length(Map.get(s, :evidence, [])) == 0 end)

    result = if has_evidence_gaps, do: [:evidence_gaps | result], else: result

    # Check for low confidence steps
    has_low_confidence =
      Enum.any?(steps, fn s -> Map.get(s, :confidence, 0.5) < 0.5 end)

    result = if has_low_confidence, do: [:low_confidence_steps | result], else: result

    # Check for dependency chain weakness
    has_weak_deps =
      Enum.any?(steps, fn s ->
        deps = Map.get(s, :depends_on, [])
        length(deps) > 0 and Map.get(s, :confidence, 0.5) < 0.6
      end)

    result = if has_weak_deps, do: [:dependency_chain_weakness | result], else: result

    # Check for high confidence variance
    if length(steps) > 1 do
      confidences = Enum.map(steps, &Map.get(&1, :confidence, 0.5))
      max_c = Enum.max(confidences)
      min_c = Enum.min(confidences)

      result =
        if max_c - min_c > 0.3, do: [:confidence_variance | result], else: result

      {:ok, Enum.reverse(result)}
    else
      {:ok, Enum.reverse(result)}
    end
  end

  def sources(_), do: {:ok, [:insufficient_data]}
end

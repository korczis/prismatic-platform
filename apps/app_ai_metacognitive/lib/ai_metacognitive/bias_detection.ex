defmodule AppAiMetacognitive.BiasDetection do
  @moduledoc """
  Cognitive bias detection in AI reasoning traces.

  Identifies and quantifies cognitive biases present in reasoning
  processes, computes severity scores, and suggests mitigation
  strategies. Supports detection of 8 well-known cognitive biases
  that commonly affect AI reasoning.
  """

  @known_biases [
    :confirmation_bias,
    :availability_bias,
    :anchoring_bias,
    :framing_bias,
    :hindsight_bias,
    :overconfidence_bias,
    :recency_bias,
    :survivorship_bias
  ]

  @doc """
  Detects cognitive biases present in a reasoning trace.

  Analyzes each step of the reasoning trace for signs of known
  cognitive biases and returns a list of detected bias findings
  with confidence scores.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :observation, content: "data matches hypothesis", confidence: 0.95, evidence: ["src1"]},
          %{id: "s2", type: :inference, content: "hypothesis confirmed", confidence: 0.9, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{domain: :classification},
        metadata: %{}
      }
      {:ok, biases} = AppAiMetacognitive.BiasDetection.detect(trace)

  """
  @spec detect(map()) :: {:ok, [map()]}
  def detect(%{steps: steps} = _trace) when is_list(steps) do
    biases =
      @known_biases
      |> Enum.flat_map(fn bias_type -> detect_specific_bias(bias_type, steps) end)
      |> Enum.sort_by(& &1.confidence, :desc)

    {:ok, biases}
  end

  def detect(_), do: {:ok, []}

  @doc """
  Returns the list of known cognitive biases checked by this module.

  ## Examples

      biases = AppAiMetacognitive.BiasDetection.known_biases()
      :confirmation_bias in biases
      #=> true

  """
  @spec known_biases() :: [atom()]
  def known_biases, do: @known_biases

  @doc """
  Computes the overall severity score for a list of detected biases.

  Returns a severity value between 0.0 (no biases) and 1.0 (severe bias).
  Severity is computed as the weighted sum of individual bias confidences,
  capped at 1.0.

  ## Examples

      biases = [%{type: :confirmation_bias, confidence: 0.8, severity_weight: 0.9}]
      severity = AppAiMetacognitive.BiasDetection.severity(biases)

  """
  @spec severity([map()]) :: float()
  def severity([]), do: 0.0

  def severity(biases) when is_list(biases) do
    total =
      Enum.reduce(biases, 0.0, fn bias, acc ->
        weight = Map.get(bias, :severity_weight, 0.5)
        confidence = Map.get(bias, :confidence, 0.0)
        acc + weight * confidence
      end)

    min(Float.round(total / max(length(biases), 1), 4), 1.0)
  end

  @doc """
  Suggests mitigation strategies for detected biases.

  For each bias type, provides a specific mitigation recommendation
  and an effectiveness estimate.

  ## Examples

      biases = [%{type: :confirmation_bias, confidence: 0.8}]
      {:ok, strategies} = AppAiMetacognitive.BiasDetection.mitigate(biases)

  """
  @spec mitigate([map()]) :: {:ok, [map()]}
  def mitigate(biases) when is_list(biases) do
    strategies =
      Enum.map(biases, fn bias ->
        bias_type = Map.get(bias, :type, :unknown)
        strategy = mitigation_for(bias_type)

        %{
          bias_type: bias_type,
          strategy: strategy.name,
          description: strategy.description,
          effectiveness: strategy.effectiveness
        }
      end)

    {:ok, strategies}
  end

  def mitigate(_), do: {:ok, []}

  # Private helpers

  @spec detect_specific_bias(atom(), [map()]) :: [map()]
  defp detect_specific_bias(:confirmation_bias, steps) do
    # Detect if evidence is only sought that confirms existing beliefs
    high_confidence_count = Enum.count(steps, fn s -> Map.get(s, :confidence, 0) > 0.85 end)
    ratio = if length(steps) > 0, do: high_confidence_count / length(steps), else: 0.0

    if ratio > 0.7 and length(steps) > 1 do
      [
        %{
          type: :confirmation_bias,
          confidence: Float.round(min(ratio, 1.0), 4),
          severity_weight: 0.9,
          description: "High proportion of high-confidence steps suggests confirmation bias",
          affected_steps: Enum.map(steps, & &1.id)
        }
      ]
    else
      []
    end
  end

  defp detect_specific_bias(:anchoring_bias, steps) do
    # Detect if first step's confidence disproportionately influences later steps
    case steps do
      [first | rest] when rest != [] ->
        first_conf = Map.get(first, :confidence, 0.5)
        later_avg = Enum.sum(Enum.map(rest, &Map.get(&1, :confidence, 0.5))) / length(rest)
        diff = abs(first_conf - later_avg)

        if diff < 0.1 and first_conf > 0.7 do
          [
            %{
              type: :anchoring_bias,
              confidence: Float.round(1.0 - diff, 4),
              severity_weight: 0.7,
              description: "Later reasoning closely anchored to initial assessment",
              affected_steps: [first.id]
            }
          ]
        else
          []
        end

      _ ->
        []
    end
  end

  defp detect_specific_bias(:overconfidence_bias, steps) do
    # Detect uniformly high confidence without sufficient evidence
    avg_confidence =
      if length(steps) > 0 do
        Enum.sum(Enum.map(steps, &Map.get(&1, :confidence, 0.5))) / length(steps)
      else
        0.0
      end

    low_evidence_count =
      Enum.count(steps, fn s ->
        evidence = Map.get(s, :evidence, [])
        length(evidence) < 2 and Map.get(s, :confidence, 0) > 0.8
      end)

    if avg_confidence > 0.85 and low_evidence_count > 0 do
      [
        %{
          type: :overconfidence_bias,
          confidence: Float.round(min(avg_confidence * 0.9, 1.0), 4),
          severity_weight: 0.8,
          description: "High confidence with insufficient supporting evidence",
          affected_steps:
            steps
            |> Enum.filter(fn s ->
              length(Map.get(s, :evidence, [])) < 2 and Map.get(s, :confidence, 0) > 0.8
            end)
            |> Enum.map(& &1.id)
        }
      ]
    else
      []
    end
  end

  defp detect_specific_bias(:recency_bias, steps) do
    # Detect if recent steps have disproportionately higher confidence
    if length(steps) >= 4 do
      mid = div(length(steps), 2)
      {early, late} = Enum.split(steps, mid)

      early_avg =
        Enum.sum(Enum.map(early, &Map.get(&1, :confidence, 0.5))) / max(length(early), 1)

      late_avg = Enum.sum(Enum.map(late, &Map.get(&1, :confidence, 0.5))) / max(length(late), 1)

      if late_avg - early_avg > 0.15 do
        [
          %{
            type: :recency_bias,
            confidence: Float.round(min(late_avg - early_avg, 1.0), 4),
            severity_weight: 0.5,
            description: "Later steps show systematically higher confidence than earlier steps",
            affected_steps: Enum.map(late, & &1.id)
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  defp detect_specific_bias(:availability_bias, steps) do
    # Detect if reasoning relies on easily available rather than comprehensive evidence
    avg_evidence_count =
      if length(steps) > 0 do
        Enum.sum(Enum.map(steps, fn s -> length(Map.get(s, :evidence, [])) end)) / length(steps)
      else
        0.0
      end

    if avg_evidence_count <= 1.0 and length(steps) > 1 do
      [
        %{
          type: :availability_bias,
          confidence: Float.round(max(1.0 - avg_evidence_count * 0.5, 0.3), 4),
          severity_weight: 0.6,
          description: "Reasoning relies on limited, easily available evidence",
          affected_steps: Enum.map(steps, & &1.id)
        }
      ]
    else
      []
    end
  end

  defp detect_specific_bias(:framing_bias, steps) do
    # Detect if reasoning type is overly uniform (same frame throughout)
    types = Enum.map(steps, &Map.get(&1, :type, :unknown))
    unique_types = Enum.uniq(types)

    if length(unique_types) == 1 and length(steps) > 2 do
      [
        %{
          type: :framing_bias,
          confidence: 0.6,
          severity_weight: 0.5,
          description: "All reasoning steps use the same approach, suggesting frame lock-in",
          affected_steps: Enum.map(steps, & &1.id)
        }
      ]
    else
      []
    end
  end

  defp detect_specific_bias(:hindsight_bias, steps) do
    # Detect if confidence increases monotonically without new evidence
    if length(steps) >= 3 do
      confidences = Enum.map(steps, &Map.get(&1, :confidence, 0.5))
      pairs = Enum.zip(confidences, Enum.drop(confidences, 1))
      all_increasing = Enum.all?(pairs, fn {a, b} -> b >= a end)

      evidence_counts = Enum.map(steps, fn s -> length(Map.get(s, :evidence, [])) end)
      evidence_stable = Enum.max(evidence_counts) - Enum.min(evidence_counts) <= 1

      if all_increasing and evidence_stable and length(steps) > 2 do
        [
          %{
            type: :hindsight_bias,
            confidence: 0.55,
            severity_weight: 0.4,
            description: "Confidence increases steadily without proportional new evidence",
            affected_steps: Enum.map(steps, & &1.id)
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  defp detect_specific_bias(:survivorship_bias, steps) do
    # Detect if reasoning only considers successful/positive outcomes
    positive_count =
      Enum.count(steps, fn s ->
        confidence = Map.get(s, :confidence, 0.5)
        type = Map.get(s, :type, :unknown)
        confidence > 0.7 and type in [:observation, :inference, :conclusion]
      end)

    ratio = if length(steps) > 0, do: positive_count / length(steps), else: 0.0

    if ratio > 0.9 and length(steps) > 2 do
      [
        %{
          type: :survivorship_bias,
          confidence: Float.round(ratio * 0.6, 4),
          severity_weight: 0.6,
          description: "Reasoning predominantly considers positive/successful outcomes",
          affected_steps: Enum.map(steps, & &1.id)
        }
      ]
    else
      []
    end
  end

  @spec mitigation_for(atom()) :: map()
  defp mitigation_for(:confirmation_bias) do
    %{
      name: :seek_disconfirming_evidence,
      description: "Actively seek evidence that contradicts the hypothesis",
      effectiveness: 0.85
    }
  end

  defp mitigation_for(:availability_bias) do
    %{
      name: :systematic_evidence_search,
      description:
        "Use structured evidence gathering rather than relying on readily available data",
      effectiveness: 0.75
    }
  end

  defp mitigation_for(:anchoring_bias) do
    %{
      name: :consider_multiple_starting_points,
      description:
        "Begin analysis from multiple independent starting points to reduce anchor effects",
      effectiveness: 0.70
    }
  end

  defp mitigation_for(:framing_bias) do
    %{
      name: :reframe_problem,
      description: "Analyze the problem from multiple frames and perspectives",
      effectiveness: 0.80
    }
  end

  defp mitigation_for(:hindsight_bias) do
    %{
      name: :pre_register_predictions,
      description: "Record predictions before outcomes are known to calibrate reasoning",
      effectiveness: 0.65
    }
  end

  defp mitigation_for(:overconfidence_bias) do
    %{
      name: :calibration_training,
      description: "Require evidence proportional to confidence and track calibration accuracy",
      effectiveness: 0.80
    }
  end

  defp mitigation_for(:recency_bias) do
    %{
      name: :time_weighted_analysis,
      description: "Apply equal weighting across temporal evidence windows",
      effectiveness: 0.70
    }
  end

  defp mitigation_for(:survivorship_bias) do
    %{
      name: :include_failure_cases,
      description: "Explicitly include failed and negative cases in the analysis",
      effectiveness: 0.75
    }
  end

  defp mitigation_for(_) do
    %{
      name: :general_debiasing,
      description: "Apply general debiasing techniques including diverse perspectives",
      effectiveness: 0.50
    }
  end
end

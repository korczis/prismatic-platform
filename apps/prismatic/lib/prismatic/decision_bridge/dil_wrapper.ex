defmodule Prismatic.DecisionBridge.DILWrapper do
  @moduledoc """
  Wraps Decision Engine output in a DecisionEnvelope (Decision Integrity Layer).

  The DIL provides 14 formal invariants, cryptographic sealing, and immutable
  audit trails for every decision produced by the platform. This module bridges
  the gap between `PrismaticIntelligence.Decision.Coordinator` output and
  `PrismaticBifurcation.DecisionEnvelope` integrity guarantees.

  ## Validation Levels

  - `:l1` - Basic bounds (confidence/uncertainty in [0,1], valid type)
  - `:l2` - Standard (+ epistemic cap, temporal ordering, payload presence)
  - `:l3` - Strict (+ semantic consistency, evidence requirements)
  - `:l4` - Autonomous (+ cryptographic signature, immutability)

  ## Invariants Enforced

  I1-I2: Confidence/Uncertainty bounds | I3: Epistemic cap |
  I4: Temporal ordering | I5: Source provenance | I6: Decision type |
  I7: Payload presence | I8: Lineage chain | I9: Semantic consistency |
  I10: Evidence support | I11: Uncertainty sourced | I12: Version monotonicity |
  I13: Signature validity | I14: Immutability post-seal
  """

  require Logger

  alias PrismaticBifurcation.DecisionEnvelope

  @spec wrap(map(), atom(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  @doc """
  Wraps a Decision struct in a validated, sealed DecisionEnvelope.
  Pipeline is `:osint | :dd | :investigation`. Options: `:level`, `:sign`.

      iex> decision = %{confidence: 0.8, selected: %{label: "high-risk"}, reasoning_trace: [], evidence_summary: %{total_items: 2}, context: %{}}
      iex> {:ok, envelope} = Prismatic.DecisionBridge.DILWrapper.wrap(decision, :osint)
      iex> envelope.sealed
      true
  """
  def wrap(decision, pipeline, opts \\ []) do
    level = Keyword.get(opts, :level, :l2)
    sign = Keyword.get(opts, :sign, true)

    with {:ok, envelope} <- build_envelope(decision, pipeline),
         {:ok, validated} <- validate_envelope(envelope, level),
         {:ok, sealed} <- seal_envelope(validated, sign) do
      Logger.info("[DILWrapper] Decision sealed",
        pipeline: pipeline,
        envelope_id: sealed.id,
        confidence: sealed.confidence,
        level: level,
        signed: sign
      )

      {:ok, sealed}
    else
      {:error, reason} = error ->
        Logger.warning("[DILWrapper] Envelope creation failed",
          pipeline: pipeline,
          error: inspect(reason)
        )

        error
    end
  end

  @spec wrap_or_passthrough(map(), atom(), keyword()) :: {:ok, map()}
  @doc """
  Wraps a Decision in DIL envelope, falling back to raw decision on failure.
  Always returns `{:ok, result}` - never blocks the pipeline.

      iex> {:ok, result} = Prismatic.DecisionBridge.DILWrapper.wrap_or_passthrough(%{confidence: 0.5}, :dd)
      iex> is_map(result)
      true
  """
  def wrap_or_passthrough(decision, pipeline, opts \\ []) do
    case wrap(decision, pipeline, opts) do
      {:ok, envelope} ->
        {:ok, %{decision: decision, envelope: envelope, sealed: true}}

      {:error, _reason} ->
        {:ok, %{decision: decision, envelope: nil, sealed: false}}
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Build envelope from decision
  # ---------------------------------------------------------------------------

  defp build_envelope(decision, pipeline) do
    confidence = Map.get(decision, :confidence, 0.5)
    uncertainty = max(1.0 - confidence, 0.05)

    envelope =
      DecisionEnvelope.new(
        decision_type: map_pipeline_to_type(pipeline),
        confidence: confidence,
        uncertainty: uncertainty,
        source: "Prismatic.DecisionBridge.#{pipeline}",
        payload: serialize_decision(decision),
        evidence: extract_evidence(decision),
        uncertainty_sources: extract_uncertainty_sources(decision, pipeline),
        metadata: %{
          pipeline: pipeline,
          strategy: get_in_safe(decision, [:strategy]),
          reasoning_steps: length(Map.get(decision, :reasoning_trace, [])),
          evidence_items: get_in_safe(decision, [:evidence_summary, :total_items]) || 0
        }
      )

    {:ok, envelope}
  rescue
    e in [ArgumentError, KeyError, FunctionClauseError] ->
      {:error, {:envelope_build_failed, Exception.message(e)}}
  end

  defp validate_envelope(envelope, level) do
    case DecisionEnvelope.validate(envelope, level: level) do
      {:ok, validated} -> {:ok, validated}
      {:error, violations} -> {:error, {:validation_failed, violations}}
    end
  end

  defp seal_envelope(validated, sign) do
    case DecisionEnvelope.seal(validated, sign: sign) do
      {:ok, sealed} -> {:ok, sealed}
      {:error, reason} -> {:error, {:seal_failed, reason}}
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Type mapping
  # ---------------------------------------------------------------------------

  defp map_pipeline_to_type(:osint), do: :trajectory_analysis
  defp map_pipeline_to_type(:dd), do: :state_change
  defp map_pipeline_to_type(:investigation), do: :epistemic_shift
  defp map_pipeline_to_type(_), do: :stability_assessment

  # ---------------------------------------------------------------------------
  # Private: Decision serialization
  # ---------------------------------------------------------------------------

  defp serialize_decision(decision) do
    %{
      selected_label: get_in_safe(decision, [:selected, :label]),
      confidence: Map.get(decision, :confidence),
      status: Map.get(decision, :status),
      strategy: Map.get(decision, :strategy),
      evidence_count: get_in_safe(decision, [:evidence_summary, :total_items]) || 0
    }
  end

  defp extract_evidence(decision) do
    summary = Map.get(decision, :evidence_summary, %{})

    %{
      total_items: Map.get(summary, :total_items, 0),
      by_type: Map.get(summary, :by_type, %{}),
      avg_weight: Map.get(summary, :avg_weight, 0.0)
    }
  end

  defp extract_uncertainty_sources(decision, pipeline) do
    trace = Map.get(decision, :reasoning_trace, [])
    base = ["#{pipeline}_pipeline_variance"]

    cond do
      trace == [] -> ["no_reasoning_trace" | base]
      length(trace) < 3 -> ["limited_reasoning_depth" | base]
      true -> base
    end
  end

  defp get_in_safe(map, keys) when is_map(map) do
    Enum.reduce_while(keys, map, fn key, acc ->
      case acc do
        %{^key => value} -> {:cont, value}
        _ -> {:halt, nil}
      end
    end)
  end

  defp get_in_safe(_, _), do: nil
end

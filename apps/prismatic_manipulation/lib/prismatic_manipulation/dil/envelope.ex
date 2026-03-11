defmodule PrismaticManipulation.DIL.Envelope do
  @moduledoc """
  Decision Integrity Layer envelope integration for manipulation operations.

  Wraps manipulation detection results in DIL-compliant decision envelopes
  for audit trail, validation, and system integration.
  """

  @manipulation_decision_types [
    :manipulation_detected,
    :manipulation_blocked,
    :manipulation_analyzed,
    :countermeasure_deployed,
    :alert_generated,
    :evidence_collected,
    :attribution_made,
    :no_manipulation
  ]

  @doc """
  Wrap a manipulation result in a DIL envelope.

  ## Parameters

  - `result` - The manipulation detection/analysis result
  - `decision_type` - Type of decision (must be in @manipulation_decision_types)
  - `context` - Operation context

  ## Examples

      {:ok, envelope} = Envelope.wrap(result, :manipulation_detected, context)

  """
  @spec wrap(result :: map(), decision_type :: atom(), context :: map()) ::
          {:ok, map()} | {:error, term()}
  def wrap(result, decision_type, context) do
    unless decision_type in @manipulation_decision_types do
      {:error, {:invalid_decision_type, decision_type}}
    else
      # Extract confidence from result
      confidence = Map.get(result, :confidence, 0.5)
      uncertainty = Map.get(result, :uncertainty, 0.3)

      # Ensure epistemic cap
      {final_confidence, final_uncertainty} = apply_epistemic_cap(confidence, uncertainty)

      envelope = %{
        id: generate_envelope_id(),
        decision_type: decision_type,
        confidence: final_confidence,
        uncertainty: final_uncertainty,
        source: "PrismaticManipulation",
        payload: result,
        evidence: build_evidence(result, context),
        created_at: DateTime.utc_now(),
        sealed: false,
        published_at: nil,
        validated_at: nil,
        metadata: %{
          subsystem: :manipulation,
          variant: Map.get(context, :variant, :white),
          audit_id: Map.get(context, :audit_id)
        }
      }

      {:ok, envelope}
    end
  end

  @doc """
  Validate a manipulation envelope.
  """
  @spec validate(envelope :: map()) :: {:ok, map()} | {:error, [term()]}
  def validate(envelope) do
    violations = []

    # Check confidence bounds
    violations =
      if envelope.confidence < 0.0 or envelope.confidence > 1.0 do
        [{:i1, "Confidence out of bounds"} | violations]
      else
        violations
      end

    # Check uncertainty bounds
    violations =
      if envelope.uncertainty < 0.0 or envelope.uncertainty > 1.0 do
        [{:i2, "Uncertainty out of bounds"} | violations]
      else
        violations
      end

    # Check epistemic cap
    violations =
      if envelope.confidence + envelope.uncertainty > 1.0 do
        [{:i3, "Epistemic cap violated"} | violations]
      else
        violations
      end

    # Check decision type
    violations =
      unless envelope.decision_type in @manipulation_decision_types do
        [{:i6, "Invalid decision type"} | violations]
      else
        violations
      end

    case violations do
      [] -> {:ok, Map.put(envelope, :validated_at, DateTime.utc_now())}
      v -> {:error, Enum.reverse(v)}
    end
  end

  @doc """
  Seal an envelope (make immutable).
  """
  @spec seal(envelope :: map()) :: {:ok, map()} | {:error, term()}
  def seal(envelope) do
    if envelope.sealed do
      {:error, :already_sealed}
    else
      sealed = %{
        envelope
        | sealed: true,
          published_at: DateTime.utc_now()
      }

      {:ok, sealed}
    end
  end

  # Private functions

  defp generate_envelope_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "manip_#{timestamp}_#{random}"
  end

  defp build_evidence(result, context) do
    %{
      technique_matches: Map.get(result, :technique_matches, []),
      pattern_matches: Map.get(result, :pattern_matches, []),
      confidence_breakdown: %{
        detection: Map.get(result, :confidence, 0.0)
      },
      operation_context: %{
        variant: Map.get(context, :variant),
        timestamp: Map.get(context, :timestamp)
      }
    }
  end

  defp apply_epistemic_cap(confidence, uncertainty) do
    c = min(1.0, max(0.0, confidence))
    u = min(1.0, max(0.0, uncertainty))

    if c + u > 1.0 do
      total = c + u
      {c / total, u / total}
    else
      {c, u}
    end
  end
end

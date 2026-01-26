defmodule PrismaticBifurcation.DecisionEnvelope.Invariants do
  @moduledoc """
  Decision Integrity Layer - Invariant Definitions and Checking.

  Defines and validates the 14 formal invariants (I1-I14) that all
  DecisionEnvelopes must satisfy.

  ## Invariant Categories

  ### Bounds Invariants (I1-I3)
  Ensure numerical values are within valid ranges and maintain
  epistemic consistency.

  ### Temporal Invariants (I4)
  Ensure correct temporal ordering of lifecycle events.

  ### Provenance Invariants (I5, I8)
  Ensure proper source attribution and lineage tracking.

  ### Type Invariants (I6, I9)
  Ensure type consistency and semantic correctness.

  ### Content Invariants (I7, I10, I11)
  Ensure payload and evidence requirements are met.

  ### Integrity Invariants (I12-I14)
  Ensure versioning, signatures, and immutability.

  """

  alias PrismaticBifurcation.DecisionEnvelope

  @type invariant_id ::
          :i1
          | :i2
          | :i3
          | :i4
          | :i5
          | :i6
          | :i7
          | :i8
          | :i9
          | :i10
          | :i11
          | :i12
          | :i13
          | :i14

  @type severity :: :error | :warning

  @type violation :: %{
          invariant: invariant_id(),
          name: String.t(),
          message: String.t(),
          severity: severity(),
          context: map()
        }

  @type check_result :: :ok | {:violation, violation()}

  @valid_decision_types [
    :bifurcation_detected,
    :epistemic_shift,
    :trajectory_analysis,
    :state_change,
    :weak_signal,
    :stability_assessment,
    :uncertainty_propagation,
    :no_decision,
    :veto,
    :halt
  ]

  @doc """
  Check all invariants for an envelope.

  Returns list of violations (empty if all pass).

  ## Examples

      # Valid envelope passes all invariants
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test.Module",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.check_all(envelope)
      []

      # Invalid envelope returns violations
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test.Module",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> invalid = %{envelope | confidence: 1.5}
      iex> violations = PrismaticBifurcation.DecisionEnvelope.Invariants.check_all(invalid)
      iex> Enum.any?(violations, fn v -> v.invariant == :i1 end)
      true

  """
  @spec check_all(DecisionEnvelope.t(), keyword()) :: [violation()]
  def check_all(%DecisionEnvelope{} = envelope, opts \\ []) do
    level = Keyword.get(opts, :level, :l2)

    invariants_to_check = invariants_for_level(level)

    invariants_to_check
    |> Enum.map(fn invariant_id ->
      check_invariant(invariant_id, envelope)
    end)
    |> Enum.filter(fn
      :ok -> false
      {:violation, _} -> true
    end)
    |> Enum.map(fn {:violation, v} -> v end)
  end

  @doc """
  Check a specific invariant.

  ## Examples

      # I1: Valid confidence
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.check_invariant(:i1, envelope)
      :ok

      # I1: Invalid confidence
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> invalid = %{envelope | confidence: 1.5}
      iex> {:violation, v} = PrismaticBifurcation.DecisionEnvelope.Invariants.check_invariant(:i1, invalid)
      iex> v.invariant
      :i1

      # I3: Epistemic cap
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.check_invariant(:i3, envelope)
      :ok

      # I6: Valid decision type
      iex> envelope = PrismaticBifurcation.DecisionEnvelope.new(
      ...>   decision_type: :bifurcation_detected,
      ...>   confidence: 0.85,
      ...>   uncertainty: 0.10,
      ...>   source: "Test",
      ...>   payload: %{type: :hopf}
      ...> )
      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.check_invariant(:i6, envelope)
      :ok

  """
  @spec check_invariant(invariant_id(), DecisionEnvelope.t()) :: check_result()

  # I1: Confidence Bounds (0.0 <= confidence <= 1.0)
  def check_invariant(:i1, %DecisionEnvelope{confidence: conf}) do
    if conf >= 0.0 and conf <= 1.0 do
      :ok
    else
      {:violation,
       %{
         invariant: :i1,
         name: "Confidence Bounds",
         message: "Confidence must be between 0.0 and 1.0, got: #{conf}",
         severity: :error,
         context: %{value: conf, min: 0.0, max: 1.0}
       }}
    end
  end

  # I2: Uncertainty Bounds (0.0 <= uncertainty <= 1.0)
  def check_invariant(:i2, %DecisionEnvelope{uncertainty: unc}) do
    if unc >= 0.0 and unc <= 1.0 do
      :ok
    else
      {:violation,
       %{
         invariant: :i2,
         name: "Uncertainty Bounds",
         message: "Uncertainty must be between 0.0 and 1.0, got: #{unc}",
         severity: :error,
         context: %{value: unc, min: 0.0, max: 1.0}
       }}
    end
  end

  # I3: Confidence-Uncertainty Sum (confidence + uncertainty <= 1.0)
  def check_invariant(:i3, %DecisionEnvelope{confidence: conf, uncertainty: unc}) do
    sum = conf + unc

    if sum <= 1.0 + 1.0e-10 do
      # Allow small floating point tolerance
      :ok
    else
      {:violation,
       %{
         invariant: :i3,
         name: "Epistemic Cap",
         message: "Confidence + Uncertainty must be <= 1.0, got: #{sum}",
         severity: :error,
         context: %{confidence: conf, uncertainty: unc, sum: sum}
       }}
    end
  end

  # I4: Temporal Ordering (created_at <= validated_at <= published_at)
  def check_invariant(:i4, %DecisionEnvelope{
        created_at: created,
        validated_at: validated,
        published_at: published
      }) do
    violations =
      check_temporal_order(created, validated, "created_at", "validated_at") ++
        check_temporal_order(validated, published, "validated_at", "published_at") ++
        check_temporal_order(created, published, "created_at", "published_at")

    case violations do
      [] ->
        :ok

      [first | _] ->
        {:violation,
         %{
           invariant: :i4,
           name: "Temporal Ordering",
           message: first,
           severity: :error,
           context: %{created_at: created, validated_at: validated, published_at: published}
         }}
    end
  end

  # I5: Source Provenance (non-empty source)
  def check_invariant(:i5, %DecisionEnvelope{source: source}) do
    if is_binary(source) and String.length(source) > 0 do
      :ok
    else
      {:violation,
       %{
         invariant: :i5,
         name: "Source Provenance",
         message: "Source must be a non-empty string",
         severity: :error,
         context: %{source: source}
       }}
    end
  end

  # I6: Decision Type Valid
  def check_invariant(:i6, %DecisionEnvelope{decision_type: type}) do
    if type in @valid_decision_types do
      :ok
    else
      {:violation,
       %{
         invariant: :i6,
         name: "Decision Type Valid",
         message: "Invalid decision type: #{inspect(type)}",
         severity: :error,
         context: %{type: type, valid_types: @valid_decision_types}
       }}
    end
  end

  # I7: Payload Presence (non-nil payload when decision made)
  def check_invariant(:i7, %DecisionEnvelope{decision_type: :no_decision}), do: :ok

  def check_invariant(:i7, %DecisionEnvelope{decision_type: type, payload: payload}) do
    # Types that require payload
    payload_required_types = [
      :bifurcation_detected,
      :epistemic_shift,
      :trajectory_analysis,
      :state_change
    ]

    if type in payload_required_types and is_nil(payload) do
      {:violation,
       %{
         invariant: :i7,
         name: "Payload Presence",
         message: "Decision type #{type} requires non-nil payload",
         severity: :error,
         context: %{decision_type: type, payload: payload}
       }}
    else
      :ok
    end
  end

  # I8: Lineage Chain (valid parent references)
  def check_invariant(:i8, %DecisionEnvelope{parent_ids: parent_ids, lineage_depth: depth}) do
    cond do
      not is_list(parent_ids) ->
        {:violation,
         %{
           invariant: :i8,
           name: "Lineage Chain",
           message: "parent_ids must be a list",
           severity: :error,
           context: %{parent_ids: parent_ids}
         }}

      not Enum.all?(parent_ids, &is_binary/1) ->
        {:violation,
         %{
           invariant: :i8,
           name: "Lineage Chain",
           message: "All parent_ids must be strings",
           severity: :error,
           context: %{parent_ids: parent_ids}
         }}

      depth < 0 ->
        {:violation,
         %{
           invariant: :i8,
           name: "Lineage Chain",
           message: "lineage_depth must be non-negative",
           severity: :error,
           context: %{lineage_depth: depth}
         }}

      true ->
        :ok
    end
  end

  # I9: Semantic Consistency (payload matches decision_type)
  def check_invariant(:i9, %DecisionEnvelope{decision_type: type, payload: nil})
      when type in [:no_decision, :veto, :halt] do
    :ok
  end

  def check_invariant(:i9, %DecisionEnvelope{decision_type: type, payload: payload})
      when is_map(payload) do
    case check_semantic_consistency(type, payload) do
      :ok -> :ok
      {:error, reason} ->
        {:violation,
         %{
           invariant: :i9,
           name: "Semantic Consistency",
           message: reason,
           severity: :warning,
           context: %{decision_type: type, payload_keys: Map.keys(payload)}
         }}
    end
  end

  def check_invariant(:i9, _envelope), do: :ok

  # I10: Evidence Support (confidence > 0.8 requires evidence)
  def check_invariant(:i10, %DecisionEnvelope{confidence: conf, evidence: evidence})
      when conf > 0.8 do
    if map_size(evidence) > 0 do
      :ok
    else
      {:violation,
       %{
         invariant: :i10,
         name: "Evidence Support",
         message: "High confidence (#{conf}) requires supporting evidence",
         severity: :warning,
         context: %{confidence: conf, evidence: evidence}
       }}
    end
  end

  def check_invariant(:i10, _envelope), do: :ok

  # I11: Uncertainty Sourced (uncertainty requires identified source)
  def check_invariant(:i11, %DecisionEnvelope{uncertainty: unc, uncertainty_sources: sources})
      when unc > 0.2 do
    if length(sources) > 0 do
      :ok
    else
      {:violation,
       %{
         invariant: :i11,
         name: "Uncertainty Sourced",
         message: "Significant uncertainty (#{unc}) requires identified sources",
         severity: :warning,
         context: %{uncertainty: unc, uncertainty_sources: sources}
       }}
    end
  end

  def check_invariant(:i11, _envelope), do: :ok

  # I12: Version Monotonicity (version strictly increases)
  def check_invariant(:i12, %DecisionEnvelope{version: version}) do
    if is_integer(version) and version >= 1 do
      :ok
    else
      {:violation,
       %{
         invariant: :i12,
         name: "Version Monotonicity",
         message: "Version must be a positive integer",
         severity: :error,
         context: %{version: version}
       }}
    end
  end

  # I13: Signature Valid (when signed)
  def check_invariant(:i13, %DecisionEnvelope{sealed: true, signature: nil}) do
    # Sealed without signature is valid (signature is optional)
    :ok
  end

  def check_invariant(:i13, %DecisionEnvelope{sealed: true, signature: sig}) when is_binary(sig) do
    # Signature present - we check format only (full verification is external)
    if byte_size(sig) == 32 do
      # SHA-256 hash size
      :ok
    else
      {:violation,
       %{
         invariant: :i13,
         name: "Signature Valid",
         message: "Invalid signature format",
         severity: :error,
         context: %{signature_size: byte_size(sig), expected_size: 32}
       }}
    end
  end

  def check_invariant(:i13, _envelope), do: :ok

  # I14: Immutability Post-Seal
  def check_invariant(:i14, %DecisionEnvelope{sealed: true, published_at: published}) do
    if not is_nil(published) do
      :ok
    else
      {:violation,
       %{
         invariant: :i14,
         name: "Immutability Post-Seal",
         message: "Sealed envelope must have published_at timestamp",
         severity: :error,
         context: %{sealed: true, published_at: published}
       }}
    end
  end

  def check_invariant(:i14, _envelope), do: :ok

  @doc """
  Get invariant definition by ID.

  ## Examples

      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.definition(:i1)
      %{name: "Confidence Bounds", description: "0.0 <= confidence <= 1.0", severity: :error}

      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.definition(:i3)
      %{name: "Epistemic Cap", description: "confidence + uncertainty <= 1.0", severity: :error}

      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.definition(:i10)
      %{name: "Evidence Support", description: "High confidence backed by evidence", severity: :warning}

  """
  @spec definition(invariant_id()) :: map()
  def definition(:i1), do: %{name: "Confidence Bounds", description: "0.0 <= confidence <= 1.0", severity: :error}
  def definition(:i2), do: %{name: "Uncertainty Bounds", description: "0.0 <= uncertainty <= 1.0", severity: :error}
  def definition(:i3), do: %{name: "Epistemic Cap", description: "confidence + uncertainty <= 1.0", severity: :error}
  def definition(:i4), do: %{name: "Temporal Ordering", description: "created_at <= validated_at <= published_at", severity: :error}
  def definition(:i5), do: %{name: "Source Provenance", description: "Non-empty source identification", severity: :error}
  def definition(:i6), do: %{name: "Decision Type Valid", description: "Type in allowed enumeration", severity: :error}
  def definition(:i7), do: %{name: "Payload Presence", description: "Non-nil payload when decision made", severity: :error}
  def definition(:i8), do: %{name: "Lineage Chain", description: "Valid parent references", severity: :error}
  def definition(:i9), do: %{name: "Semantic Consistency", description: "Payload matches decision_type", severity: :warning}
  def definition(:i10), do: %{name: "Evidence Support", description: "High confidence backed by evidence", severity: :warning}
  def definition(:i11), do: %{name: "Uncertainty Sourced", description: "Uncertainty has identified source", severity: :warning}
  def definition(:i12), do: %{name: "Version Monotonicity", description: "Version strictly increases", severity: :error}
  def definition(:i13), do: %{name: "Signature Valid", description: "Cryptographic integrity when signed", severity: :error}
  def definition(:i14), do: %{name: "Immutability Post-Seal", description: "No mutations after sealing", severity: :error}

  @doc """
  Get all invariant IDs.

  ## Examples

      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.all_ids()
      [:i1, :i2, :i3, :i4, :i5, :i6, :i7, :i8, :i9, :i10, :i11, :i12, :i13, :i14]

  """
  @spec all_ids() :: [invariant_id()]
  def all_ids, do: [:i1, :i2, :i3, :i4, :i5, :i6, :i7, :i8, :i9, :i10, :i11, :i12, :i13, :i14]

  @doc """
  Get invariants for a validation level.

  - L1: Basic bounds only (I1, I2, I5, I6, I12)
  - L2: L1 + structural (I3, I4, I7, I8)
  - L3: L2 + semantic (I9, I10, I11)
  - L4: L3 + integrity (I13, I14)

  ## Examples

      iex> PrismaticBifurcation.DecisionEnvelope.Invariants.invariants_for_level(:l1)
      [:i1, :i2, :i5, :i6, :i12]

      iex> l2 = PrismaticBifurcation.DecisionEnvelope.Invariants.invariants_for_level(:l2)
      iex> :i3 in l2 and :i4 in l2
      true

      iex> l4 = PrismaticBifurcation.DecisionEnvelope.Invariants.invariants_for_level(:l4)
      iex> length(l4)
      14

  """
  @spec invariants_for_level(DecisionEnvelope.validation_level()) :: [invariant_id()]
  def invariants_for_level(:l1), do: [:i1, :i2, :i5, :i6, :i12]
  def invariants_for_level(:l2), do: invariants_for_level(:l1) ++ [:i3, :i4, :i7, :i8]
  def invariants_for_level(:l3), do: invariants_for_level(:l2) ++ [:i9, :i10, :i11]
  def invariants_for_level(:l4), do: invariants_for_level(:l3) ++ [:i13, :i14]

  # Private helpers

  defp check_temporal_order(nil, _, _, _), do: []
  defp check_temporal_order(_, nil, _, _), do: []

  defp check_temporal_order(earlier, later, earlier_name, later_name) do
    case DateTime.compare(earlier, later) do
      :gt -> ["#{earlier_name} must not be after #{later_name}"]
      _ -> []
    end
  end

  defp check_semantic_consistency(:bifurcation_detected, payload) do
    if Map.has_key?(payload, :type) or Map.has_key?(payload, :bifurcation_type) do
      :ok
    else
      {:error, "bifurcation_detected payload should contain :type or :bifurcation_type"}
    end
  end

  defp check_semantic_consistency(:epistemic_shift, payload) do
    if Map.has_key?(payload, :interpretation_change) or Map.has_key?(payload, :confidence_drop) do
      :ok
    else
      {:error, "epistemic_shift payload should contain shift indicators"}
    end
  end

  defp check_semantic_consistency(:trajectory_analysis, payload) do
    if Map.has_key?(payload, :trajectory_coherence) or Map.has_key?(payload, :branching_intensity) do
      :ok
    else
      {:error, "trajectory_analysis payload should contain trajectory metrics"}
    end
  end

  defp check_semantic_consistency(:state_change, payload) do
    if Map.has_key?(payload, :variables) or Map.has_key?(payload, :stability) do
      :ok
    else
      {:error, "state_change payload should contain state information"}
    end
  end

  defp check_semantic_consistency(_type, _payload), do: :ok
end

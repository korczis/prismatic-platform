defmodule PrismaticBifurcation.DecisionEnvelope do
  @moduledoc """
  Decision Integrity Layer (DIL) - Core Contract.

  Provides a unified, validated wrapper for all decision pipeline outputs in
  the bifurcation system. Every decision, epistemic analysis, detection result,
  and state analysis flows through this envelope to ensure:

  - **Structural Integrity**: All required fields present and correctly typed
  - **Invariant Enforcement**: 14 formal invariants (I1-I14) validated
  - **Audit Trail**: Complete provenance and lineage tracking
  - **Metamorphic Properties**: Verified through property-based testing

  ## Core Invariants

  | ID  | Name                    | Description                                          |
  |-----|-------------------------|------------------------------------------------------|
  | I1  | Confidence Bounds       | 0.0 <= confidence <= 1.0                             |
  | I2  | Uncertainty Bounds      | 0.0 <= uncertainty <= 1.0                            |
  | I3  | Confidence-Uncertainty  | confidence + uncertainty <= 1.0 (epistemic cap)      |
  | I4  | Temporal Ordering       | created_at <= validated_at <= published_at           |
  | I5  | Source Provenance       | Non-empty source identification                      |
  | I6  | Decision Type Valid     | Type in allowed enumeration                          |
  | I7  | Payload Presence        | Non-nil payload when decision made                   |
  | I8  | Lineage Chain           | Valid parent references (if any)                     |
  | I9  | Semantic Consistency    | Payload matches declared decision_type               |
  | I10 | Evidence Support        | Confidence backed by evidence when > 0.8             |
  | I11 | Uncertainty Sourced     | Uncertainty has identified source                    |
  | I12 | Version Monotonicity    | Version strictly increases                           |
  | I13 | Signature Valid         | Cryptographic integrity (when signed)                |
  | I14 | Immutability Post-Seal  | No mutations after sealing                           |

  ## Metamorphic Relations

  | ID  | Name              | Description                                            |
  |-----|-------------------|--------------------------------------------------------|
  | M1  | Scaling           | Scaling input by k scales output confidence linearly   |
  | M2  | Composition       | f(f(x)) has confidence <= f(x).confidence              |
  | M3  | Perturbation      | Small input changes -> bounded output changes          |
  | M4  | Identity          | No-op transformations preserve envelope structure      |

  ## Usage

      # Create and validate an envelope
      envelope = DecisionEnvelope.new(
        decision_type: :bifurcation_detected,
        confidence: 0.85,
        uncertainty: 0.10,
        source: "PrismaticBifurcation.Detection",
        payload: %{type: :hopf, critical_parameter: 0.5}
      )

      # Validate against all invariants
      {:ok, validated} = DecisionEnvelope.Validator.validate(envelope)

      # Seal for immutability
      {:ok, sealed} = DecisionEnvelope.seal(validated)

  """

  alias __MODULE__.{Validator, Invariants, Audit}

  @type decision_type ::
          :bifurcation_detected
          | :epistemic_shift
          | :trajectory_analysis
          | :state_change
          | :weak_signal
          | :stability_assessment
          | :uncertainty_propagation
          | :no_decision
          | :veto
          | :halt

  @type validation_level :: :l1 | :l2 | :l3 | :l4

  @type t :: %__MODULE__{
          # Identity
          id: String.t(),
          version: pos_integer(),

          # Core Decision Data
          decision_type: decision_type(),
          confidence: float(),
          uncertainty: float(),
          payload: map() | nil,

          # Provenance
          source: String.t(),
          parent_ids: [String.t()],
          lineage_depth: non_neg_integer(),

          # Temporal
          created_at: DateTime.t(),
          validated_at: DateTime.t() | nil,
          published_at: DateTime.t() | nil,

          # Integrity
          sealed: boolean(),
          signature: binary() | nil,
          validation_level: validation_level(),

          # Evidence & Audit
          evidence: map(),
          uncertainty_sources: [String.t()],
          audit_events: [Audit.event()],

          # Metadata
          metadata: map()
        }

  @enforce_keys [:id, :decision_type, :confidence, :uncertainty, :source, :created_at]

  defstruct [
    :id,
    :decision_type,
    :confidence,
    :uncertainty,
    :source,
    :created_at,
    :payload,
    :validated_at,
    :published_at,
    :signature,
    version: 1,
    parent_ids: [],
    lineage_depth: 0,
    sealed: false,
    validation_level: :l1,
    evidence: %{},
    uncertainty_sources: [],
    audit_events: [],
    metadata: %{}
  ]

  @doc """
  Create a new DecisionEnvelope with automatic ID generation and timestamp.

  ## Options

  - `:decision_type` - Type of decision (required)
  - `:confidence` - Confidence level 0.0-1.0 (required)
  - `:uncertainty` - Uncertainty level 0.0-1.0 (required)
  - `:source` - Source module/function (required)
  - `:payload` - Decision payload data (optional)
  - `:parent_ids` - IDs of parent envelopes (optional)
  - `:evidence` - Supporting evidence (optional)
  - `:uncertainty_sources` - Sources of uncertainty (optional)
  - `:metadata` - Additional metadata (optional)

  ## Examples

      envelope = DecisionEnvelope.new(
        decision_type: :bifurcation_detected,
        confidence: 0.85,
        uncertainty: 0.10,
        source: "PrismaticBifurcation.Detection.analyze/3",
        payload: %{type: :hopf, critical_parameter: 0.5}
      )

  """
  @spec new(keyword()) :: t()
  def new(opts) do
    id = generate_id()
    now = DateTime.utc_now()

    parent_ids = Keyword.get(opts, :parent_ids, [])
    lineage_depth = compute_lineage_depth(parent_ids)

    envelope = %__MODULE__{
      id: id,
      decision_type: Keyword.fetch!(opts, :decision_type),
      confidence: Keyword.fetch!(opts, :confidence),
      uncertainty: Keyword.fetch!(opts, :uncertainty),
      source: Keyword.fetch!(opts, :source),
      created_at: now,
      payload: Keyword.get(opts, :payload),
      parent_ids: parent_ids,
      lineage_depth: lineage_depth,
      evidence: Keyword.get(opts, :evidence, %{}),
      uncertainty_sources: Keyword.get(opts, :uncertainty_sources, []),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    # Record creation event
    Audit.record(envelope, :created, %{opts: Keyword.keys(opts)})
  end

  @doc """
  Validate an envelope against all invariants.

  Returns `{:ok, validated_envelope}` if all invariants pass,
  or `{:error, violations}` with list of violated invariants.

  ## Options

  - `:level` - Validation level (:l1, :l2, :l3, :l4), default :l2
  - `:strict` - Fail on any warning (default: false)

  """
  @spec validate(t(), keyword()) :: {:ok, t()} | {:error, [Invariants.violation()]}
  def validate(%__MODULE__{} = envelope, opts \\ []) do
    Validator.validate(envelope, opts)
  end

  @doc """
  Seal an envelope to prevent further modifications.

  Once sealed, the envelope becomes immutable. Any attempt to modify
  it will fail validation (I14).

  ## Options

  - `:sign` - Generate cryptographic signature (default: false)

  """
  @spec seal(t(), keyword()) :: {:ok, t()} | {:error, term()}
  def seal(envelope, opts \\ [])

  def seal(%__MODULE__{sealed: true} = envelope, _opts) do
    {:error, {:already_sealed, envelope.id}}
  end

  def seal(%__MODULE__{} = envelope, opts) do
    now = DateTime.utc_now()

    sealed_envelope = %{
      envelope
      | sealed: true,
        published_at: now
    }

    # Generate signature if requested
    sealed_envelope =
      if Keyword.get(opts, :sign, false) do
        signature = generate_signature(sealed_envelope)
        %{sealed_envelope | signature: signature}
      else
        sealed_envelope
      end

    # Record seal event
    final = Audit.record(sealed_envelope, :sealed, %{signed: Keyword.get(opts, :sign, false)})

    {:ok, final}
  end

  @doc """
  Create a child envelope that inherits lineage from parent(s).

  """
  @spec derive(t() | [t()], keyword()) :: t()
  def derive(parent_or_parents, opts) do
    parent_ids =
      case parent_or_parents do
        %__MODULE__{id: id} -> [id]
        parents when is_list(parents) -> Enum.map(parents, & &1.id)
      end

    new(Keyword.put(opts, :parent_ids, parent_ids))
  end

  @doc """
  Increment version of an envelope (for updates before sealing).

  """
  @spec increment_version(t()) :: {:ok, t()} | {:error, term()}
  def increment_version(%__MODULE__{sealed: true}) do
    {:error, :cannot_modify_sealed_envelope}
  end

  def increment_version(%__MODULE__{} = envelope) do
    updated = %{envelope | version: envelope.version + 1}
    {:ok, Audit.record(updated, :version_incremented, %{from: envelope.version, to: updated.version})}
  end

  @doc """
  Check if envelope is valid according to specified invariants.

  """
  @spec valid?(t(), keyword()) :: boolean()
  def valid?(%__MODULE__{} = envelope, opts \\ []) do
    case validate(envelope, opts) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Get all invariant violations for an envelope.

  """
  @spec violations(t(), keyword()) :: [Invariants.violation()]
  def violations(%__MODULE__{} = envelope, opts \\ []) do
    case validate(envelope, opts) do
      {:ok, _} -> []
      {:error, violations} -> violations
    end
  end

  @doc """
  Update envelope payload (only if not sealed).

  """
  @spec update_payload(t(), map()) :: {:ok, t()} | {:error, term()}
  def update_payload(%__MODULE__{sealed: true}, _payload) do
    {:error, :cannot_modify_sealed_envelope}
  end

  def update_payload(%__MODULE__{} = envelope, payload) when is_map(payload) do
    updated = %{envelope | payload: payload}
    {:ok, Audit.record(updated, :payload_updated, %{keys: Map.keys(payload)})}
  end

  @doc """
  Update confidence and uncertainty (only if not sealed).

  """
  @spec update_confidence(t(), float(), float()) :: {:ok, t()} | {:error, term()}
  def update_confidence(%__MODULE__{sealed: true}, _conf, _unc) do
    {:error, :cannot_modify_sealed_envelope}
  end

  def update_confidence(%__MODULE__{} = envelope, confidence, uncertainty)
      when is_float(confidence) and is_float(uncertainty) do
    updated = %{envelope | confidence: confidence, uncertainty: uncertainty}

    {:ok,
     Audit.record(updated, :confidence_updated, %{
       old_confidence: envelope.confidence,
       new_confidence: confidence,
       old_uncertainty: envelope.uncertainty,
       new_uncertainty: uncertainty
     })}
  end

  @doc """
  Add evidence to envelope (only if not sealed).

  """
  @spec add_evidence(t(), atom(), term()) :: {:ok, t()} | {:error, term()}
  def add_evidence(%__MODULE__{sealed: true}, _key, _value) do
    {:error, :cannot_modify_sealed_envelope}
  end

  def add_evidence(%__MODULE__{} = envelope, key, value) when is_atom(key) do
    updated = %{envelope | evidence: Map.put(envelope.evidence, key, value)}
    {:ok, Audit.record(updated, :evidence_added, %{key: key})}
  end

  @doc """
  Add uncertainty source (only if not sealed).

  """
  @spec add_uncertainty_source(t(), String.t()) :: {:ok, t()} | {:error, term()}
  def add_uncertainty_source(%__MODULE__{sealed: true}, _source) do
    {:error, :cannot_modify_sealed_envelope}
  end

  def add_uncertainty_source(%__MODULE__{} = envelope, source) when is_binary(source) do
    updated = %{envelope | uncertainty_sources: [source | envelope.uncertainty_sources]}
    {:ok, Audit.record(updated, :uncertainty_source_added, %{source: source})}
  end

  @doc """
  Convert envelope to a plain map for serialization.

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = envelope) do
    envelope
    |> Map.from_struct()
    |> Map.update!(:created_at, &DateTime.to_iso8601/1)
    |> maybe_format_datetime(:validated_at)
    |> maybe_format_datetime(:published_at)
  end

  @doc """
  Create envelope from a map (deserialization).

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    try do
      envelope = %__MODULE__{
        id: Map.fetch!(map, :id) || Map.fetch!(map, "id"),
        decision_type: parse_decision_type(map[:decision_type] || map["decision_type"]),
        confidence: parse_float(map[:confidence] || map["confidence"]),
        uncertainty: parse_float(map[:uncertainty] || map["uncertainty"]),
        source: Map.get(map, :source) || Map.get(map, "source"),
        created_at: parse_datetime(map[:created_at] || map["created_at"]),
        payload: Map.get(map, :payload) || Map.get(map, "payload"),
        version: Map.get(map, :version) || Map.get(map, "version") || 1,
        parent_ids: Map.get(map, :parent_ids) || Map.get(map, "parent_ids") || [],
        lineage_depth: Map.get(map, :lineage_depth) || Map.get(map, "lineage_depth") || 0,
        sealed: Map.get(map, :sealed) || Map.get(map, "sealed") || false,
        validation_level: parse_validation_level(map[:validation_level] || map["validation_level"]),
        evidence: Map.get(map, :evidence) || Map.get(map, "evidence") || %{},
        uncertainty_sources: Map.get(map, :uncertainty_sources) || Map.get(map, "uncertainty_sources") || [],
        audit_events: Map.get(map, :audit_events) || Map.get(map, "audit_events") || [],
        metadata: Map.get(map, :metadata) || Map.get(map, "metadata") || %{}
      }

      {:ok, envelope}
    rescue
      e -> {:error, {:deserialization_failed, e}}
    end
  end

  # Private helpers

  defp generate_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "dil_#{timestamp}_#{random}"
  end

  defp compute_lineage_depth([]), do: 0
  defp compute_lineage_depth(parent_ids), do: length(parent_ids)

  defp generate_signature(%__MODULE__{} = envelope) do
    content =
      envelope
      |> Map.from_struct()
      |> Map.drop([:signature, :audit_events])
      |> :erlang.term_to_binary()

    :crypto.hash(:sha256, content)
  end

  defp maybe_format_datetime(map, key) do
    case Map.get(map, key) do
      nil -> map
      dt -> Map.put(map, key, DateTime.to_iso8601(dt))
    end
  end

  defp parse_decision_type(type) when is_atom(type), do: type
  defp parse_decision_type(type) when is_binary(type), do: String.to_existing_atom(type)

  defp parse_float(f) when is_float(f), do: f
  defp parse_float(i) when is_integer(i), do: i / 1

  defp parse_datetime(%DateTime{} = dt), do: dt
  defp parse_datetime(str) when is_binary(str), do: DateTime.from_iso8601(str) |> elem(1)

  defp parse_validation_level(nil), do: :l1
  defp parse_validation_level(level) when is_atom(level), do: level
  defp parse_validation_level(level) when is_binary(level), do: String.to_existing_atom(level)
end

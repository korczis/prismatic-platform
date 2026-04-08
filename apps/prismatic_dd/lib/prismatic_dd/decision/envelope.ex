defmodule PrismaticDd.Decision.Envelope do
  @moduledoc """
  Canonical decision output contract.

  Every decision the system produces MUST be wrapped in an Envelope.
  This is the auditable, serializable, reproducible unit of decision output.

  ## Fields

  - `case_id` - UUID of the DecisionCase
  - `subject_id` - Subject identifier (ICO, name, etc.)
  - `subject_type` - "company" | "person" | "deal" | "asset"
  - `verdict` - "proceed" | "proceed_with_conditions" | "caution" | "halt"
  - `risk_score` - 0-100 composite risk score
  - `confidence` - 0.0-1.0 confidence in the verdict
  - `risk_level` - :low | :medium | :high | :critical
  - `reasons` - Top drivers for the verdict
  - `counter_evidence` - Evidence that contradicts the verdict
  - `evidence_refs` - List of evidence item IDs used
  - `uncertainty` - Epistemic/aleatoric decomposition
  - `hypotheses` - Ranked competing hypotheses
  - `explanation` - Structured explanation with provenance
  - `policy_version` - Version of scoring weights/thresholds used
  - `pipeline_telemetry` - Stage durations and metadata
  - `trace_id` - Unique trace identifier for audit
  - `generated_at` - UTC timestamp of generation

  ## Design Principles

  - Deterministic: same evidence + same policy -> same envelope
  - Auditable: every field traceable to specific evidence
  - Serializable: can be stored, transmitted, compared
  - Immutable: once generated, never modified (new envelope for updates)

  ## Examples

      {:ok, envelope} = Envelope.from_pipeline_result(case, result)
      envelope.verdict       # "caution"
      envelope.risk_score    # 62.5
      envelope.confidence    # 0.73
      envelope.trace_id      # "dec_a1b2c3d4..."

  """

  @type t :: %__MODULE__{
          case_id: Ecto.UUID.t(),
          subject_id: String.t(),
          subject_type: String.t(),
          verdict: String.t(),
          risk_score: float(),
          confidence: float(),
          risk_level: atom(),
          reasons: [map()],
          counter_evidence: [map()],
          evidence_refs: [Ecto.UUID.t()],
          uncertainty: map(),
          hypotheses: [map()],
          explanation: map() | nil,
          policy_version: String.t(),
          pipeline_telemetry: map(),
          trace_id: String.t(),
          generated_at: DateTime.t()
        }

  @enforce_keys [
    :case_id,
    :subject_id,
    :subject_type,
    :verdict,
    :risk_score,
    :confidence,
    :risk_level,
    :reasons,
    :evidence_refs,
    :policy_version,
    :trace_id,
    :generated_at
  ]

  defstruct [
    :case_id,
    :subject_id,
    :subject_type,
    :verdict,
    :risk_score,
    :confidence,
    :risk_level,
    :reasons,
    :counter_evidence,
    :evidence_refs,
    :uncertainty,
    :hypotheses,
    :explanation,
    :policy_version,
    :pipeline_telemetry,
    :trace_id,
    :generated_at
  ]

  @current_policy_version "1.0.0"

  @doc """
  Builds a DecisionEnvelope from a pipeline result and decision case.

  This is the canonical way to produce a decision output. The pipeline
  result comes from `PrismaticDd.Decision.Pipeline.run/4`.

  ## Examples

      {:ok, result} = Pipeline.run(case, evidence, hypotheses)
      {:ok, envelope} = Envelope.from_pipeline_result(case, evidence, result)

  """
  @spec from_pipeline_result(map(), [map()], map()) :: {:ok, t()} | {:error, term()}
  def from_pipeline_result(decision_case, evidence, pipeline_result) do
    envelope = %__MODULE__{
      case_id: decision_case.id,
      subject_id: decision_case.subject_name,
      subject_type: decision_case.subject_type,
      verdict: get_in(pipeline_result, [:recommendation, :verdict]) || "unknown",
      risk_score: get_in(pipeline_result, [:scorecard, :overall_score]) || 0.0,
      confidence: get_in(pipeline_result, [:recommendation, :confidence]) || 0.0,
      risk_level: derive_risk_level(pipeline_result),
      reasons: get_in(pipeline_result, [:recommendation, :top_drivers]) || [],
      counter_evidence: get_in(pipeline_result, [:recommendation, :counter_evidence]) || [],
      evidence_refs: Enum.map(evidence, &extract_evidence_id/1),
      uncertainty: Map.get(pipeline_result, :uncertainty, %{}),
      hypotheses: Map.get(pipeline_result, :hypotheses, []),
      explanation: Map.get(pipeline_result, :explanation),
      policy_version: @current_policy_version,
      pipeline_telemetry: Map.get(pipeline_result, :telemetry, %{}),
      trace_id: generate_trace_id(),
      generated_at: DateTime.utc_now()
    }

    {:ok, envelope}
  end

  @doc """
  Serializes an envelope to a plain map suitable for JSON encoding or storage.

  ## Examples

      map = Envelope.to_map(envelope)
      Jason.encode!(map)

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = envelope) do
    %{
      case_id: envelope.case_id,
      subject_id: envelope.subject_id,
      subject_type: envelope.subject_type,
      verdict: envelope.verdict,
      risk_score: envelope.risk_score,
      confidence: envelope.confidence,
      risk_level: to_string(envelope.risk_level),
      reasons: envelope.reasons,
      counter_evidence: envelope.counter_evidence || [],
      evidence_refs: envelope.evidence_refs,
      uncertainty: serialize_uncertainty(envelope.uncertainty),
      hypotheses: envelope.hypotheses,
      explanation: envelope.explanation,
      policy_version: envelope.policy_version,
      pipeline_telemetry: envelope.pipeline_telemetry,
      trace_id: envelope.trace_id,
      generated_at: DateTime.to_iso8601(envelope.generated_at)
    }
  end

  @doc """
  Compares two envelopes to detect decision drift.

  Returns a map of fields that changed between the two envelopes.
  Useful for understanding how a decision would change with updated evidence.

  ## Examples

      changes = Envelope.diff(old_envelope, new_envelope)
      changes.verdict_changed?  # true
      changes.score_delta       # -12.5

  """
  @spec diff(t(), t()) :: map()
  def diff(%__MODULE__{} = old, %__MODULE__{} = new) do
    %{
      verdict_changed?: old.verdict != new.verdict,
      score_delta: new.risk_score - old.risk_score,
      confidence_delta: new.confidence - old.confidence,
      risk_level_changed?: old.risk_level != new.risk_level,
      evidence_added: new.evidence_refs -- old.evidence_refs,
      evidence_removed: old.evidence_refs -- new.evidence_refs,
      policy_version_changed?: old.policy_version != new.policy_version
    }
  end

  @doc """
  Persists an envelope to the database for audit trail.

  Returns the inserted record or an error.

  ## Examples

      {:ok, record} = Envelope.persist(envelope, MyApp.Repo)

  """
  @spec persist(t(), module()) :: {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def persist(%__MODULE__{} = envelope, repo) do
    alias PrismaticDd.Schemas.DecisionEnvelopeRecord

    attrs = %{
      case_id: envelope.case_id,
      trace_id: envelope.trace_id,
      subject_id: envelope.subject_id,
      subject_type: envelope.subject_type,
      verdict: envelope.verdict,
      risk_score: envelope.risk_score,
      confidence: envelope.confidence,
      risk_level: to_string(envelope.risk_level),
      reasons: envelope.reasons || [],
      counter_evidence: envelope.counter_evidence || [],
      evidence_refs: Enum.reject(envelope.evidence_refs || [], &is_nil/1),
      uncertainty: serialize_uncertainty_for_db(envelope.uncertainty),
      hypotheses: envelope.hypotheses || [],
      explanation: envelope.explanation,
      policy_version: envelope.policy_version,
      pipeline_telemetry: envelope.pipeline_telemetry || %{}
    }

    %DecisionEnvelopeRecord{}
    |> DecisionEnvelopeRecord.changeset(attrs)
    |> repo.insert()
  end

  # --- Private ---

  defp derive_risk_level(pipeline_result) do
    case get_in(pipeline_result, [:recommendation, :risk_level]) do
      level when is_atom(level) -> level
      "low" -> :low
      "medium" -> :medium
      "high" -> :high
      "critical" -> :critical
      _ -> :unknown
    end
  end

  defp extract_evidence_id(%{id: id}), do: id
  defp extract_evidence_id(%{"id" => id}), do: id
  defp extract_evidence_id(_), do: nil

  defp generate_trace_id do
    "dec_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end

  defp serialize_uncertainty(uncertainty) when is_map(uncertainty) do
    uncertainty
    |> Map.take([:epistemic, :aleatoric, :total, :confidence_interval, :limiting_factors])
    |> Enum.map(fn
      {k, v} when is_tuple(v) -> {k, Tuple.to_list(v)}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  end

  defp serialize_uncertainty(_), do: %{}

  defp serialize_uncertainty_for_db(%{} = map) do
    map
    |> Enum.map(fn
      {k, v} when is_tuple(v) -> {k, Tuple.to_list(v)}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  end

  defp serialize_uncertainty_for_db(other), do: other || %{}
end

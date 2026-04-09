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

  # Allowed verdicts and risk levels mirror the persistence schema
  # (DecisionEnvelopeRecord). Keeping them here lets construction reject
  # invalid values *before* hitting the database.
  @allowed_verdicts ~w(proceed proceed_with_conditions caution halt unknown)
  @allowed_risk_levels [:low, :medium, :high, :critical, :unknown]

  @doc """
  Builds a DecisionEnvelope from a pipeline result and decision case.

  This is the canonical way to produce a decision output. The pipeline
  result comes from `PrismaticDd.Decision.Pipeline.run/4`.

  Returns `{:error, {:invalid_verdict, value}}` if the recommendation's
  verdict is not in the allowed set. Construction fails fast rather than
  letting the persistence layer reject it later.

  ## Options

  - `:policy_version` — explicit policy version string. Defaults to a
    derived identifier of the form `"scorer-<engine_version>/<profile>"`
    so the audit trail records *which* scoring rules produced the verdict.

  ## Examples

      {:ok, result} = Pipeline.run(case, evidence, hypotheses)
      {:ok, envelope} = Envelope.from_pipeline_result(case, evidence, result)

  """
  @spec from_pipeline_result(map(), [map()], map(), keyword()) ::
          {:ok, t()} | {:error, {:invalid_verdict, term()}}
  def from_pipeline_result(decision_case, evidence, pipeline_result, opts \\ []) do
    raw_verdict = get_in(pipeline_result, [:recommendation, :verdict]) || "unknown"

    if raw_verdict in @allowed_verdicts do
      envelope = %__MODULE__{
        case_id: decision_case.id,
        subject_id: subject_id_for(decision_case),
        subject_type: decision_case.subject_type,
        verdict: raw_verdict,
        risk_score: get_in(pipeline_result, [:scorecard, :overall_score]) || 0.0,
        confidence: get_in(pipeline_result, [:recommendation, :confidence]) || 0.0,
        risk_level: derive_risk_level(pipeline_result),
        reasons: get_in(pipeline_result, [:recommendation, :top_drivers]) || [],
        counter_evidence: get_in(pipeline_result, [:recommendation, :counter_evidence]) || [],
        evidence_refs: Enum.map(evidence, &extract_evidence_id/1),
        uncertainty: Map.get(pipeline_result, :uncertainty, %{}),
        hypotheses: Map.get(pipeline_result, :hypotheses, []),
        explanation: Map.get(pipeline_result, :explanation),
        policy_version: Keyword.get(opts, :policy_version) || derive_policy_version(pipeline_result),
        pipeline_telemetry: Map.get(pipeline_result, :telemetry, %{}),
        trace_id: generate_trace_id(),
        generated_at: DateTime.utc_now()
      }

      {:ok, envelope}
    else
      {:error, {:invalid_verdict, raw_verdict}}
    end
  end

  @doc """
  Computes the *effective confidence* — raw recommendation confidence
  attenuated by epistemic uncertainty.

  This is the value most callers actually want when communicating
  certainty to a human: it answers "how sure are we, given how much
  we know" rather than "how sure does the recommender claim to be".

  Aleatoric uncertainty is intentionally NOT subtracted — it represents
  irreducible domain noise and the recommender already prices it in via
  reliability variance.

      effective = confidence × (1 - epistemic)

  ## Examples

      iex> envelope = %PrismaticDd.Decision.Envelope{confidence: 0.8, uncertainty: %{epistemic: 0.25}, case_id: "x", subject_id: "x", subject_type: "x", verdict: "proceed", risk_score: 10.0, risk_level: :low, reasons: [], evidence_refs: [], policy_version: "x", trace_id: "x", generated_at: DateTime.utc_now()}
      iex> PrismaticDd.Decision.Envelope.effective_confidence(envelope)
      0.6

  """
  @spec effective_confidence(t()) :: float()
  def effective_confidence(%__MODULE__{confidence: c, uncertainty: u}) do
    epistemic = (is_map(u) && Map.get(u, :epistemic, 0.0)) || 0.0
    Float.round(c * (1.0 - epistemic), 4)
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
      effective_confidence: effective_confidence(envelope),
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
      level when level in @allowed_risk_levels -> level
      "low" -> :low
      "medium" -> :medium
      "high" -> :high
      "critical" -> :critical
      _ -> :unknown
    end
  end

  # Subject ID resolution: prefer a structural identifier (ICO, etc.) over
  # the human-readable name. Falls back through plausible field names so
  # the envelope still has *something* to point at.
  defp subject_id_for(dc) do
    Map.get(dc, :subject_identifier) ||
      Map.get(dc, :subject_ico) ||
      Map.get(dc, :external_id) ||
      Map.get(dc, :subject_name) ||
      "unknown"
  end

  # The "policy" that produced this decision is the combination of the
  # scoring engine and the active weight profile. Hardcoding "1.0.0" hides
  # the fact that policy v1.0 with profile=finance is materially different
  # from policy v1.0 with profile=hiring. We surface both.
  defp derive_policy_version(pipeline_result) do
    profile =
      get_in(pipeline_result, [:scorecard, :profile]) ||
        get_in(pipeline_result, [:telemetry, :scoring_profile]) ||
        "default"

    engine_version = safe_engine_version()
    "scorer-#{engine_version}/#{profile}"
  end

  defp safe_engine_version do
    if Code.ensure_loaded?(PrismaticDd.Core.Scorer) and
         function_exported?(PrismaticDd.Core.Scorer, :engine_version, 0) do
      PrismaticDd.Core.Scorer.engine_version()
    else
      "unknown"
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
    |> Map.new(fn
      {k, v} when is_tuple(v) -> {k, Tuple.to_list(v)}
      {k, v} -> {k, v}
    end)
  end

  defp serialize_uncertainty(_), do: %{}

  defp serialize_uncertainty_for_db(%{} = map) do
    map
    |> Map.new(fn
      {k, v} when is_tuple(v) -> {k, Tuple.to_list(v)}
      {k, v} -> {k, v}
    end)
  end

  defp serialize_uncertainty_for_db(other), do: other || %{}
end

defmodule PrismaticDd.Schemas.ReconciliationRecord do
  @moduledoc """
  Persisted reconciliation report comparing predicted vs actual outcomes.

  Stores the structured analysis of how well the system's recommendation
  matched reality, enabling long-term calibration tracking and audit.

  ## Verdict Alignment

  - `:aligned` - Recommendation matched reality
  - `:partially_aligned` - Some aspects matched
  - `:misaligned` - Recommendation was wrong
  - `:indeterminate` - Cannot determine alignment

  ## Confidence Calibration

  - `:well_calibrated` - Confidence reflected actual accuracy
  - `:overconfident` - System was too confident
  - `:underconfident` - System was too cautious
  - `:insufficient_data` - Not enough data to assess
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @verdict_alignments ~w(aligned partially_aligned misaligned indeterminate)
  @calibration_grades ~w(well_calibrated overconfident underconfident insufficient_data)

  schema "dd_reconciliation_records" do
    field :verdict_alignment, :string
    field :score_delta, :float
    field :confidence_calibration, :string
    field :confidence_error, :float

    field :evidence_analysis, :map, default: %{}
    field :diagnostics, {:array, :map}, default: []
    field :improvement_signals, {:array, :map}, default: []

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase
    belongs_to :outcome_record, PrismaticDd.Schemas.OutcomeRecord

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_case_id outcome_record_id verdict_alignment)a
  @optional_fields ~w(score_delta confidence_calibration confidence_error
    evidence_analysis diagnostics improvement_signals)a

  @doc """
  Changeset for creating a reconciliation record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:verdict_alignment, @verdict_alignments)
    |> validate_calibration()
    |> foreign_key_constraint(:decision_case_id)
    |> foreign_key_constraint(:outcome_record_id)
    |> unique_constraint(:outcome_record_id, name: :dd_reconciliation_records_outcome_record_id_index)
  end

  @doc """
  Creates a reconciliation record from a Reconciliation module report.
  """
  @spec from_report(map()) :: map()
  def from_report(report) do
    %{
      decision_case_id: report.decision_case_id,
      outcome_record_id: report.outcome_id,
      verdict_alignment: to_string(report.verdict_alignment),
      score_delta: report.score_delta,
      confidence_calibration: to_string(report.confidence_calibration),
      confidence_error: report.confidence_error,
      evidence_analysis: report.evidence_analysis,
      diagnostics: serialize_diagnostics(report.diagnostics),
      improvement_signals: serialize_signals(report.improvement_signals)
    }
  end

  defp validate_calibration(changeset) do
    case get_change(changeset, :confidence_calibration) do
      nil -> changeset
      value when value in @calibration_grades -> changeset
      _ -> add_error(changeset, :confidence_calibration, "must be one of: #{Enum.join(@calibration_grades, ", ")}")
    end
  end

  defp serialize_diagnostics(diagnostics) when is_list(diagnostics) do
    Enum.map(diagnostics, fn d ->
      %{
        "code" => to_string(Map.get(d, :code)),
        "severity" => to_string(Map.get(d, :severity)),
        "message" => Map.get(d, :message),
        "data" => stringify_keys(Map.get(d, :data, %{}))
      }
    end)
  end

  defp serialize_signals(signals) when is_list(signals) do
    Enum.map(signals, fn s ->
      %{
        "category" => to_string(Map.get(s, :category)),
        "direction" => to_string(Map.get(s, :direction)),
        "target" => Map.get(s, :target),
        "magnitude" => Map.get(s, :magnitude),
        "reason" => Map.get(s, :reason)
      }
    end)
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  defp stringify_keys(other), do: other
end

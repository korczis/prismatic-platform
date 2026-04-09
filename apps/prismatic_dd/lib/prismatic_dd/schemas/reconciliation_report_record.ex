defmodule PrismaticDd.Schemas.ReconciliationReportRecord do
  @moduledoc """
  Persisted reconciliation report for feedback loop tracking.

  A ReconciliationReportRecord captures the structured comparison between
  the decision engine's prediction and the actual outcome, enabling
  long-term calibration, trend analysis, and continuous improvement.

  ## Verdict Alignment

  - `aligned` - Decision matched the actual outcome
  - `misaligned` - Decision contradicted the actual outcome
  - `partial` - Some aspects aligned, others did not
  - `unknown` - Cannot determine alignment (insufficient data)

  ## Confidence Calibration

  - `well_calibrated` - Stated confidence reflected actual accuracy
  - `overconfident` - System was more confident than warranted
  - `underconfident` - System was less confident than warranted
  - `insufficient_data` - Not enough history to assess calibration
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @verdict_alignments ~w(aligned misaligned partial unknown)
  @calibration_grades ~w(well_calibrated overconfident underconfident insufficient_data)

  schema "dd_reconciliation_reports" do
    field(:trace_id, :string)
    field(:verdict_alignment, :string)
    field(:structural_alignment, :string)
    field(:alignment_disagreement, :boolean, default: false)
    field(:score_delta, :float)
    field(:confidence_calibration, :string)
    field(:confidence_error, :float)
    field(:evidence_analysis, :map, default: %{})
    field(:diagnostics, {:array, :map}, default: [])
    field(:improvement_signals, {:array, :map}, default: [])

    belongs_to(:decision_case, PrismaticDd.Schemas.DecisionCase, foreign_key: :case_id)
    belongs_to(:outcome, PrismaticDd.Schemas.OutcomeRecord, foreign_key: :outcome_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(case_id verdict_alignment score_delta confidence_calibration confidence_error)a
  @optional_fields ~w(outcome_id trace_id structural_alignment alignment_disagreement
    evidence_analysis diagnostics improvement_signals)a

  @doc """
  Changeset for creating or updating a reconciliation report record.

  ## Examples

      iex> changeset = ReconciliationReportRecord.changeset(%ReconciliationReportRecord{}, %{
      ...>   case_id: Ecto.UUID.generate(),
      ...>   verdict_alignment: "aligned",
      ...>   score_delta: 2.5,
      ...>   confidence_calibration: "well_calibrated",
      ...>   confidence_error: 0.05
      ...> })
      iex> changeset.valid?
      true

  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:verdict_alignment, @verdict_alignments)
    |> validate_inclusion(:structural_alignment, @verdict_alignments ++ [nil])
    |> validate_inclusion(:confidence_calibration, @calibration_grades)
    |> foreign_key_constraint(:case_id)
    |> foreign_key_constraint(:outcome_id)
  end

  @doc """
  Returns valid verdict alignment values.
  """
  @spec verdict_alignments() :: [String.t()]
  def verdict_alignments, do: @verdict_alignments

  @doc """
  Returns valid confidence calibration grades.
  """
  @spec calibration_grades() :: [String.t()]
  def calibration_grades, do: @calibration_grades
end

defmodule PrismaticDd.Schemas.CfoAssessment do
  @moduledoc """
  Persistent record for the CFO-grade Cyber Risk demo flow.

  Each assessment captures one end-to-end run:
  input (company + domain) → QuickInvestigate → Decision pipeline →
  CFO-readable summary → exportable report.

  The full envelope produced by `PrismaticDd.QuickInvestigate.run/2`
  is snapshotted into `envelope_snapshot` so the result page can
  render without re-running the pipeline.

  ## Status lifecycle

  `pending → running → completed | failed`

  ## CFO severity levels

  `informational | watch | actionable | urgent | critical`

  These map to verdicts produced by `PrismaticDd.Decision.RecommendationEngine`
  (proceed → informational, halt → critical, etc.).
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(pending running completed failed)
  @severity_levels ~w(informational watch actionable urgent critical)

  schema "dd_cfo_assessments" do
    field(:case_id, Ecto.UUID)
    field(:company_name, :string)
    field(:domain, :string)
    field(:notes, :string)
    field(:status, :string, default: "pending")
    field(:envelope_snapshot, :map, default: %{})
    field(:executive_summary, :string)
    field(:cfo_recommendation, :string)
    field(:cfo_severity_level, :string)
    field(:overall_score, :float)
    field(:confidence, :float)
    field(:error, :string)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(company_name)a
  @optional_fields ~w(case_id domain notes status envelope_snapshot
    executive_summary cfo_recommendation cfo_severity_level
    overall_score confidence error started_at completed_at)a

  @doc """
  Build a changeset for creating or updating an assessment.

  ## Examples

      iex> alias PrismaticDd.Schemas.CfoAssessment
      iex> changeset = CfoAssessment.changeset(%CfoAssessment{}, %{company_name: "Acme s.r.o."})
      iex> changeset.valid?
      true

  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> maybe_validate_severity()
    |> validate_number(:overall_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 100.0
    )
    |> validate_number(:confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_length(:company_name, min: 1, max: 500)
  end

  defp maybe_validate_severity(changeset) do
    case get_field(changeset, :cfo_severity_level) do
      nil -> changeset
      _ -> validate_inclusion(changeset, :cfo_severity_level, @severity_levels)
    end
  end

  @doc "Returns the list of valid status values."
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc "Returns the list of valid CFO severity levels (low → high)."
  @spec severity_levels() :: [String.t()]
  def severity_levels, do: @severity_levels
end

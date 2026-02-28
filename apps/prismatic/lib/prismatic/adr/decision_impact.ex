defmodule Prismatic.ADR.DecisionImpact do
  @moduledoc """
  Ecto schema for tracking ADR decision impact on codebase.

  Tracks metrics, test coverage, and decision validation over time.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.ADR.ADR

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          adr_id: binary(),
          adr: ADR.t() | Ecto.Association.NotLoaded.t(),
          files_changed: integer() | nil,
          lines_added: integer() | nil,
          lines_removed: integer() | nil,
          modules_affected: [String.t()],
          test_coverage_before: float() | nil,
          test_coverage_after: float() | nil,
          tests_added: integer() | nil,
          quality_score_before: integer() | nil,
          quality_score_after: integer() | nil,
          warnings_before: integer() | nil,
          warnings_after: integer() | nil,
          performance_baseline: map() | nil,
          performance_current: map() | nil,
          assumptions_validated: [map()],
          risks_realized: [map()],
          success_criteria: [map()],
          success_rate: float() | nil,
          snapshot_timestamp: DateTime.t() | nil,
          git_commit_sha: String.t() | nil,
          git_branch: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "decision_impacts" do
    belongs_to :adr, ADR, type: :binary_id

    # Code impact metrics
    field :files_changed, :integer
    field :lines_added, :integer
    field :lines_removed, :integer
    field :modules_affected, {:array, :string}, default: []

    # Test coverage metrics
    field :test_coverage_before, :float
    field :test_coverage_after, :float
    field :tests_added, :integer

    # Quality metrics
    field :quality_score_before, :integer
    field :quality_score_after, :integer
    field :warnings_before, :integer
    field :warnings_after, :integer

    # Performance metrics
    field :performance_baseline, :map
    field :performance_current, :map

    # Validation results
    field :assumptions_validated, {:array, :map}, default: []
    field :risks_realized, {:array, :map}, default: []

    # Success metrics
    field :success_criteria, {:array, :map}, default: []
    field :success_rate, :float

    # Snapshot data
    field :snapshot_timestamp, :utc_datetime
    field :git_commit_sha, :string
    field :git_branch, :string

    # Metadata
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating impact record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(impact, attrs) do
    impact
    |> cast(attrs, [
      :adr_id,
      :files_changed,
      :lines_added,
      :lines_removed,
      :modules_affected,
      :test_coverage_before,
      :test_coverage_after,
      :tests_added,
      :quality_score_before,
      :quality_score_after,
      :warnings_before,
      :warnings_after,
      :performance_baseline,
      :performance_current,
      :assumptions_validated,
      :risks_realized,
      :success_criteria,
      :success_rate,
      :snapshot_timestamp,
      :git_commit_sha,
      :git_branch,
      :metadata
    ])
    |> validate_required([:adr_id, :snapshot_timestamp])
    |> validate_number(:test_coverage_before,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 100.0
    )
    |> validate_number(:test_coverage_after,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 100.0
    )
    |> validate_number(:quality_score_before,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:quality_score_after,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:adr_id)
  end

  @doc """
  Calculate impact score (0-100).
  """
  @spec calculate_impact_score(t()) :: integer()
  def calculate_impact_score(impact) do
    scores = []

    # Code churn score (max 25)
    code_churn = (impact.files_changed || 0) + div(impact.lines_added || 0, 100)
    scores = [min(25, code_churn) | scores]

    # Test coverage improvement (max 25)
    coverage_delta = (impact.test_coverage_after || 0.0) - (impact.test_coverage_before || 0.0)
    scores = [min(25, max(0, trunc(coverage_delta * 2.5))) | scores]

    # Quality improvement (max 25)
    quality_delta = (impact.quality_score_after || 0) - (impact.quality_score_before || 0)
    scores = [min(25, max(0, quality_delta)) | scores]

    # Success rate (max 25)
    success_score = trunc((impact.success_rate || 0.0) * 25)
    scores = [success_score | scores]

    Enum.sum(scores)
  end

  @doc """
  Check if decision is meeting success criteria.
  """
  @spec meeting_success_criteria?(t()) :: boolean()
  def meeting_success_criteria?(impact) do
    (impact.success_rate || 0.0) >= 0.7 &&
      (impact.test_coverage_after || 0.0) >= (impact.test_coverage_before || 0.0) &&
      (impact.quality_score_after || 0) >= (impact.quality_score_before || 0)
  end
end

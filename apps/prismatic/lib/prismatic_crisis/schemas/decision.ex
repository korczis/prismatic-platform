defmodule PrismaticCrisis.Schemas.Decision do
  @moduledoc """
  Schema for individual decisions made during crisis exercises.

  Records each decision point in a crisis exercise including the chosen option,
  risk assessment, consequences, and performance metrics. Decisions are immutable
  once recorded and form the audit trail for exercise replay and analysis.

  ## Fields

  - `id` - UUID primary key
  - `exercise_id` - Foreign key to the parent Exercise
  - `step_number` - The scenario step at which this decision was made
  - `option_id` - Identifier of the chosen option (e.g., "hn_1_calm")
  - `option_text` - Full text of the chosen option
  - `risk_level` - Risk assessment of the chosen option (low, medium, high)
  - `consequence_type` - Type of consequence (success, warning, danger, info)
  - `consequence_text` - Narrative consequence text
  - `impact` - Impact assessment (positive, neutral, negative, critical)
  - `score_impact` - Points added or subtracted from exercise score
  - `trust_delta` - Change in trust/rapport level
  - `response_time_ms` - Time taken to make the decision in milliseconds
  - `metadata` - Additional decision metadata
  - `decided_at` - Timestamp when the decision was made

  ## Associations

  - `belongs_to :exercise` - The exercise this decision belongs to
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          exercise_id: Ecto.UUID.t(),
          step_number: pos_integer(),
          option_id: String.t(),
          option_text: String.t() | nil,
          risk_level: String.t() | nil,
          consequence_type: String.t() | nil,
          consequence_text: String.t() | nil,
          impact: String.t() | nil,
          score_impact: number(),
          trust_delta: number(),
          response_time_ms: non_neg_integer() | nil,
          metadata: map(),
          decided_at: DateTime.t(),
          exercise: PrismaticCrisis.Schemas.Exercise.t() | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crisis_decisions" do
    field :step_number, :integer
    field :option_id, :string
    field :option_text, :string
    field :risk_level, :string
    field :consequence_type, :string
    field :consequence_text, :string
    field :impact, :string
    field :score_impact, :float, default: 0.0
    field :trust_delta, :float, default: 0.0
    field :response_time_ms, :integer
    field :metadata, :map, default: %{}
    field :decided_at, :utc_datetime

    belongs_to :exercise, PrismaticCrisis.Schemas.Exercise

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields [:exercise_id, :step_number, :option_id, :decided_at]
  @optional_fields [
    :option_text,
    :risk_level,
    :consequence_type,
    :consequence_text,
    :impact,
    :score_impact,
    :trust_delta,
    :response_time_ms,
    :metadata
  ]

  @valid_risk_levels ~w(low medium high)
  @valid_consequence_types ~w(success warning danger info)
  @valid_impacts ~w(positive neutral negative critical)

  @doc """
  Creates a changeset for a Decision record.

  ## Validations

  - `exercise_id` - Required, must reference valid exercise
  - `step_number` - Required, must be > 0
  - `option_id` - Required
  - `decided_at` - Required
  - `risk_level` - Must be one of: #{Enum.join(@valid_risk_levels, ", ")}
  - `consequence_type` - Must be one of: #{Enum.join(@valid_consequence_types, ", ")}
  - `impact` - Must be one of: #{Enum.join(@valid_impacts, ", ")}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(decision, attrs) do
    decision
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:step_number, greater_than: 0)
    |> validate_inclusion(:risk_level, @valid_risk_levels)
    |> validate_inclusion(:consequence_type, @valid_consequence_types)
    |> validate_inclusion(:impact, @valid_impacts)
    |> validate_number(:response_time_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:exercise_id)
  end
end

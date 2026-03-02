defmodule PrismaticCrisis.Schemas.Exercise do
  @moduledoc """
  Schema for crisis simulation exercises stored in PostgreSQL.

  An Exercise represents a single user's attempt at a crisis scenario. It tracks
  the exercise lifecycle from start to completion, including current step, score,
  trust level, and elapsed time. Each exercise belongs to a ScenarioTemplate and
  contains all state needed to resume or review the exercise.

  ## Fields

  - `id` - UUID primary key
  - `template_id` - Foreign key to the ScenarioTemplate used
  - `user_id` - Identifier of the user running the exercise
  - `scenario_type` - Denormalized scenario type for quick filtering
  - `status` - Exercise lifecycle status
  - `current_step` - Current step number in the scenario progression
  - `score` - Accumulated score from decisions
  - `trust_level` - Current trust/rapport level with scenario subjects
  - `time_elapsed_seconds` - Total elapsed time in seconds
  - `state_data` - Full exercise state snapshot for resumption
  - `metadata` - Additional exercise metadata
  - `started_at` - When the exercise was started
  - `completed_at` - When the exercise was completed or abandoned

  ## Associations

  - `belongs_to :template` - The ScenarioTemplate this exercise is based on
  - `has_many :decisions` - All decisions made during this exercise
  - `has_one :replay` - Generated replay analysis for completed exercises
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type status :: :pending | :active | :paused | :completed | :failed | :abandoned

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          template_id: Ecto.UUID.t() | nil,
          user_id: String.t(),
          scenario_type: String.t(),
          status: status(),
          current_step: non_neg_integer(),
          score: number(),
          trust_level: number(),
          time_elapsed_seconds: non_neg_integer(),
          state_data: map(),
          metadata: map(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          template: PrismaticCrisis.Schemas.ScenarioTemplate.t() | Ecto.Association.NotLoaded.t(),
          decisions: [PrismaticCrisis.Schemas.Decision.t()] | Ecto.Association.NotLoaded.t(),
          replay: PrismaticCrisis.Schemas.Replay.t() | nil | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending active paused completed failed abandoned)

  schema "crisis_exercises" do
    field :user_id, :string
    field :scenario_type, :string
    field :status, :string, default: "active"
    field :current_step, :integer, default: 1
    field :score, :float, default: 0.0
    field :trust_level, :float, default: 50.0
    field :time_elapsed_seconds, :integer, default: 0
    field :state_data, :map, default: %{}
    field :metadata, :map, default: %{}
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    belongs_to :template, PrismaticCrisis.Schemas.ScenarioTemplate
    has_many :decisions, PrismaticCrisis.Schemas.Decision
    has_one :replay, PrismaticCrisis.Schemas.Replay

    timestamps(type: :utc_datetime)
  end

  @required_fields [:user_id, :scenario_type]
  @optional_fields [
    :template_id,
    :status,
    :current_step,
    :score,
    :trust_level,
    :time_elapsed_seconds,
    :state_data,
    :metadata,
    :started_at,
    :completed_at
  ]

  @doc """
  Creates a changeset for an Exercise.

  ## Validations

  - `user_id` - Required
  - `scenario_type` - Required
  - `status` - Must be one of: #{Enum.join(@valid_statuses, ", ")}
  - `current_step` - Must be >= 0
  - `score` - Numeric
  - `trust_level` - Between 0 and 100
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(exercise, attrs) do
    exercise
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:current_step, greater_than_or_equal_to: 0)
    |> validate_number(:trust_level, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> foreign_key_constraint(:template_id)
  end

  @doc """
  Creates a changeset for updating exercise state during progression.

  Accepts only mutable state fields, not identity fields.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(exercise, attrs) do
    exercise
    |> cast(attrs, [
      :status,
      :current_step,
      :score,
      :trust_level,
      :time_elapsed_seconds,
      :state_data,
      :metadata,
      :completed_at
    ])
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:current_step, greater_than_or_equal_to: 0)
    |> validate_number(:trust_level, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
  end
end

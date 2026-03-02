defmodule PrismaticCrisis.Schemas.UserProgress do
  @moduledoc """
  Schema for tracking cumulative user progress in crisis simulations.

  Maintains per-user aggregate statistics including total points, completed
  scenario counts, per-scenario-type best scores, attempt counts, and
  experience/level progression. This is the persistent equivalent of the
  ETS-backed `PrismaticCrisis.ProgressTracker`.

  ## Fields

  - `id` - UUID primary key
  - `user_id` - Unique user identifier
  - `total_points` - Cumulative points earned across all exercises
  - `completed_scenarios` - Total number of completed scenario exercises
  - `scenario_scores` - Map of scenario_type to best score achieved
  - `scenario_attempts` - Map of scenario_type to total attempt count
  - `level` - Current user level based on experience points
  - `experience_points` - Total experience points for leveling
  - `last_activity_at` - Timestamp of the most recent exercise activity
  - `metadata` - Additional progress metadata

  ## Constraints

  - `user_id` has a unique constraint (one progress record per user)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          user_id: String.t(),
          total_points: non_neg_integer(),
          completed_scenarios: non_neg_integer(),
          scenario_scores: map(),
          scenario_attempts: map(),
          level: non_neg_integer(),
          experience_points: non_neg_integer(),
          last_activity_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crisis_user_progress" do
    field :user_id, :string
    field :total_points, :integer, default: 0
    field :completed_scenarios, :integer, default: 0
    field :scenario_scores, :map, default: %{}
    field :scenario_attempts, :map, default: %{}
    field :level, :integer, default: 1
    field :experience_points, :integer, default: 0
    field :last_activity_at, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @required_fields [:user_id]
  @optional_fields [
    :total_points,
    :completed_scenarios,
    :scenario_scores,
    :scenario_attempts,
    :level,
    :experience_points,
    :last_activity_at,
    :metadata
  ]

  @doc """
  Creates a changeset for UserProgress.

  ## Validations

  - `user_id` - Required, unique
  - `total_points` - Must be >= 0
  - `completed_scenarios` - Must be >= 0
  - `level` - Must be >= 1
  - `experience_points` - Must be >= 0
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(progress, attrs) do
    progress
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint(:user_id)
    |> validate_number(:total_points, greater_than_or_equal_to: 0)
    |> validate_number(:completed_scenarios, greater_than_or_equal_to: 0)
    |> validate_number(:level, greater_than_or_equal_to: 1)
    |> validate_number(:experience_points, greater_than_or_equal_to: 0)
  end

  @doc """
  Creates an update changeset for progress after exercise completion.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(progress, attrs) do
    progress
    |> cast(attrs, [
      :total_points,
      :completed_scenarios,
      :scenario_scores,
      :scenario_attempts,
      :level,
      :experience_points,
      :last_activity_at,
      :metadata
    ])
    |> validate_number(:total_points, greater_than_or_equal_to: 0)
    |> validate_number(:completed_scenarios, greater_than_or_equal_to: 0)
    |> validate_number(:level, greater_than_or_equal_to: 1)
    |> validate_number(:experience_points, greater_than_or_equal_to: 0)
  end
end

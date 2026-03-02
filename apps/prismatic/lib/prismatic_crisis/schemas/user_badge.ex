defmodule PrismaticCrisis.Schemas.UserBadge do
  @moduledoc """
  Schema for user badge awards in the crisis simulation system.

  Records each badge earned by a user, including the badge definition details
  and the timestamp when it was earned. This is the persistent, database-backed
  equivalent of the ETS-backed `PrismaticCrisis.BadgeSystem`.

  ## Fields

  - `id` - UUID primary key
  - `user_id` - Identifier of the user who earned the badge
  - `badge_id` - Unique badge type identifier (e.g., "first_responder", "perfect_score")
  - `badge_name` - Human-readable badge name
  - `badge_description` - Description of what the badge represents
  - `badge_icon` - Icon identifier for UI rendering
  - `points_awarded` - Points awarded when this badge was earned
  - `earned_at` - Timestamp when the badge was earned
  - `metadata` - Additional badge metadata

  ## Constraints

  - Unique constraint on `[user_id, badge_id]` - each user earns each badge at most once
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          user_id: String.t(),
          badge_id: String.t(),
          badge_name: String.t(),
          badge_description: String.t() | nil,
          badge_icon: String.t() | nil,
          points_awarded: non_neg_integer(),
          earned_at: DateTime.t(),
          metadata: map(),
          inserted_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crisis_user_badges" do
    field :user_id, :string
    field :badge_id, :string
    field :badge_name, :string
    field :badge_description, :string
    field :badge_icon, :string
    field :points_awarded, :integer, default: 0
    field :earned_at, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields [:user_id, :badge_id, :badge_name, :earned_at]
  @optional_fields [:badge_description, :badge_icon, :points_awarded, :metadata]

  @doc """
  Creates a changeset for a UserBadge award.

  ## Validations

  - `user_id` - Required
  - `badge_id` - Required
  - `badge_name` - Required
  - `earned_at` - Required
  - `points_awarded` - Must be >= 0
  - Unique constraint on `[user_id, badge_id]`
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(badge, attrs) do
    badge
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:points_awarded, greater_than_or_equal_to: 0)
    |> unique_constraint([:user_id, :badge_id],
      name: :crisis_user_badges_user_id_badge_id_index
    )
  end
end

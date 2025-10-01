defmodule SocialCore.Schema.Relationship do
  @moduledoc """
  Core social relationship schema representing connections between profiles.

  ## Relationship Types

  * `follows` - Source follows target
  * `friend` - Mutual friendship (Facebook)
  * `connection` - Professional connection (LinkedIn)
  * `subscriber` - Source subscribes to target
  * `member` - Source is member of target (groups/pages)

  ## Fields

  * `source_profile_id` - Profile initiating the relationship
  * `target_profile_id` - Profile receiving the relationship
  * `relationship_type` - Type of relationship
  * `platform` - Platform where relationship exists
  * `metadata` - Additional relationship data
  * `first_seen_at` - When relationship was first observed
  * `last_seen_at` - When relationship was last confirmed
  * `ended_at` - When relationship ended (if applicable)

  ## Examples

      iex> relationship = %SocialCore.Schema.Relationship{
      ...>   relationship_type: "follows",
      ...>   platform: "facebook"
      ...> }
      iex> relationship.relationship_type
      "follows"

  """

  use Ecto.Schema
  import Ecto.Changeset

  alias SocialCore.Schema.Profile

  @type t :: %__MODULE__{
          id: binary() | nil,
          source_profile_id: binary(),
          target_profile_id: binary(),
          source_profile: Profile.t() | Ecto.Association.NotLoaded.t() | nil,
          target_profile: Profile.t() | Ecto.Association.NotLoaded.t() | nil,
          relationship_type: String.t(),
          platform: String.t(),
          metadata: map() | nil,
          first_seen_at: DateTime.t() | nil,
          last_seen_at: DateTime.t() | nil,
          ended_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "social_relationships" do
    belongs_to :source_profile, Profile, foreign_key: :source_profile_id
    belongs_to :target_profile, Profile, foreign_key: :target_profile_id

    field :relationship_type, :string
    field :platform, :string
    field :metadata, :map, default: %{}
    field :first_seen_at, :utc_datetime_usec
    field :last_seen_at, :utc_datetime_usec
    field :ended_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_profile_id target_profile_id relationship_type platform)a
  @optional_fields ~w(metadata first_seen_at last_seen_at ended_at)a

  @doc """
  Creates a changeset for a relationship.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(relationship, attrs) do
    relationship
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_relationship_type()
    |> validate_platform()
    |> validate_not_self_relationship()
    |> foreign_key_constraint(:source_profile_id)
    |> foreign_key_constraint(:target_profile_id)
    |> unique_constraint([:source_profile_id, :target_profile_id, :relationship_type, :platform],
      name: :social_relationships_unique_index
    )
    |> set_timestamps()
  end

  @doc """
  Marks a relationship as ended.
  """
  @spec mark_ended(t()) :: Ecto.Changeset.t()
  def mark_ended(relationship) do
    change(relationship, %{ended_at: DateTime.utc_now()})
  end

  @doc """
  Updates the last seen timestamp.
  """
  @spec touch_last_seen(t()) :: Ecto.Changeset.t()
  def touch_last_seen(relationship) do
    now = DateTime.utc_now()

    relationship
    |> change(%{last_seen_at: now})
    |> change(%{first_seen_at: relationship.first_seen_at || now})
  end

  # Private functions

  defp validate_relationship_type(changeset) do
    validate_inclusion(changeset, :relationship_type, valid_relationship_types(),
      message: "must be one of: #{Enum.join(valid_relationship_types(), ", ")}"
    )
  end

  defp valid_relationship_types do
    ["follows", "friend", "connection", "subscriber", "member", "blocked"]
  end

  defp validate_platform(changeset) do
    validate_inclusion(changeset, :platform, valid_platforms(),
      message: "must be one of: #{Enum.join(valid_platforms(), ", ")}"
    )
  end

  defp valid_platforms do
    ["facebook", "linkedin", "twitter", "instagram", "tiktok", "youtube", "github"]
  end

  defp validate_not_self_relationship(changeset) do
    source_id = get_field(changeset, :source_profile_id)
    target_id = get_field(changeset, :target_profile_id)

    if source_id && target_id && source_id == target_id do
      add_error(changeset, :target_profile_id, "cannot create relationship with self")
    else
      changeset
    end
  end

  defp set_timestamps(changeset) do
    now = DateTime.utc_now()

    changeset
    |> put_change(:first_seen_at, get_field(changeset, :first_seen_at) || now)
    |> put_change(:last_seen_at, now)
  end
end

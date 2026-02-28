defmodule PrismaticSocialCore.Schema.Profile do
  @moduledoc """
  Core social profile schema representing a unified view of a social media profile
  across multiple platforms.

  ## Fields

  * `platform` - Source platform (facebook, linkedin, twitter, instagram, etc.)
  * `platform_id` - Unique identifier on the source platform
  * `username` - Platform username/handle
  * `display_name` - Display name on the platform
  * `bio` - Profile biography/description
  * `avatar_url` - Profile picture URL
  * `cover_url` - Cover/banner image URL
  * `location` - Geographic location
  * `website` - Associated website URL
  * `verified` - Verification status on platform
  * `follower_count` - Number of followers
  * `following_count` - Number of accounts followed
  * `post_count` - Total number of posts/updates
  * `metadata` - Additional platform-specific data
  * `first_seen_at` - When this profile was first observed
  * `last_seen_at` - When this profile was last observed
  * `last_updated_at` - When profile data was last updated

  ## Examples

      iex> profile = %PrismaticSocialCore.Schema.Profile{
      ...>   platform: "facebook",
      ...>   platform_id: "123456789",
      ...>   username: "john.doe",
      ...>   display_name: "John Doe"
      ...> }
      iex> profile.platform
      "facebook"

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary() | nil,
          platform: String.t(),
          platform_id: String.t(),
          username: String.t() | nil,
          display_name: String.t() | nil,
          bio: String.t() | nil,
          avatar_url: String.t() | nil,
          cover_url: String.t() | nil,
          location: String.t() | nil,
          website: String.t() | nil,
          verified: boolean() | nil,
          follower_count: integer() | nil,
          following_count: integer() | nil,
          post_count: integer() | nil,
          metadata: map() | nil,
          first_seen_at: DateTime.t() | nil,
          last_seen_at: DateTime.t() | nil,
          last_updated_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "social_profiles" do
    field(:platform, :string)
    field(:platform_id, :string)
    field(:username, :string)
    field(:display_name, :string)
    field(:bio, :string)
    field(:avatar_url, :string)
    field(:cover_url, :string)
    field(:location, :string)
    field(:website, :string)
    field(:verified, :boolean, default: false)
    field(:follower_count, :integer)
    field(:following_count, :integer)
    field(:post_count, :integer)
    field(:metadata, :map, default: %{})
    field(:first_seen_at, :utc_datetime_usec)
    field(:last_seen_at, :utc_datetime_usec)
    field(:last_updated_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(platform platform_id)a
  @optional_fields ~w(username display_name bio avatar_url cover_url location website
                     verified follower_count following_count post_count metadata
                     first_seen_at last_seen_at last_updated_at)a

  @doc """
  Creates a changeset for a profile.

  ## Examples

      iex> changeset = PrismaticSocialCore.Schema.Profile.changeset(%PrismaticSocialCore.Schema.Profile{}, %{
      ...>   platform: "facebook",
      ...>   platform_id: "123456789"
      ...> })
      iex> changeset.valid?
      true

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_platform()
    |> unique_constraint([:platform, :platform_id],
      name: :social_profiles_platform_platform_id_index
    )
  end

  @doc """
  Updates the last seen timestamp.
  """
  @spec touch_last_seen(t()) :: Ecto.Changeset.t()
  def touch_last_seen(profile) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    profile
    |> change(%{last_seen_at: now})
    |> change(%{first_seen_at: profile.first_seen_at || now})
  end

  # Private functions

  defp validate_platform(changeset) do
    validate_inclusion(changeset, :platform, valid_platforms(),
      message: "must be one of: #{Enum.join(valid_platforms(), ", ")}"
    )
  end

  defp valid_platforms do
    ["facebook", "linkedin", "twitter", "instagram", "tiktok", "youtube", "github"]
  end

  # Timestamp setting function - reserved for future automatic timestamp management
  # defp set_timestamps(changeset) do
  #   now = DateTime.utc_now() |> DateTime.truncate(:second)
  #
  #   changeset
  #   |> put_change(:first_seen_at, get_field(changeset, :first_seen_at) || now)
  #   |> put_change(:last_seen_at, now)
  #   |> put_change(:last_updated_at, now)
  # end
end

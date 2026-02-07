defmodule PrismaticSocialCore.Schema.Post do
  @moduledoc """
  Core social post/content schema representing a unified view of social media posts
  across multiple platforms.

  ## Fields

  * `profile_id` - Reference to the author profile
  * `platform` - Source platform
  * `platform_id` - Unique identifier on the source platform
  * `post_type` - Type of post (post, story, reel, video, etc.)
  * `content` - Text content of the post
  * `media_urls` - List of media URLs (images, videos)
  * `link_url` - Shared link URL
  * `hashtags` - List of hashtags used
  * `mentions` - List of mentioned users
  * `like_count` - Number of likes/reactions
  * `comment_count` - Number of comments
  * `share_count` - Number of shares/retweets
  * `view_count` - Number of views
  * `engagement_score` - Calculated engagement metric
  * `metadata` - Additional platform-specific data
  * `published_at` - When the post was published
  * `captured_at` - When we captured this post
  * `deleted_at` - When the post was deleted (if applicable)

  ## Examples

      iex> post = %PrismaticSocialCore.Schema.Post{
      ...>   platform: "facebook",
      ...>   platform_id: "post_123",
      ...>   content: "Hello world!"
      ...> }
      iex> post.content
      "Hello world!"

  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticSocialCore.Schema.Profile

  @type t :: %__MODULE__{
          id: binary() | nil,
          profile_id: binary() | nil,
          profile: Profile.t() | Ecto.Association.NotLoaded.t() | nil,
          platform: String.t(),
          platform_id: String.t(),
          post_type: String.t() | nil,
          content: String.t() | nil,
          media_urls: [String.t()] | nil,
          link_url: String.t() | nil,
          hashtags: [String.t()] | nil,
          mentions: [String.t()] | nil,
          like_count: integer() | nil,
          comment_count: integer() | nil,
          share_count: integer() | nil,
          view_count: integer() | nil,
          engagement_score: float() | nil,
          metadata: map() | nil,
          published_at: DateTime.t() | nil,
          captured_at: DateTime.t() | nil,
          deleted_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "social_posts" do
    belongs_to(:profile, Profile)

    field(:platform, :string)
    field(:platform_id, :string)
    field(:post_type, :string)
    field(:content, :string)
    field(:media_urls, {:array, :string}, default: [])
    field(:link_url, :string)
    field(:hashtags, {:array, :string}, default: [])
    field(:mentions, {:array, :string}, default: [])
    field(:like_count, :integer)
    field(:comment_count, :integer)
    field(:share_count, :integer)
    field(:view_count, :integer)
    field(:engagement_score, :float)
    field(:metadata, :map, default: %{})
    field(:published_at, :utc_datetime_usec)
    field(:captured_at, :utc_datetime_usec)
    field(:deleted_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(platform platform_id)a
  @optional_fields ~w(profile_id post_type content media_urls link_url hashtags mentions
                     like_count comment_count share_count view_count engagement_score
                     metadata published_at captured_at deleted_at)a

  @doc """
  Creates a changeset for a post.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(post, attrs) do
    post
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_platform()
    |> foreign_key_constraint(:profile_id)
    |> unique_constraint([:platform, :platform_id],
      name: :social_posts_platform_platform_id_index
    )
    |> calculate_engagement_score()
    |> set_captured_at()
  end

  @doc """
  Marks a post as deleted.
  """
  @spec mark_deleted(t()) :: Ecto.Changeset.t()
  def mark_deleted(post) do
    change(post, %{deleted_at: DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  @doc """
  Updates engagement metrics.
  """
  @spec update_engagement(t(), map()) :: Ecto.Changeset.t()
  def update_engagement(post, metrics) do
    post
    |> cast(metrics, [:like_count, :comment_count, :share_count, :view_count])
    |> calculate_engagement_score()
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

  defp calculate_engagement_score(changeset) do
    with true <- changeset.valid?,
         likes when not is_nil(likes) <- get_field(changeset, :like_count),
         comments when not is_nil(comments) <- get_field(changeset, :comment_count),
         shares when not is_nil(shares) <- get_field(changeset, :share_count) do
      # Weighted engagement score: likes (1x) + comments (2x) + shares (3x)
      score = likes * 1.0 + comments * 2.0 + shares * 3.0
      put_change(changeset, :engagement_score, score)
    else
      _ -> changeset
    end
  end

  defp set_captured_at(changeset) do
    if get_field(changeset, :captured_at) do
      changeset
    else
      put_change(changeset, :captured_at, DateTime.utc_now() |> DateTime.truncate(:second))
    end
  end
end

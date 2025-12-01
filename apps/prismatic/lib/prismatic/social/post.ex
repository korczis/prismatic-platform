defmodule Prismatic.Social.Post do
  @moduledoc """
  Represents a social media post created and managed by a persona.

  Posts can be drafted, scheduled, or published across persona channels.
  Supports text content, media attachments, and engagement metrics tracking.

  ## Fields

  - `id` - UUID primary key
  - `persona_id` - Reference to persona that created the post
  - `channel_id` - Reference to channel where post was/will be published
  - `content` - Post text content
  - `media_urls` - List of media attachment URLs
  - `status` - Post lifecycle status (:draft, :scheduled, :published, :failed, :deleted)
  - `scheduled_at` - When the post should be published (if scheduled)
  - `published_at` - When the post was actually published
  - `failed_at` - When publishing failed (if status is :failed)
  - `platform_post_id` - External platform's post ID after publishing
  - `metrics` - Engagement metrics (likes, shares, comments, impressions)
  - `error_message` - Error details if publishing failed
  - `retry_count` - Number of retry attempts
  - `metadata` - Additional extensible metadata

  ## Status Flow

      draft → scheduled → published
                  ↓
                failed → (retry) → published

  ## Examples

      # Draft post
      %Post{
        content: "Exciting new developments in AI...",
        status: :draft,
        metadata: %{"tags" => ["ai", "tech"]}
      }

      # Scheduled post
      %Post{
        content: "Join our webinar tomorrow!",
        status: :scheduled,
        scheduled_at: ~U[2025-10-10 14:00:00Z],
        media_urls: ["https://example.com/image.jpg"]
      }

      # Published post with metrics
      %Post{
        content: "Great discussion today...",
        status: :published,
        published_at: ~U[2025-10-09 10:30:00Z],
        platform_post_id: "1234567890",
        metrics: %{
          "likes" => 42,
          "shares" => 7,
          "comments" => 5,
          "impressions" => 350
        }
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Social.{Persona, PersonaChannel}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type status :: :draft | :scheduled | :published | :failed | :deleted

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          persona_id: Ecto.UUID.t(),
          persona: Persona.t() | Ecto.Association.NotLoaded.t(),
          channel_id: Ecto.UUID.t() | nil,
          channel: PersonaChannel.t() | Ecto.Association.NotLoaded.t() | nil,
          content: String.t(),
          media_urls: [String.t()],
          status: status(),
          scheduled_at: DateTime.t() | nil,
          published_at: DateTime.t() | nil,
          failed_at: DateTime.t() | nil,
          platform_post_id: String.t() | nil,
          metrics: map(),
          error_message: String.t() | nil,
          retry_count: integer(),
          metadata: map(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "posts" do
    belongs_to :persona, Persona
    belongs_to :channel, PersonaChannel

    field :content, :string
    field :media_urls, {:array, :string}, default: []

    field :status, Ecto.Enum,
      values: [:draft, :scheduled, :published, :failed, :deleted],
      default: :draft

    field :scheduled_at, :utc_datetime
    field :published_at, :utc_datetime
    field :failed_at, :utc_datetime

    field :platform_post_id, :string
    field :metrics, :map, default: %{}
    field :error_message, :string
    field :retry_count, :integer, default: 0
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a new post.

  ## Required fields

  - `persona_id` - Must reference an existing persona
  - `content` - Must be non-empty

  ## Optional fields

  - `channel_id` - Required for scheduled/published posts
  - `media_urls` - Default: `[]`
  - `status` - Default: `:draft`
  - `scheduled_at`, `metadata`, etc.

  ## Validations

  - `content` - Required, minimum 1 character, maximum 5000 characters
  - `status` - Must be valid enum value
  - `scheduled_at` - Must be in the future for scheduled posts
  - `channel_id` - Required if status is :scheduled or :published

  ## Examples

      iex> changeset(%Post{}, %{persona_id: uuid, content: "Hello!"})
      #Ecto.Changeset<valid>

      iex> changeset(%Post{}, %{content: ""})
      #Ecto.Changeset<errors: [content: {"can't be blank", ...}]>
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(post, attrs) do
    post
    |> cast(attrs, [
      :persona_id,
      :channel_id,
      :content,
      :media_urls,
      :status,
      :scheduled_at,
      :published_at,
      :failed_at,
      :platform_post_id,
      :metrics,
      :error_message,
      :retry_count,
      :metadata
    ])
    |> validate_required([:persona_id, :content])
    |> validate_length(:content, min: 1, max: 5000)
    |> validate_scheduled_time()
    |> validate_channel_for_publishing()
    |> foreign_key_constraint(:persona_id)
    |> foreign_key_constraint(:channel_id)
  end

  @doc """
  Creates a creation changeset for a new draft post.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> put_change(:status, :draft)
  end

  @doc """
  Schedules a post for future publication.
  """
  @spec schedule_changeset(t(), Ecto.UUID.t(), DateTime.t()) :: Ecto.Changeset.t()
  def schedule_changeset(post, channel_id, scheduled_at) do
    post
    |> change(channel_id: channel_id)
    |> change(scheduled_at: scheduled_at)
    |> change(status: :scheduled)
    |> validate_required([:channel_id, :scheduled_at])
    |> validate_future_time(:scheduled_at)
  end

  @doc """
  Marks post as published.
  """
  @spec publish_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def publish_changeset(post, platform_post_id) do
    post
    |> change(status: :published)
    |> change(published_at: DateTime.utc_now() |> DateTime.truncate(:second))
    |> change(platform_post_id: platform_post_id)
  end

  @doc """
  Marks post as failed with error message.
  """
  @spec fail_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def fail_changeset(post, error_message) do
    post
    |> change(status: :failed)
    |> change(failed_at: DateTime.utc_now() |> DateTime.truncate(:second))
    |> change(error_message: error_message)
    |> update_change(:retry_count, &(&1 + 1))
  end

  @doc """
  Updates post engagement metrics.
  """
  @spec update_metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_metrics_changeset(post, metrics) do
    current_metrics = post.metrics || %{}
    merged_metrics = Map.merge(current_metrics, metrics)

    post
    |> change(metrics: merged_metrics)
  end

  @doc """
  Soft deletes a post.
  """
  @spec delete_changeset(t()) :: Ecto.Changeset.t()
  def delete_changeset(post) do
    post
    |> change(status: :deleted)
  end

  defp validate_scheduled_time(changeset) do
    case get_field(changeset, :status) do
      :scheduled ->
        changeset
        |> validate_required([:scheduled_at])
        |> validate_future_time(:scheduled_at)

      _ ->
        changeset
    end
  end

  defp validate_channel_for_publishing(changeset) do
    status = get_field(changeset, :status)

    if status in [:scheduled, :published] do
      validate_required(changeset, [:channel_id])
    else
      changeset
    end
  end

  defp validate_future_time(changeset, field) do
    case get_change(changeset, field) do
      nil ->
        changeset

      datetime ->
        if DateTime.compare(datetime, DateTime.utc_now() |> DateTime.truncate(:second)) == :gt do
          changeset
        else
          add_error(changeset, field, "must be in the future")
        end
    end
  end
end

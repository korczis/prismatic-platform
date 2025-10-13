defmodule Prismatic.Social.PersonaChannel do
  @moduledoc """
  Represents a connection between a persona and a social media platform.

  Personas can have multiple channels (e.g., Twitter, Facebook) for publishing
  content. Each channel maintains its own credentials, status, and rate limits.

  ## Fields

  - `id` - UUID primary key
  - `persona_id` - Reference to parent persona
  - `platform` - Platform identifier ("twitter", "facebook")
  - `credentials_encrypted` - Encrypted OAuth tokens/API keys
  - `status` - Connection status (:connected, :disconnected, :error, :rate_limited)
  - `rate_limit_remaining` - Remaining API calls
  - `rate_limit_reset_at` - Rate limit reset timestamp
  - `metadata` - Platform-specific data (user handle, page ID, etc.)
  - `last_post_at` - Last successful post timestamp
  - `last_error` - Most recent error message

  ## Examples

      # Create a Twitter channel
      %PersonaChannel{
        platform: "twitter",
        status: :connected,
        metadata: %{
          "handle" => "@techexpert",
          "user_id" => "123456789"
        }
      }

      # Facebook page channel
      %PersonaChannel{
        platform: "facebook",
        status: :connected,
        metadata: %{
          "page_id" => "987654321",
          "page_name" => "Tech Insights"
        }
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Social.{Persona, Post}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type platform :: String.t()
  @type status :: :connected | :disconnected | :error | :rate_limited

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          persona_id: Ecto.UUID.t(),
          persona: Persona.t() | Ecto.Association.NotLoaded.t(),
          platform: platform(),
          credentials_encrypted: String.t() | nil,
          status: status(),
          rate_limit_remaining: integer() | nil,
          rate_limit_reset_at: DateTime.t() | nil,
          metadata: map(),
          last_post_at: DateTime.t() | nil,
          last_error: String.t() | nil,
          posts: [Post.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "persona_channels" do
    belongs_to :persona, Persona

    field :platform, :string
    field :credentials_encrypted, :string

    field :status, Ecto.Enum,
      values: [:connected, :disconnected, :error, :rate_limited],
      default: :disconnected

    field :rate_limit_remaining, :integer
    field :rate_limit_reset_at, :utc_datetime

    field :metadata, :map, default: %{}
    field :last_post_at, :utc_datetime
    field :last_error, :string

    has_many :posts, Post, foreign_key: :channel_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a new persona channel.

  ## Required fields

  - `persona_id` - Must reference an existing persona
  - `platform` - Must be non-empty string

  ## Optional fields

  - `credentials_encrypted` - Encrypted credentials
  - `status` - Default: `:disconnected`
  - `metadata` - Default: `%{}`
  - `rate_limit_remaining`, `rate_limit_reset_at`, `last_post_at`, `last_error`

  ## Validations

  - `platform` - Required, one of supported platforms
  - `credentials_encrypted` - Optional string
  - `status` - Must be valid enum value
  - Unique constraint on `[persona_id, platform]`

  ## Examples

      iex> changeset(%PersonaChannel{}, %{persona_id: uuid, platform: "twitter"})
      #Ecto.Changeset<valid>

      iex> changeset(%PersonaChannel{}, %{platform: "invalid"})
      #Ecto.Changeset<errors: [platform: {"is invalid", ...}]>
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(channel, attrs) do
    channel
    |> cast(attrs, [
      :persona_id,
      :platform,
      :credentials_encrypted,
      :status,
      :rate_limit_remaining,
      :rate_limit_reset_at,
      :metadata,
      :last_post_at,
      :last_error
    ])
    |> validate_required([:persona_id, :platform])
    |> validate_platform()
    |> foreign_key_constraint(:persona_id)
    |> unique_constraint([:persona_id, :platform])
  end

  @doc """
  Creates a creation changeset with stricter validation.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> validate_required([:persona_id, :platform, :status])
  end

  @doc """
  Updates channel credentials.
  """
  @spec update_credentials_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def update_credentials_changeset(channel, encrypted_credentials) do
    channel
    |> change(credentials_encrypted: encrypted_credentials)
    |> change(status: :connected)
  end

  @doc """
  Marks channel as disconnected with optional error.
  """
  @spec disconnect_changeset(t(), String.t() | nil) :: Ecto.Changeset.t()
  def disconnect_changeset(channel, error \\ nil) do
    channel
    |> change(status: :disconnected)
    |> change(last_error: error)
  end

  @doc """
  Updates rate limit information.
  """
  @spec update_rate_limit_changeset(t(), integer(), DateTime.t()) :: Ecto.Changeset.t()
  def update_rate_limit_changeset(channel, remaining, reset_at) do
    channel
    |> change(rate_limit_remaining: remaining)
    |> change(rate_limit_reset_at: reset_at)
    |> maybe_update_status(remaining)
  end

  defp maybe_update_status(changeset, remaining) when remaining <= 0 do
    change(changeset, status: :rate_limited)
  end

  defp maybe_update_status(changeset, _remaining), do: changeset

  @supported_platforms ["twitter", "facebook", "linkedin", "instagram", "mastodon"]

  defp validate_platform(changeset) do
    changeset
    |> validate_inclusion(:platform, @supported_platforms)
  end

  @doc """
  Returns list of supported platforms.

  ## Examples

      iex> Prismatic.Social.PersonaChannel.supported_platforms()
      ["twitter", "facebook", "linkedin", "instagram", "mastodon"]
  """
  @spec supported_platforms() :: [String.t()]
  def supported_platforms, do: @supported_platforms
end

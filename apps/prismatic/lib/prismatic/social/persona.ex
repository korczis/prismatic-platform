defmodule Prismatic.Social.Persona do
  @moduledoc """
  Represents a social media persona with traits, modalities, and behavior weights.

  A persona embodies a consistent personality and communication style across
  multiple social media channels. Personas survive system restarts and maintain
  their characteristics through database persistence.

  ## Fields

  - `id` - UUID primary key
  - `name` - Display name for the persona
  - `avatar_url` - URL to avatar image
  - `traits` - Personality characteristics, expertise, communication style
  - `modalities` - Communication channels and content type preferences
  - `weights` - Importance multipliers for different aspects
  - `status` - Current status (:active, :paused, :archived)
  - `metadata` - Additional extensible metadata

  ## Traits

  Traits define the persona's personality and behavior:

      %{
        "creativity" => 0.8,        # Innovation vs tradition (0.0-1.0)
        "formality" => 0.6,          # Formal vs casual (0.0-1.0)
        "expertise" => ["tech", "finance"],  # Domain knowledge areas
        "tone" => "professional",    # Communication tone
        "authenticity" => 0.9,       # Genuine vs scripted (0.0-1.0)
        "engagement" => 0.7          # Active vs passive interaction (0.0-1.0)
      }

  ## Modalities

  Modalities define communication channel preferences:

      %{
        "text" => 0.9,               # Text-based posts (0.0-1.0)
        "visual" => 0.7,             # Images, infographics (0.0-1.0)
        "interactive" => 0.6,        # Polls, questions (0.0-1.0)
        "video" => 0.4,              # Video content (0.0-1.0)
        "link_sharing" => 0.8        # Article/resource sharing (0.0-1.0)
      }

  ## Weights

  Weights control importance multipliers:

      %{
        "engagement" => 1.2,         # Prioritize engagement metrics
        "authenticity" => 1.5,       # Strong authenticity emphasis
        "frequency" => 0.8,          # Reduce posting frequency
        "reach" => 1.1               # Slight reach optimization
      }

  ## Examples

      # Create a technical expert persona
      %Persona{
        name: "Tech Insights",
        traits: %{
          "expertise" => ["technology", "software engineering"],
          "tone" => "professional",
          "creativity" => 0.7,
          "formality" => 0.8
        },
        modalities: %{
          "text" => 0.9,
          "visual" => 0.6,
          "link_sharing" => 0.8
        },
        weights: %{
          "authenticity" => 1.5,
          "engagement" => 1.2
        },
        status: :active
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type status :: :active | :paused | :archived

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          name: String.t(),
          avatar_url: String.t() | nil,
          traits: map(),
          modalities: map(),
          weights: map(),
          status: status(),
          metadata: map(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "personas" do
    field :name, :string
    field :avatar_url, :string

    field :traits, :map, default: %{}
    field :modalities, :map, default: %{}
    field :weights, :map, default: %{}

    field :status, Ecto.Enum, values: [:active, :paused, :archived], default: :active

    field :metadata, :map, default: %{}

    has_many :channels, Prismatic.Social.PersonaChannel
    has_many :posts, Prismatic.Social.Post
    has_many :run_logs, Prismatic.Social.RunLog

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a new persona.

  ## Required fields

  - `name` - Must be present and non-empty

  ## Optional fields

  - `avatar_url` - URL to avatar image
  - `traits` - Default: `%{}`
  - `modalities` - Default: `%{}`
  - `weights` - Default: `%{}`
  - `status` - Default: `:active`
  - `metadata` - Default: `%{}`

  ## Validations

  - `name` - Required, at least 1 character
  - `avatar_url` - Must be valid URL if present
  - `traits` - Numeric values must be between 0.0 and 1.0
  - `modalities` - Numeric values must be between 0.0 and 1.0
  - `weights` - Numeric values must be positive
  - `status` - Must be one of: `:active`, `:paused`, `:archived`

  ## Examples

      iex> changeset(%Persona{}, %{name: "Tech Expert", traits: %{"creativity" => 0.8}})
      #Ecto.Changeset<...>

      iex> changeset(%Persona{}, %{name: ""})
      #Ecto.Changeset<errors: [name: {"can't be blank", ...}]>
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(persona, attrs) do
    persona
    |> cast(attrs, [:name, :avatar_url, :traits, :modalities, :weights, :status, :metadata])
    |> validate_required([:name])
    |> validate_length(:name, min: 1)
    |> validate_url(:avatar_url)
    |> validate_traits()
    |> validate_modalities()
    |> validate_weights()
  end

  @doc """
  Creates a creation changeset with stricter validation for new personas.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> validate_required([:name, :status])
  end

  @doc """
  Creates an update changeset allowing partial updates.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(persona, attrs) do
    persona
    |> changeset(attrs)
  end

  @doc """
  Validates that traits follow expected structure and ranges.
  """
  @spec validate_traits(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_traits(changeset) do
    case get_change(changeset, :traits) do
      nil ->
        changeset

      traits when is_map(traits) ->
        case validate_trait_values(traits) do
          :ok ->
            changeset

          {:error, key} ->
            add_error(
              changeset,
              :traits,
              "trait '#{key}' must be a number between 0.0 and 1.0 or a list"
            )
        end

      _ ->
        add_error(changeset, :traits, "must be a map")
    end
  end

  @spec validate_trait_values(map()) :: :ok | {:error, String.t()}
  defp validate_trait_values(traits) do
    traits
    |> Enum.reduce_while(:ok, fn {key, value}, _acc ->
      cond do
        is_number(value) and value >= 0.0 and value <= 1.0 ->
          {:cont, :ok}

        is_list(value) ->
          {:cont, :ok}

        is_binary(value) ->
          {:cont, :ok}

        true ->
          {:halt, {:error, key}}
      end
    end)
  end

  @doc """
  Validates that modalities follow expected structure and ranges.
  """
  @spec validate_modalities(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_modalities(changeset) do
    case get_change(changeset, :modalities) do
      nil ->
        changeset

      modalities when is_map(modalities) ->
        case validate_modality_values(modalities) do
          :ok ->
            changeset

          {:error, key} ->
            add_error(
              changeset,
              :modalities,
              "modality '#{key}' must be a number between 0.0 and 1.0"
            )
        end

      _ ->
        add_error(changeset, :modalities, "must be a map")
    end
  end

  @spec validate_modality_values(map()) :: :ok | {:error, String.t()}
  defp validate_modality_values(modalities) do
    modalities
    |> Enum.reduce_while(:ok, fn {key, value}, _acc ->
      if is_number(value) and value >= 0.0 and value <= 1.0 do
        {:cont, :ok}
      else
        {:halt, {:error, key}}
      end
    end)
  end

  @doc """
  Validates that weights are positive numbers.
  """
  @spec validate_weights(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_weights(changeset) do
    case get_change(changeset, :weights) do
      nil ->
        changeset

      weights when is_map(weights) ->
        case validate_weight_values(weights) do
          :ok ->
            changeset

          {:error, key} ->
            add_error(changeset, :weights, "weight '#{key}' must be a positive number")
        end

      _ ->
        add_error(changeset, :weights, "must be a map")
    end
  end

  @spec validate_weight_values(map()) :: :ok | {:error, String.t()}
  defp validate_weight_values(weights) do
    weights
    |> Enum.reduce_while(:ok, fn {key, value}, _acc ->
      if is_number(value) and value > 0 do
        {:cont, :ok}
      else
        {:halt, {:error, key}}
      end
    end)
  end

  @doc """
  Validates URL format if avatar_url is present.
  """
  @spec validate_url(Ecto.Changeset.t(), atom()) :: Ecto.Changeset.t()
  defp validate_url(changeset, field) do
    case get_change(changeset, field) do
      nil ->
        changeset

      "" ->
        changeset

      url ->
        if valid_url?(url) do
          changeset
        else
          add_error(changeset, field, "must be a valid URL")
        end
    end
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(url) do
    uri = URI.parse(url)
    uri.scheme in ["http", "https"] and not is_nil(uri.host)
  end
end

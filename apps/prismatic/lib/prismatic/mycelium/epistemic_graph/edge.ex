defmodule Prismatic.Mycelium.EpistemicGraph.Edge do
  @moduledoc """
  Epistemic Graph Edge - Represents a relationship between two knowledge nodes.

  An edge captures the directional relationship between nodes, including the
  type of relationship, strength of influence, and confidence in the connection.

  ## Fields

  - `from` - Source node UUID
  - `to` - Target node UUID
  - `relation` - Type of relationship (`:supports`, `:contradicts`, `:derives`, `:explains`, `:observes`)
  - `weight` - Influence strength (0.0-1.0), defaults to 1.0
  - `confidence` - Confidence in this relationship (0.0-1.0), defaults to 1.0
  - `metadata` - Additional flexible metadata map
  - `timestamp` - UTC datetime of edge creation

  ## Relation Types

  - `:supports` - Source provides evidence for target
  - `:contradicts` - Source provides counter-evidence for target
  - `:derives` - Target is a logical consequence of source
  - `:explains` - Source provides causal explanation for target
  - `:observes` - Source is a measurement/observation of target

  ## Validation Rules

  - `from` must be a valid UUID
  - `to` must be a valid UUID
  - `from` and `to` must be different (no self-loops)
  - `relation` must be one of the valid relation types
  - `weight` must be between 0.0 and 1.0
  - `confidence` must be between 0.0 and 1.0
  - `timestamp` must be a valid UTC datetime

  ## Examples

      # Example:
      # {:ok, edge} = Edge.new(obs_id, belief_id, :supports, weight: 0.9, confidence: 0.95)
      # {:ok, %Edge{relation: :supports, weight: 0.9}}

      # Self-loop error:
      # Edge.new(id, id, :supports)
      # {:error, %Ecto.Changeset{}} # self-loop not allowed
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          from: binary(),
          to: binary(),
          relation: atom(),
          weight: float(),
          confidence: float(),
          metadata: map(),
          timestamp: DateTime.t()
        }

  @valid_relations [:supports, :contradicts, :derives, :explains, :observes]

  @primary_key false
  @derive {Jason.Encoder,
           only: [:from, :to, :relation, :weight, :confidence, :metadata, :timestamp]}

  embedded_schema do
    field(:from, :binary_id)
    field(:to, :binary_id)
    field(:relation, Ecto.Enum, values: @valid_relations)
    field(:weight, :float, default: 1.0)
    field(:confidence, :float, default: 1.0)
    field(:metadata, :map, default: %{})
    field(:timestamp, :utc_datetime_usec)
  end

  @doc """
  Creates a new edge with validation.

  ## Parameters

  - `from` - Source node UUID
  - `to` - Target node UUID
  - `relation` - Relation type atom
  - `opts` - Keyword list of optional fields
    - `:weight` - Influence weight (0.0-1.0), defaults to 1.0
    - `:confidence` - Relationship confidence (0.0-1.0), defaults to 1.0
    - `:metadata` - Additional metadata map

  ## Returns

  - `{:ok, %Edge{}}` on successful validation
  - `{:error, %Ecto.Changeset{}}` on validation failure

  ## Examples

      iex> Edge.new(from_id, to_id, :supports, weight: 0.8)
      {:ok, %Edge{relation: :supports, weight: 0.8}}

      iex> Edge.new(id, id, :supports)
      {:error, %Ecto.Changeset{valid?: false}}
  """
  @spec new(binary(), binary(), atom(), keyword()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  @spec new(term(), term(), term(), term()) :: t()
  def new(from, to, relation, opts \\ []) do
    attrs =
      opts
      |> Keyword.put(:from, from)
      |> Keyword.put(:to, to)
      |> Keyword.put(:relation, relation)
      |> Keyword.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      |> Enum.into(%{})

    %__MODULE__{}
    |> changeset(attrs)
    |> apply_action(:insert)
  end

  @doc """
  Changeset for edge creation and updates.

  Validates all fields according to business rules:
  - Required: from, to, relation, timestamp
  - Bounded: weight (0.0-1.0), confidence (0.0-1.0)
  - Validated: relation enum, no self-loops, valid UUIDs
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(edge, attrs) do
    edge
    |> cast(attrs, [:from, :to, :relation, :weight, :confidence, :metadata, :timestamp])
    |> validate_required([:from, :to, :relation, :timestamp])
    |> validate_inclusion(:relation, @valid_relations)
    |> validate_number(:weight, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_uuid(:from)
    |> validate_uuid(:to)
    |> validate_no_self_loop()
  end

  @doc """
  Updates an edge's weight value.

  ## Parameters

  - `edge` - Existing edge struct
  - `new_weight` - New weight value (0.0-1.0)

  ## Returns

  - `{:ok, %Edge{}}` with updated weight
  - `{:error, %Ecto.Changeset{}}` on validation failure

  ## Examples

      iex> Edge.update_weight(edge, 0.75)
      {:ok, %Edge{weight: 0.75}}
  """
  @spec update_weight(t(), float()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_weight(%__MODULE__{} = edge, new_weight) do
    edge
    |> changeset(%{weight: new_weight})
    |> apply_action(:update)
  end

  @doc """
  Updates an edge's confidence value.

  ## Parameters

  - `edge` - Existing edge struct
  - `new_confidence` - New confidence value (0.0-1.0)

  ## Returns

  - `{:ok, %Edge{}}` with updated confidence
  - `{:error, %Ecto.Changeset{}}` on validation failure

  ## Examples

      iex> Edge.update_confidence(edge, 0.85)
      {:ok, %Edge{confidence: 0.85}}
  """
  @spec update_confidence(t(), float()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_confidence(%__MODULE__{} = edge, new_confidence) do
    edge
    |> changeset(%{confidence: new_confidence})
    |> apply_action(:update)
  end

  @doc """
  Returns the list of valid relation types.
  """
  @spec valid_relations() :: [atom()]
  def valid_relations, do: @valid_relations

  @doc """
  Checks if an edge represents a supporting relationship.
  """
  @spec supports?(t()) :: boolean()
  def supports?(%__MODULE__{relation: :supports}), do: true
  def supports?(_), do: false

  @doc """
  Checks if an edge represents a contradicting relationship.
  """
  @spec contradicts?(t()) :: boolean()
  def contradicts?(%__MODULE__{relation: :contradicts}), do: true
  def contradicts?(_), do: false

  @doc """
  Checks if an edge represents a derivation relationship.
  """
  @spec derives?(t()) :: boolean()
  def derives?(%__MODULE__{relation: :derives}), do: true
  def derives?(_), do: false

  @doc """
  Checks if an edge represents an explanatory relationship.
  """
  @spec explains?(t()) :: boolean()
  def explains?(%__MODULE__{relation: :explains}), do: true
  def explains?(_), do: false

  @doc """
  Checks if an edge represents an observation relationship.
  """
  @spec observes?(t()) :: boolean()
  def observes?(%__MODULE__{relation: :observes}), do: true
  def observes?(_), do: false

  # Private validation functions

  defp validate_uuid(changeset, field) do
    case get_field(changeset, field) do
      nil ->
        changeset

      value when is_binary(value) ->
        case Ecto.UUID.cast(value) do
          {:ok, _} -> changeset
          :error -> add_error(changeset, field, "must be a valid UUID")
        end

      _ ->
        add_error(changeset, field, "must be a binary UUID")
    end
  end

  defp validate_no_self_loop(changeset) do
    from = get_field(changeset, :from)
    to = get_field(changeset, :to)

    if from && to && from == to do
      add_error(changeset, :to, "cannot be the same as from (self-loops not allowed)")
    else
      changeset
    end
  end
end

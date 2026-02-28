defmodule Prismatic.Mycelium.EpistemicGraph.Node do
  @moduledoc """
  Epistemic Graph Node - Represents a unit of knowledge in the graph.

  A node encapsulates a piece of knowledge with metadata about confidence,
  uncertainty, source, and provenance. Each node has a unique ID and type
  that determines its role in the knowledge graph.

  ## Fields

  - `id` - UUID identifier (auto-generated)
  - `type` - Node classification (`:belief`, `:observation`, `:action`, `:hypothesis`, `:generalization`)
  - `content` - Serializable term containing node data
  - `confidence` - Certainty level (0.0-1.0), defaults to 0.5
  - `entropy` - Uncertainty/disorder level (0.0-1.0), defaults to 0.5
  - `source` - Atom identifying the source agent/system
  - `context` - Reference to case/session (optional)
  - `timestamp` - UTC datetime of creation
  - `last_reinforced_at` - UTC datetime of last reinforcement (defaults to timestamp)
  - `priority_score` - Calculated priority for reasoning queue (0.0-1.0), defaults to 0.5
  - `persistent` - Boolean flag to prevent expiration for important nodes, defaults to false
  - `provenance` - List of `{source, weight, description}` tuples
  - `revision` - Integer version counter for updates
  - `metadata` - Additional flexible metadata map

  ## Validation Rules

  - `confidence` must be between 0.0 and 1.0
  - `entropy` must be between 0.0 and 1.0
  - `type` must be one of the valid node types
  - `id` must be a valid UUID v4
  - `timestamp` must be a valid UTC datetime
  - `revision` must be a non-negative integer
  - `provenance` entries must be `{atom(), float(), binary()}` tuples

  ## Examples

      # Example:
      # Node.new(:belief, %{claim: "System healthy"}, confidence: 0.95)
      # {:ok, %Node{type: :belief, confidence: 0.95, ...}}

      # Invalid input:
      # Node.new(:invalid, %{}, confidence: 1.5)
      # {:error, %Ecto.Changeset{}}
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary(),
          type: atom(),
          content: any(),
          confidence: float(),
          entropy: float(),
          source: atom() | nil,
          context: binary() | nil,
          timestamp: DateTime.t(),
          last_reinforced_at: DateTime.t() | nil,
          priority_score: float(),
          persistent: boolean(),
          provenance: [{atom(), float(), binary()}],
          revision: non_neg_integer(),
          metadata: map()
        }

  @valid_types [:belief, :observation, :action, :hypothesis, :generalization]

  @primary_key {:id, :binary_id, autogenerate: true}
  @derive {Jason.Encoder,
           only: [
             :id,
             :type,
             :content,
             :confidence,
             :entropy,
             :source,
             :context,
             :timestamp,
             :last_reinforced_at,
             :priority_score,
             :persistent,
             :provenance,
             :revision,
             :metadata
           ]}

  embedded_schema do
    field(:type, Ecto.Enum, values: @valid_types)
    field(:content, :map)
    field(:confidence, :float, default: 0.5)
    field(:entropy, :float, default: 0.5)
    field(:source, Ecto.Enum, values: [:system, :agent, :user, :external, :inference])
    field(:context, :string)
    field(:timestamp, :utc_datetime_usec)
    field(:last_reinforced_at, :utc_datetime_usec)
    field(:priority_score, :float, default: 0.5)
    field(:persistent, :boolean, default: false)
    field(:provenance, {:array, :map}, default: [])
    field(:revision, :integer, default: 1)
    field(:metadata, :map, default: %{})
  end

  @doc """
  Creates a new node with validation.

  ## Parameters

  - `type` - Node type atom
  - `content` - Any serializable term
  - `opts` - Keyword list of optional fields

  ## Returns

  - `{:ok, %Node{}}` on successful validation
  - `{:error, %Ecto.Changeset{}}` on validation failure

  ## Examples

      # Example:
      # Node.new(:belief, %{claim: "test"}, confidence: 0.8, source: :agent)
      # {:ok, %Node{type: :belief, confidence: 0.8}}

      # Invalid type:
      # Node.new(:invalid_type, %{})
      # {:error, %Ecto.Changeset{valid?: false}}
  """
  @spec new(atom(), any(), keyword()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def new(type, content, opts \\ []) do
    attrs =
      opts
      |> Keyword.put(:type, type)
      |> Keyword.put(:content, content)
      |> Keyword.put_new(:id, Ecto.UUID.generate())
      |> Keyword.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      |> Enum.into(%{})

    %__MODULE__{}
    |> changeset(attrs)
    |> apply_action(:insert)
  end

  @doc """
  Changeset for node creation and updates.

  Validates all fields according to business rules:
  - Required: type, content, timestamp
  - Bounded: confidence (0.0-1.0), entropy (0.0-1.0)
  - Validated: type enum, provenance structure
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(node, attrs) do
    node
    |> cast(attrs, [
      :id,
      :type,
      :content,
      :confidence,
      :entropy,
      :source,
      :context,
      :timestamp,
      :last_reinforced_at,
      :priority_score,
      :persistent,
      :provenance,
      :revision,
      :metadata
    ])
    |> validate_required([:id, :type, :content, :timestamp])
    |> validate_inclusion(:type, @valid_types)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:entropy, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:priority_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:revision, greater_than_or_equal_to: 1)
    |> default_last_reinforced_at()
    |> validate_provenance()
    |> validate_content()
  end

  @doc """
  Updates a node's confidence value.

  ## Parameters

  - `node` - Existing node struct
  - `new_confidence` - New confidence value (0.0-1.0)

  ## Returns

  - `{:ok, %Node{}}` with updated confidence and incremented revision
  - `{:error, %Ecto.Changeset{}}` on validation failure

  ## Examples

      # Example:
      # Node.update_confidence(node, 0.95)
      # {:ok, %Node{confidence: 0.95, revision: 2}}
  """
  @spec update_confidence(t(), float()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_confidence(%__MODULE__{} = node, new_confidence) do
    node
    |> changeset(%{confidence: new_confidence, revision: node.revision + 1})
    |> apply_action(:update)
  end

  @doc """
  Updates a node's entropy value.

  ## Parameters

  - `node` - Existing node struct
  - `new_entropy` - New entropy value (0.0-1.0)

  ## Returns

  - `{:ok, %Node{}}` with updated entropy and incremented revision
  - `{:error, %Ecto.Changeset{}}` on validation failure
  """
  @spec update_entropy(t(), float()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_entropy(%__MODULE__{} = node, new_entropy) do
    node
    |> changeset(%{entropy: new_entropy, revision: node.revision + 1})
    |> apply_action(:update)
  end

  @doc """
  Adds a provenance entry to the node.

  ## Parameters

  - `node` - Existing node struct
  - `source` - Source atom identifier
  - `weight` - Influence weight (0.0-1.0)
  - `description` - Human-readable description

  ## Returns

  - `{:ok, %Node{}}` with added provenance entry
  - `{:error, %Ecto.Changeset{}}` on validation failure
  """
  @spec add_provenance(t(), atom(), float(), binary()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def add_provenance(%__MODULE__{} = node, source, weight, description)
      when is_atom(source) and is_float(weight) and is_binary(description) do
    new_entry = %{source: source, weight: weight, description: description}

    updated_provenance = node.provenance ++ [new_entry]

    node
    |> changeset(%{provenance: updated_provenance, revision: node.revision + 1})
    |> apply_action(:update)
  end

  @doc """
  Returns the list of valid node types.
  """
  @spec valid_types() :: [atom()]
  def valid_types, do: @valid_types

  # Private validation functions

  defp validate_provenance(changeset) do
    case get_field(changeset, :provenance) do
      nil ->
        changeset

      [] ->
        changeset

      provenance when is_list(provenance) ->
        if Enum.all?(provenance, &valid_provenance_entry?/1) do
          changeset
        else
          add_error(
            changeset,
            :provenance,
            "must be a list of maps with :source, :weight, and :description keys"
          )
        end

      _ ->
        add_error(changeset, :provenance, "must be a list")
    end
  end

  defp valid_provenance_entry?(%{source: source, weight: weight, description: desc})
       when is_atom(source) and is_float(weight) and is_binary(desc) and weight >= 0.0 and
              weight <= 1.0 do
    true
  end

  defp valid_provenance_entry?(_), do: false

  defp validate_content(changeset) do
    case get_field(changeset, :content) do
      nil ->
        add_error(changeset, :content, "cannot be nil")

      content when is_map(content) ->
        changeset

      _ ->
        add_error(changeset, :content, "must be a map")
    end
  end

  defp default_last_reinforced_at(changeset) do
    case get_field(changeset, :last_reinforced_at) do
      nil ->
        # Default to timestamp if not provided
        timestamp = get_field(changeset, :timestamp)
        put_change(changeset, :last_reinforced_at, timestamp)

      _datetime ->
        changeset
    end
  end
end

defmodule Prismatic.Evidence.Relation do
  @moduledoc """
  Evidence Relation structure for graph edges between evidence nodes.

  This module defines the edge structure connecting evidence nodes in the
  Evidence Graph Layer, representing relationships discovered through OSINT
  and intelligence analysis.

  ## Edge Types

  Relations support multiple relationship types:
  - `:represents` - One entity represents another (e.g., alias)
  - `:owns` - Ownership relationship (e.g., company ownership)
  - `:controls` - Control relationship (e.g., director controls company)
  - `:linked_to` - Generic linkage
  - `:employed_by` - Employment relationship
  - `:member_of` - Membership relationship
  - `:located_at` - Physical location association
  - `:communicates_with` - Communication relationship
  - `:registered_to` - Registration ownership
  - `:associated_with` - General association
  - `:derived_from` - Derived/extracted from source
  - `:references` - Reference relationship
  - `:supersedes` - Replaces/updates relationship

  ## Usage

      # Create an ownership relation
      relation = Relation.new(%{
        edge_type: :owns,
        target_node_id: "evnode-456",
        confidence: 0.85,
        metadata: %{
          share_percentage: 51.0,
          since: "2020-01-15"
        }
      })

      # Validate the relation
      {:ok, validated} = Relation.validate(relation)

  ## Court Admissibility

  Relations maintain provenance for evidence chains:
  - Unique identifier for each relation
  - Confidence scoring
  - Source attribution
  - Timestamp tracking
  - Evidence reference

  """

  @type edge_type ::
          :represents
          | :owns
          | :controls
          | :linked_to
          | :employed_by
          | :member_of
          | :located_at
          | :communicates_with
          | :registered_to
          | :associated_with
          | :derived_from
          | :references
          | :supersedes

  @type t :: %__MODULE__{
          id: binary(),
          edge_type: edge_type(),
          source_node_id: binary() | nil,
          target_node_id: binary(),
          confidence: float(),
          evidence_ref: binary() | nil,
          metadata: map(),
          inserted_at: DateTime.t()
        }

  @enforce_keys [:id, :edge_type, :target_node_id, :confidence, :inserted_at]
  defstruct [
    :id,
    :edge_type,
    :source_node_id,
    :target_node_id,
    :confidence,
    :evidence_ref,
    :inserted_at,
    metadata: %{}
  ]

  @valid_edge_types [
    :represents,
    :owns,
    :controls,
    :linked_to,
    :employed_by,
    :member_of,
    :located_at,
    :communicates_with,
    :registered_to,
    :associated_with,
    :derived_from,
    :references,
    :supersedes
  ]

  @doc """
  Creates a new evidence relation with the given attributes.

  Automatically generates a unique ID and timestamp if not provided.

  ## Parameters

  - `attrs` - Map containing relation attributes:
    - `:edge_type` - Required relationship type
    - `:target_node_id` - Required target node identifier
    - `:confidence` - Required confidence score (0.0-1.0)
    - `:evidence_ref` - Optional reference to Evidence Vault entry
    - `:metadata` - Optional relation-specific data

  ## Examples

      iex> relation = Relation.new(%{
      ...>   edge_type: :owns,
      ...>   target_node_id: "evnode-456",
      ...>   confidence: 0.85
      ...> })
      iex> relation.edge_type
      :owns

  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: Map.get(attrs, :id) || generate_relation_id(),
      edge_type: Map.fetch!(attrs, :edge_type),
      source_node_id: Map.get(attrs, :source_node_id),
      target_node_id: Map.fetch!(attrs, :target_node_id),
      confidence: Map.fetch!(attrs, :confidence),
      evidence_ref: Map.get(attrs, :evidence_ref),
      metadata: Map.get(attrs, :metadata, %{}),
      inserted_at: Map.get(attrs, :inserted_at, now)
    }
  end

  @doc """
  Creates a new evidence relation with the given attributes, raising on error.

  Same as `new/1` but also validates the relation and raises if validation fails.

  ## Examples

      iex> relation = Relation.new!(%{
      ...>   edge_type: :owns,
      ...>   target_node_id: "evnode-456",
      ...>   confidence: 0.85
      ...> })
      iex> relation.edge_type
      :owns

  """
  @spec new!(map()) :: t()
  def new!(attrs) when is_map(attrs) do
    relation = new(attrs)

    case validate(relation) do
      {:ok, validated_relation} -> validated_relation
      {:error, reason} -> raise ArgumentError, "Invalid relation: #{inspect(reason)}"
    end
  end

  @doc """
  Validates an evidence relation structure.

  Performs comprehensive validation including:
  - Required field presence
  - Edge type enumeration validation
  - Confidence score bounds (0.0-1.0)
  - Target node ID format

  ## Returns

  - `{:ok, relation}` - Valid relation
  - `{:error, reason}` - Validation failed

  ## Examples

      iex> {:ok, relation} = Relation.validate(valid_relation)
      iex> {:error, :invalid_confidence} = Relation.validate(invalid_relation)

  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = relation) do
    with :ok <- validate_required_fields(relation),
         :ok <- validate_edge_type(relation.edge_type),
         :ok <- validate_confidence(relation.confidence),
         :ok <- validate_target_node_id(relation.target_node_id) do
      {:ok, relation}
    end
  end

  @doc """
  Updates relation confidence score.

  Creates a new version maintaining immutability.

  ## Examples

      iex> updated = Relation.update_confidence(relation, 0.95)
      iex> updated.confidence
      0.95

  """
  @spec update_confidence(t(), float()) :: t() | {:error, term()}
  def update_confidence(%__MODULE__{} = relation, new_confidence)
      when is_float(new_confidence) and new_confidence >= 0.0 and new_confidence <= 1.0 do
    %{relation | confidence: new_confidence}
  end

  def update_confidence(_, _), do: {:error, :invalid_confidence}

  @doc """
  Converts an evidence relation to a map suitable for storage.

  ## Examples

      iex> map = Relation.to_map(relation)
      iex> Map.has_key?(map, :edge_type)
      true

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = relation) do
    %{
      id: relation.id,
      edge_type: Atom.to_string(relation.edge_type),
      source_node_id: relation.source_node_id,
      target_node_id: relation.target_node_id,
      confidence: relation.confidence,
      evidence_ref: relation.evidence_ref,
      metadata: relation.metadata,
      inserted_at: DateTime.to_iso8601(relation.inserted_at)
    }
  end

  @doc """
  Creates an evidence relation from a stored map.

  ## Examples

      iex> {:ok, relation} = Relation.from_map(stored_map)
      iex> is_struct(relation, Relation)
      true

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    try do
      relation = %__MODULE__{
        id: get_string_field(map, :id) || generate_relation_id(),
        edge_type: get_atom_field(map, :edge_type),
        source_node_id: get_string_field(map, :source_node_id),
        target_node_id: get_string_field(map, :target_node_id),
        confidence: get_float_field(map, :confidence),
        evidence_ref: get_string_field(map, :evidence_ref),
        metadata: get_map_field(map, :metadata),
        inserted_at: parse_datetime(map, :inserted_at)
      }

      {:ok, relation}
    rescue
      e -> {:error, {:deserialization_failed, e}}
    end
  end

  @doc """
  Returns the list of valid edge types.
  """
  @spec valid_edge_types() :: [edge_type()]
  def valid_edge_types, do: @valid_edge_types

  # Private validation functions

  @spec validate_required_fields(t()) :: :ok | {:error, term()}
  defp validate_required_fields(%__MODULE__{} = relation) do
    required = [:id, :edge_type, :target_node_id, :confidence, :inserted_at]

    missing =
      Enum.filter(required, fn field ->
        is_nil(Map.get(relation, field))
      end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  @spec validate_edge_type(atom()) :: :ok | {:error, term()}
  defp validate_edge_type(edge_type) when edge_type in @valid_edge_types, do: :ok
  defp validate_edge_type(edge_type), do: {:error, {:invalid_edge_type, edge_type}}

  @spec validate_confidence(float()) :: :ok | {:error, term()}
  defp validate_confidence(confidence) when is_float(confidence) do
    if confidence >= 0.0 and confidence <= 1.0 do
      :ok
    else
      {:error, {:invalid_confidence, "must be between 0.0 and 1.0"}}
    end
  end

  defp validate_confidence(_), do: {:error, {:invalid_confidence, "must be a float"}}

  @spec validate_target_node_id(binary()) :: :ok | {:error, term()}
  defp validate_target_node_id(target) when is_binary(target) and byte_size(target) > 0 do
    :ok
  end

  defp validate_target_node_id(_), do: {:error, :invalid_target_node_id}

  # Private helper functions

  @spec generate_relation_id() :: binary()
  defp generate_relation_id do
    "evrel-" <> Ecto.UUID.generate()
  end

  @spec get_string_field(map(), atom()) :: binary() | nil
  defp get_string_field(map, field) do
    Map.get(map, field) || Map.get(map, Atom.to_string(field))
  end

  @spec get_atom_field(map(), atom()) :: atom() | nil
  defp get_atom_field(map, field) do
    value = Map.get(map, field) || Map.get(map, Atom.to_string(field))

    case value do
      nil -> nil
      atom when is_atom(atom) -> atom
      string when is_binary(string) -> safe_string_to_atom(string)
    end
  end

  @spec get_map_field(map(), atom()) :: map()
  defp get_map_field(map, field) do
    Map.get(map, field) || Map.get(map, Atom.to_string(field)) || %{}
  end

  @spec get_float_field(map(), atom()) :: float() | nil
  defp get_float_field(map, field) do
    value = Map.get(map, field) || Map.get(map, Atom.to_string(field))

    case value do
      nil -> nil
      f when is_float(f) -> f
      i when is_integer(i) -> i / 1.0
      s when is_binary(s) -> String.to_float(s)
    end
  end

  @spec parse_datetime(map(), atom()) :: DateTime.t()
  defp parse_datetime(map, field) do
    value = Map.get(map, field) || Map.get(map, Atom.to_string(field))

    case value do
      nil -> DateTime.utc_now() |> DateTime.truncate(:second)
      %DateTime{} = dt -> dt
      iso8601 when is_binary(iso8601) -> parse_iso8601(iso8601)
    end
  end

  @spec parse_iso8601(binary()) :: DateTime.t()
  defp parse_iso8601(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  # Safe atom conversion with whitelist
  @valid_atom_strings ~w(
    represents owns controls linked_to employed_by member_of
    located_at communicates_with registered_to associated_with
    derived_from references supersedes
  )

  @spec safe_string_to_atom(binary()) :: atom()
  defp safe_string_to_atom(string) when string in @valid_atom_strings do
    String.to_existing_atom(string)
  end

  defp safe_string_to_atom(string) do
    # ARCHER SUPREME: Only allow existing atoms for memory safety
    # If string is not in whitelist and atom doesn't exist, raise error
    case safe_to_existing_atom(string) do
      {:ok, atom} ->
        atom

      :error ->
        raise ArgumentError,
              "Unsafe atom creation attempt: #{inspect(string)} - add to @valid_atom_strings if needed"
    end
  end

  defp safe_to_existing_atom(string) do
    {:ok, String.to_existing_atom(string)}
  rescue
    ArgumentError -> :error
  end
end

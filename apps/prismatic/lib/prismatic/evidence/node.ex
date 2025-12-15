defmodule Prismatic.Evidence.Node do
  @moduledoc """
  Evidence Node structure for normalized OSINT/CER/registry inputs.

  This module defines the core data structure for evidence nodes in the
  Evidence Graph Layer, providing a unified representation for all OSINT
  intelligence data regardless of source.

  ## Node Types

  Evidence nodes support multiple entity types:
  - `:person` - Individual persons
  - `:company` - Business entities
  - `:domain` - Internet domains
  - `:email` - Email addresses
  - `:address` - Physical addresses
  - `:phone` - Phone numbers
  - `:ip` - IP addresses
  - `:document` - Documents and files
  - `:credential` - Credentials and accounts
  - `:social_profile` - Social media profiles
  - `:financial` - Financial records
  - `:vehicle` - Vehicle records
  - `:property` - Real estate properties

  ## Data Sources

  Nodes track their origin source:
  - `:ares` - Czech Business Registry (ARES)
  - `:or` - Czech Commercial Register
  - `:whois` - WHOIS domain lookups
  - `:github` - GitHub profiles
  - `:linkedin` - LinkedIn profiles
  - `:breach_data` - Data breach sources
  - `:llm` - LLM-extracted intelligence
  - `:manual` - Manual input
  - `:osint_engine` - OSINT search engines
  - `:czech_court` - Czech court records
  - `:isir` - Czech insolvency register

  ## Usage

      # Create a person node from ARES data
      node = EvidenceNode.new(%{
        tenant_id: "tenant-123",
        type: :person,
        source: :ares,
        attributes: %{
          name: "Jan Novak",
          ico: "12345678",
          role: "CEO"
        },
        confidence: 0.95
      })

      # Validate the node
      {:ok, validated_node} = EvidenceNode.validate(node)

  ## Court Admissibility

  Evidence nodes maintain full provenance for court proceedings:
  - Unique cryptographic identifier
  - Source attribution
  - Timestamp of collection
  - Confidence scoring
  - Relation chain tracking

  """

  # Note: Relation module is referenced but not aliased to avoid cyclic compile-time dependency
  # Use Prismatic.Evidence.Relation directly at runtime

  @type node_type ::
          :person
          | :company
          | :domain
          | :email
          | :address
          | :phone
          | :ip
          | :document
          | :credential
          | :social_profile
          | :financial
          | :vehicle
          | :property

  @type source_type ::
          :ares
          | :or
          | :whois
          | :github
          | :linkedin
          | :breach_data
          | :llm
          | :manual
          | :osint_engine
          | :czech_court
          | :isir

  @type t :: %__MODULE__{
          id: binary(),
          tenant_id: binary(),
          investigation_id: binary() | nil,
          type: node_type(),
          source: source_type(),
          attributes: map(),
          relations: [Prismatic.Evidence.Relation.t()],
          confidence: float(),
          status: :active | :inactive | :superseded,
          version: non_neg_integer(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:id, :tenant_id, :type, :source, :attributes, :confidence, :inserted_at]
  defstruct [
    :id,
    :tenant_id,
    :investigation_id,
    :type,
    :source,
    :attributes,
    :confidence,
    :inserted_at,
    :updated_at,
    relations: [],
    status: :active,
    version: 1,
    metadata: %{}
  ]

  @valid_node_types [
    :person,
    :company,
    :domain,
    :email,
    :address,
    :phone,
    :ip,
    :document,
    :credential,
    :social_profile,
    :financial,
    :vehicle,
    :property
  ]

  @valid_sources [
    :ares,
    :or,
    :whois,
    :github,
    :linkedin,
    :breach_data,
    :llm,
    :manual,
    :osint_engine,
    :czech_court,
    :isir
  ]

  @doc """
  Creates a new evidence node with the given attributes.

  Automatically generates a unique ID and timestamps if not provided.

  ## Parameters

  - `attrs` - Map containing node attributes:
    - `:tenant_id` - Required tenant identifier
    - `:type` - Required node type
    - `:source` - Required data source
    - `:attributes` - Required source-specific data
    - `:confidence` - Required confidence score (0.0-1.0)
    - `:relations` - Optional list of relations
    - `:metadata` - Optional metadata

  ## Examples

      iex> node = EvidenceNode.new(%{
      ...>   tenant_id: "tenant-123",
      ...>   type: :company,
      ...>   source: :ares,
      ...>   attributes: %{name: "Acme Corp", ico: "12345678"},
      ...>   confidence: 0.9
      ...> })
      iex> node.type
      :company

  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: Map.get(attrs, :id) || generate_node_id(),
      tenant_id: Map.fetch!(attrs, :tenant_id),
      investigation_id: Map.get(attrs, :investigation_id),
      type: Map.fetch!(attrs, :type),
      source: Map.fetch!(attrs, :source),
      attributes: Map.fetch!(attrs, :attributes),
      relations: Map.get(attrs, :relations, []),
      confidence: Map.fetch!(attrs, :confidence),
      status: Map.get(attrs, :status, :active),
      version: Map.get(attrs, :version, 1),
      inserted_at: Map.get(attrs, :inserted_at, now),
      updated_at: Map.get(attrs, :updated_at, now),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Creates a new evidence node with the given attributes, raising on error.

  Same as `new/1` but also validates the node and raises if validation fails.

  ## Examples

      iex> node = EvidenceNode.new!(%{
      ...>   tenant_id: "tenant-123",
      ...>   type: :company,
      ...>   source: :ares,
      ...>   attributes: %{name: "Acme Corp", ico: "12345678"},
      ...>   confidence: 0.9
      ...> })
      iex> node.type
      :company

  """
  @spec new!(map()) :: t()
  def new!(attrs) when is_map(attrs) do
    node = new(attrs)

    case validate(node) do
      {:ok, validated_node} -> validated_node
      {:error, reason} -> raise ArgumentError, "Invalid node: #{inspect(reason)}"
    end
  end

  @doc """
  Validates an evidence node structure.

  Performs comprehensive validation including:
  - Required field presence
  - Type enumeration validation
  - Confidence score bounds (0.0-1.0)
  - Tenant ID format
  - Relation structure validation

  ## Returns

  - `{:ok, node}` - Valid node
  - `{:error, reason}` - Validation failed

  ## Examples

      iex> {:ok, node} = EvidenceNode.validate(valid_node)
      iex> {:error, :invalid_confidence} = EvidenceNode.validate(invalid_node)

  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = node) do
    with :ok <- validate_required_fields(node),
         :ok <- validate_type(node.type),
         :ok <- validate_source(node.source),
         :ok <- validate_confidence(node.confidence),
         :ok <- validate_tenant_id(node.tenant_id),
         :ok <- validate_relations(node.relations) do
      {:ok, node}
    end
  end

  @doc """
  Adds a relation to an evidence node.

  Creates a new version of the node with the relation appended.
  This maintains append-only semantics.

  ## Parameters

  - `node` - The evidence node
  - `relation` - The relation to add

  ## Returns

  Updated node with the new relation

  ## Examples

      iex> relation = Relation.new(%{
      ...>   edge_type: :owns,
      ...>   target_node_id: "node-456",
      ...>   confidence: 0.85
      ...> })
      iex> updated_node = EvidenceNode.add_relation(node, relation)
      iex> length(updated_node.relations)
      1

  """
  @spec add_relation(t(), Prismatic.Evidence.Relation.t()) :: t()
  def add_relation(%__MODULE__{} = node, relation)
      when is_struct(relation, Prismatic.Evidence.Relation) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      node
      | relations: node.relations ++ [relation],
        updated_at: now,
        version: node.version + 1
    }
  end

  @doc """
  Marks a node as superseded (append-only delete semantics).

  Instead of deleting nodes, we mark them as superseded to maintain
  the complete audit trail.

  ## Examples

      iex> superseded_node = EvidenceNode.supersede(node)
      iex> superseded_node.status
      :superseded

  """
  @spec supersede(t()) :: t()
  def supersede(%__MODULE__{} = node) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      node
      | status: :superseded,
        updated_at: now,
        version: node.version + 1
    }
  end

  @doc """
  Updates node attributes while maintaining version history.

  Creates a new version of the node with merged attributes.
  Original attributes are preserved in metadata for audit trail.

  ## Examples

      iex> updated_node = EvidenceNode.update_attributes(node, %{role: "CTO"})
      iex> updated_node.attributes.role
      "CTO"

  """
  @spec update_attributes(t(), map()) :: t()
  def update_attributes(%__MODULE__{} = node, new_attributes) when is_map(new_attributes) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Store previous attributes in metadata for audit trail
    history = Map.get(node.metadata, :attribute_history, [])
    updated_history = [%{attributes: node.attributes, updated_at: node.updated_at} | history]

    %{
      node
      | attributes: Map.merge(node.attributes, new_attributes),
        updated_at: now,
        version: node.version + 1,
        metadata: Map.put(node.metadata, :attribute_history, updated_history)
    }
  end

  @doc """
  Converts an evidence node to a map suitable for storage.

  Serializes the node including all relations and metadata.

  ## Examples

      iex> map = EvidenceNode.to_map(node)
      iex> Map.has_key?(map, :id)
      true

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = node) do
    %{
      id: node.id,
      tenant_id: node.tenant_id,
      investigation_id: node.investigation_id,
      type: Atom.to_string(node.type),
      source: Atom.to_string(node.source),
      attributes: node.attributes,
      relations: Enum.map(node.relations, &Prismatic.Evidence.Relation.to_map/1),
      confidence: node.confidence,
      status: Atom.to_string(node.status),
      version: node.version,
      inserted_at: DateTime.to_iso8601(node.inserted_at),
      updated_at: DateTime.to_iso8601(node.updated_at),
      metadata: node.metadata
    }
  end

  @doc """
  Creates an evidence node from a stored map.

  Deserializes a node from storage format.

  ## Examples

      iex> {:ok, node} = EvidenceNode.from_map(stored_map)
      iex> is_struct(node, EvidenceNode)
      true

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    try do
      node = %__MODULE__{
        id: get_string_field(map, :id) || raise(KeyError, key: :id, term: map),
        tenant_id: get_string_field(map, :tenant_id),
        investigation_id: get_string_field(map, :investigation_id),
        type: get_atom_field(map, :type),
        source: get_atom_field(map, :source),
        attributes: get_map_field(map, :attributes),
        relations: parse_relations(map),
        confidence: get_float_field(map, :confidence),
        status: get_atom_field(map, :status) || :active,
        version: get_integer_field(map, :version) || 1,
        inserted_at: parse_datetime(map, :inserted_at),
        updated_at: parse_datetime(map, :updated_at),
        metadata: get_map_field(map, :metadata) || %{}
      }

      {:ok, node}
    rescue
      e -> {:error, {:deserialization_failed, e}}
    end
  end

  @doc """
  Returns the list of valid node types.
  """
  @spec valid_node_types() :: [node_type()]
  def valid_node_types, do: @valid_node_types

  @doc """
  Returns the list of valid data sources.
  """
  @spec valid_sources() :: [source_type()]
  def valid_sources, do: @valid_sources

  # Private validation functions

  @spec validate_required_fields(t()) :: :ok | {:error, term()}
  defp validate_required_fields(%__MODULE__{} = node) do
    required = [:id, :tenant_id, :type, :source, :attributes, :confidence, :inserted_at]

    missing =
      Enum.filter(required, fn field ->
        is_nil(Map.get(node, field))
      end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  @spec validate_type(atom()) :: :ok | {:error, term()}
  defp validate_type(type) when type in @valid_node_types, do: :ok
  defp validate_type(type), do: {:error, {:invalid_node_type, type}}

  @spec validate_source(atom()) :: :ok | {:error, term()}
  defp validate_source(source) when source in @valid_sources, do: :ok
  defp validate_source(source), do: {:error, {:invalid_source, source}}

  @spec validate_confidence(float()) :: :ok | {:error, term()}
  defp validate_confidence(confidence) when is_float(confidence) do
    if confidence >= 0.0 and confidence <= 1.0 do
      :ok
    else
      {:error, {:invalid_confidence, "must be between 0.0 and 1.0"}}
    end
  end

  defp validate_confidence(_), do: {:error, {:invalid_confidence, "must be a float"}}

  @spec validate_tenant_id(binary()) :: :ok | {:error, term()}
  defp validate_tenant_id(tenant_id) when is_binary(tenant_id) and byte_size(tenant_id) > 0 do
    :ok
  end

  defp validate_tenant_id(_), do: {:error, :invalid_tenant_id}

  @spec validate_relations([Prismatic.Evidence.Relation.t()]) :: :ok | {:error, term()}
  defp validate_relations(relations) when is_list(relations) do
    invalid =
      Enum.find(relations, fn rel ->
        case Prismatic.Evidence.Relation.validate(rel) do
          {:ok, _} -> false
          {:error, _} -> true
        end
      end)

    case invalid do
      nil -> :ok
      rel -> {:error, {:invalid_relation, rel}}
    end
  end

  defp validate_relations(_), do: {:error, :relations_must_be_list}

  # Private helper functions

  @spec generate_node_id() :: binary()
  defp generate_node_id do
    "evnode-" <> Ecto.UUID.generate()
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

  @spec get_integer_field(map(), atom()) :: integer() | nil
  defp get_integer_field(map, field) do
    value = Map.get(map, field) || Map.get(map, Atom.to_string(field))

    case value do
      nil -> nil
      i when is_integer(i) -> i
      s when is_binary(s) -> String.to_integer(s)
    end
  end

  @spec parse_relations(map()) :: [Prismatic.Evidence.Relation.t()]
  defp parse_relations(map) do
    relations = Map.get(map, :relations) || Map.get(map, "relations") || []

    Enum.map(relations, fn rel_map ->
      case Prismatic.Evidence.Relation.from_map(rel_map) do
        {:ok, relation} -> relation
        {:error, _} -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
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
    person company domain email address phone ip document credential
    social_profile financial vehicle property
    ares or whois github linkedin breach_data llm manual osint_engine czech_court isir
    active inactive superseded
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

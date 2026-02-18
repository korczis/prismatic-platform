defmodule PrismaticNexus.Entity.Canonical do
  @moduledoc """
  Canonical entity model for unified entity resolution.

  A Canonical entity represents the merged, deduplicated view of an entity
  discovered across multiple OSINT sources. It provides a single source of
  truth with full provenance tracking.

  ## Entity Types

  - `:person` - Natural person (individual)
  - `:company` - Business entity (corporation, LLC, etc.)
  - `:organization` - Non-profit, government body, NGO
  - `:domain` - Internet domain name
  - `:ip_address` - IP address (v4 or v6)
  - `:email` - Email address
  - `:phone` - Phone number
  - `:document` - Legal document, certificate, filing
  - `:asset` - Financial asset, property, vehicle
  - `:event` - Court case, proceeding, transaction

  ## Struct Fields

  - `id` - Deterministic entity ID (SHA-256 based)
  - `type` - Entity type atom
  - `canonical_name` - Primary display name
  - `normalized_name` - Lowercase, diacritics-stripped name for matching
  - `identifiers` - Map of typed identifiers (ICO, DIC, DUNS, etc.)
  - `attributes` - Map of entity attributes from all sources
  - `evidence_chain` - List of Evidence structs tracking provenance
  - `confidence` - Aggregate confidence score (0.0-1.0)
  - `source_count` - Number of distinct sources contributing data
  - `first_seen` - Earliest observation timestamp
  - `last_seen` - Most recent observation timestamp
  - `tags` - Set of classification tags
  - `metadata` - Arbitrary metadata map

  ## Examples

      {:ok, entity} = Canonical.new(:company, "Navigara AI s.r.o.", %{
        ico: "21893641",
        country: "CZ"
      })

      entity.id
      # => "nexus:company:sha256:a1b2c3..."

      entity.type
      # => :company
  """

  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Entity.Identity

  @type entity_type ::
          :person
          | :company
          | :organization
          | :domain
          | :ip_address
          | :email
          | :phone
          | :document
          | :asset
          | :event

  @type t :: %__MODULE__{
          id: String.t(),
          type: entity_type(),
          canonical_name: String.t(),
          normalized_name: String.t(),
          identifiers: map(),
          attributes: map(),
          evidence_chain: [Evidence.t()],
          confidence: float(),
          source_count: non_neg_integer(),
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          tags: MapSet.t(String.t()),
          metadata: map()
        }

  @enforce_keys [:id, :type, :canonical_name, :normalized_name]
  defstruct [
    :id,
    :type,
    :canonical_name,
    :normalized_name,
    identifiers: %{},
    attributes: %{},
    evidence_chain: [],
    confidence: 0.0,
    source_count: 0,
    first_seen: nil,
    last_seen: nil,
    tags: MapSet.new(),
    metadata: %{}
  ]

  @supported_types [
    :person,
    :company,
    :organization,
    :domain,
    :ip_address,
    :email,
    :phone,
    :document,
    :asset,
    :event
  ]

  @doc """
  Creates a new canonical entity with deterministic ID generation.

  ## Parameters

  - `type` - Entity type (one of `supported_types/0`)
  - `canonical_name` - Primary display name
  - `identifiers` - Map of typed identifiers for ID generation

  ## Options

  - `:attributes` - Initial attributes map (default: `%{}`)
  - `:tags` - Initial tags (default: `MapSet.new()`)
  - `:metadata` - Metadata map (default: `%{}`)
  - `:confidence` - Initial confidence (default: `0.0`)
  - `:evidence` - Initial evidence (default: `[]`)

  ## Returns

  - `{:ok, %Canonical{}}` on success
  - `{:error, reason}` on validation failure
  """
  @spec new(entity_type(), String.t(), map(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def new(type, canonical_name, identifiers \\ %{}, opts \\ [])

  def new(type, canonical_name, identifiers, opts)
      when is_atom(type) and is_binary(canonical_name) and is_map(identifiers) do
    with :ok <- validate_type(type),
         :ok <- validate_name(canonical_name) do
      now = DateTime.utc_now()
      evidence = Keyword.get(opts, :evidence, [])
      tags = Keyword.get(opts, :tags, MapSet.new())

      tags =
        case tags do
          %MapSet{} -> tags
          list when is_list(list) -> MapSet.new(list)
          _ -> MapSet.new()
        end

      entity = %__MODULE__{
        id: Identity.generate(type, identifiers),
        type: type,
        canonical_name: canonical_name,
        normalized_name: normalize_name(canonical_name),
        identifiers: identifiers,
        attributes: Keyword.get(opts, :attributes, %{}),
        evidence_chain: List.wrap(evidence),
        confidence: Keyword.get(opts, :confidence, 0.0),
        source_count: count_sources(evidence),
        first_seen: now,
        last_seen: now,
        tags: tags,
        metadata: Keyword.get(opts, :metadata, %{})
      }

      emit_telemetry(:entity_created, entity)
      {:ok, entity}
    end
  end

  def new(_type, _name, _identifiers, _opts) do
    {:error, :invalid_arguments}
  end

  @doc """
  Adds evidence to an existing entity, updating confidence and timestamps.
  """
  @spec add_evidence(t(), Evidence.t()) :: {:ok, t()}
  def add_evidence(%__MODULE__{} = entity, %Evidence{} = evidence) do
    updated_chain = [evidence | entity.evidence_chain]
    new_confidence = compute_aggregate_confidence(updated_chain)
    now = DateTime.utc_now()

    updated = %{
      entity
      | evidence_chain: updated_chain,
        confidence: new_confidence,
        source_count: count_sources(updated_chain),
        last_seen: now
    }

    emit_telemetry(:evidence_added, updated)
    {:ok, updated}
  end

  @doc """
  Merges attributes from a source into the entity.
  """
  @spec merge_attributes(t(), map()) :: {:ok, t()}
  def merge_attributes(%__MODULE__{} = entity, new_attributes) when is_map(new_attributes) do
    merged = Map.merge(entity.attributes, new_attributes)
    {:ok, %{entity | attributes: merged, last_seen: DateTime.utc_now()}}
  end

  @doc """
  Adds tags to the entity.
  """
  @spec add_tags(t(), [String.t()] | MapSet.t(String.t())) :: {:ok, t()}
  def add_tags(%__MODULE__{} = entity, new_tags) do
    new_tags =
      case new_tags do
        %MapSet{} -> new_tags
        list when is_list(list) -> MapSet.new(list)
      end

    {:ok, %{entity | tags: MapSet.union(entity.tags, new_tags)}}
  end

  @doc """
  Returns the list of supported entity types.
  """
  @spec supported_types() :: [entity_type()]
  def supported_types, do: @supported_types

  @doc """
  Validates whether a given atom is a supported entity type.
  """
  @spec valid_type?(atom()) :: boolean()
  def valid_type?(type), do: type in @supported_types

  @doc """
  Converts the entity to a JSON-serializable map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = entity) do
    %{
      id: entity.id,
      type: Atom.to_string(entity.type),
      canonical_name: entity.canonical_name,
      normalized_name: entity.normalized_name,
      identifiers: entity.identifiers,
      attributes: entity.attributes,
      evidence_count: length(entity.evidence_chain),
      confidence: entity.confidence,
      source_count: entity.source_count,
      first_seen: format_datetime(entity.first_seen),
      last_seen: format_datetime(entity.last_seen),
      tags: MapSet.to_list(entity.tags),
      metadata: entity.metadata
    }
  end

  @doc """
  Returns the age of the entity (time since first seen).
  """
  @spec age(t()) :: non_neg_integer()
  def age(%__MODULE__{first_seen: first_seen}) when not is_nil(first_seen) do
    DateTime.diff(DateTime.utc_now(), first_seen, :second)
  end

  def age(%__MODULE__{}), do: 0

  @doc """
  Checks if entity data is stale (older than given seconds).
  """
  @spec stale?(t(), non_neg_integer()) :: boolean()
  def stale?(%__MODULE__{last_seen: last_seen}, max_age_seconds) when not is_nil(last_seen) do
    DateTime.diff(DateTime.utc_now(), last_seen, :second) > max_age_seconds
  end

  def stale?(%__MODULE__{}, _max_age_seconds), do: true

  # -- Private Functions --

  @spec validate_type(atom()) :: :ok | {:error, {:invalid_entity_type, atom()}}
  defp validate_type(type) when type in @supported_types, do: :ok
  defp validate_type(type), do: {:error, {:invalid_entity_type, type}}

  @spec validate_name(String.t()) :: :ok | {:error, :empty_canonical_name}
  defp validate_name(name) when is_binary(name) and byte_size(name) > 0, do: :ok
  defp validate_name(_name), do: {:error, :empty_canonical_name}

  @spec normalize_name(String.t()) :: String.t()
  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  @spec count_sources(list()) :: non_neg_integer()
  defp count_sources(evidence_chain) when is_list(evidence_chain) do
    evidence_chain
    |> Enum.map(fn
      %Evidence{source_adapter: adapter} -> adapter
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_sources(_), do: 0

  @spec compute_aggregate_confidence([Evidence.t()]) :: float()
  defp compute_aggregate_confidence(evidence_chain) do
    confidences =
      evidence_chain
      |> Enum.map(fn
        %Evidence{confidence: c} when is_number(c) -> c
        _ -> 0.0
      end)
      |> Enum.filter(&(&1 > 0.0))

    case confidences do
      [] ->
        0.0

      [single] ->
        Float.round(single, 4)

      multiple ->
        # Bayesian-inspired aggregation: P(A or B) = 1 - (1-P(A)) * (1-P(B))
        combined =
          Enum.reduce(multiple, 1.0, fn c, acc -> acc * (1.0 - c) end)

        Float.round(1.0 - combined, 4)
    end
  end

  @spec format_datetime(DateTime.t() | nil) :: String.t() | nil
  defp format_datetime(nil), do: nil
  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  @spec emit_telemetry(atom(), t()) :: :ok
  defp emit_telemetry(event, entity) do
    :telemetry.execute(
      [:prismatic_nexus, :entity, event],
      %{confidence: entity.confidence, source_count: entity.source_count},
      %{entity_type: entity.type, entity_id: entity.id}
    )
  end
end

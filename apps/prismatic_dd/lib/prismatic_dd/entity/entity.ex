defmodule PrismaticDd.Entity do
  @moduledoc """
  Entity represents a single investigable subject (person, company, domain, etc.).

  Each entity is self-contained with:
  - Core identity data
  - Type-specific attributes
  - Documents/attachments
  - Analysis results
  - Metadata and timestamps

  Relationships to other entities are stored separately in the Graph.
  """

  @type entity_type :: :person | :company | :domain | :asset | :document

  @type t :: %__MODULE__{
          id: String.t(),
          type: entity_type(),
          name: String.t(),
          identifiers: %{optional(String.t()) => String.t()},
          attributes: map(),
          documents: [document()],
          analysis: map(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type document :: %{
          id: String.t(),
          name: String.t(),
          type: String.t(),
          content: String.t(),
          created_at: DateTime.t()
        }

  defstruct [
    :id,
    :type,
    :name,
    identifiers: %{},
    attributes: %{},
    documents: [],
    analysis: %{},
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Creates a new entity with the given type and name.
  """
  @spec new(entity_type(), String.t(), map()) :: t()
  def new(type, name, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: generate_id(type, name),
      type: type,
      name: name,
      identifiers: Map.get(attrs, :identifiers, %{}),
      attributes: Map.get(attrs, :attributes, %{}),
      documents: [],
      analysis: %{},
      metadata: Map.get(attrs, :metadata, %{}),
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Creates a person entity.
  """
  @spec person(String.t(), map()) :: t()
  def person(name, attrs \\ %{}) do
    new(:person, name, attrs)
  end

  @doc """
  Creates a company entity.
  """
  @spec company(String.t(), map()) :: t()
  def company(name, attrs \\ %{}) do
    new(:company, name, attrs)
  end

  @doc """
  Adds an identifier to the entity (e.g., IČO, birth_date, etc.)
  """
  @spec add_identifier(t(), String.t(), String.t()) :: t()
  def add_identifier(%__MODULE__{} = entity, key, value) do
    identifiers = Map.put(entity.identifiers, key, value)
    %{entity | identifiers: identifiers, updated_at: now()}
  end

  @doc """
  Get ICO (Czech company ID) from entity identifiers.
  Returns nil if not found.
  """
  @spec get_ico(t()) :: String.t() | nil
  def get_ico(%__MODULE__{identifiers: identifiers}) do
    identifiers["ico"] || identifiers["IČO"] || identifiers["ic"]
  end

  @doc """
  Get all available Czech data source URLs for this entity.
  Returns empty map if entity has no ICO.
  """
  @spec czech_source_urls(t()) :: %{atom() => String.t()}
  def czech_source_urls(%__MODULE__{} = entity) do
    case get_ico(entity) do
      nil -> %{}
      ico -> PrismaticDd.Sources.CzechSources.all_sources(ico)
    end
  end

  @doc """
  Adds or updates attributes on the entity.
  """
  @spec put_attributes(t(), map()) :: t()
  def put_attributes(%__MODULE__{} = entity, attrs) do
    attributes = Map.merge(entity.attributes, attrs)
    %{entity | attributes: attributes, updated_at: now()}
  end

  @doc """
  Adds a document to the entity.
  """
  @spec add_document(t(), String.t(), String.t(), String.t()) :: t()
  def add_document(%__MODULE__{} = entity, name, type, content) do
    doc = %{
      id: "doc_#{:erlang.unique_integer([:positive])}",
      name: name,
      type: type,
      content: content,
      created_at: now()
    }

    %{entity | documents: [doc | entity.documents], updated_at: now()}
  end

  @doc """
  Adds analysis results to the entity.
  """
  @spec put_analysis(t(), String.t(), map()) :: t()
  def put_analysis(%__MODULE__{} = entity, category, results) do
    analysis = Map.put(entity.analysis, category, %{
      results: results,
      analyzed_at: now()
    })

    %{entity | analysis: analysis, updated_at: now()}
  end

  @doc """
  Serializes entity to map for JSON encoding.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = entity) do
    %{
      id: entity.id,
      type: to_string(entity.type),
      name: entity.name,
      identifiers: entity.identifiers,
      attributes: entity.attributes,
      documents: entity.documents,
      analysis: entity.analysis,
      metadata: entity.metadata,
      created_at: DateTime.to_iso8601(entity.created_at),
      updated_at: DateTime.to_iso8601(entity.updated_at)
    }
  end

  @doc """
  Deserializes entity from map.
  """
  @spec from_map(map()) :: t()
  def from_map(data) do
    %__MODULE__{
      id: get_key(data, :id),
      type: parse_atom(get_key(data, :type)),
      name: get_key(data, :name),
      identifiers: get_key(data, :identifiers) || %{},
      attributes: get_key(data, :attributes) || %{},
      documents: get_key(data, :documents) || [],
      analysis: get_key(data, :analysis) || %{},
      metadata: get_key(data, :metadata) || %{},
      created_at: parse_datetime(get_key(data, :created_at)),
      updated_at: parse_datetime(get_key(data, :updated_at))
    }
  end

  # Private helpers

  defp generate_id(type, name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
      |> String.slice(0, 30)

    "#{type}-#{slug}-#{:erlang.unique_integer([:positive])}"
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  @valid_entity_types ~w(person company domain asset document individual_business organization)a

  defp parse_atom(nil), do: nil
  defp parse_atom(atom) when is_atom(atom), do: atom

  defp parse_atom(str) when is_binary(str) do
    atom = String.to_existing_atom(str)

    if atom in @valid_entity_types do
      atom
    else
      raise ArgumentError, "Invalid entity type: #{str}"
    end
  rescue
    ArgumentError ->
      reraise ArgumentError, "Invalid entity type: #{str}", __STACKTRACE__
  end

  # Support both string and atom keys
  defp get_key(map, key) when is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end
end

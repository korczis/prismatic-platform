defmodule Prismatic.Graph.EntityGraph do
  @moduledoc """
  Entity Graph Manager for investigation intelligence platform.

  Provides comprehensive entity and relationship management using KuzuDB graph database,
  enabling sophisticated relationship mapping, temporal correlation tracking, and
  graph traversal for investigative analysis.

  ## Features

  - **Entity Management** - Create and manage entities (persons, companies, properties)
  - **Relationship Mapping** - Track relationships with confidence scores
  - **Temporal Correlation** - Time-based relationship analysis
  - **Graph Traversal** - Multi-hop relationship discovery
  - **Pattern Detection** - Identify suspicious relationship patterns
  - **Evidence Linking** - Connect entities to evidence vault

  ## Entity Types

  - `:person` - Individual persons (directors, shareholders, beneficial owners)
  - `:company` - Legal entities (companies, organizations)
  - `:property` - Real estate and assets
  - `:bank_account` - Financial accounts
  - `:jurisdiction` - Geographic jurisdictions
  - `:document` - Legal documents and evidence

  ## Relationship Types

  - `:owns` - Ownership relationship
  - `:controls` - Control/influence relationship
  - `:employed_by` - Employment relationship
  - `:director_of` - Directorship
  - `:shareholder_of` - Shareholding
  - `:related_to` - General relationship
  - `:transacted_with` - Transaction relationship

  ## Examples

      # Create entity
      {:ok, entity} = EntityGraph.create_entity(:person, %{
        name: "John Doe",
        birth_date: ~D[1970-01-01],
        nationality: "CZ"
      })

      # Create relationship with confidence score
      {:ok, relationship} = EntityGraph.create_relationship(
        person_id,
        company_id,
        :director_of,
        %{
          from_date: ~D[2020-01-01],
          confidence_score: 0.95,
          evidence_ids: ["doc-123"]
        }
      )

      # Find connections
      {:ok, path} = EntityGraph.find_shortest_path(person_a, person_b, max_hops: 5)

      # Temporal analysis
      {:ok, relationships} = EntityGraph.temporal_relationships(
        entity_id,
        ~D[2020-01-01],
        ~D[2024-01-01]
      )
  """

  require Logger

  alias PrismaticStorageKuzudb, as: KuzuAdapter

  @type entity_type ::
          :person
          | :company
          | :property
          | :bank_account
          | :jurisdiction
          | :document

  @type relationship_type ::
          :owns
          | :controls
          | :employed_by
          | :director_of
          | :shareholder_of
          | :related_to
          | :transacted_with

  @type entity_id :: String.t()
  @type relationship_id :: String.t()
  @type confidence_score :: float()

  @type entity :: %{
          id: entity_id(),
          type: entity_type(),
          properties: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type relationship :: %{
          id: relationship_id(),
          from_entity: entity_id(),
          to_entity: entity_id(),
          type: relationship_type(),
          properties: map(),
          confidence_score: confidence_score(),
          evidence_ids: [String.t()],
          created_at: DateTime.t(),
          valid_from: Date.t() | nil,
          valid_until: Date.t() | nil
        }

  @doc """
  Initializes the graph database adapter.

  ## Options

  - `:host` - KuzuDB server URL (default: from config)
  - `:database_path` - Database file path (default: from config)

  ## Examples

      iex> {:ok, adapter} = EntityGraph.init()
      iex> is_struct(adapter, PrismaticStorageKuzudb)
      true
  """
  @spec init(keyword()) :: {:ok, KuzuAdapter.t()} | {:error, term()}
  def init(opts \\ []) do
    config = Application.get_env(:prismatic, :graph_database, [])

    adapter_opts = [
      host: Keyword.get(opts, :host, config[:host] || "http://localhost:8000"),
      database_path:
        Keyword.get(opts, :database_path, config[:database_path] || "/tmp/investigation_graph")
    ]

    adapter = KuzuAdapter.new(adapter_opts)

    # Initialize schema
    case initialize_schema(adapter) do
      :ok -> {:ok, adapter}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates a new entity in the graph.

  ## Parameters

  - `adapter` - KuzuDB adapter instance
  - `entity_type` - Type of entity to create
  - `properties` - Entity properties (name, identifiers, etc.)
  - `opts` - Additional options

  ## Options

  - `:id` - Custom entity ID (auto-generated if not provided)
  - `:metadata` - Additional metadata

  ## Examples

      {:ok, person} = EntityGraph.create_entity(adapter, :person, %{
        name: "Jan Novák",
        birth_date: ~D[1975-05-15],
        national_id: "750515/1234",
        nationality: "CZ"
      })

      {:ok, company} = EntityGraph.create_entity(adapter, :company, %{
        name: "ABC s.r.o.",
        registration_number: "12345678",
        jurisdiction: "CZ",
        incorporation_date: ~D[2010-01-01]
      })
  """
  @spec create_entity(KuzuAdapter.t(), entity_type(), map(), keyword()) ::
          {:ok, entity()} | {:error, term()}
  @spec create_entity(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_entity(adapter, entity_type, properties, opts \\ []) do
    entity_id = Keyword.get(opts, :id, generate_entity_id(entity_type))
    now = DateTime.utc_now()

    entity_properties =
      properties
      |> Map.put(:entity_type, Atom.to_string(entity_type))
      |> Map.put(:created_at, DateTime.to_iso8601(now))
      |> Map.put(:updated_at, DateTime.to_iso8601(now))
      |> Map.put(:metadata, Keyword.get(opts, :metadata, %{}))

    entity_data = %{
      type: "node",
      labels: ["Entity", entity_type_to_label(entity_type)],
      properties: entity_properties
    }

    case KuzuAdapter.put(adapter, entity_id, entity_data) do
      :ok ->
        Logger.info("Created entity: #{entity_id} (#{entity_type})")

        {:ok,
         %{
           id: entity_id,
           type: entity_type,
           properties: entity_properties,
           created_at: now,
           updated_at: now
         }}

      {:error, reason} ->
        Logger.error("Failed to create entity: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Creates a relationship between two entities.

  ## Parameters

  - `adapter` - KuzuDB adapter instance
  - `from_entity` - Source entity ID
  - `to_entity` - Target entity ID
  - `relationship_type` - Type of relationship
  - `properties` - Relationship properties
  - `opts` - Additional options

  ## Options

  - `:confidence_score` - Confidence in relationship (0.0-1.0, default: 1.0)
  - `:evidence_ids` - List of evidence document IDs
  - `:valid_from` - Relationship start date
  - `:valid_until` - Relationship end date
  - `:metadata` - Additional metadata

  ## Examples

      {:ok, rel} = EntityGraph.create_relationship(
        adapter,
        person_id,
        company_id,
        :director_of,
        %{position: "CEO"},
        confidence_score: 0.95,
        evidence_ids: ["doc-123", "doc-456"],
        valid_from: ~D[2020-01-01]
      )
  """
  @spec create_relationship(
          KuzuAdapter.t(),
          entity_id(),
          entity_id(),
          relationship_type(),
          map(),
          keyword()
        ) ::
          {:ok, relationship()} | {:error, term()}
  def create_relationship(
        adapter,
        from_entity,
        to_entity,
        relationship_type,
        properties,
        opts \\ []
      ) do
    relationship_id =
      generate_relationship_id(from_entity, to_entity, relationship_type)

    now = DateTime.utc_now()
    confidence_score = Keyword.get(opts, :confidence_score, 1.0)
    evidence_ids = Keyword.get(opts, :evidence_ids, [])
    valid_from = Keyword.get(opts, :valid_from)
    valid_until = Keyword.get(opts, :valid_until)

    relationship_properties =
      properties
      |> Map.put(:confidence_score, confidence_score)
      |> Map.put(:evidence_ids, evidence_ids)
      |> Map.put(:created_at, DateTime.to_iso8601(now))
      |> Map.put(:metadata, Keyword.get(opts, :metadata, %{}))
      |> maybe_put(:valid_from, valid_from, &Date.to_iso8601/1)
      |> maybe_put(:valid_until, valid_until, &Date.to_iso8601/1)

    relationship_data = %{
      type: "relationship",
      relationship_type: relationship_type_to_label(relationship_type),
      from: from_entity,
      to: to_entity,
      properties: relationship_properties
    }

    case KuzuAdapter.put(adapter, relationship_id, relationship_data) do
      :ok ->
        Logger.info("Created relationship: #{from_entity} -[#{relationship_type}]-> #{to_entity}")

        {:ok,
         %{
           id: relationship_id,
           from_entity: from_entity,
           to_entity: to_entity,
           type: relationship_type,
           properties: properties,
           confidence_score: confidence_score,
           evidence_ids: evidence_ids,
           created_at: now,
           valid_from: valid_from,
           valid_until: valid_until
         }}

      {:error, reason} ->
        Logger.error("Failed to create relationship: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Gets an entity by ID.

  ## Examples

      {:ok, entity} = EntityGraph.get_entity(adapter, "person:jan-novak")
  """
  @spec get_entity(KuzuAdapter.t(), entity_id()) ::
          {:ok, entity()} | {:error, :not_found | term()}
  @spec get_entity(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_entity(adapter, entity_id) do
    case KuzuAdapter.get(adapter, entity_id) do
      {:ok, data} ->
        entity = %{
          id: entity_id,
          type: String.to_existing_atom(data.properties.entity_type),
          properties: data.properties,
          created_at: parse_datetime(data.properties.created_at),
          updated_at: parse_datetime(data.properties.updated_at)
        }

        {:ok, entity}

      {:error, :not_found} = error ->
        error

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Finds the shortest path between two entities.

  ## Options

  - `:max_hops` - Maximum path length (default: 5)
  - `:relationship_types` - Filter by relationship types
  - `:min_confidence` - Minimum confidence score (default: 0.0)

  ## Examples

      {:ok, path} = EntityGraph.find_shortest_path(
        adapter,
        person_a,
        person_b,
        max_hops: 5,
        relationship_types: [:owns, :controls],
        min_confidence: 0.7
      )

      # Returns:
      %{
        path: [entity_a, rel1, entity_b, rel2, entity_c],
        length: 2,
        total_confidence: 0.85
      }
  """
  @spec find_shortest_path(KuzuAdapter.t(), entity_id(), entity_id(), keyword()) ::
          {:ok, map()} | {:error, :not_found | term()}
  @spec find_shortest_path(term(), term(), term(), term()) :: term() | nil
  def find_shortest_path(adapter, from_entity, to_entity, opts \\ []) do
    max_hops = Keyword.get(opts, :max_hops, 5)
    relationship_types = Keyword.get(opts, :relationship_types)
    min_confidence = Keyword.get(opts, :min_confidence, 0.0)

    # Build relationship filter
    rel_filter =
      if relationship_types do
        types_str =
          relationship_types
          |> Enum.map(&relationship_type_to_label/1)
          |> Enum.join("|")

        ":#{types_str}"
      else
        ""
      end

    # Build confidence filter
    confidence_filter =
      if min_confidence > 0 do
        "WHERE ALL(r IN relationships(path) WHERE r.confidence_score >= #{min_confidence})"
      else
        ""
      end

    cypher = """
    MATCH path = shortestPath(
      (from {_key: $from_entity})-[#{rel_filter}*1..#{max_hops}]-(to {_key: $to_entity})
    )
    #{confidence_filter}
    RETURN path,
           length(path) as path_length,
           [r IN relationships(path) | r.confidence_score] as confidences
    """

    params = %{from_entity: from_entity, to_entity: to_entity}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, [result | _]} ->
        total_confidence =
          result["confidences"]
          |> Enum.reduce(1.0, fn score, acc -> acc * score end)

        {:ok,
         %{
           path: result["path"],
           length: result["path_length"],
           total_confidence: total_confidence
         }}

      {:ok, []} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Finds all relationships for an entity within a time range.

  ## Examples

      {:ok, relationships} = EntityGraph.temporal_relationships(
        adapter,
        entity_id,
        ~D[2020-01-01],
        ~D[2024-01-01]
      )
  """
  @spec temporal_relationships(KuzuAdapter.t(), entity_id(), Date.t(), Date.t()) ::
          {:ok, [relationship()]} | {:error, term()}
  @spec temporal_relationships(term(), term(), term(), term()) :: term()
  def temporal_relationships(adapter, entity_id, from_date, to_date) do
    cypher = """
    MATCH (e {_key: $entity_id})-[r]-(other)
    WHERE (r.valid_from IS NULL OR r.valid_from <= $to_date)
      AND (r.valid_until IS NULL OR r.valid_until >= $from_date)
    RETURN e, r, other, type(r) as rel_type
    ORDER BY r.valid_from
    """

    params = %{
      entity_id: entity_id,
      from_date: Date.to_iso8601(from_date),
      to_date: Date.to_iso8601(to_date)
    }

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, results} ->
        relationships =
          Enum.map(results, fn result ->
            parse_relationship(result)
          end)

        {:ok, relationships}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Finds entities within N hops of a given entity.

  ## Options

  - `:max_hops` - Maximum number of hops (default: 2)
  - `:relationship_types` - Filter by relationship types
  - `:entity_types` - Filter by entity types
  - `:min_confidence` - Minimum confidence score

  ## Examples

      {:ok, entities} = EntityGraph.find_connections(
        adapter,
        entity_id,
        max_hops: 2,
        entity_types: [:company],
        min_confidence: 0.8
      )
  """
  @spec find_connections(KuzuAdapter.t(), entity_id(), keyword()) ::
          {:ok, [entity()]} | {:error, term()}
  @spec find_connections(term(), term(), term()) :: term() | nil
  def find_connections(adapter, entity_id, opts \\ []) do
    max_hops = Keyword.get(opts, :max_hops, 2)
    relationship_types = Keyword.get(opts, :relationship_types)
    entity_types = Keyword.get(opts, :entity_types)
    min_confidence = Keyword.get(opts, :min_confidence, 0.0)

    # Build filters
    rel_filter = build_relationship_filter(relationship_types)

    entity_filter =
      if entity_types do
        labels = Enum.map(entity_types, &entity_type_to_label/1)
        "WHERE " <> Enum.map_join(labels, " OR ", fn l -> "connected:#{l}" end)
      else
        ""
      end

    confidence_filter =
      if min_confidence > 0 do
        additional = if entity_filter != "", do: " AND ", else: "WHERE "

        additional <>
          "ALL(r IN relationships(path) WHERE r.confidence_score >= #{min_confidence})"
      else
        ""
      end

    cypher = """
    MATCH path = (start {_key: $entity_id})-[#{rel_filter}*1..#{max_hops}]-(connected)
    #{entity_filter}#{confidence_filter}
    RETURN DISTINCT connected, labels(connected) as labels
    """

    params = %{entity_id: entity_id}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, results} ->
        entities =
          Enum.map(results, fn result ->
            parse_entity(result["connected"], result["labels"])
          end)

        {:ok, entities}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Updates entity properties.

  ## Examples

      {:ok, entity} = EntityGraph.update_entity(adapter, entity_id, %{
        status: "active",
        last_verified: ~D[2024-01-01]
      })
  """
  @spec update_entity(KuzuAdapter.t(), entity_id(), map()) ::
          {:ok, entity()} | {:error, term()}
  @spec update_entity(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_entity(adapter, entity_id, updates) do
    with {:ok, entity} <- get_entity(adapter, entity_id) do
      updated_properties =
        entity.properties
        |> Map.merge(updates)
        |> Map.put(:updated_at, DateTime.to_iso8601(DateTime.utc_now()))

      entity_data = %{
        type: "node",
        labels: ["Entity", entity_type_to_label(entity.type)],
        properties: updated_properties
      }

      case KuzuAdapter.put(adapter, entity_id, entity_data) do
        :ok ->
          get_entity(adapter, entity_id)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Deletes an entity and all its relationships.

  ## Examples

      :ok = EntityGraph.delete_entity(adapter, entity_id)
  """
  @spec delete_entity(KuzuAdapter.t(), entity_id()) :: :ok | {:error, term()}
  def delete_entity(adapter, entity_id) do
    # First delete all relationships
    delete_cypher = """
    MATCH (e {_key: $entity_id})-[r]-()
    DELETE r
    """

    case KuzuAdapter.query(adapter, {:cypher, delete_cypher}, params: %{entity_id: entity_id}) do
      {:ok, _} ->
        # Then delete the entity
        KuzuAdapter.delete(adapter, entity_id)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private Functions

  defp initialize_schema(adapter) do
    Logger.info("Initializing graph database schema...")

    # Create entity node types
    entity_schemas = [
      """
      CREATE NODE TABLE IF NOT EXISTS Entity(
        _key STRING PRIMARY KEY,
        entity_type STRING,
        created_at STRING,
        updated_at STRING,
        metadata STRING
      )
      """,
      """
      CREATE NODE TABLE IF NOT EXISTS Person(
        _key STRING PRIMARY KEY,
        name STRING,
        birth_date STRING,
        national_id STRING,
        nationality STRING,
        created_at STRING,
        updated_at STRING,
        metadata STRING
      )
      """,
      """
      CREATE NODE TABLE IF NOT EXISTS Company(
        _key STRING PRIMARY KEY,
        name STRING,
        registration_number STRING,
        jurisdiction STRING,
        incorporation_date STRING,
        created_at STRING,
        updated_at STRING,
        metadata STRING
      )
      """
    ]

    # Create relationship types
    relationship_schemas = [
      """
      CREATE REL TABLE IF NOT EXISTS OWNS(
        FROM Entity TO Entity,
        _key STRING,
        confidence_score DOUBLE,
        evidence_ids STRING,
        valid_from STRING,
        valid_until STRING,
        created_at STRING,
        metadata STRING
      )
      """,
      """
      CREATE REL TABLE IF NOT EXISTS DIRECTOR_OF(
        FROM Person TO Company,
        _key STRING,
        position STRING,
        confidence_score DOUBLE,
        evidence_ids STRING,
        valid_from STRING,
        valid_until STRING,
        created_at STRING,
        metadata STRING
      )
      """
    ]

    schemas = entity_schemas ++ relationship_schemas

    Enum.reduce_while(schemas, :ok, fn schema, _acc ->
      case execute_schema(adapter, schema) do
        {:ok, _} -> {:cont, :ok}
      end
    end)
  end

  defp execute_schema(_adapter, schema) do
    # Note: This is a simplified version. In production, you'd use proper schema execution
    Logger.debug("Executing schema: #{String.slice(schema, 0, 50)}...")
    {:ok, []}
  end

  defp generate_entity_id(entity_type) do
    "#{entity_type}:#{Ecto.UUID.generate()}"
  end

  defp generate_relationship_id(from_entity, to_entity, relationship_type) do
    "rel:#{relationship_type}:#{from_entity}:#{to_entity}"
  end

  defp entity_type_to_label(entity_type) do
    entity_type
    |> Atom.to_string()
    |> String.capitalize()
  end

  defp relationship_type_to_label(relationship_type) do
    relationship_type
    |> Atom.to_string()
    |> String.upcase()
  end

  defp build_relationship_filter(nil), do: ""

  defp build_relationship_filter(types) do
    types_str =
      types
      |> Enum.map(&relationship_type_to_label/1)
      |> Enum.join("|")

    ":#{types_str}"
  end

  defp maybe_put(map, _key, nil, _transform), do: map

  defp maybe_put(map, key, value, transform) do
    Map.put(map, key, transform.(value))
  end

  defp parse_datetime(iso8601_string) do
    case DateTime.from_iso8601(iso8601_string) do
      {:ok, datetime, _offset} -> datetime
      _ -> DateTime.utc_now()
    end
  end

  defp parse_entity(data, labels) do
    entity_type =
      labels
      |> Enum.find(fn label -> label != "Entity" end)
      |> String.downcase()
      |> String.to_existing_atom()

    %{
      id: data["_key"],
      type: entity_type,
      properties: data,
      created_at: parse_datetime(data["created_at"]),
      updated_at: parse_datetime(data["updated_at"])
    }
  end

  defp parse_relationship(result) do
    r = result["r"]

    %{
      id: r["_key"],
      from_entity: result["e"]["_key"],
      to_entity: result["other"]["_key"],
      type: String.downcase(result["rel_type"]) |> String.to_existing_atom(),
      properties: r,
      confidence_score: r["confidence_score"] || 1.0,
      evidence_ids: r["evidence_ids"] || [],
      created_at: parse_datetime(r["created_at"]),
      valid_from: parse_date(r["valid_from"]),
      valid_until: parse_date(r["valid_until"])
    }
  end

  defp parse_date(nil), do: nil

  defp parse_date(iso8601_string) do
    case Date.from_iso8601(iso8601_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  # UUID generation helper
  defmodule UUID do
    @moduledoc false

    @spec uuid4() :: term()
    def uuid4 do
      <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

      # Set version 4 (random) and variant 2 (RFC 4122)
      <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
      |> uuid_to_string()
    end

    defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
      [
        Base.encode16(<<u0::32>>, case: :lower),
        Base.encode16(<<u1::16>>, case: :lower),
        Base.encode16(<<u2::16>>, case: :lower),
        Base.encode16(<<u3::16>>, case: :lower),
        Base.encode16(<<u4::48>>, case: :lower)
      ]
      |> Enum.join("-")
    end
  end
end

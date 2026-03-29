defmodule PrismaticDd do
  @moduledoc """
  Due Diligence Investigation Platform.

  Public API for managing entities, relationships, and cases.

  ## Architecture

  - **Entities**: Isolated investigable subjects (persons, companies, domains, etc.)
  - **Graph**: Relationships between entities with traversal support
  - **Cases**: Investigation scopes grouping entities for specific investigations

  ## Quick Start

      # Create entities
      person = PrismaticDd.create_person("John Doe")
      company = PrismaticDd.create_company("Acme Corp")

      # Create relationship
      PrismaticDd.create_relationship(person.id, company.id, :director_of)

      # Create case and add entities
      case_data = PrismaticDd.create_case("Acme Investigation")
      PrismaticDd.add_entity_to_case(case_data.id, person.id)
      PrismaticDd.add_entity_to_case(case_data.id, company.id)

      # Explore graph
      PrismaticDd.related_entities(person.id, depth: 2)
  """

  alias PrismaticDd.Case
  alias PrismaticDd.Case.Store, as: CaseStore
  alias PrismaticDd.Entity
  alias PrismaticDd.Entity.Store, as: EntityStore
  alias PrismaticDd.Graph.Relationship
  alias PrismaticDd.Graph.Store
  alias PrismaticDd.Investigation

  # ============================================================================
  # Entity Operations
  # ============================================================================

  @doc """
  Creates a person entity.
  """
  @spec create_person(String.t(), map()) :: {:ok, Entity.t()} | {:error, term()}
  def create_person(name, attrs \\ %{}) do
    name
    |> Entity.person(attrs)
    |> EntityStore.save()
  end

  @doc """
  Creates a company entity.
  """
  @spec create_company(String.t(), map()) :: {:ok, Entity.t()} | {:error, term()}
  def create_company(name, attrs \\ %{}) do
    name
    |> Entity.company(attrs)
    |> EntityStore.save()
  end

  @doc """
  Creates an entity of any type.
  """
  @spec create_entity(atom(), String.t(), map()) :: {:ok, Entity.t()} | {:error, term()}
  def create_entity(type, name, attrs \\ %{}) do
    type
    |> Entity.new(name, attrs)
    |> EntityStore.save()
  end

  @doc """
  Gets an entity by ID.
  """
  @spec get_entity(String.t()) :: {:ok, Entity.t()} | {:error, :not_found}
  def get_entity(id), do: EntityStore.get(id)

  @doc """
  Lists all entities, optionally filtered by type.
  """
  @spec list_entities(atom() | nil) :: [Entity.t()]
  def list_entities(type \\ nil), do: EntityStore.list(type)

  @doc """
  Searches entities by name.
  """
  @spec search_entities(String.t()) :: [Entity.t()]
  def search_entities(query), do: EntityStore.search(query)

  @doc """
  Updates an entity.
  """
  @spec update_entity(Entity.t()) :: {:ok, Entity.t()} | {:error, term()}
  def update_entity(%Entity{} = entity), do: EntityStore.save(entity)

  @doc """
  Deletes an entity and all its relationships.
  """
  @spec delete_entity(String.t()) :: :ok | {:error, :not_found}
  def delete_entity(id) do
    # Delete relationships first
    Store.delete_for_entity(id)
    # Then delete entity
    EntityStore.delete(id)
  end

  @doc """
  Adds an identifier to an entity.
  """
  @spec add_identifier(String.t(), String.t(), String.t()) ::
          {:ok, Entity.t()} | {:error, term()}
  def add_identifier(entity_id, key, value) do
    with {:ok, entity} <- EntityStore.get(entity_id) do
      entity
      |> Entity.add_identifier(key, value)
      |> EntityStore.save()
    end
  end

  @doc """
  Adds a document to an entity.
  """
  @spec add_document(String.t(), String.t(), String.t(), String.t()) ::
          {:ok, Entity.t()} | {:error, term()}
  def add_document(entity_id, name, type, content) do
    with {:ok, entity} <- EntityStore.get(entity_id) do
      entity
      |> Entity.add_document(name, type, content)
      |> EntityStore.save()
    end
  end

  @doc """
  Adds analysis results to an entity.
  """
  @spec add_analysis(String.t(), String.t(), map()) :: {:ok, Entity.t()} | {:error, term()}
  def add_analysis(entity_id, category, results) do
    with {:ok, entity} <- EntityStore.get(entity_id) do
      entity
      |> Entity.put_analysis(category, results)
      |> EntityStore.save()
    end
  end

  # ============================================================================
  # Relationship Operations
  # ============================================================================

  @doc """
  Creates a relationship between two entities.
  """
  @spec create_relationship(String.t(), String.t(), atom(), map()) ::
          {:ok, Relationship.t()} | {:error, term()}
  def create_relationship(from_id, to_id, type, attrs \\ %{}) do
    from_id
    |> Relationship.new(to_id, type, attrs)
    |> Store.save()
  end

  @doc """
  Gets a relationship by ID.
  """
  @spec get_relationship(String.t()) :: {:ok, Relationship.t()} | {:error, :not_found}
  def get_relationship(id), do: Store.get(id)

  @doc """
  Lists all relationships.
  """
  @spec list_relationships() :: [Relationship.t()]
  def list_relationships, do: Store.list()

  @doc """
  Gets all relationships FROM an entity.
  """
  @spec relationships_from(String.t()) :: [Relationship.t()]
  def relationships_from(entity_id), do: Store.from_entity(entity_id)

  @doc """
  Gets all relationships TO an entity.
  """
  @spec relationships_to(String.t()) :: [Relationship.t()]
  def relationships_to(entity_id), do: Store.to_entity(entity_id)

  @doc """
  Gets all relationships connected to an entity (both directions).
  """
  @spec relationships_for(String.t()) :: [Relationship.t()]
  def relationships_for(entity_id), do: Store.connected_to(entity_id)

  @doc """
  Deletes a relationship.
  """
  @spec delete_relationship(String.t()) :: :ok | {:error, :not_found}
  def delete_relationship(id), do: Store.delete(id)

  # ============================================================================
  # Graph Traversal
  # ============================================================================

  @doc """
  Traverses the graph from an entity, returning entities within N levels.

  ## Options
  - `:depth` - Maximum traversal depth (default: 1)

  Returns a map of %{entity_id => level} where level is distance from start.
  """
  @spec traverse(String.t(), keyword()) :: %{String.t() => non_neg_integer()}
  def traverse(entity_id, opts \\ []) do
    depth = Keyword.get(opts, :depth, 1)
    Store.traverse(entity_id, depth)
  end

  @doc """
  Gets all entity IDs related to the given entity within N levels.

  ## Options
  - `:depth` - Maximum traversal depth (default: 1)
  """
  @spec related_entities(String.t(), keyword()) :: [String.t()]
  def related_entities(entity_id, opts \\ []) do
    depth = Keyword.get(opts, :depth, 1)
    Store.related_entities(entity_id, depth)
  end

  @doc """
  Gets entities with their data for a given entity and depth.

  Combines graph traversal with entity lookup.
  """
  @spec explore(String.t(), keyword()) :: %{
          center: Entity.t() | nil,
          related: [%{entity: Entity.t(), level: non_neg_integer()}],
          relationships: [Relationship.t()]
        }
  def explore(entity_id, opts \\ []) do
    depth = Keyword.get(opts, :depth, 1)

    # Get center entity
    center =
      case EntityStore.get(entity_id) do
        {:ok, entity} -> entity
        {:error, _} -> nil
      end

    # Get related entity IDs with levels
    traversal = Store.traverse(entity_id, depth)

    # Load related entities
    related =
      traversal
      |> Map.delete(entity_id)
      |> Enum.map(fn {id, level} ->
        case EntityStore.get(id) do
          {:ok, entity} -> %{entity: entity, level: level}
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.level)

    # Get all relationships for entities in the graph
    all_ids = Map.keys(traversal)

    relationships =
      all_ids
      |> Enum.flat_map(&Store.connected_to/1)
      |> Enum.uniq_by(& &1.id)
      |> Enum.filter(fn rel ->
        rel.from_id in all_ids and rel.to_id in all_ids
      end)

    %{
      center: center,
      related: related,
      relationships: relationships
    }
  end

  # ============================================================================
  # Case Operations
  # ============================================================================

  @doc """
  Creates a new case.
  """
  @spec create_case(String.t(), map()) :: {:ok, Case.t()} | {:error, term()}
  def create_case(name, attrs \\ %{}) do
    name
    |> Case.new(attrs)
    |> CaseStore.save()
  end

  @doc """
  Gets a case by ID.
  """
  @spec get_case(String.t()) :: {:ok, Case.t()} | {:error, :not_found}
  def get_case(id), do: CaseStore.get(id)

  @doc """
  Lists all cases, optionally filtered by status.
  """
  @spec list_cases(atom() | nil) :: [Case.t()]
  def list_cases(status \\ nil), do: CaseStore.list(status)

  @doc """
  Searches cases by name.
  """
  @spec search_cases(String.t()) :: [Case.t()]
  def search_cases(query), do: CaseStore.search(query)

  @doc """
  Updates a case.
  """
  @spec update_case(Case.t()) :: {:ok, Case.t()} | {:error, term()}
  def update_case(%Case{} = case_data), do: CaseStore.save(case_data)

  @doc """
  Deletes a case.
  """
  @spec delete_case(String.t()) :: :ok | {:error, :not_found}
  def delete_case(id), do: CaseStore.delete(id)

  @doc """
  Adds an entity to a case.
  """
  @spec add_entity_to_case(String.t(), String.t()) :: {:ok, Case.t()} | {:error, term()}
  def add_entity_to_case(case_id, entity_id) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      case_data
      |> Case.add_entity(entity_id)
      |> CaseStore.save()
    end
  end

  @doc """
  Removes an entity from a case.
  """
  @spec remove_entity_from_case(String.t(), String.t()) :: {:ok, Case.t()} | {:error, term()}
  def remove_entity_from_case(case_id, entity_id) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      case_data
      |> Case.remove_entity(entity_id)
      |> CaseStore.save()
    end
  end

  @doc """
  Sets the status of a case.
  """
  @spec set_case_status(String.t(), Case.status()) :: {:ok, Case.t()} | {:error, term()}
  def set_case_status(case_id, status) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      case_data
      |> Case.set_status(status)
      |> CaseStore.save()
    end
  end

  @doc """
  Sets the risk level of a case.
  """
  @spec set_case_risk(String.t(), Case.risk_level()) :: {:ok, Case.t()} | {:error, term()}
  def set_case_risk(case_id, risk_level) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      case_data
      |> Case.set_risk_level(risk_level)
      |> CaseStore.save()
    end
  end

  @doc """
  Gets the README.md content for a case.
  """
  @spec get_case_readme(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_case_readme(case_id), do: CaseStore.get_readme(case_id)

  @doc """
  Updates the README.md content for a case.
  """
  @spec put_case_readme(String.t(), String.t()) :: :ok | {:error, term()}
  def put_case_readme(case_id, content), do: CaseStore.put_readme(case_id, content)

  @doc """
  Gets the AGENTS.md content for a case.
  """
  @spec get_case_agents(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_case_agents(case_id), do: CaseStore.get_agents_md(case_id)

  @doc """
  Updates the AGENTS.md content for a case.
  """
  @spec put_case_agents(String.t(), String.t()) :: :ok | {:error, term()}
  def put_case_agents(case_id, content), do: CaseStore.put_agents_md(case_id, content)

  @doc """
  Gets all entities in a case with full data.
  """
  @spec case_entities(String.t()) :: {:ok, [Entity.t()]} | {:error, term()}
  def case_entities(case_id) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      entities =
        case_data.entity_ids
        |> Enum.map(fn id ->
          case EntityStore.get(id) do
            {:ok, entity} -> entity
            {:error, _} -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      {:ok, entities}
    end
  end

  @doc """
  Gets the relationship graph for a case (only relationships between case entities).
  """
  @spec case_graph(String.t()) :: {:ok, [Relationship.t()]} | {:error, term()}
  def case_graph(case_id) do
    with {:ok, case_data} <- CaseStore.get(case_id) do
      entity_ids = MapSet.new(case_data.entity_ids)

      relationships =
        case_data.entity_ids
        |> Enum.flat_map(&Store.connected_to/1)
        |> Enum.uniq_by(& &1.id)
        |> Enum.filter(fn rel ->
          MapSet.member?(entity_ids, rel.from_id) and MapSet.member?(entity_ids, rel.to_id)
        end)

      {:ok, relationships}
    end
  end

  # ============================================================================
  # OSINT Investigation Operations
  # ============================================================================

  @doc """
  Runs OSINT investigation for an entity using specified sources.

  If no source modules are given, uses recommended sources for the entity type.
  """
  @spec investigate_entity(String.t(), [module()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def investigate_entity(entity_id, source_modules \\ [], opts \\ []) do
    Investigation.run_for_entity(entity_id, source_modules, opts)
  end

  @doc """
  Runs OSINT investigation for all entities in a case.

  Returns a map of entity_id => investigation results.
  """
  @spec investigate_case(String.t(), [module()], keyword()) ::
          {:ok, %{String.t() => map()}} | {:error, term()}
  def investigate_case(case_id, source_modules \\ [], opts \\ []) do
    Investigation.run_for_case(case_id, source_modules, opts)
  end

  @doc """
  Returns available OSINT source modules for a given entity type.
  """
  @spec available_osint_sources(atom()) :: [map()]
  def available_osint_sources(entity_type) do
    Investigation.available_sources(entity_type)
  end

  # ============================================================================
  # Quick Investigation (Generic, Interactive)
  # ============================================================================

  @doc """
  Starts an interactive investigation session for any target.

  Resolves the input, creates a DD entity, and launches OSINT queries
  in parallel with real-time PubSub streaming.

  ## Parameters

  - `input` - Raw input string (ICO, company name, domain, email, etc.)
  - `opts` - Options passed to TargetResolver and SessionSupervisor

  ## Options

  - `:type` - Force target type (`:company`, `:person`, `:domain`, etc.)
  - `:sources` - List of source modules (auto-selected if omitted)
  - `:case_id` - Attach to existing case
  - `:identifiers` - Extra identifiers map

  ## Returns

  - `{:ok, session_id, pid}` - Session started, subscribe to PubSub for updates
  - `{:error, reason}` - Failed to start

  ## Examples

      # Investigate a Czech company by ICO
      {:ok, session_id, _pid} = PrismaticDd.quick_investigate("12345678")

      # Investigate a person
      {:ok, session_id, _pid} = PrismaticDd.quick_investigate("Jan Novak", type: :person)

      # Subscribe to real-time findings
      Phoenix.PubSub.subscribe(Prismatic.PubSub, PrismaticDd.Session.topic(session_id))
  """
  @spec quick_investigate(String.t(), keyword()) :: {:ok, String.t(), pid()} | {:error, term()}
  def quick_investigate(input, opts \\ []) do
    resolver_opts = Keyword.take(opts, [:type, :identifiers])
    session_opts = Keyword.take(opts, [:sources, :case_id])

    with {:ok, target} <- PrismaticDd.TargetResolver.resolve(input, resolver_opts),
         {:ok, pid, session_id} <-
           PrismaticDd.SessionSupervisor.start_session(Keyword.put(session_opts, :target, target)),
         :ok <- PrismaticDd.Session.run(pid) do
      {:ok, session_id, pid}
    end
  end

  @doc """
  Resolves an input string into a typed investigation target without starting an investigation.

  Useful for UI preview of what will be investigated.
  """
  @spec resolve_target(String.t(), keyword()) ::
          {:ok, PrismaticDd.TargetResolver.resolved_target()} | {:error, term()}
  def resolve_target(input, opts \\ []) do
    PrismaticDd.TargetResolver.resolve(input, opts)
  end

  @doc """
  Returns available sources for a given target type from the SourceRegistry.
  """
  @spec sources_for_target(atom()) :: [map()]
  def sources_for_target(target_type) do
    PrismaticDd.SourceRegistry.sources_for(target_type)
  end

  @doc """
  Returns the current state of an investigation session.
  """
  @spec session_state(String.t()) :: {:ok, map()} | {:error, :not_found}
  def session_state(session_id) do
    case PrismaticDd.Session.lookup(session_id) do
      {:ok, pid} -> {:ok, PrismaticDd.Session.get_state(pid)}
      {:error, :not_found} -> {:error, :not_found}
    end
  end

  # ============================================================================
  # Case Findings Aggregation
  # ============================================================================

  @doc """
  Aggregates all investigation findings for a case across all entities.

  Returns a flat list of finding maps suitable for passing to
  `Prismatic.DecisionBridge.from_dd/3`.

  ## Examples

      {:ok, findings} = PrismaticDd.aggregate_case_findings("case-123")
      {:ok, decision} = Prismatic.DecisionBridge.from_dd("case-123", findings)

  """
  @spec aggregate_case_findings(String.t()) :: {:ok, [map()]} | {:error, term()}
  def aggregate_case_findings(case_id) do
    with {:ok, _case_data} <- CaseStore.get(case_id),
         {:ok, entities} <- case_entities(case_id) do
      findings =
        entities
        |> Enum.flat_map(fn entity ->
          Map.get(entity, :analysis, %{})
          |> Map.values()
          |> Enum.flat_map(fn analysis_result ->
            case analysis_result do
              %{findings: findings} when is_list(findings) -> findings
              _ -> []
            end
          end)
        end)

      {:ok, findings}
    end
  end

  # -----------------------------------------------------------
  # Dataroom (Seller-Side M&A)
  # -----------------------------------------------------------

  @doc """
  Returns the Dataroom facade module for seller-side DD operations.

  ## Examples

      PrismaticDd.dataroom().create_deal(%{name: "Project Alpha"})
      PrismaticDd.dataroom().setup_deal(%{name: "Phoenix"}, actor: "admin")

  """
  @spec dataroom() :: module()
  def dataroom, do: PrismaticDd.Dataroom
end

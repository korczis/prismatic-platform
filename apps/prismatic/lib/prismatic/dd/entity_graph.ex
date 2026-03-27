defmodule Prismatic.DD.EntityGraph do
  @moduledoc """
  Entity Graph operations for the Due Diligence system.

  Provides graph query operations backed by real ETS data from
  `PrismaticDd.Entity.Store` and `PrismaticDd.Graph.Store`.

  Replaces the former KuzuDB mock layer with live data access
  through the `PrismaticDd` context API.

  ## Query Patterns

  `execute_cypher/1` parses Cypher-like query strings and routes them
  to the appropriate ETS-backed store operation:

  - `:sample_graph` -- returns a bounded sample of entities + relationships
  - `:centered_graph` -- returns the neighborhood of a specific entity
  - `:ownership_chains` -- returns ownership-type relationship paths
  - `:entity_stats` -- returns entity/relationship counts by type

  ## Error Handling

  All calls to `PrismaticDd` stores are wrapped in `try/rescue` with
  typed exceptions. On failure the module returns empty result sets
  and logs the error, so callers never crash.
  """

  require Logger

  @max_sample_entities 200
  @max_sample_relationships 500

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Execute a Cypher-like query against the DD entity graph.

  The query string is pattern-matched to determine the operation
  and routed to real ETS-backed data via `PrismaticDd`.

  Returns `{:ok, results}` on success or `{:error, reason}` on failure.
  """
  @spec execute_cypher(String.t()) :: {:ok, list()} | {:error, String.t()}
  def execute_cypher(cypher_query) when is_binary(cypher_query) do
    case analyze_query_pattern(cypher_query) do
      :sample_graph ->
        {:ok, fetch_sample_graph_data()}

      :centered_graph ->
        entity_id = extract_entity_id(cypher_query)
        depth = extract_depth(cypher_query)
        {:ok, fetch_centered_graph_data(entity_id, depth)}

      :ownership_chains ->
        entity_id = extract_target_entity_id(cypher_query)
        depth = extract_ownership_depth(cypher_query)
        {:ok, fetch_ownership_chain_data(entity_id, depth)}

      :entity_stats ->
        {:ok, fetch_entity_statistics()}

      _unknown ->
        {:ok, []}
    end
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError] ->
      Logger.error("[EntityGraph] Cypher execution failed: #{Exception.message(e)}")
      {:error, "Entity graph query failed: #{Exception.message(e)}"}
  end

  @doc """
  Get an entity by ID from the DD entity store.

  Returns `{:ok, entity_map}` or `{:error, :not_found}`.
  """
  @spec get_entity(String.t()) :: {:ok, map()} | {:error, :not_found | String.t()}
  def get_entity(entity_id) when is_binary(entity_id) do
    case safe_call(fn -> PrismaticDd.get_entity(entity_id) end) do
      {:ok, entity} ->
        {:ok, entity_to_map(entity)}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get relationships for an entity up to `max_depth` levels.

  Returns `{:ok, results}` where results is a list of relationship maps,
  or `{:error, reason}` on failure.
  """
  @spec get_entity_relationships(String.t(), non_neg_integer()) ::
          {:ok, list()} | {:error, String.t()}
  def get_entity_relationships(entity_id, max_depth \\ 2) when is_binary(entity_id) do
    {:ok, fetch_centered_graph_data(entity_id, max_depth)}
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError] ->
      Logger.error(
        "[EntityGraph] Failed to get relationships for #{entity_id}: #{Exception.message(e)}"
      )

      {:error, "Failed to get entity relationships: #{Exception.message(e)}"}
  end

  # ---------------------------------------------------------------------------
  # Query Pattern Analysis
  # ---------------------------------------------------------------------------

  @spec analyze_query_pattern(String.t()) :: atom()
  defp analyze_query_pattern(query) do
    cond do
      String.contains?(query, "LIMIT") and String.contains?(query, "MATCH (n)-[r]->(m)") ->
        :sample_graph

      String.contains?(query, "center") and String.contains?(query, "*1..") ->
        :centered_graph

      String.contains?(query, ":OWNS*") ->
        :ownership_chains

      String.contains?(query, "count(") ->
        :entity_stats

      true ->
        :unknown
    end
  end

  # ---------------------------------------------------------------------------
  # Real Data Fetchers
  # ---------------------------------------------------------------------------

  @spec fetch_sample_graph_data() :: list()
  defp fetch_sample_graph_data do
    entities = safe_list_entities()
    relationships = safe_list_relationships()

    # Bound the result sets
    sampled_entities = Enum.take(entities, @max_sample_entities)
    entity_ids = MapSet.new(sampled_entities, & &1.id)

    # Only include relationships between sampled entities
    sampled_rels =
      relationships
      |> Enum.filter(fn rel ->
        MapSet.member?(entity_ids, rel.from_id) and MapSet.member?(entity_ids, rel.to_id)
      end)
      |> Enum.take(@max_sample_relationships)

    # Build KuzuDB-style result rows: each row has "n", "r", "m"
    Enum.map(sampled_rels, fn rel ->
      from_entity = Enum.find(sampled_entities, &(&1.id == rel.from_id))
      to_entity = Enum.find(sampled_entities, &(&1.id == rel.to_id))

      %{
        "n" => entity_to_node_map(from_entity),
        "r" => relationship_to_edge_map(rel),
        "m" => entity_to_node_map(to_entity)
      }
    end)
  end

  @spec fetch_centered_graph_data(String.t() | nil, non_neg_integer()) :: list()
  defp fetch_centered_graph_data(nil, _depth) do
    Logger.warning("[EntityGraph] Centered graph requested without entity_id, returning empty")
    []
  end

  defp fetch_centered_graph_data(entity_id, depth) do
    case safe_call(fn -> PrismaticDd.explore(entity_id, depth: depth) end) do
      {:ok, %{center: center, related: related, relationships: relationships}} ->
        all_entities = build_entity_lookup(center, related)

        Enum.map(relationships, fn rel ->
          from_entity = Map.get(all_entities, rel.from_id)
          to_entity = Map.get(all_entities, rel.to_id)

          %{
            "n" => entity_to_node_map(from_entity),
            "r" => relationship_to_edge_map(rel),
            "m" => entity_to_node_map(to_entity)
          }
        end)

      {:error, reason} ->
        Logger.warning("[EntityGraph] Centered graph failed for #{entity_id}: #{inspect(reason)}")
        []
    end
  end

  @spec fetch_ownership_chain_data(String.t() | nil, non_neg_integer()) :: list()
  defp fetch_ownership_chain_data(nil, _depth) do
    Logger.warning(
      "[EntityGraph] Ownership chain requested without target entity, returning empty"
    )

    []
  end

  defp fetch_ownership_chain_data(entity_id, depth) do
    case safe_call(fn -> PrismaticDd.explore(entity_id, depth: depth) end) do
      {:ok, %{center: _center, related: _related, relationships: relationships}} ->
        # Filter to ownership-type relationships and build chain paths
        ownership_rels =
          Enum.filter(relationships, fn rel ->
            rel.type in [:owns, :owned_by, :shareholder_of, :has_shareholder]
          end)

        build_ownership_chains(entity_id, ownership_rels)

      {:error, reason} ->
        Logger.warning(
          "[EntityGraph] Ownership chain failed for #{entity_id}: #{inspect(reason)}"
        )

        []
    end
  end

  @spec fetch_entity_statistics() :: list()
  defp fetch_entity_statistics do
    entities = safe_list_entities()
    relationships = safe_list_relationships()

    entity_counts =
      entities
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, group} ->
        %{"type" => to_string(type), "count" => length(group)}
      end)

    rel_count = %{"type" => "Relationship", "count" => length(relationships)}

    entity_counts ++ [rel_count]
  end

  # ---------------------------------------------------------------------------
  # Entity/Relationship Conversion Helpers
  # ---------------------------------------------------------------------------

  @spec entity_to_map(struct()) :: map()
  defp entity_to_map(entity) do
    %{
      "id" => entity.id,
      "type" => to_string(entity.type),
      "name" => entity.name,
      "identifiers" => entity.identifiers || %{},
      "attributes" => entity.attributes || %{},
      "created_at" => entity.created_at,
      "updated_at" => entity.updated_at
    }
  end

  @spec entity_to_node_map(struct() | nil) :: map()
  defp entity_to_node_map(nil) do
    %{
      "id" => "unknown",
      "type" => "Unknown",
      "name" => "Unknown Entity",
      "source" => "unknown",
      "confidence" => 0.0
    }
  end

  defp entity_to_node_map(entity) do
    type_str =
      case entity.type do
        :person -> "Person"
        :company -> "Organization"
        :domain -> "Domain"
        :asset -> "Asset"
        :document -> "Document"
        other -> to_string(other) |> String.capitalize()
      end

    source = Map.get(entity.attributes, "source", Map.get(entity.metadata || %{}, "source", "dd"))

    %{
      "id" => entity.id,
      "type" => type_str,
      "name" => entity.name,
      "source" => source,
      "confidence" => Map.get(entity.attributes, "confidence", 1.0),
      "jurisdiction" => Map.get(entity.attributes, "jurisdiction"),
      "registration_number" => get_identifier(entity, "ico") || get_identifier(entity, "reg_no")
    }
  end

  @spec relationship_to_edge_map(struct()) :: map()
  defp relationship_to_edge_map(rel) do
    type_str =
      case rel.type do
        :owns -> "OWNS"
        :owned_by -> "OWNED_BY"
        :director_of -> "DIRECTS"
        :has_director -> "HAS_DIRECTOR"
        :shareholder_of -> "OWNS"
        :has_shareholder -> "HAS_SHAREHOLDER"
        :employee_of -> "EMPLOYS"
        :employs -> "EMPLOYS"
        :related_to -> "RELATED_TO"
        :associated_with -> "ASSOCIATED_WITH"
        :founded -> "FOUNDED"
        :founded_by -> "FOUNDED_BY"
        :family_of -> "FAMILY_OF"
        other -> other |> to_string() |> String.upcase()
      end

    %{
      "type" => type_str,
      "from" => rel.from_id,
      "to" => rel.to_id,
      "source" => Map.get(rel.attributes || %{}, "source", "dd"),
      "ownership_percentage" => Map.get(rel.attributes || %{}, "ownership_percentage"),
      "role" => Map.get(rel.attributes || %{}, "role"),
      "weight" => 1.0,
      "confidence" => Map.get(rel.attributes || %{}, "confidence", 1.0)
    }
  end

  # ---------------------------------------------------------------------------
  # Safe Wrappers (typed rescue, returns empty on failure)
  # ---------------------------------------------------------------------------

  @spec safe_list_entities() :: list()
  defp safe_list_entities do
    case safe_call(fn -> PrismaticDd.list_entities() end) do
      {:ok, entities} when is_list(entities) -> entities
      _other -> []
    end
  end

  @spec safe_list_relationships() :: list()
  defp safe_list_relationships do
    case safe_call(fn -> PrismaticDd.list_relationships() end) do
      {:ok, rels} when is_list(rels) -> rels
      _other -> []
    end
  end

  @spec safe_call((-> term())) :: {:ok, term()} | {:error, String.t()}
  defp safe_call(fun) when is_function(fun, 0) do
    result = fun.()

    case result do
      {:ok, _} = ok -> ok
      {:error, _} = err -> err
      other -> {:ok, other}
    end
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError, ErlangError] ->
      Logger.warning("[EntityGraph] PrismaticDd call failed: #{Exception.message(e)}")
      {:error, "PrismaticDd unavailable: #{Exception.message(e)}"}

    e in [UndefinedFunctionError] ->
      Logger.warning("[EntityGraph] PrismaticDd module not loaded: #{Exception.message(e)}")
      {:error, "PrismaticDd module not available"}
  end

  # ---------------------------------------------------------------------------
  # Query Extraction Helpers
  # ---------------------------------------------------------------------------

  @spec extract_entity_id(String.t()) :: String.t() | nil
  defp extract_entity_id(query) do
    case Regex.run(~r/center\.id\s*=\s*'([^']+)'/, query) do
      [_, id] -> id
      _ -> nil
    end
  end

  @spec extract_depth(String.t()) :: non_neg_integer()
  defp extract_depth(query) do
    case Regex.run(~r/\*1\.\.(\d+)/, query) do
      [_, depth_str] -> String.to_integer(depth_str)
      _ -> 2
    end
  end

  @spec extract_target_entity_id(String.t()) :: String.t() | nil
  defp extract_target_entity_id(query) do
    case Regex.run(~r/target\.id\s*=\s*'([^']+)'/, query) do
      [_, id] -> id
      _ -> extract_entity_id(query)
    end
  end

  @spec extract_ownership_depth(String.t()) :: non_neg_integer()
  defp extract_ownership_depth(query) do
    case Regex.run(~r/:OWNS\*1\.\.(\d+)/, query) do
      [_, depth_str] -> String.to_integer(depth_str)
      _ -> 5
    end
  end

  # ---------------------------------------------------------------------------
  # Ownership Chain Builder
  # ---------------------------------------------------------------------------

  @spec build_ownership_chains(String.t(), list()) :: list()
  defp build_ownership_chains(_target_id, []) do
    []
  end

  defp build_ownership_chains(target_id, ownership_rels) do
    # Build simple chains from relationships leading to/from the target
    ownership_rels
    |> Enum.map(fn rel ->
      # Load the entities for the path
      from_entity = load_entity_safe(rel.from_id)
      to_entity = load_entity_safe(rel.to_id)

      path_nodes =
        [from_entity, to_entity]
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn entity ->
          %{"id" => entity.id, "name" => entity.name, "type" => to_string(entity.type)}
        end)

      percentage = Map.get(rel.attributes || %{}, "ownership_percentage")
      percentages = if percentage, do: [percentage], else: []

      %{
        "path" => path_nodes,
        "percentages" => percentages,
        "target_id" => target_id
      }
    end)
  end

  @spec load_entity_safe(String.t()) :: struct() | nil
  defp load_entity_safe(entity_id) do
    case safe_call(fn -> PrismaticDd.get_entity(entity_id) end) do
      {:ok, entity} -> entity
      _other -> nil
    end
  end

  @spec build_entity_lookup(struct() | nil, list()) :: map()
  defp build_entity_lookup(center, related) do
    base = if center, do: %{center.id => center}, else: %{}

    Enum.reduce(related, base, fn %{entity: entity}, acc ->
      Map.put(acc, entity.id, entity)
    end)
  end

  @spec get_identifier(struct(), String.t()) :: String.t() | nil
  defp get_identifier(entity, key) do
    Map.get(entity.identifiers || %{}, key)
  end
end

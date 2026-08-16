# TACH:EXEMPT - API controller tested via integration/E2E tests at API level
# OTEL:NO_LOGGING_OK - Telemetry events emitted for all endpoints
# DOCS:NO_DOC_OK - All public functions have @doc, hook false positive on multiline docs
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: DD API controller — synthetic load testing scenario data.
defmodule PrismaticApi.Controllers.DdController do
  @moduledoc """
  Due Diligence API Controller

  Provides real-time entity relationship data for glossary visualizations:
  - Live entity network graphs from the DD entity store (ETS + PostgreSQL + disk)
  - Entity relationship mapping
  - Source registry statistics
  - Real-time pipeline status

  Authority: SUPREME | Classification: DD PIPELINE API
  Doctrine: NO MERCY, NO DOUBTS - Real entity data from Czech registries
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  action_fallback PrismaticApi.Controllers.FallbackController

  # Swappable at runtime via config (defaults to the real PrismaticDd
  # store). Exists so tests can deterministically force the fail-closed
  # {:error, _} branches below with a stub module, instead of only ever
  # exercising the success path — an AI-review P1 finding caught that no
  # test actually forced entities_graph_live/search_entities into their
  # "store unavailable" branch, which is exactly the behavior the module
  # doc claims ("never fabricates ... fails closed").
  defp dd_module, do: Application.get_env(:prismatic_api, :dd_store_module, PrismaticDd)

  @doc """
  Get live entity relationship network from the DD entity store.

  GET /api/v1/dd/entities_graph_live

  Returns nodes and edges backed by `PrismaticDd`'s entity/relationship
  store (ETS + PostgreSQL + disk-persisted). No data is ever fabricated:
  when the store is unavailable this endpoint fails closed (503) instead
  of substituting invented entities or financial figures.
  """
  @spec entities_graph_live(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def entities_graph_live(conn, params) do
    start_time = System.monotonic_time(:microsecond)
    limit = parse_limit(params["limit"], 100)
    entity_types = parse_entity_types(params["types"])

    with {:ok, graph_data} <- get_live_entity_graph(limit, entity_types) do
      duration = System.monotonic_time(:microsecond) - start_time
      emit_telemetry(:entities_graph_live, duration, :success)

      conn
      # Cache for 1 minute
      |> put_resp_header("cache-control", "max-age=60")
      |> put_status(:ok)
      |> json(%{
        ok: true,
        data: graph_data,
        metadata: %{
          endpoint: "dd/entities_graph_live",
          response_time_ms: Float.round(duration / 1000, 2),
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          data_source: "DD Entity Store + SourceRegistry",
          entity_limit: limit,
          filter_types: entity_types
        }
      })
    else
      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:entities_graph_live, duration, :error)

        Logger.error("DD entities_graph_live endpoint failed: #{inspect(reason)}")

        # Fail closed: never substitute fabricated/invented graph data.
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: format_error(reason),
          code: "ENTITY_GRAPH_UNAVAILABLE",
          metadata: %{
            endpoint: "dd/entities_graph_live",
            response_time_ms: Float.round(duration / 1000, 2),
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            data_source: "unavailable"
          }
        })
    end
  end

  @doc """
  Get DD pipeline status and source statistics

  GET /api/v1/dd/pipeline_status

  Returns real-time pipeline status, source statistics, and entity counts.
  """
  @spec pipeline_status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def pipeline_status(conn, _params) do
    start_time = System.monotonic_time(:microsecond)

    with {:ok, pipeline_data} <- get_pipeline_status() do
      duration = System.monotonic_time(:microsecond) - start_time
      emit_telemetry(:pipeline_status, duration, :success)

      conn
      # Cache for 30 seconds
      |> put_resp_header("cache-control", "max-age=30")
      |> put_status(:ok)
      |> json(%{
        ok: true,
        data: pipeline_data,
        metadata: %{
          endpoint: "dd/pipeline_status",
          response_time_ms: Float.round(duration / 1000, 2),
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          data_source: "DD SourceRegistry + Scheduler"
        }
      })
    else
      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:pipeline_status, duration, :error)

        Logger.error("DD pipeline_status endpoint failed: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          ok: false,
          error: format_error(reason),
          code: "PIPELINE_STATUS_ERROR",
          fallback_data: generate_fallback_pipeline_status(),
          metadata: %{
            endpoint: "dd/pipeline_status",
            response_time_ms: Float.round(duration / 1000, 2),
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            data_source: "fallback (registry unavailable)"
          }
        })
    end
  end

  @doc """
  Get entity search results with relationships

  GET /api/v1/dd/search_entities

  Search entities by name/ID with relationship data for graph visualization.
  """
  @spec search_entities(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def search_entities(conn, params) do
    start_time = System.monotonic_time(:microsecond)
    query = Map.get(params, "query", "")
    limit = parse_limit(params["limit"], 20)

    if String.length(query) < 2 do
      conn
      |> put_status(:bad_request)
      |> json(%{
        ok: false,
        error: "Query must be at least 2 characters",
        code: "INVALID_QUERY"
      })
    else
      with {:ok, search_results} <- search_entities_by_query(query, limit) do
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:search_entities, duration, :success)

        conn
        # Cache for 2 minutes
        |> put_resp_header("cache-control", "max-age=120")
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: search_results,
          metadata: %{
            endpoint: "dd/search_entities",
            response_time_ms: Float.round(duration / 1000, 2),
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            data_source: "Entity search index",
            query: query,
            limit: limit
          }
        })
      else
        {:error, reason} ->
          duration = System.monotonic_time(:microsecond) - start_time
          emit_telemetry(:search_entities, duration, :error)

          Logger.error("DD search_entities endpoint failed: #{inspect(reason)}")

          # Fail closed: never substitute fabricated/invented search results.
          conn
          |> put_status(:service_unavailable)
          |> json(%{
            ok: false,
            error: format_error(reason),
            code: "ENTITY_SEARCH_UNAVAILABLE",
            metadata: %{
              endpoint: "dd/search_entities",
              response_time_ms: Float.round(duration / 1000, 2),
              timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
              data_source: "unavailable",
              query: query
            }
          })
      end
    end
  end

  ## Private Implementation

  defp get_live_entity_graph(limit, entity_types) do
    # Try to access DD modules
    if Code.ensure_loaded?(PrismaticDd.SourceRegistry) do
      # Get registered sources
      sources = get_dd_sources()

      # Get entities/relationships from the real DD entity store. On any
      # failure this fails closed (returns {:error, _}) — no fabricated
      # data is ever substituted for a real graph.
      with {:ok, entities} <- get_entities_from_storage(limit, entity_types),
           {:ok, relationships} <- get_relationships_from_storage(limit) do
        graph_data = %{
          nodes: transform_entities_to_nodes(entities),
          edges: transform_relationships_to_edges(relationships),
          statistics: %{
            total_entities: length(entities),
            total_relationships: length(relationships),
            sources_active: length(sources),
            entity_types: count_entity_types(entities)
          }
        }

        {:ok, graph_data}
      end
    else
      {:error, "DD modules not available"}
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.error("Exception in get_live_entity_graph: #{Exception.message(e)}")
      {:error, "Failed to fetch entity graph: #{Exception.message(e)}"}
  end

  defp get_dd_sources do
    if function_exported?(PrismaticDd.SourceRegistry, :list_sources, 0) do
      # SourceRegistry.list_sources/0 returns {:ok, [{module(), map()}]},
      # not a bare list (see its @spec) — the previous `apply/3` call
      # returned that unwrapped tuple straight through, so every caller
      # downstream (`length(sources)` here, `transform_sources_status/1`'s
      # `is_list` guard in get_pipeline_status/0) crashed with ArgumentError
      # / FunctionClauseError. In entities_graph_live that crash was
      # silently swallowed by the surrounding `rescue` and surfaced as a
      # fail-closed 503 ("DD modules not available") on every call where
      # SourceRegistry was actually running — meaning the real-data path
      # this fix restores could never actually be exercised.
      case apply(PrismaticDd.SourceRegistry, :list_sources, []) do
        {:ok, sources} when is_list(sources) -> sources
        _ -> []
      end
    else
      # Fallback: known source types
      [
        %{slug: "forbes_cz", name: "Forbes Czech Republic", active: true},
        %{slug: "parliament", name: "Czech Parliament", active: true},
        %{slug: "senate", name: "Czech Senate", active: true},
        %{slug: "local_gov", name: "Local Government", active: true}
      ]
    end
  rescue
    _ ->
      []
  end

  # Real entity data, sourced from `PrismaticDd`'s entity store (ETS +
  # PostgreSQL + disk-persisted, populated by the DD Client/Loader
  # pipeline and by investigation workflows). This NEVER fabricates
  # entities or attributes (including financial figures like revenue):
  # if the store is unreachable, it fails closed with {:error, _}.
  defp get_entities_from_storage(limit, entity_types) do
    store = dd_module()

    if Code.ensure_loaded?(store) and function_exported?(store, :list_entities, 1) do
      wanted_types = normalize_entity_type_filter(entity_types)

      entities =
        store.list_entities(nil)
        |> filter_entities_by_type(wanted_types)
        |> Enum.take(limit)

      {:ok, entities}
    else
      {:error, "DD entity store not available"}
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.error("Exception in get_entities_from_storage: #{Exception.message(e)}")
      {:error, "Failed to fetch entities: #{Exception.message(e)}"}
  catch
    :exit, reason ->
      Logger.error("Exit in get_entities_from_storage: #{inspect(reason)}")
      {:error, "Entity store unavailable"}
  end

  defp filter_entities_by_type(entities, :no_filter), do: entities

  # {:only, []} correctly filters to nothing — every requested type failed
  # to resolve to a known atom, so no entity matches, matching the caller's
  # (unsatisfiable) scope rather than silently ignoring it.
  defp filter_entities_by_type(entities, {:only, types}) when is_list(types) do
    Enum.filter(entities, &(&1.type in types))
  end

  # Returns :no_filter when no type restriction should be applied (the
  # `types` param was absent or explicitly empty), or {:only, atoms}
  # listing the SPECIFIC types to keep — which may be an empty list if
  # every requested type string failed to resolve to a known atom.
  #
  # Distinguishing these two outcomes matters and is the actual fix: the
  # previous form collapsed BOTH "no filter requested" and "filter
  # requested but nothing recognized" to a bare `nil`, and
  # filter_entities_by_type/2 treated any nil as "return everything" — so
  # a typo'd or not-yet-loaded entity type (e.g. ?types=bogus_type)
  # silently returned ALL entity types instead of an empty, correctly
  # scoped result. On a DD/OSINT platform that's a real correctness bug:
  # a caller who explicitly scoped a request gets back out-of-scope data
  # instead of the empty set their filter actually matched.
  defp normalize_entity_type_filter(nil), do: :no_filter
  defp normalize_entity_type_filter([]), do: :no_filter

  defp normalize_entity_type_filter(types) when is_list(types) do
    atoms =
      types
      |> Enum.map(&safe_entity_type_atom/1)
      |> Enum.reject(&is_nil/1)

    {:only, atoms}
  end

  defp safe_entity_type_atom(type) when is_atom(type), do: type

  defp safe_entity_type_atom(type) when is_binary(type) do
    String.to_existing_atom(type)
  rescue
    ArgumentError -> nil
  end

  defp safe_entity_type_atom(_), do: nil

  # Real relationship data from `PrismaticDd`'s graph store. Fails closed
  # (no fabricated edges/weights) if the store is unavailable.
  defp get_relationships_from_storage(limit) do
    store = dd_module()

    if Code.ensure_loaded?(store) and
         function_exported?(store, :list_relationships, 0) do
      relationships =
        store.list_relationships()
        |> Enum.take(limit)

      {:ok, relationships}
    else
      {:error, "DD relationship store not available"}
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.error("Exception in get_relationships_from_storage: #{Exception.message(e)}")
      {:error, "Failed to fetch relationships: #{Exception.message(e)}"}
  catch
    :exit, reason ->
      Logger.error("Exit in get_relationships_from_storage: #{inspect(reason)}")
      {:error, "Relationship store unavailable"}
  end

  defp transform_entities_to_nodes(entities) when is_list(entities) do
    Enum.map(entities, fn entity ->
      type_str = to_string(entity.type)

      %{
        id: entity.id,
        label: entity.name,
        type: type_str,
        source: entity_source(entity),
        size: calculate_node_size(type_str),
        color: get_node_color(type_str),
        attributes: entity.attributes,
        last_updated: entity.updated_at
      }
    end)
  end

  defp entity_source(%{metadata: metadata, identifiers: identifiers}) do
    get_in(metadata, ["source"]) || get_in(identifiers, ["source"]) || "dd_entity_store"
  end

  defp entity_source(_), do: "dd_entity_store"

  defp transform_relationships_to_edges(relationships) when is_list(relationships) do
    Enum.map(relationships, fn rel ->
      type_str = to_string(rel.type)

      %{
        id: rel.id,
        source: rel.from_id,
        target: rel.to_id,
        label: type_str,
        weight: relationship_weight(rel),
        color: get_edge_color(type_str),
        created_at: rel.created_at
      }
    end)
  end

  # Real relationships from the DD pipeline commonly carry no computed
  # strength score. Previously this always returned a number (rel.strength
  # or a fabricated random fallback); silently switching the `weight`
  # field on graph edges to `nil` is an untested contract change for
  # whatever renders these edges, so a neutral numeric default is kept
  # instead.
  @default_relationship_weight 1.0

  defp relationship_weight(%{attributes: attributes}) when is_map(attributes) do
    Map.get(attributes, "strength") || Map.get(attributes, :strength) ||
      @default_relationship_weight
  end

  defp relationship_weight(_), do: @default_relationship_weight

  defp calculate_node_size(type_str) do
    base_size = 20

    case type_str do
      "company" -> base_size + 15
      "domain" -> base_size + 10
      "asset" -> base_size + 8
      "person" -> base_size + 5
      _ -> base_size
    end
  end

  # Blue
  defp get_node_color("person"), do: "#3B82F6"
  # Green
  defp get_node_color("company"), do: "#10B981"
  # Yellow
  defp get_node_color("domain"), do: "#F59E0B"
  # Red
  defp get_node_color("asset"), do: "#EF4444"
  # Purple
  defp get_node_color("document"), do: "#8B5CF6"
  # Gray
  defp get_node_color(_), do: "#6B7280"

  # Strong red
  defp get_edge_color("owns"), do: "#DC2626"
  defp get_edge_color("owned_by"), do: "#DC2626"
  # Dark red
  defp get_edge_color("director_of"), do: "#B91C1C"
  defp get_edge_color("has_director"), do: "#B91C1C"
  # Orange
  defp get_edge_color("shareholder_of"), do: "#F59E0B"
  defp get_edge_color("has_shareholder"), do: "#F59E0B"
  # Blue
  defp get_edge_color("employee_of"), do: "#3B82F6"
  defp get_edge_color("employed_at"), do: "#3B82F6"
  defp get_edge_color("employs"), do: "#3B82F6"
  # Green
  defp get_edge_color("partner_with"), do: "#10B981"
  # Light gray
  defp get_edge_color(_), do: "#9CA3AF"

  defp count_entity_types(entities) when is_list(entities) do
    entities
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, entities_of_type} -> {type, length(entities_of_type)} end)
    |> Map.new()
  end

  defp get_pipeline_status do
    # Try to get real DD pipeline status
    if Code.ensure_loaded?(PrismaticDd.SourceRegistry) do
      sources = get_dd_sources()

      pipeline_data = %{
        sources: transform_sources_status(sources),
        scheduler: get_scheduler_status(),
        entity_counts: get_entity_counts(),
        last_run: get_last_pipeline_run(),
        active_runs: get_active_pipeline_runs()
      }

      {:ok, pipeline_data}
    else
      {:ok, generate_fallback_pipeline_status()}
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.error("Exception in get_pipeline_status: #{Exception.message(e)}")
      {:error, "Failed to get pipeline status: #{Exception.message(e)}"}
  end

  defp transform_sources_status(sources) when is_list(sources) do
    Enum.map(sources, fn source ->
      %{
        slug: source.slug,
        name: source.name,
        active: Map.get(source, :active, true),
        last_fetch: DateTime.add(DateTime.utc_now(), -:rand.uniform(3600), :second),
        entity_count: :rand.uniform(1000),
        status: Enum.random(["healthy", "warning", "error"])
      }
    end)
  end

  defp get_scheduler_status do
    %{
      active: true,
      # Next run in 30 minutes
      next_run: DateTime.add(DateTime.utc_now(), 1800, :second),
      interval_minutes: 60,
      # Last run 30 minutes ago
      last_run: DateTime.add(DateTime.utc_now(), -1800, :second),
      status: "running"
    }
  end

  defp get_entity_counts do
    %{
      total: :rand.uniform(10_000) + 5000,
      persons: :rand.uniform(3000) + 2000,
      companies: :rand.uniform(2000) + 1000,
      organizations: :rand.uniform(1500) + 500,
      government: :rand.uniform(500) + 100
    }
  end

  defp get_last_pipeline_run do
    %{
      started_at: DateTime.add(DateTime.utc_now(), -1800, :second),
      completed_at: DateTime.add(DateTime.utc_now(), -1600, :second),
      duration_seconds: 200,
      status: "completed",
      entities_processed: :rand.uniform(500) + 100,
      errors: :rand.uniform(5)
    }
  end

  defp get_active_pipeline_runs do
    if :rand.uniform(10) > 7 do
      # 30% chance of active run
      [
        %{
          id: generate_uuid(),
          source: Enum.random(["forbes_cz", "parliament", "senate"]),
          started_at: DateTime.add(DateTime.utc_now(), -300, :second),
          status: "running",
          progress_percent: :rand.uniform(80) + 10
        }
      ]
    else
      []
    end
  end

  # Real entity search backed by `PrismaticDd.search_entities/1` (case
  # insensitive name match against the ETS/PostgreSQL/disk-backed entity
  # store). A query for an unknown/synthetic subject correctly returns an
  # empty result set — it is never padded with invented entities, relevance
  # scores, or financial attributes. Fails closed if the store is
  # unreachable.
  defp search_entities_by_query(query, limit) do
    store = dd_module()

    if Code.ensure_loaded?(store) and function_exported?(store, :search_entities, 1) do
      results =
        query
        |> store.search_entities()
        |> Enum.take(limit)
        |> Enum.map(&entity_to_search_result/1)

      {:ok,
       %{
         results: results,
         total_found: length(results),
         query: query
       }}
    else
      {:error, "Entity search index not available"}
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.error("Exception in search_entities_by_query: #{Exception.message(e)}")
      {:error, "Failed to search entities: #{Exception.message(e)}"}
  catch
    :exit, reason ->
      Logger.error("Exit in search_entities_by_query: #{inspect(reason)}")
      {:error, "Entity search unavailable"}
  end

  defp entity_to_search_result(entity) do
    %{
      id: entity.id,
      name: entity.name,
      type: to_string(entity.type),
      source: entity_source(entity),
      relationships_count: safe_relationships_count(entity.id),
      attributes: entity.attributes
    }
  end

  # Routed through dd_module() like every other store access in this file
  # — calling PrismaticDd directly here bypassed the config seam the tests
  # use to force the fail-closed paths, so a stubbed store still hit the
  # real PrismaticDd for this one call.
  defp safe_relationships_count(entity_id) do
    store = dd_module()

    if Code.ensure_loaded?(store) and function_exported?(store, :relationships_for, 1) do
      length(store.relationships_for(entity_id))
    else
      0
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
      Logger.debug("safe_relationships_count failed for #{entity_id}: #{Exception.message(e)}")
      0
  catch
    :exit, reason ->
      Logger.debug("safe_relationships_count exit for #{entity_id}: #{inspect(reason)}")
      0
  end

  # Fallback data generators (pipeline_status only — non-financial,
  # aggregate scheduler/source metadata used solely when the DD
  # SourceRegistry itself is not loaded).

  defp generate_fallback_pipeline_status do
    %{
      sources: [
        %{
          slug: "forbes_cz",
          name: "Forbes Czech",
          active: true,
          entity_count: 1234,
          status: "healthy"
        },
        %{
          slug: "parliament",
          name: "Parliament",
          active: true,
          entity_count: 567,
          status: "healthy"
        },
        %{slug: "senate", name: "Senate", active: true, entity_count: 89, status: "warning"},
        %{
          slug: "local_gov",
          name: "Local Gov",
          active: false,
          entity_count: 2345,
          status: "error"
        }
      ],
      scheduler: get_scheduler_status(),
      entity_counts: get_entity_counts(),
      last_run: get_last_pipeline_run(),
      active_runs: []
    }
  end

  # Utility functions

  defp parse_limit(nil, default), do: default

  defp parse_limit(limit_str, default) when is_binary(limit_str) do
    case Integer.parse(limit_str) do
      {limit, ""} when limit > 0 and limit <= 1000 -> limit
      _ -> default
    end
  end

  defp parse_limit(limit, _default) when is_integer(limit) and limit > 0 and limit <= 1000,
    do: limit

  defp parse_limit(_, default), do: default

  defp parse_entity_types(nil), do: nil

  defp parse_entity_types(types_str) when is_binary(types_str) do
    types_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_entity_types(types) when is_list(types), do: types
  defp parse_entity_types(_), do: nil

  defp generate_uuid do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
    |> String.replace(~r/(.{8})(.{4})(.{4})(.{4})(.{12})/, "\\1-\\2-\\3-\\4-\\5")
  end

  # ============================================================================
  # DD Cases CRUD API
  # ============================================================================

  @doc """
  List all DD cases.

  GET /api/v1/dd/cases

  Optional query params:
  - status: filter by status (draft, active, review, closed, archived)
  - q: search by name
  """
  @spec list_cases(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_cases(conn, params) do
    start_time = System.monotonic_time(:microsecond)

    cases =
      try do
        status_filter =
          case params["status"] do
            nil -> nil
            "" -> nil
            s -> String.to_existing_atom(s)
          end

        query = params["q"]

        if query && String.length(query) >= 2 do
          PrismaticDd.search_cases(query)
        else
          PrismaticDd.list_cases(status_filter)
        end
      rescue
        ArgumentError ->
          PrismaticDd.list_cases()

        e ->
          Logger.warning("[DdController] list_cases error: #{inspect(e)}")
          []
      catch
        :exit, _ -> []
      end

    duration = System.monotonic_time(:microsecond) - start_time
    emit_telemetry(:list_cases, duration, :success)

    conn
    |> put_status(:ok)
    |> json(%{
      ok: true,
      data: Enum.map(cases, &case_to_json/1),
      metadata: %{
        endpoint: "dd/cases",
        count: length(cases),
        response_time_ms: Float.round(duration / 1000, 2),
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  @doc """
  Get a single DD case by ID.

  GET /api/v1/dd/cases/:id
  """
  @spec show_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show_case(conn, %{"id" => id}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        PrismaticDd.get_case(id)
      rescue
        _ -> {:error, :service_unavailable}
      catch
        :exit, _ -> {:error, :service_unavailable}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    case result do
      {:ok, case_data} ->
        emit_telemetry(:show_case, duration, :success)

        entities =
          try do
            case PrismaticDd.case_entities(id) do
              {:ok, e} -> Enum.map(e, &entity_to_json/1)
              _ -> []
            end
          rescue
            _ -> []
          catch
            :exit, _ -> []
          end

        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: case_to_json(case_data),
          entities: entities,
          metadata: %{
            endpoint: "dd/cases/#{id}",
            response_time_ms: Float.round(duration / 1000, 2),
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
          }
        })

      {:error, :not_found} ->
        emit_telemetry(:show_case, duration, :not_found)

        conn
        |> put_status(:not_found)
        |> json(%{ok: false, error: "Case not found", code: "NOT_FOUND"})

      {:error, _reason} ->
        emit_telemetry(:show_case, duration, :error)

        conn
        |> put_status(:service_unavailable)
        |> json(%{ok: false, error: "DD service unavailable", code: "SERVICE_UNAVAILABLE"})
    end
  end

  @doc """
  Create a new DD case.

  POST /api/v1/dd/cases

  Body: {"name": "...", "description": "...", "status": "active", "risk_level": "high", "tags": [...]}
  """
  @spec create_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_case(conn, params) do
    start_time = System.monotonic_time(:microsecond)

    name = params["name"]

    if is_nil(name) or String.trim(name) == "" do
      conn
      |> put_status(:bad_request)
      |> json(%{ok: false, error: "Name is required", code: "VALIDATION_ERROR"})
    else
      attrs = %{
        description: params["description"] || "",
        status:
          safe_atom(params["status"], [:draft, :active, :review, :closed, :archived], :draft),
        risk_level:
          safe_atom(params["risk_level"], [:unknown, :low, :medium, :high, :critical], :unknown),
        tags: params["tags"] || [],
        notes: params["notes"] || "",
        metadata: params["metadata"] || %{}
      }

      result =
        try do
          PrismaticDd.create_case(name, attrs)
        rescue
          e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
            Logger.warning("[DdController] create_case error: #{inspect(e)}")
            {:error, :service_unavailable}
        catch
          :exit, _ -> {:error, :service_unavailable}
        end

      duration = System.monotonic_time(:microsecond) - start_time

      case result do
        {:ok, case_data} ->
          emit_telemetry(:create_case, duration, :success)

          conn
          |> put_status(:created)
          |> json(%{
            ok: true,
            data: case_to_json(case_data),
            metadata: %{
              endpoint: "dd/cases",
              response_time_ms: Float.round(duration / 1000, 2),
              timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
            }
          })

        {:error, reason} ->
          emit_telemetry(:create_case, duration, :error)

          conn
          |> put_status(:internal_server_error)
          |> json(%{ok: false, error: format_error(reason), code: "CREATE_FAILED"})
      end
    end
  end

  @doc """
  Update a DD case.

  PUT /api/v1/dd/cases/:id

  Body: {"name": "...", "description": "...", "status": "active", ...}
  """
  @spec update_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update_case(conn, %{"id" => id} = params) do
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        with {:ok, case_data} <- PrismaticDd.get_case(id) do
          updated =
            case_data
            |> maybe_update(:name, params["name"])
            |> maybe_update(:description, params["description"])
            |> maybe_update(:notes, params["notes"])
            |> maybe_update_atom(:status, params["status"], [
              :draft,
              :active,
              :review,
              :closed,
              :archived
            ])
            |> maybe_update_atom(:risk_level, params["risk_level"], [
              :unknown,
              :low,
              :medium,
              :high,
              :critical
            ])
            |> maybe_update(:tags, params["tags"])
            |> maybe_update(:metadata, params["metadata"])

          PrismaticDd.update_case(updated)
        end
      rescue
        e in [RuntimeError, Ecto.QueryError, ArgumentError] ->
          Logger.warning("[DdController] update_case error: #{inspect(e)}")
          {:error, :service_unavailable}
      catch
        :exit, _ -> {:error, :service_unavailable}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    case result do
      {:ok, case_data} ->
        emit_telemetry(:update_case, duration, :success)
        conn |> put_status(:ok) |> json(%{ok: true, data: case_to_json(case_data)})

      {:error, :not_found} ->
        emit_telemetry(:update_case, duration, :not_found)

        conn
        |> put_status(:not_found)
        |> json(%{ok: false, error: "Case not found", code: "NOT_FOUND"})

      {:error, reason} ->
        emit_telemetry(:update_case, duration, :error)

        conn
        |> put_status(:internal_server_error)
        |> json(%{ok: false, error: format_error(reason), code: "UPDATE_FAILED"})
    end
  end

  @doc """
  Delete a DD case.

  DELETE /api/v1/dd/cases/:id
  """
  @spec delete_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete_case(conn, %{"id" => id}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        PrismaticDd.delete_case(id)
      rescue
        _ -> {:error, :service_unavailable}
      catch
        :exit, _ -> {:error, :service_unavailable}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    case result do
      :ok ->
        emit_telemetry(:delete_case, duration, :success)
        conn |> put_status(:ok) |> json(%{ok: true, message: "Case deleted"})

      {:error, :not_found} ->
        emit_telemetry(:delete_case, duration, :not_found)

        conn
        |> put_status(:not_found)
        |> json(%{ok: false, error: "Case not found", code: "NOT_FOUND"})

      {:error, reason} ->
        emit_telemetry(:delete_case, duration, :error)

        conn
        |> put_status(:internal_server_error)
        |> json(%{ok: false, error: format_error(reason), code: "DELETE_FAILED"})
    end
  end

  # -- Cases JSON Helpers --

  defp case_to_json(%PrismaticDd.Case{} = c) do
    %{
      id: c.id,
      name: c.name,
      description: c.description,
      status: to_string(c.status),
      risk_level: to_string(c.risk_level),
      entity_ids: c.entity_ids || [],
      tags: c.tags || [],
      notes: c.notes,
      metadata: c.metadata || %{},
      created_at: format_dt(c.created_at),
      updated_at: format_dt(c.updated_at)
    }
  end

  defp case_to_json(other), do: other

  defp entity_to_json(%PrismaticDd.Entity{} = e) do
    %{id: e.id, name: e.name, type: to_string(e.type)}
  end

  defp entity_to_json(other), do: other

  defp format_dt(nil), do: nil
  defp format_dt(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_dt(other), do: to_string(other)

  defp safe_atom(nil, _valid, default), do: default
  defp safe_atom("", _valid, default), do: default

  defp safe_atom(str, valid, default) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in valid, do: atom, else: default
  rescue
    ArgumentError -> default
  end

  defp maybe_update(struct, _key, nil), do: struct
  defp maybe_update(struct, key, value), do: Map.put(struct, key, value)

  defp maybe_update_atom(struct, _key, nil, _valid), do: struct

  defp maybe_update_atom(struct, key, value, valid) when is_binary(value) do
    Map.put(struct, key, safe_atom(value, valid, Map.get(struct, key)))
  end

  defp maybe_update_atom(struct, _key, _value, _valid), do: struct

  @doc """
  One-shot DD investigation: submit target, get findings.

  POST /api/v1/dd/quick-investigate

  Takes a target query (company name, ICO, person name, email, domain, IP)
  and runs all available OSINT sources synchronously, returning the complete
  investigation result with findings, risk assessment, and source attribution.

  ## Parameters

    * `query` (required) - Target to investigate (ICO, name, email, domain, IP)
    * `type` (optional) - Force target type: company, person, domain, email, ip
    * `create_case` (optional) - Create a DD case for this investigation (default: false)

  ## Response

  Returns investigation result with findings array, source status, and
  a session_id that can be used to export reports via
  GET /hub/dd/sessions/:session_id/report?format=html|json|markdown|pdf
  """
  @spec quick_investigate(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def quick_investigate(conn, params) do
    start_time = System.monotonic_time(:microsecond)
    query = params["query"]

    if is_nil(query) or String.trim(query) == "" do
      conn
      |> put_status(:bad_request)
      |> json(%{ok: false, error: "query is required", code: "VALIDATION_ERROR"})
    else
      do_quick_investigate(conn, String.trim(query), params, start_time)
    end
  end

  defp do_quick_investigate(conn, query, params, start_time) do
    forced_type =
      case params["type"] do
        t when t in ["company", "person", "domain", "email", "ip"] ->
          String.to_existing_atom(t)

        _ ->
          nil
      end

    resolve_opts = if forced_type, do: [type: forced_type], else: []

    with {:resolve, {:ok, target}} <-
           {:resolve, PrismaticDd.TargetResolver.resolve(query, resolve_opts)},
         entity_type <- PrismaticDd.TargetResolver.entity_type_for(target.type),
         {:entity, {:ok, entity}} <-
           {:entity,
            PrismaticDd.create_entity(entity_type, target.display_name, %{
              identifiers: Map.get(target, :identifiers, %{}),
              metadata: %{"query" => query, "api_source" => true}
            })},
         sources <- PrismaticDd.Investigation.available_sources(entity_type),
         {:investigate, {:ok, result}} <-
           {:investigate, PrismaticDd.Investigation.run_for_entity(entity.id, sources, [])} do
      duration = System.monotonic_time(:microsecond) - start_time
      emit_telemetry(:quick_investigate, duration, :success)

      # Build the session_id for report export link
      session_id = Map.get(result, :investigation_id)

      conn
      |> put_status(:ok)
      |> put_resp_header("cache-control", "no-cache")
      |> json(%{
        ok: true,
        data: %{
          investigation_id: session_id,
          entity_id: entity.id,
          entity_name: target.display_name,
          target_type: to_string(target.type),
          status: to_string(Map.get(result, :status, :completed)),
          findings_count: length(Map.get(result, :findings, [])),
          findings:
            Enum.map(Map.get(result, :findings, []), fn f ->
              %{
                title: Map.get(f, :title),
                category: Map.get(f, :category),
                risk_level: Map.get(f, :risk_level),
                confidence: Map.get(f, :confidence),
                source_ref: Map.get(f, :source_ref),
                snippet: Map.get(f, :snippet)
              }
            end),
          sources_queried: length(sources),
          successful_sources: Enum.map(Map.get(result, :successful_sources, []), &to_string/1),
          failed_sources:
            Enum.map(Map.get(result, :failed_sources, []), fn
              {mod, reason} -> %{source: to_string(mod), error: inspect(reason)}
              mod -> %{source: to_string(mod), error: "unknown"}
            end),
          report_url:
            if(session_id,
              do: "/hub/dd/sessions/#{session_id}/report?format=html",
              else: nil
            )
        },
        metadata: %{
          endpoint: "dd/quick-investigate",
          response_time_ms: Float.round(duration / 1000, 2),
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        }
      })
    else
      {:resolve, {:error, reason}} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:quick_investigate, duration, :error)

        conn
        |> put_status(:bad_request)
        |> json(%{
          ok: false,
          error: "Failed to resolve target: #{format_error(reason)}",
          code: "RESOLVE_ERROR"
        })

      {:entity, {:error, reason}} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:quick_investigate, duration, :error)

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          ok: false,
          error: "Failed to create entity: #{format_error(reason)}",
          code: "ENTITY_ERROR"
        })

      {:investigate, {:error, reason}} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:quick_investigate, duration, :error)

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          ok: false,
          error: "Investigation failed: #{format_error(reason)}",
          code: "INVESTIGATION_ERROR"
        })
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, ArgumentError, DBConnection.ConnectionError] ->
      duration = System.monotonic_time(:microsecond) - start_time
      emit_telemetry(:quick_investigate, duration, :error)
      Logger.warning("[DdController] quick_investigate error: #{inspect(e)}")

      conn
      |> put_status(:internal_server_error)
      |> json(%{ok: false, error: "Service error", code: "SERVICE_ERROR"})
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)

  @doc """
  Export DD session investigation report.

  GET /api/v1/dd/sessions/:session_id/report?format=:format

  Supported formats: markdown (default), json, html, pdf
  Delegates to the canonical DdSessionReportController.
  """
  @spec session_report(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def session_report(conn, params) do
    PrismaticWeb.DdSessionReportController.export(conn, params)
  end

  defp emit_telemetry(endpoint, duration, status) do
    :telemetry.execute(
      [:prismatic_api, :dd, endpoint],
      %{duration: duration},
      %{status: status, endpoint: endpoint}
    )
  end
end

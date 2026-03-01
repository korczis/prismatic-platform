defmodule PrismaticPowerGraph.DdCrossReference do
  @moduledoc """
  Cross-reference integration between DD (Due Diligence) entities
  and Power Graph entities.

  Bridges the PrismaticDd pipeline (ForbesCz, Parliament, Senate, LocalGov)
  with Power Graph nodes, enabling enriched intelligence correlation.

  ## Cross-Reference Operations

  - Match DD entities to existing Power Graph nodes by name/ICO
  - Import DD entity batch into Power Graph (with confidence scoring)
  - Enrich Power Graph entities with DD relationship data
  - Generate correlation reports spanning both systems

  ## Usage

      # Import all DD entities into Power Graph
      {:ok, stats} = DdCrossReference.import_dd_entities()

      # Find Power Graph match for a DD entity
      {:ok, match} = DdCrossReference.find_power_graph_match("12345678", :company)

      # Enrich Power Graph entity with DD relationships
      {:ok, enriched} = DdCrossReference.enrich_from_dd("cz-company-12345678")
  """

  require Logger

  alias PrismaticPowerGraph.Entity

  @type match_result :: %{
          dd_entity_id: String.t(),
          power_graph_entity_id: String.t() | nil,
          confidence: float(),
          match_type: :exact | :fuzzy | :none
        }

  @type import_stats :: %{
          dd_entities_scanned: non_neg_integer(),
          imported: non_neg_integer(),
          updated: non_neg_integer(),
          skipped: non_neg_integer(),
          errors: non_neg_integer()
        }

  @doc """
  Import DD entities into the Power Graph.

  Reads from the DD entity store and creates/updates corresponding
  Power Graph entities with DD as the evidence source.
  """
  @spec import_dd_entities(keyword()) :: {:ok, import_stats()} | {:error, term()}
  def import_dd_entities(opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    Logger.info("DdCrossReference: starting DD entity import (limit=#{limit})")

    case load_dd_entities(limit) do
      {:ok, dd_entities} ->
        stats = process_dd_entities(dd_entities)
        Logger.info("DdCrossReference: import complete - #{inspect(stats)}")
        {:ok, stats}

      {:error, reason} ->
        Logger.error("DdCrossReference: failed to load DD entities: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Find a matching Power Graph entity for a DD entity.

  Matches by ICO (exact), then by normalized name (fuzzy).
  """
  @spec find_power_graph_match(String.t(), atom()) :: {:ok, match_result()}
  def find_power_graph_match(identifier, entity_type) do
    # Try exact ICO match first
    ico_match = try_exact_match(identifier, entity_type)

    result =
      case ico_match do
        {:ok, entity_id} ->
          %{
            dd_entity_id: identifier,
            power_graph_entity_id: entity_id,
            confidence: 1.0,
            match_type: :exact
          }

        {:error, _} ->
          # Try fuzzy name match
          case try_fuzzy_match(identifier) do
            {:ok, entity_id, score} ->
              %{
                dd_entity_id: identifier,
                power_graph_entity_id: entity_id,
                confidence: score,
                match_type: :fuzzy
              }

            {:error, _} ->
              %{
                dd_entity_id: identifier,
                power_graph_entity_id: nil,
                confidence: 0.0,
                match_type: :none
              }
          end
      end

    {:ok, result}
  end

  @doc """
  Enrich a Power Graph entity with additional data from DD.

  Looks up the entity in DD by ICO/name and merges relationship data.
  """
  @spec enrich_from_dd(Entity.entity_id()) :: {:ok, Entity.entity()} | {:error, term()}
  def enrich_from_dd(entity_id) do
    with {:ok, entity} <- PrismaticPowerGraph.get_entity(entity_id),
         {:ok, dd_data} <- fetch_dd_data_for_entity(entity),
         {:ok, enriched} <- merge_dd_data(entity, dd_data) do
      {:ok, _version} = PrismaticPowerGraph.put_entity(entity_id, enriched)
      {:ok, enriched}
    end
  end

  @doc """
  Generate a cross-reference correlation report for a query.

  Searches both DD entities and Power Graph nodes, merging results
  with relationship context from both systems.
  """
  @spec correlation_report(String.t()) :: {:ok, map()} | {:error, term()}
  def correlation_report(query) do
    Logger.info("DdCrossReference: generating correlation report for '#{query}'")

    with {:ok, pg_matches} <- search_power_graph(query),
         {:ok, dd_matches} <- search_dd(query) do
      correlations = cross_correlate(pg_matches, dd_matches)

      {:ok, %{
        query: query,
        power_graph_matches: pg_matches,
        dd_matches: dd_matches,
        correlations: correlations,
        total_entities: length(pg_matches) + length(dd_matches),
        generated_at: DateTime.utc_now()
      }}
    end
  end

  # --- Private Implementation ---

  defp load_dd_entities(limit) do
    try do
      # Try to load from PrismaticDd if available
      if Code.ensure_loaded?(PrismaticDd) do
        load_from_prismatic_dd(limit)
      else
        # Fallback: scan existing Power Graph for DD-sourced entities
        {:ok, []}
      end
    rescue
      e -> {:error, {:dd_load_failed, e}}
    end
  end

  defp load_from_prismatic_dd(_limit) do
    # PrismaticDd entity loading - group by available sources
    entities =
      try do
        case apply(PrismaticDd.SourceRegistry, :list_sources, []) do
          {:ok, sources} ->
            Enum.flat_map(sources, fn {_slug, config} ->
              case load_dd_source_entities(config) do
                {:ok, ents} -> ents
              end
            end)

          _ ->
            []
        end
      rescue
        _ -> []
      end

    {:ok, entities}
  end

  defp load_dd_source_entities(_config) do
    # Load entities from DD entity store
    # In full implementation, query dd_entities table via Ecto
    {:ok, []}
  end

  defp process_dd_entities(dd_entities) do
    stats = %{
      dd_entities_scanned: length(dd_entities),
      imported: 0,
      updated: 0,
      skipped: 0,
      errors: 0
    }

    Enum.reduce(dd_entities, stats, fn dd_entity, acc ->
      case import_single_dd_entity(dd_entity) do
        {:ok, :created} -> %{acc | imported: acc.imported + 1}
        {:ok, :skipped} -> %{acc | skipped: acc.skipped + 1}
        {:error, _} -> %{acc | errors: acc.errors + 1}
        _ -> %{acc | skipped: acc.skipped + 1}
      end
    end)
  end

  defp import_single_dd_entity(%{"ico" => ico, "name" => name} = entity) do
    entity_data = %{
      "ico" => ico,
      "nazev" => name,
      "sidlo" => Map.get(entity, "address"),
      "pravni_forma" => Map.get(entity, "legal_form"),
      "stav" => Map.get(entity, "status")
    }

    case Entity.new_czech_company(ico, entity_data,
      evidence_ref: dd_evidence_ref(entity)
    ) do
      {:ok, power_entity} ->
        case PrismaticPowerGraph.put_entity(power_entity.id, power_entity) do
          {:ok, _} -> {:ok, :created}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp import_single_dd_entity(%{"full_name" => name} = entity) do
    person_data = %{
      "jmeno" => Map.get(entity, "first_name", name),
      "prijmeni" => Map.get(entity, "last_name"),
      "politicka_strana" => Map.get(entity, "party")
    }

    case Entity.new_czech_person(name, person_data,
      evidence_ref: dd_evidence_ref(entity)
    ) do
      {:ok, power_entity} ->
        case PrismaticPowerGraph.put_entity(power_entity.id, power_entity) do
          {:ok, _} -> {:ok, :created}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp import_single_dd_entity(_entity) do
    {:ok, :skipped}
  end

  defp try_exact_match(ico, :company) do
    entity_id = "cz-company-#{ico}"

    case PrismaticPowerGraph.get_entity(entity_id) do
      {:ok, _} -> {:ok, entity_id}
      {:error, _} -> {:error, :not_found}
    end
  end

  defp try_exact_match(name, :person) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9\-]/, "-")
      |> String.replace(~r/-+/, "-")
      |> String.trim("-")

    entity_id = "cz-person-#{slug}"

    case PrismaticPowerGraph.get_entity(entity_id) do
      {:ok, _} -> {:ok, entity_id}
      {:error, _} -> {:error, :not_found}
    end
  end

  defp try_exact_match(_, _), do: {:error, :not_found}

  defp try_fuzzy_match(name) do
    name_lower = String.downcase(name)

    try do
      {:ok, discovery} = PrismaticPowerGraph.discover_entities()

      entity_ids =
        discovery
        |> Map.values()
        |> List.flatten()

      match =
        entity_ids
        |> Enum.find_value(fn id ->
          case PrismaticPowerGraph.get_entity(id) do
            {:ok, entity} ->
              score = fuzzy_name_score(entity.normalized_name, name_lower)
              if score > 0.8, do: {id, score}, else: nil

            _ ->
              nil
          end
        end)

      case match do
        {id, score} -> {:ok, id, score}
        nil -> {:error, :no_match}
      end
    rescue
      _ -> {:error, :match_failed}
    end
  end

  defp fuzzy_name_score(s1, s2) when is_binary(s1) and is_binary(s2) do
    if s1 == s2 do
      1.0
    else
      # Simple Jaccard similarity on word tokens
      words1 = s1 |> String.split() |> MapSet.new()
      words2 = s2 |> String.split() |> MapSet.new()

      intersection = MapSet.intersection(words1, words2) |> MapSet.size()
      union = MapSet.union(words1, words2) |> MapSet.size()

      if union > 0, do: intersection / union, else: 0.0
    end
  end

  defp fuzzy_name_score(_, _), do: 0.0

  defp fetch_dd_data_for_entity(entity) do
    ico = get_in(entity, [:identifiers, "ico"])

    if ico && Code.ensure_loaded?(PrismaticDd) do
      try do
        case apply(PrismaticDd.Loader, :load_entity, [:forbes, ico]) do
          {:ok, data} -> {:ok, data}
          _ -> {:ok, %{}}
        end
      rescue
        _ -> {:ok, %{}}
      end
    else
      {:ok, %{}}
    end
  end

  defp merge_dd_data(entity, dd_data) when map_size(dd_data) == 0 do
    {:ok, entity}
  end

  defp merge_dd_data(entity, dd_data) do
    enriched_metadata =
      Map.merge(
        entity.metadata,
        %{
          "dd_enriched" => true,
          "dd_data" => dd_data,
          "dd_enriched_at" => DateTime.to_iso8601(DateTime.utc_now())
        }
      )

    {:ok, %{entity | metadata: enriched_metadata, updated_at: DateTime.utc_now()}}
  end

  defp dd_evidence_ref(entity) do
    source = Map.get(entity, "source", "dd_pipeline")

    %{
      source_kind: "dd_pipeline",
      source_id: source,
      source_url: nil,
      retrieved_at: DateTime.utc_now(),
      confidence: 0.88,
      ref: "dd/#{source}/#{Map.get(entity, "ico", Map.get(entity, "id", "unknown"))}"
    }
  end

  defp search_power_graph(query) do
    query_lower = String.downcase(query)

    try do
      {:ok, discovery} = PrismaticPowerGraph.discover_entities()
      entity_ids = discovery |> Map.values() |> List.flatten() |> Enum.take(500)

      matches =
        entity_ids
        |> Task.async_stream(
          fn id ->
            case PrismaticPowerGraph.get_entity(id) do
              {:ok, entity} ->
                if String.contains?(entity.normalized_name, query_lower) do
                  entity
                else
                  nil
                end

              _ ->
                nil
            end
          end,
          max_concurrency: 20,
          timeout: 5_000
        )
        |> Enum.flat_map(fn
          {:ok, nil} -> []
          {:ok, e} -> [e]
          _ -> []
        end)
        |> Enum.take(50)

      {:ok, matches}
    rescue
      e -> {:error, {:power_graph_search_failed, e}}
    end
  end

  defp search_dd(query) do
    # Search in DD entity store if available
    if Code.ensure_loaded?(PrismaticDd) do
      try do
        case apply(PrismaticDd, :search_entities, [query]) do
          {:ok, results} -> {:ok, results}
          _ -> {:ok, []}
        end
      rescue
        _ -> {:ok, []}
      end
    else
      {:ok, []}
    end
  end

  defp cross_correlate(pg_matches, dd_matches) do
    for pg <- pg_matches, dd <- dd_matches do
      pg_name = pg.normalized_name
      dd_name = String.downcase(Map.get(dd, "name", ""))

      score = fuzzy_name_score(pg_name, dd_name)

      if score > 0.5 do
        %{
          power_graph_entity: pg.id,
          dd_entity: Map.get(dd, "id"),
          similarity_score: Float.round(score, 3),
          pg_name: pg.canonical_name,
          dd_name: Map.get(dd, "name")
        }
      else
        nil
      end
    end
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.similarity_score, :desc)
    |> Enum.take(20)
  end
end

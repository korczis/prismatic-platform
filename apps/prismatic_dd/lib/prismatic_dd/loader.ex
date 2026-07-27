# DOCS:NO_DOCTEST_OK - Functions require database connection
defmodule PrismaticDd.Loader do
  @moduledoc """
  DD Loader (persister) - Normalizes fetched data into entities and relationships.

  The Loader phase of the pipeline:
  1. Reads pending FetchRecords from dd_fetch_records
  2. Compares content_hash with existing entities (diff detection)
  3. For new/changed records: normalizes via source.normalize/1
  4. Upserts entities into dd_entities
  5. Extracts and upserts relationships via source.extract_relationships/2
  6. Updates fetch_record status to loaded/skipped/failed
  7. Creates/updates LoadRun record with stats

  ## Usage

      # Load all pending fetch records for Forbes
      {:ok, run} = Loader.load_group(:forbes)

      # Force reload (ignore content hash)
      {:ok, run} = Loader.load_group(:parliament, force: true)

      # Dry run (show what would change)
      {:ok, stats} = Loader.load_group(:senate, dry_run: true)
  """

  require Logger

  alias PrismaticDd.Schemas.{EntityRecord, LoadRun, RelationshipRecord}
  alias PrismaticDd.{Repo, SourceRegistry}

  @doc "Loads pending fetch records for a group into entities and relationships."
  @spec load_group(atom(), keyword()) :: {:ok, LoadRun.t()} | {:error, term()}
  def load_group(group, opts \\ []) when is_atom(group) do
    group_str = Atom.to_string(group)
    force = Keyword.get(opts, :force, false)
    dry_run = Keyword.get(opts, :dry_run, false)

    fetch_records = Repo.pending_fetch_records(group_str, limit: 10_000)

    if fetch_records == [] do
      {:ok, %LoadRun{
        source_group: group_str,
        phase: "load",
        status: "completed",
        stats: %{"total" => 0, "message" => "no pending records"}
      }}
    else
      if dry_run do
        load_dry_run(group_str, fetch_records)
      else
        load_and_persist(group, group_str, fetch_records, force, opts)
      end
    end
  end

  @doc "Loads all groups that have pending fetch records."
  @spec load_all(keyword()) :: {:ok, [LoadRun.t()]}
  def load_all(opts \\ []) do
    case SourceRegistry.get_groups() do
      {:ok, groups} ->
        runs =
          Enum.flat_map(groups, fn {group, _count} ->
            {:ok, run} = load_group(group, opts)
            [run]
          end)

        {:ok, runs}

      _ ->
        {:ok, []}
    end
  end

  ## Private Functions

  defp load_dry_run(group_str, fetch_records) do
    diff = Repo.diff_fetch_records(group_str)

    stats = %{
      "total" => length(fetch_records),
      "new" => Enum.count(diff, fn {_id, status} -> status == :new end),
      "changed" => Enum.count(diff, fn {_id, status} -> status == :changed end),
      "unchanged" => Enum.count(diff, fn {_id, status} -> status == :unchanged end)
    }

    {:ok, %LoadRun{
      source_group: group_str,
      phase: "load",
      status: "completed",
      stats: stats
    }}
  end

  defp load_and_persist(group, group_str, fetch_records, force, _opts) do
    {:ok, run} =
      Repo.create_load_run(%{
        source_group: group_str,
        phase: "load",
        status: "running",
        started_at: DateTime.utc_now()
      })

    broadcast(group, {:load_started, group, run.id})

    source_module = resolve_source_module(group)

    stats =
      Enum.reduce(fetch_records, %{new: 0, updated: 0, unchanged: 0, failed: 0, relationships: 0}, fn record, acc ->
        case load_single_record(record, source_module, group_str, force) do
          {:ok, :inserted, rel_count} ->
            broadcast(group, {:load_progress, group, %{current: acc.new + acc.updated + acc.unchanged + 1}})
            %{acc | new: acc.new + 1, relationships: acc.relationships + rel_count}

          {:ok, :updated, rel_count} ->
            %{acc | updated: acc.updated + 1, relationships: acc.relationships + rel_count}

          {:ok, :unchanged} ->
            Repo.update_fetch_record_status(record.id, "skipped")
            %{acc | unchanged: acc.unchanged + 1}

          {:error, reason} ->
            Logger.warning("[DD.Loader] Failed to load record #{record.id}: #{inspect(reason)}")
            Repo.update_fetch_record_status(record.id, "failed")
            %{acc | failed: acc.failed + 1}
        end
      end)

    final_stats = %{
      "total" => length(fetch_records),
      "new" => stats.new,
      "updated" => stats.updated,
      "unchanged" => stats.unchanged,
      "failed" => stats.failed,
      "relationships_created" => stats.relationships
    }

    {:ok, completed_run} =
      Repo.update_load_run(run, %{
        status: "completed",
        completed_at: DateTime.utc_now(),
        stats: final_stats
      })

    broadcast(group, {:load_completed, group, final_stats})

    {:ok, completed_run}
  end

  defp load_single_record(fetch_record, source_module, group_str, force) do
    normalized = source_module.normalize(fetch_record.raw_data)
    content_hash = EntityRecord.compute_content_hash(normalized.attributes)

    entity_attrs = %{
      type: normalized.type,
      name: normalized.name,
      source_group: group_str,
      source_id: normalized.source_id,
      content_hash: content_hash,
      fetch_version: fetch_record.fetch_version,
      status: "active",
      identifiers: Map.get(normalized, :identifiers, %{}),
      attributes: Map.get(normalized, :attributes, %{})
    }

    if force do
      do_upsert_entity(entity_attrs, fetch_record, source_module)
    else
      case Repo.find_entity_by_source(group_str, normalized.source_id) do
        %{content_hash: ^content_hash} ->
          {:ok, :unchanged}

        _ ->
          do_upsert_entity(entity_attrs, fetch_record, source_module)
      end
    end
  end

  defp do_upsert_entity(entity_attrs, fetch_record, source_module) do
    case Repo.upsert_entity(entity_attrs) do
      {:ok, entity, action} ->
        Repo.update_fetch_record_status(fetch_record.id, "loaded")

        # ADR-028 W2: best-effort provenance assertion linking the normalized
        # entity back to the fetch record's content hash - never fails the load
        emit_provenance_assertion(fetch_record, entity_attrs)

        # Sync to Entity.Store ETS cache so GraphLive sees the entity immediately
        sync_entity_to_cache(entity)

        rel_count = load_relationships(source_module, fetch_record.raw_data, entity)

        {:ok, action, rel_count}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp load_relationships(source_module, raw_data, entity) do
    relationships = source_module.extract_relationships(raw_data, entity.source_id || entity.id)

    Enum.reduce(relationships, 0, fn rel_attrs, count ->
      to_entity = Repo.find_entity_by_source(entity.source_group, rel_attrs.to_source_id)

      if to_entity do
        case Repo.upsert_relationship(%{
               from_entity_id: entity.id,
               to_entity_id: to_entity.id,
               type: rel_attrs.type,
               source: entity.source_group,
               attributes: Map.get(rel_attrs, :attributes, %{})
             }) do
          {:ok, rel_record, _action} ->
            # Sync to Graph.Store ETS so explore/2 sees the relationship immediately
            sync_relationship_to_cache(rel_record)
            count + 1

          {:error, _} ->
            count
        end
      else
        count
      end
    end)
  end

  # ADR-028 W2: assertions are DERIVED data - the fetch record is the custody
  # anchor. Emission failures are surfaced by ProvenanceEmission itself
  # (telemetry + log); the load result is never affected.
  defp emit_provenance_assertion(fetch_record, entity_attrs) do
    case PrismaticDd.ProvenanceEmission.emit_from_fetch_record(fetch_record, entity_attrs) do
      {:ok, _assertions} -> :ok
      {:error, _reason} -> :ok
    end
  end

  defp resolve_source_module(group) do
    case SourceRegistry.sources_by_group(group) do
      {:ok, [{module, _config} | _]} -> module
      _ -> raise "No source module registered for group: #{group}"
    end
  end

  defp sync_entity_to_cache(%EntityRecord{} = record) do
    entity = EntityRecord.to_entity(record)
    PrismaticDd.Entity.Store.save(entity)
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.warning("[DD.Loader] Entity cache sync failed: #{Exception.message(e)}")
      :ok
  end

  defp sync_relationship_to_cache(%RelationshipRecord{} = record) do
    rel = RelationshipRecord.to_relationship(record)
    PrismaticDd.Graph.Store.save(rel)
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.warning("[DD.Loader] Relationship cache sync failed: #{Exception.message(e)}")
      :ok
  end

  defp broadcast(_group, message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "dd:pipeline",
      message
    )
  rescue
    e in [ArgumentError, RuntimeError] ->
      require Logger
      Logger.warning("DD pipeline broadcast failed: #{Exception.message(e)}")
      :ok
  end
end

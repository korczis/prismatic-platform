defmodule PrismaticDd.Client do
  @moduledoc """
  DD Client (fetcher) - Downloads raw data from OSINT sources.

  The Client phase of the pipeline:
  1. Resolves source module from SourceRegistry by group
  2. Calls `source.fetch(opts)` to download raw data
  3. Computes content hashes for diff detection
  4. Stores raw data in `dd_fetch_records` table
  5. Creates a LoadRun record for tracking

  ## Usage

      # Fetch all Forbes CZ data
      {:ok, run} = Client.fetch_group(:forbes)

      # Fetch with limit
      {:ok, run} = Client.fetch_group(:parliament, limit: 10)

      # Fetch only, don't store (dry run)
      {:ok, records} = Client.fetch_group(:forbes, dry_run: true)
  """

  require Logger

  alias PrismaticDd.Schemas.{FetchRecord, LoadRun}
  alias PrismaticDd.{Repo, SourceRegistry}

  @doc """
  Fetches raw data for a source group and stores in dd_fetch_records.

  Returns the LoadRun record with stats.
  """
  @spec fetch_group(atom(), keyword()) :: {:ok, LoadRun.t()} | {:error, term()}
  def fetch_group(group, opts \\ []) when is_atom(group) do
    dry_run = Keyword.get(opts, :dry_run, false)

    with {:ok, sources} <- SourceRegistry.sources_by_group(group),
         :ok <- validate_sources(sources, group) do
      if dry_run do
        fetch_dry_run(sources, opts)
      else
        fetch_and_store(group, sources, opts)
      end
    end
  end

  @doc """
  Fetches data from all registered source groups.
  """
  @spec fetch_all(keyword()) :: {:ok, [LoadRun.t()]} | {:error, term()}
  def fetch_all(opts \\ []) do
    groups = Keyword.get(opts, :groups)

    with {:ok, group_list} <- SourceRegistry.get_groups() do
      target_groups =
        if groups do
          Enum.filter(group_list, fn {group, _count} -> group in groups end)
        else
          group_list
        end

      results =
        Enum.map(target_groups, fn {group, _count} ->
          case fetch_group(group, opts) do
            {:ok, run} -> {:ok, group, run}
            {:error, reason} -> {:error, group, reason}
          end
        end)

      runs = Enum.flat_map(results, fn
        {:ok, _group, run} -> [run]
        _ -> []
      end)

      {:ok, runs}
    end
  end

  ## Private Functions

  defp validate_sources([], group) do
    {:error, {:no_sources_registered, group}}
  end

  defp validate_sources(_sources, _group), do: :ok

  defp fetch_dry_run(sources, opts) do
    results =
      Enum.flat_map(sources, fn {module, _config} ->
        case module.fetch(opts) do
          {:ok, records} -> records
          {:error, _} -> []
        end
      end)

    {:ok, %LoadRun{
      source_group: "dry_run",
      phase: "fetch",
      status: "completed",
      stats: %{"total" => length(results)}
    }}
  end

  defp fetch_and_store(group, sources, opts) do
    group_str = Atom.to_string(group)
    fetch_version = LoadRun.next_fetch_version(Repo.repo(), group_str)

    {:ok, run} =
      Repo.create_load_run(%{
        source_group: group_str,
        phase: "fetch",
        status: "running",
        fetch_version: fetch_version,
        started_at: DateTime.utc_now()
      })

    broadcast(group, {:fetch_started, group, run.id})

    {total, failed} =
      Enum.reduce(sources, {0, 0}, fn {module, config}, {total_acc, failed_acc} ->
        case fetch_from_source(module, config, group_str, fetch_version, run, opts) do
          {:ok, count} ->
            broadcast(group, {:fetch_progress, group, %{current: total_acc + count, source: config.slug}})
            {total_acc + count, failed_acc}

          {:error, reason} ->
            Logger.warning("[DD.Client] Failed to fetch from #{config.slug}: #{inspect(reason)}")
            {total_acc, failed_acc + 1}
        end
      end)

    stats = %{"total" => total, "failed_sources" => failed, "fetch_version" => fetch_version}

    {:ok, completed_run} =
      Repo.update_load_run(run, %{
        status: "completed",
        completed_at: DateTime.utc_now(),
        stats: stats
      })

    broadcast(group, {:fetch_completed, group, stats})

    {:ok, completed_run}
  end

  defp fetch_from_source(module, config, group_str, fetch_version, run, opts) do
    adapter_name = Map.get(config, :slug, inspect(module))

    case module.fetch(opts) do
      {:ok, raw_records} ->
        now = DateTime.utc_now()

        fetch_entries =
          Enum.map(raw_records, fn raw_data ->
            source_id = extract_source_id(module, raw_data)
            content_hash = FetchRecord.compute_hash(raw_data)

            %{
              source_group: group_str,
              source_adapter: adapter_name,
              source_id: source_id,
              raw_data: normalize_raw_data(raw_data),
              content_hash: content_hash,
              fetch_version: fetch_version,
              fetched_at: now,
              status: "pending",
              load_run_id: run.id
            }
          end)

        {inserted, _} = Repo.bulk_insert_fetch_records(fetch_entries)
        Logger.info("[DD.Client] Fetched #{inserted} records from #{adapter_name}")
        {:ok, length(fetch_entries)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_source_id(module, raw_data) do
    normalized = module.normalize(raw_data)
    Map.get(normalized, :source_id, generate_source_id(raw_data))
  end

  defp generate_source_id(raw_data) do
    raw_data
    |> Jason.encode!()
    |> then(&:crypto.hash(:md5, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp normalize_raw_data(data) when is_map(data) do
    Map.new(data, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp normalize_raw_data(data), do: %{"data" => data}

  defp broadcast(_group, message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "dd:pipeline",
      message
    )
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.debug("[DD.Client] PubSub broadcast failed: #{Exception.message(e)}")
      :ok
  end
end

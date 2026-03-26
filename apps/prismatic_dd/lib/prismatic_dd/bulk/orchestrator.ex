defmodule PrismaticDd.Bulk.Orchestrator do
  @moduledoc """
  Master orchestrator for bulk DD entity processing.

  Coordinates sequential processing of entity groups, manages the full lifecycle
  from seed data ingestion through OSINT investigation to influence scoring.

  ## Processing Order (Priority)

      1. :sanctions    (EU/OFAC/UN sanctioned entities - highest priority)
      2. :forbes       (Forbes CZ richest)
      3. :parliament   (Czech Parliament MPs)
      4. :senate       (Czech Senate)
      5. :local_gov    (Hejtmani, primatori)
      6. :pep          (Politically Exposed Persons)
      7. :top_firms    (Top government contractors)
      8. :ares_sweep   (ARES alphabetic sweep)
      9. :isir         (Insolvency registry)
      10. :court_parties (Court case parties)

  ## Usage

      # Run all groups
      {:ok, report} = Orchestrator.run_all()

      # Run specific groups
      {:ok, report} = Orchestrator.run_all(groups: [:forbes, :parliament])

      # Check status
      {:ok, status} = Orchestrator.status()
  """

  require Logger

  alias PrismaticDd.Bulk.CheckpointStore

  @group_priority [
    :sanctions,
    :forbes,
    :parliament,
    :senate,
    :local_gov,
    :pep,
    :top_firms,
    :ares_sweep,
    :isir,
    :court_parties
  ]

  @type group_name :: CheckpointStore.group_name()

  @type group_result :: %{
          group: group_name(),
          entities_processed: non_neg_integer(),
          entities_failed: non_neg_integer(),
          entities_skipped: non_neg_integer(),
          duration_ms: non_neg_integer(),
          status: :completed | :partial | :failed | :skipped
        }

  @type run_report :: %{
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          total_duration_ms: non_neg_integer(),
          groups_run: non_neg_integer(),
          total_entities_processed: non_neg_integer(),
          total_entities_failed: non_neg_integer(),
          group_results: %{group_name() => group_result()},
          influence_scores: [map()] | nil,
          report_path: String.t() | nil
        }

  @type run_opts :: [
          groups: [group_name()],
          limit: pos_integer(),
          skip_osint: boolean(),
          skip_sanctions: boolean(),
          skip_pagerank: boolean(),
          dry_run: boolean(),
          resume: boolean(),
          max_concurrency: pos_integer(),
          report_path: String.t()
        ]

  # -- Public API --

  @doc """
  Runs bulk DD processing for all groups (or a subset) in priority order.

  Groups are processed sequentially in the order defined by `@group_priority`.
  After all groups complete, influence scoring is computed (unless `:skip_pagerank`
  is set) and a summary report is generated.

  ## Options

  - `:groups` - list of groups to run (default: all in priority order)
  - `:limit` - per-group entity limit
  - `:skip_osint` - skip OSINT investigation phase
  - `:skip_sanctions` - skip sanctions screening phase
  - `:skip_pagerank` - skip final PageRank computation
  - `:dry_run` - preview seed data counts without processing
  - `:resume` - resume from checkpoints (skip already-completed entities)
  - `:max_concurrency` - parallel workers per group (default: 4)
  - `:report_path` - custom report output path

  ## Returns

  `{:ok, report}` with combined statistics across all groups, or
  `{:error, reason}` if orchestration itself fails.
  """
  @spec run_all(run_opts()) :: {:ok, run_report()} | {:error, term()}
  def run_all(opts \\ []) do
    ensure_checkpoint_store()
    started_at = DateTime.utc_now()
    groups = resolve_groups(opts)

    Logger.info(
      "Bulk DD orchestration starting: #{length(groups)} groups, " <>
        "dry_run=#{Keyword.get(opts, :dry_run, false)}"
    )

    group_results = execute_groups_sequentially(groups, opts)

    influence_scores = maybe_run_influence_scoring(group_results, opts)

    completed_at = DateTime.utc_now()
    total_duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

    report = build_run_report(started_at, completed_at, total_duration_ms, group_results, influence_scores)

    report_path = maybe_generate_report(report, opts)
    report = %{report | report_path: report_path}

    Logger.info(
      "Bulk DD orchestration complete: " <>
        "#{report.total_entities_processed} processed, " <>
        "#{report.total_entities_failed} failed, " <>
        "#{total_duration_ms}ms total"
    )

    {:ok, report}
  end

  @doc """
  Runs a single group by name.

  Fetches seed data from the appropriate source adapter, then delegates
  processing to `PrismaticDd.Bulk.GroupProcessor.process_group/3`.

  ## Options

  Same as `run_all/1` minus `:groups`.
  """
  @spec run_group(group_name(), keyword()) :: {:ok, group_result()} | {:error, term()}
  def run_group(group, opts \\ []) when group in @group_priority do
    ensure_checkpoint_store()
    Logger.info("Processing group :#{group}")
    start_time = System.monotonic_time(:millisecond)

    case Keyword.get(opts, :dry_run, false) do
      true ->
        execute_dry_run(group, opts)

      false ->
        execute_group(group, start_time, opts)
    end
  end

  @doc """
  Returns processing status from CheckpointStore for all or a single group.

  ## Options

  - `:group` - atom, return status for a single group only
  - `:format` - `:json` to return JSON-serializable map
  """
  @spec status(keyword()) :: {:ok, map()}
  def status(opts \\ []) do
    case Keyword.get(opts, :group) do
      nil ->
        {:ok, summaries} = CheckpointStore.all_groups_summary()

        status_map = %{
          groups: summaries,
          group_priority: @group_priority,
          total_groups: length(@group_priority),
          active_groups: map_size(summaries)
        }

        maybe_format(status_map, opts)

      group when is_atom(group) ->
        case CheckpointStore.group_summary(group) do
          {:ok, summary} ->
            maybe_format(%{group: group, summary: summary}, opts)

          {:error, _reason} = error ->
            error
        end
    end
  end

  @doc """
  Generates a markdown summary report and saves to disk.

  Report includes per-group stats, total entities, relationships created,
  top-10 influence scores (if PageRank ran), and processing time breakdown.

  ## Options

  - `:report_path` - custom output path (default: `.claude/reports/dd-bulk/summary-YYYY-MM-DD.md`)
  """
  @spec generate_report(run_report(), keyword()) :: {:ok, String.t()}
  def generate_report(results, opts \\ []) do
    report_path = Keyword.get_lazy(opts, :report_path, fn -> default_report_path() end)

    content = format_report_markdown(results)

    report_dir = Path.dirname(report_path)
    :ok = File.mkdir_p(report_dir)
    :ok = File.write(report_path, content)

    Logger.info("Bulk DD report saved to #{report_path}")
    {:ok, report_path}
  end

  @doc """
  Fetches seed data from the appropriate source adapter for a group.

  Dispatches to the correct OSINT adapter based on the group name.
  Returns a list of seed entity maps suitable for ingestion into the DD pipeline.

  ## Options

  - `:limit` - maximum number of entities to fetch
  """
  @spec fetch_seed_data(group_name(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def fetch_seed_data(group, opts \\ [])

  def fetch_seed_data(:forbes, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.ForbesCz,
      :list_richest,
      [adapter_opts(opts)],
      :forbes
    )
  end

  def fetch_seed_data(:parliament, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.Parliament,
      :list_mps,
      [adapter_opts(opts)],
      :parliament
    )
  end

  def fetch_seed_data(:senate, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.Senate,
      :list_senators,
      [adapter_opts(opts)],
      :senate
    )
  end

  def fetch_seed_data(:sanctions, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Global.OpenSanctions,
      :search_cz_entities,
      [adapter_opts(opts)],
      :sanctions
    )
  end

  def fetch_seed_data(:pep, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Global.OpenSanctions,
      :search_cz_peps,
      [adapter_opts(opts)],
      :pep
    )
  end

  def fetch_seed_data(:top_firms, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.HlidacStatu,
      :list_top_contractors,
      [adapter_opts(opts)],
      :top_firms
    )
  end

  def fetch_seed_data(:local_gov, opts) do
    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.LocalGovernment,
      :list_officials,
      [adapter_opts(opts)],
      :local_gov
    )
  end

  def fetch_seed_data(:ares_sweep, opts) do
    fetch_ares_sweep_data(opts)
  end

  def fetch_seed_data(:isir, opts) do
    query = Keyword.get(opts, :query, "*")
    limit = Keyword.get(opts, :limit, 1000)

    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.Isir,
      :search,
      [query, [limit: limit]],
      :isir
    )
  end

  def fetch_seed_data(:court_parties, opts) do
    query = Keyword.get(opts, :query, "*")
    limit = Keyword.get(opts, :limit, 1000)

    safe_adapter_call(
      PrismaticOsintSources.Adapters.Czech.CourtCases,
      :search,
      [query, [limit: limit]],
      :court_parties
    )
  end

  @doc """
  Returns the processing status for a single group.

  Delegates to `CheckpointStore.group_summary/1` and returns a flat status map
  compatible with the `mix dd.seed.status` task.

  ## Returns

  - `{:ok, status_map}` with keys: `:group`, `:total`, `:pending`, `:loaded`,
    `:investigated`, `:scored`, `:failed`
  - `{:error, reason}` if the group summary cannot be retrieved
  """
  @spec group_status(group_name()) :: {:ok, map()} | {:error, term()}
  def group_status(group) when group in @group_priority do
    ensure_checkpoint_store()

    case CheckpointStore.group_summary(group) do
      {:ok, summary} ->
        status = %{
          group: group,
          total: Map.get(summary, :total, 0),
          pending: Map.get(summary, :pending, 0),
          loaded: Map.get(summary, :loaded, 0),
          investigated: Map.get(summary, :investigated, 0),
          scored: Map.get(summary, :scored, 0),
          failed: Map.get(summary, :failed, 0)
        }

        {:ok, status}

      {:error, _reason} ->
        {:ok,
         %{
           group: group,
           total: 0,
           pending: 0,
           loaded: 0,
           investigated: 0,
           scored: 0,
           failed: 0
         }}
    end
  end

  @doc """
  Returns the ordered list of all group names by priority.
  """
  @spec group_priority() :: [group_name()]
  def group_priority, do: @group_priority

  # -- Private: Infrastructure --

  @spec ensure_checkpoint_store() :: :ok
  defp ensure_checkpoint_store do
    case Process.whereis(CheckpointStore) do
      nil ->
        case CheckpointStore.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, reason} ->
            Logger.warning("[Orchestrator] Could not start CheckpointStore: #{inspect(reason)}")
            :ok
        end

      _pid ->
        :ok
    end
  end

  # -- Private: Group Execution --

  @spec resolve_groups(keyword()) :: [group_name()]
  defp resolve_groups(opts) do
    case Keyword.get(opts, :groups) do
      nil ->
        @group_priority

      requested when is_list(requested) ->
        # Maintain priority order for requested groups
        Enum.filter(@group_priority, &(&1 in requested))
    end
  end

  @spec execute_groups_sequentially([group_name()], keyword()) :: %{
          group_name() => group_result()
        }
  defp execute_groups_sequentially(groups, opts) do
    Enum.reduce(groups, %{}, fn group, acc ->
      case run_group(group, opts) do
        {:ok, result} ->
          Map.put(acc, group, result)

        {:error, reason} ->
          Logger.error("Group :#{group} failed: #{inspect(reason)}")

          failed_result = %{
            group: group,
            entities_processed: 0,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 0,
            status: :failed
          }

          Map.put(acc, group, failed_result)
      end
    end)
  end

  @spec execute_group(group_name(), integer(), keyword()) ::
          {:ok, group_result()} | {:error, term()}
  defp execute_group(group, start_time, opts) do
    with {:ok, seed_entities} <- fetch_seed_data(group, opts),
         seed_entities <- maybe_apply_limit(seed_entities, opts),
         seed_entities <- maybe_filter_resumed(seed_entities, group, opts) do
      result = process_group_entities(group, seed_entities, opts)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      group_result = %{
        group: group,
        entities_processed: result.processed,
        entities_failed: result.failed,
        entities_skipped: result.skipped,
        duration_ms: duration_ms,
        status: determine_group_status(result)
      }

      Logger.info(
        "Group :#{group} complete: " <>
          "#{group_result.entities_processed} processed, " <>
          "#{group_result.entities_failed} failed, " <>
          "#{group_result.entities_skipped} skipped, " <>
          "#{duration_ms}ms"
      )

      {:ok, group_result}
    end
  end

  @spec execute_dry_run(group_name(), keyword()) :: {:ok, group_result()}
  defp execute_dry_run(group, opts) do
    case fetch_seed_data(group, opts) do
      {:ok, seed_entities} ->
        count = length(maybe_apply_limit(seed_entities, opts))

        Logger.info("Dry run :#{group}: #{count} seed entities available")

        {:ok,
         %{
           group: group,
           entities_processed: 0,
           entities_failed: 0,
           entities_skipped: count,
           duration_ms: 0,
           status: :skipped
         }}

      {:error, reason} ->
        Logger.warning("Dry run :#{group}: seed fetch failed: #{inspect(reason)}")

        {:ok,
         %{
           group: group,
           entities_processed: 0,
           entities_failed: 0,
           entities_skipped: 0,
           duration_ms: 0,
           status: :failed
         }}
    end
  end

  @spec process_group_entities(group_name(), [map()], keyword()) :: %{
          processed: non_neg_integer(),
          failed: non_neg_integer(),
          skipped: non_neg_integer()
        }
  defp process_group_entities(group, seed_entities, opts) do
    case Code.ensure_loaded(PrismaticDd.Bulk.GroupProcessor) do
      {:module, _} ->
        case PrismaticDd.Bulk.GroupProcessor.process_group(group, seed_entities, opts) do
          {:ok, result} ->
            result

          {:error, reason} ->
            Logger.error("GroupProcessor failed for :#{group}: #{inspect(reason)}")
            %{processed: 0, failed: length(seed_entities), skipped: 0}
        end

      {:error, _} ->
        Logger.warning(
          "PrismaticDd.Bulk.GroupProcessor not available, " <>
            "registering #{length(seed_entities)} entities as pending"
        )

        register_as_pending(group, seed_entities)
        %{processed: 0, failed: 0, skipped: length(seed_entities)}
    end
  end

  @spec register_as_pending(group_name(), [map()]) :: :ok
  defp register_as_pending(group, seed_entities) do
    pairs =
      Enum.map(seed_entities, fn entity ->
        entity_id = extract_entity_id(entity)
        {entity_id, :pending}
      end)

    case CheckpointStore.batch_set_status(group, pairs) do
      :ok -> :ok
      {:error, reason} -> Logger.error("Failed to register pending entities: #{inspect(reason)}")
    end

    :ok
  end

  # -- Private: Seed Data Helpers --

  @spec safe_adapter_call(module(), atom(), [term()], group_name()) ::
          {:ok, [map()]} | {:error, term()}
  defp safe_adapter_call(module, function, args, group) do
    case Code.ensure_loaded(module) do
      {:module, _} ->
        if function_exported?(module, function, length(args)) do
          case apply(module, function, args) do
            {:ok, results} when is_list(results) ->
              {:ok, results}

            {:ok, result} when is_map(result) ->
              {:ok, [result]}

            {:error, _reason} = error ->
              error

            other ->
              Logger.warning(
                "Unexpected adapter response for :#{group}: #{inspect(other, limit: 200)}"
              )

              {:ok, []}
          end
        else
          {:error, {:function_not_exported, module, function, length(args)}}
        end

      {:error, reason} ->
        {:error, {:module_not_loaded, module, reason}}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, UndefinedFunctionError, MatchError] ->
      Logger.warning("Adapter #{inspect(module)} raised for :#{group}: #{Exception.message(e)}")
      {:error, {:adapter_error, module, Exception.message(e)}}
  catch
    :exit, reason ->
      Logger.warning("Adapter #{inspect(module)} exited for :#{group}: #{inspect(reason, limit: 200)}")
      {:error, {:adapter_exit, module, reason}}
  end

  @spec fetch_ares_sweep_data(keyword()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_ares_sweep_data(opts) do
    limit = Keyword.get(opts, :limit, 1000)
    batch_size = Keyword.get(opts, :batch_size, 100)

    # Generate ICO ranges for batch ARES queries
    # Czech ICOs are 8-digit numbers, sweep common ranges
    ico_ranges = generate_ico_ranges(limit, batch_size)

    results =
      Enum.reduce_while(ico_ranges, [], fn {range_start, range_end}, acc ->
        case safe_adapter_call(
               PrismaticOsintSources.Adapters.Czech.Ares,
               :search,
               [%{ico_from: range_start, ico_to: range_end}, [limit: batch_size]],
               :ares_sweep
             ) do
          {:ok, batch} ->
            combined = acc ++ batch

            if length(combined) >= limit do
              {:halt, Enum.take(combined, limit)}
            else
              {:cont, combined}
            end

          {:error, reason} ->
            Logger.warning("ARES sweep batch #{range_start}-#{range_end} failed: #{inspect(reason)}")
            {:cont, acc}
        end
      end)

    {:ok, results}
  end

  @spec generate_ico_ranges(pos_integer(), pos_integer()) :: [{String.t(), String.t()}]
  defp generate_ico_ranges(limit, batch_size) do
    num_batches = div(limit, batch_size) + 1

    Enum.map(0..(num_batches - 1), fn batch_idx ->
      start_ico = batch_idx * batch_size * 1000 + 1_000_000
      end_ico = start_ico + batch_size * 1000 - 1

      {
        String.pad_leading(Integer.to_string(start_ico), 8, "0"),
        String.pad_leading(Integer.to_string(end_ico), 8, "0")
      }
    end)
  end

  @spec adapter_opts(keyword()) :: keyword()
  defp adapter_opts(opts) do
    opts
    |> Keyword.take([:limit, :timeout, :retry])
    |> Keyword.put_new(:limit, 1000)
  end

  @spec maybe_apply_limit([map()], keyword()) :: [map()]
  defp maybe_apply_limit(entities, opts) do
    case Keyword.get(opts, :limit) do
      nil -> entities
      limit when is_integer(limit) and limit > 0 -> Enum.take(entities, limit)
    end
  end

  @spec maybe_filter_resumed([map()], group_name(), keyword()) :: [map()]
  defp maybe_filter_resumed(entities, group, opts) do
    if Keyword.get(opts, :resume, false) do
      Enum.reject(entities, fn entity ->
        entity_id = extract_entity_id(entity)

        case CheckpointStore.get_status(group, entity_id) do
          {:ok, :scored} -> true
          {:ok, :investigated} -> true
          _ -> false
        end
      end)
    else
      entities
    end
  end

  @spec extract_entity_id(map()) :: String.t()
  defp extract_entity_id(%{id: id}) when is_binary(id), do: id
  defp extract_entity_id(%{"id" => id}) when is_binary(id), do: id
  defp extract_entity_id(%{ico: ico}) when is_binary(ico), do: "ico:#{ico}"
  defp extract_entity_id(%{"ico" => ico}) when is_binary(ico), do: "ico:#{ico}"
  defp extract_entity_id(%{name: name}) when is_binary(name), do: "name:#{name}"
  defp extract_entity_id(%{"name" => name}) when is_binary(name), do: "name:#{name}"
  defp extract_entity_id(entity), do: "unknown:#{:erlang.phash2(entity)}"

  # -- Private: Influence Scoring --

  @spec maybe_run_influence_scoring(%{group_name() => group_result()}, keyword()) ::
          [map()] | nil
  defp maybe_run_influence_scoring(group_results, opts) do
    skip_pagerank = Keyword.get(opts, :skip_pagerank, false)
    any_processed = Enum.any?(group_results, fn {_g, r} -> r.entities_processed > 0 end)

    if skip_pagerank or not any_processed do
      nil
    else
      run_influence_scoring()
    end
  end

  @spec run_influence_scoring() :: [map()]
  defp run_influence_scoring do
    Logger.info("Running influence scoring (PageRank) across all DD entities")

    case Code.ensure_loaded(PrismaticDd.Bulk.InfluenceScorer) do
      {:module, _} ->
        case apply(PrismaticDd.Bulk.InfluenceScorer, :score_all, []) do
          {:ok, scoring_result} ->
            scores = Map.get(scoring_result, :top_entities, [])
            Logger.info("Influence scoring complete: #{length(scores)} entities scored")
            scores

          {:error, reason} ->
            Logger.error("Influence scoring failed: #{inspect(reason)}")
            []
        end

      {:error, _} ->
        Logger.warning("PrismaticDd.Bulk.InfluenceScorer not available, skipping PageRank")
        []
    end
  end

  # -- Private: Reporting --

  @spec build_run_report(
          DateTime.t(),
          DateTime.t(),
          non_neg_integer(),
          %{group_name() => group_result()},
          [map()] | nil
        ) :: run_report()
  defp build_run_report(started_at, completed_at, total_duration_ms, group_results, influence_scores) do
    total_processed =
      group_results
      |> Map.values()
      |> Enum.map(& &1.entities_processed)
      |> Enum.sum()

    total_failed =
      group_results
      |> Map.values()
      |> Enum.map(& &1.entities_failed)
      |> Enum.sum()

    %{
      started_at: started_at,
      completed_at: completed_at,
      total_duration_ms: total_duration_ms,
      groups_run: map_size(group_results),
      total_entities_processed: total_processed,
      total_entities_failed: total_failed,
      group_results: group_results,
      influence_scores: influence_scores,
      report_path: nil
    }
  end

  @spec maybe_generate_report(run_report(), keyword()) :: String.t() | nil
  defp maybe_generate_report(report, opts) do
    case generate_report(report, opts) do
      {:ok, path} -> path
      _ -> nil
    end
  end

  @spec format_report_markdown(run_report()) :: String.t()
  defp format_report_markdown(report) do
    group_rows = format_group_rows(report.group_results)
    influence_section = format_influence_section(report.influence_scores)
    time_breakdown = format_time_breakdown(report.group_results)

    """
    # Bulk DD Processing Report

    **Generated**: #{DateTime.to_iso8601(report.completed_at)}
    **Duration**: #{format_duration(report.total_duration_ms)}

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Groups Run | #{report.groups_run} |
    | Total Entities Processed | #{report.total_entities_processed} |
    | Total Entities Failed | #{report.total_entities_failed} |
    | Total Duration | #{format_duration(report.total_duration_ms)} |

    ## Per-Group Results

    | Group | Status | Processed | Failed | Skipped | Duration |
    |-------|--------|-----------|--------|---------|----------|
    #{group_rows}

    ## Processing Time Breakdown

    #{time_breakdown}
    #{influence_section}
    ---

    *Report generated by PrismaticDd.Bulk.Orchestrator*
    """
  end

  @spec format_group_rows(%{group_name() => group_result()}) :: String.t()
  defp format_group_rows(group_results) do
    @group_priority
    |> Enum.filter(&Map.has_key?(group_results, &1))
    |> Enum.map(fn group ->
      r = Map.fetch!(group_results, group)

      "| :#{group} | #{r.status} | #{r.entities_processed} | " <>
        "#{r.entities_failed} | #{r.entities_skipped} | #{format_duration(r.duration_ms)} |"
    end)
    |> Enum.join("\n")
  end

  @spec format_influence_section([map()] | nil) :: String.t()
  defp format_influence_section(nil), do: ""
  defp format_influence_section([]), do: ""

  defp format_influence_section(scores) do
    top_10 = Enum.take(scores, 10)

    rows =
      top_10
      |> Enum.with_index(1)
      |> Enum.map(fn {score, rank} ->
        name = Map.get(score, :name, Map.get(score, :entity_id, "unknown"))
        value = Map.get(score, :score, 0.0)
        "| #{rank} | #{name} | #{Float.round(value * 1.0, 6)} |"
      end)
      |> Enum.join("\n")

    """

    ## Top-10 Influence Scores (PageRank)

    | Rank | Entity | Score |
    |------|--------|-------|
    #{rows}
    """
  end

  @spec format_time_breakdown(%{group_name() => group_result()}) :: String.t()
  defp format_time_breakdown(group_results) do
    total_ms =
      group_results
      |> Map.values()
      |> Enum.map(& &1.duration_ms)
      |> Enum.sum()

    if total_ms == 0 do
      "No processing time recorded."
    else
      @group_priority
      |> Enum.filter(&Map.has_key?(group_results, &1))
      |> Enum.map(fn group ->
        r = Map.fetch!(group_results, group)
        pct = if total_ms > 0, do: Float.round(r.duration_ms / total_ms * 100.0, 1), else: 0.0
        "- **:#{group}**: #{format_duration(r.duration_ms)} (#{pct}%)"
      end)
      |> Enum.join("\n")
    end
  end

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(ms) when ms < 1_000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000.0, 1)}s"
  defp format_duration(ms) when ms < 3_600_000, do: "#{Float.round(ms / 60_000.0, 1)}m"
  defp format_duration(ms), do: "#{Float.round(ms / 3_600_000.0, 1)}h"

  @spec default_report_path() :: String.t()
  defp default_report_path do
    date = Date.utc_today() |> Date.to_iso8601()
    Path.join([".claude", "reports", "dd-bulk", "summary-#{date}.md"])
  end

  @spec determine_group_status(%{processed: non_neg_integer(), failed: non_neg_integer()}) ::
          :completed | :partial | :failed
  defp determine_group_status(%{processed: 0, failed: failed}) when failed > 0, do: :failed
  defp determine_group_status(%{processed: _, failed: 0}), do: :completed
  defp determine_group_status(%{processed: p, failed: f}) when p > 0 and f > 0, do: :partial
  defp determine_group_status(_), do: :completed

  @spec maybe_format(map(), keyword()) :: {:ok, map()}
  defp maybe_format(data, opts) do
    case Keyword.get(opts, :format) do
      :json -> {:ok, json_serialize(data)}
      _ -> {:ok, data}
    end
  end

  @spec json_serialize(map()) :: map()
  defp json_serialize(data) when is_map(data) do
    Map.new(data, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), json_serialize_value(value)}
      {key, value} -> {key, json_serialize_value(value)}
    end)
  end

  @spec json_serialize_value(term()) :: term()
  defp json_serialize_value(value) when is_atom(value), do: Atom.to_string(value)
  defp json_serialize_value(value) when is_map(value), do: json_serialize(value)

  defp json_serialize_value(value) when is_list(value),
    do: Enum.map(value, &json_serialize_value/1)

  defp json_serialize_value(value), do: value
end

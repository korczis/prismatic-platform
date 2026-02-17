defmodule Mix.Tasks.Dd.Seed.All do
  @moduledoc """
  Master orchestrator for bulk Czech entity DD seeding.

  Processes entity groups in priority order, creating DD entities and
  PowerGraph entities, running OSINT investigations, and computing
  influence scores via PageRank.

  ## Usage

      mix dd.seed.all                            # Run all groups
      mix dd.seed.all --groups forbes,parliament  # Specific groups only
      mix dd.seed.all --limit 10                  # 10 entities per group
      mix dd.seed.all --dry-run                   # Preview without processing
      mix dd.seed.all --resume                    # Resume from checkpoints
      mix dd.seed.all --skip-osint                # Load only, no investigation
      mix dd.seed.all --skip-pagerank             # Skip final PageRank
      mix dd.seed.all --report-only               # Show status only
      mix dd.seed.all --concurrency 5             # 5 parallel workers

  ## Groups (Priority Order)

      1. sanctions    (~100 entities)  - EU/OFAC/UN sanctioned
      2. forbes       (~100 entities)  - Forbes CZ richest
      3. parliament   (~200 entities)  - Czech MPs
      4. senate       (~81 entities)   - Czech Senators
      5. local_gov    (~200 entities)  - Hejtmani, primatori
      6. pep          (~2000 entities) - Politically Exposed Persons
      7. top_firms    (~10000 entities)- Top government contractors
      8. ares_sweep   (~20000 entities)- ARES registry sweep
      9. isir         (~5000 entities) - Insolvency debtors
      10. court_parties(~5000 entities)- Court case parties
  """

  use Mix.Task

  require Logger

  alias PrismaticDd.Bulk.CheckpointStore
  alias PrismaticDd.Bulk.Orchestrator

  @shortdoc "Seed Czech entities for bulk DD investigation"

  @valid_group_names ~w(sanctions forbes parliament senate local_gov pep top_firms ares_sweep isir court_parties)

  @switches [
    groups: :string,
    limit: :integer,
    dry_run: :boolean,
    resume: :boolean,
    skip_osint: :boolean,
    skip_sanctions: :boolean,
    skip_pagerank: :boolean,
    report_only: :boolean,
    concurrency: :integer
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} = OptionParser.parse(args, strict: @switches)

    case Keyword.get(opts, :report_only, false) do
      true ->
        display_report_only()

      false ->
        orchestrator_opts = build_orchestrator_opts(opts)
        display_header(orchestrator_opts)
        execute_orchestration(orchestrator_opts)
    end
  end

  # -- Report Only Mode --

  @spec display_report_only() :: :ok
  defp display_report_only do
    Mix.shell().info("")
    Mix.shell().info("=== Bulk DD Seed: Status Report ===")
    Mix.shell().info("")

    case CheckpointStore.all_groups_summary() do
      {:ok, summaries} when map_size(summaries) == 0 ->
        Mix.shell().info("No checkpoint data found. Run `mix dd.seed.all` to start processing.")

      {:ok, summaries} ->
        display_group_summaries(summaries)

      {:error, reason} ->
        Mix.shell().error("Failed to load checkpoint data: #{inspect(reason)}")
    end

    :ok
  end

  @spec display_group_summaries(%{atom() => CheckpointStore.group_summary()}) :: :ok
  defp display_group_summaries(summaries) do
    header =
      String.pad_trailing("Group", 16) <>
        String.pad_trailing("Total", 8) <>
        String.pad_trailing("Pending", 10) <>
        String.pad_trailing("Loaded", 10) <>
        String.pad_trailing("Investigated", 14) <>
        String.pad_trailing("Scored", 10) <>
        String.pad_trailing("Failed", 8)

    Mix.shell().info(header)
    Mix.shell().info(String.duplicate("-", 76))

    Orchestrator.group_priority()
    |> Enum.each(fn group ->
      case Map.get(summaries, group) do
        nil ->
          :ok

        summary ->
          row =
            String.pad_trailing(Atom.to_string(group), 16) <>
              String.pad_trailing(Integer.to_string(summary.total), 8) <>
              String.pad_trailing(Integer.to_string(summary.pending), 10) <>
              String.pad_trailing(Integer.to_string(summary.loaded), 10) <>
              String.pad_trailing(Integer.to_string(summary.investigated), 14) <>
              String.pad_trailing(Integer.to_string(summary.scored), 10) <>
              String.pad_trailing(Integer.to_string(summary.failed), 8)

          Mix.shell().info(row)
      end
    end)

    total_entities =
      summaries
      |> Map.values()
      |> Enum.map(& &1.total)
      |> Enum.sum()

    total_failed =
      summaries
      |> Map.values()
      |> Enum.map(& &1.failed)
      |> Enum.sum()

    total_scored =
      summaries
      |> Map.values()
      |> Enum.map(& &1.scored)
      |> Enum.sum()

    Mix.shell().info(String.duplicate("-", 76))

    Mix.shell().info(
      "Total: #{total_entities} entities, #{total_scored} scored, #{total_failed} failed"
    )

    Mix.shell().info(
      "Groups with data: #{map_size(summaries)}/#{length(Orchestrator.group_priority())}"
    )

    Mix.shell().info("")
    :ok
  end

  # -- Orchestration Execution --

  @spec build_orchestrator_opts(keyword()) :: keyword()
  defp build_orchestrator_opts(opts) do
    orchestrator_opts = []

    orchestrator_opts = maybe_add_groups(orchestrator_opts, opts)
    orchestrator_opts = maybe_add_opt(orchestrator_opts, opts, :limit)
    orchestrator_opts = maybe_add_bool(orchestrator_opts, opts, :dry_run)
    orchestrator_opts = maybe_add_bool(orchestrator_opts, opts, :resume)
    orchestrator_opts = maybe_add_bool(orchestrator_opts, opts, :skip_osint)
    orchestrator_opts = maybe_add_bool(orchestrator_opts, opts, :skip_sanctions)
    orchestrator_opts = maybe_add_bool(orchestrator_opts, opts, :skip_pagerank)

    case Keyword.get(opts, :concurrency) do
      nil -> orchestrator_opts
      n when is_integer(n) and n > 0 -> Keyword.put(orchestrator_opts, :max_concurrency, n)
      _ -> orchestrator_opts
    end
  end

  @spec maybe_add_groups(keyword(), keyword()) :: keyword()
  defp maybe_add_groups(orchestrator_opts, opts) do
    case Keyword.get(opts, :groups) do
      nil ->
        orchestrator_opts

      groups_str when is_binary(groups_str) ->
        groups =
          groups_str
          |> String.split(",", trim: true)
          |> Enum.map(&String.trim/1)
          |> Enum.filter(&(&1 in @valid_group_names))
          |> Enum.map(&String.to_existing_atom/1)

        if groups == [] do
          Mix.shell().error(
            "No valid groups specified. Valid groups: #{Enum.join(@valid_group_names, ", ")}"
          )

          exit({:shutdown, 1})
        end

        Keyword.put(orchestrator_opts, :groups, groups)
    end
  end

  @spec maybe_add_opt(keyword(), keyword(), atom()) :: keyword()
  defp maybe_add_opt(orchestrator_opts, opts, key) do
    case Keyword.get(opts, key) do
      nil -> orchestrator_opts
      value -> Keyword.put(orchestrator_opts, key, value)
    end
  end

  @spec maybe_add_bool(keyword(), keyword(), atom()) :: keyword()
  defp maybe_add_bool(orchestrator_opts, opts, key) do
    if Keyword.get(opts, key, false) do
      Keyword.put(orchestrator_opts, key, true)
    else
      orchestrator_opts
    end
  end

  @spec display_header(keyword()) :: :ok
  defp display_header(opts) do
    groups = Keyword.get(opts, :groups, Orchestrator.group_priority())
    group_names = Enum.map_join(groups, ", ", &Atom.to_string/1)

    limit_str =
      case Keyword.get(opts, :limit) do
        nil -> "unlimited"
        n -> Integer.to_string(n)
      end

    concurrency = Keyword.get(opts, :max_concurrency, 4)
    resume = Keyword.get(opts, :resume, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    skip_osint = Keyword.get(opts, :skip_osint, false)
    skip_pagerank = Keyword.get(opts, :skip_pagerank, false)

    Mix.shell().info("")
    Mix.shell().info("=== Bulk DD Seed: Czech Entity Loading ===")
    Mix.shell().info("Groups: #{group_names}")

    flags = []
    flags = if dry_run, do: ["dry-run" | flags], else: flags
    flags = if resume, do: ["resume" | flags], else: flags
    flags = if skip_osint, do: ["skip-osint" | flags], else: flags
    flags = if skip_pagerank, do: ["skip-pagerank" | flags], else: flags

    flags_str = if flags == [], do: "none", else: Enum.join(Enum.reverse(flags), ", ")

    Mix.shell().info(
      "Options: limit=#{limit_str}, concurrency=#{concurrency}, " <>
        "resume=#{resume}, flags=[#{flags_str}]"
    )

    Mix.shell().info("")
    :ok
  end

  @spec execute_orchestration(keyword()) :: :ok
  defp execute_orchestration(opts) do
    start_time = System.monotonic_time(:millisecond)

    case Orchestrator.run_all(opts) do
      {:ok, report} ->
        elapsed_ms = System.monotonic_time(:millisecond) - start_time
        display_summary(report, elapsed_ms)

      {:error, reason} ->
        Mix.shell().error("Orchestration failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end

    :ok
  end

  @spec display_summary(Orchestrator.run_report(), non_neg_integer()) :: :ok
  defp display_summary(report, elapsed_ms) do
    total_skipped =
      report.group_results
      |> Map.values()
      |> Enum.map(& &1.entities_skipped)
      |> Enum.sum()

    Mix.shell().info("")
    Mix.shell().info("=== Summary ===")

    Mix.shell().info(
      "Total: #{report.total_entities_processed + report.total_entities_failed + total_skipped} entities processed"
    )

    Mix.shell().info(
      "  Loaded: #{report.total_entities_processed} | " <>
        "Failed: #{report.total_entities_failed} | " <>
        "Skipped: #{total_skipped}"
    )

    Mix.shell().info("  Time: #{format_duration(elapsed_ms)}")
    Mix.shell().info("  Groups: #{report.groups_run}")

    display_per_group_results(report.group_results)

    if report.influence_scores != nil and report.influence_scores != [] do
      display_influence_scores(report.influence_scores)
    end

    if report.report_path do
      Mix.shell().info("  Report: #{report.report_path}")
    end

    Mix.shell().info("")
    :ok
  end

  @spec display_per_group_results(%{atom() => Orchestrator.group_result()}) :: :ok
  defp display_per_group_results(group_results) do
    Mix.shell().info("")
    Mix.shell().info("Per-Group Results:")

    Orchestrator.group_priority()
    |> Enum.each(fn group ->
      case Map.get(group_results, group) do
        nil ->
          :ok

        result ->
          status_indicator =
            case result.status do
              :completed -> "[OK]"
              :partial -> "[PARTIAL]"
              :failed -> "[FAILED]"
              :skipped -> "[SKIPPED]"
            end

          Mix.shell().info(
            "  #{status_indicator} #{Atom.to_string(group)}: " <>
              "#{result.entities_processed} loaded, " <>
              "#{result.entities_failed} failed, " <>
              "#{result.entities_skipped} skipped " <>
              "(#{format_duration(result.duration_ms)})"
          )
      end
    end)

    :ok
  end

  @spec display_influence_scores([map()]) :: :ok
  defp display_influence_scores(scores) do
    top_5 = Enum.take(scores, 5)

    Mix.shell().info("")
    Mix.shell().info("Top Influence Scores (PageRank):")

    Enum.with_index(top_5, 1)
    |> Enum.each(fn {score_entry, rank} ->
      name = Map.get(score_entry, :name, Map.get(score_entry, :entity_id, "unknown"))
      score = Map.get(score_entry, :score, 0.0)
      Mix.shell().info("  #{rank}. #{name} (#{Float.round(score * 1.0, 6)})")
    end)

    :ok
  end

  # -- Duration Formatting --

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(ms) when ms < 1_000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000.0, 1)}s"

  defp format_duration(ms) when ms < 3_600_000 do
    minutes = div(ms, 60_000)
    seconds = div(rem(ms, 60_000), 1_000)
    "#{minutes}m #{seconds}s"
  end

  defp format_duration(ms) do
    hours = div(ms, 3_600_000)
    minutes = div(rem(ms, 3_600_000), 60_000)
    seconds = div(rem(ms, 60_000), 1_000)
    "#{hours}h #{minutes}m #{seconds}s"
  end
end

defmodule Mix.Tasks.Adr.Impact do
  @moduledoc """
  Analyze ADR impact on codebase.

  ## Usage

      mix adr.impact 32                    # Analyze current impact
      mix adr.impact 32 --baseline         # Create baseline snapshot
      mix adr.impact 32 --compare          # Compare with baseline

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Analyze ADR codebase impact"

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, args, []} =
      OptionParser.parse(args,
        strict: [baseline: :boolean, compare: :boolean]
      )

    case args do
      [number_str] ->
        number = String.to_integer(number_str)

        case ADR.get_adr_by_number(number) do
          nil ->
            Mix.raise("ADR-#{number} not found")

          adr ->
            cond do
              Map.get(opts, :baseline) -> create_baseline(adr)
              Map.get(opts, :compare) -> compare_with_baseline(adr)
              true -> show_current_impact(adr)
            end
        end

      _ ->
        Mix.raise("Usage: mix adr.impact <number>")
    end
  end

  @spec create_baseline(map()) :: :ok
  defp create_baseline(adr) do
    Mix.shell().info("\n🔍 Creating baseline snapshot for ADR-#{adr.number}...\n")

    impact_data = collect_impact_metrics(adr)

    case ADR.create_impact_snapshot(adr.id, impact_data) do
      {:ok, snapshot} ->
        Mix.shell().info("✅ Baseline snapshot created")
        print_impact_metrics(snapshot)

      {:error, changeset} ->
        Mix.shell().error("❌ Failed to create snapshot: #{inspect(changeset.errors)}")
    end
  end

  @spec compare_with_baseline(map()) :: :ok
  defp compare_with_baseline(adr) do
    baseline = ADR.latest_impact_snapshot(adr.id)

    if baseline do
      Mix.shell().info("\n🔍 Comparing with baseline (#{baseline.snapshot_timestamp})...\n")
      current = collect_impact_metrics(adr)
      print_comparison(baseline, current)
    else
      Mix.shell().error(
        "\n❌ No baseline found. Create one with: mix adr.impact #{adr.number} --baseline\n"
      )
    end
  end

  @spec show_current_impact(map()) :: :ok
  defp show_current_impact(adr) do
    Mix.shell().info("\n🔍 Current impact analysis for ADR-#{adr.number}...\n")

    metrics = collect_impact_metrics(adr)
    print_impact_metrics_map(metrics)
  end

  @spec collect_impact_metrics(map()) :: map()
  defp collect_impact_metrics(adr) do
    affected_files = get_affected_files(adr.affected_modules)
    git_info = get_git_info()

    %{
      snapshot_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      files_changed: length(affected_files),
      modules_affected: adr.affected_modules || [],
      git_commit_sha: git_info.commit_sha,
      git_branch: git_info.branch,
      quality_score_before: get_quality_score(),
      metadata: %{
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    }
  end

  @spec get_affected_files(list() | nil) :: list()
  defp get_affected_files(nil), do: []

  defp get_affected_files(modules) do
    Enum.flat_map(modules, fn module_name ->
      # Convert module name to file paths
      paths = module_to_paths(module_name)
      Enum.filter(paths, &File.exists?/1)
    end)
  end

  @spec module_to_paths(String.t()) :: [String.t()]
  defp module_to_paths(module_name) do
    parts = String.split(module_name, ".")
    joined = Enum.join(parts, "/")
    underscored = Macro.underscore(joined)
    file_name = underscored <> ".ex"

    [
      "lib/#{file_name}",
      "apps/*/lib/#{file_name}"
    ]
  end

  @spec get_git_info() :: map()
  defp get_git_info do
    {commit_sha, _} = System.cmd("git", ["rev-parse", "HEAD"])
    {branch, _} = System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"])

    %{
      commit_sha: String.trim(commit_sha),
      branch: String.trim(branch)
    }
  rescue
    _ -> %{commit_sha: "unknown", branch: "unknown"}
  end

  @spec get_quality_score() :: integer()
  defp get_quality_score do
    # Integrate with quality gates if available
    0
  end

  @spec print_impact_metrics(map()) :: :ok
  defp print_impact_metrics(snapshot) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Impact Metrics:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Files Changed:    #{snapshot.files_changed || 0}")
    Mix.shell().info("Modules Affected: #{length(snapshot.modules_affected || [])}")
    Mix.shell().info("Git Commit:       #{snapshot.git_commit_sha}")
    Mix.shell().info("Git Branch:       #{snapshot.git_branch}")
    Mix.shell().info("Quality Score:    #{snapshot.quality_score_before || "N/A"}")
    Mix.shell().info("Timestamp:        #{snapshot.snapshot_timestamp}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  @spec print_impact_metrics_map(map()) :: :ok
  defp print_impact_metrics_map(metrics) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Files Changed:    #{metrics.files_changed}")
    Mix.shell().info("Modules Affected: #{length(metrics.modules_affected)}")
    Mix.shell().info("Git Commit:       #{metrics.git_commit_sha}")
    Mix.shell().info("Git Branch:       #{metrics.git_branch}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  @spec print_comparison(map(), map()) :: :ok
  defp print_comparison(baseline, current) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Comparison:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Metric             Baseline    Current    Delta")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    compare_metric("Files Changed", baseline.files_changed || 0, current.files_changed)

    compare_metric(
      "Modules",
      length(baseline.modules_affected || []),
      length(current.modules_affected)
    )

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  @spec compare_metric(String.t(), integer(), integer()) :: :ok
  defp compare_metric(name, baseline, current) do
    delta = current - baseline
    delta_str = if delta >= 0, do: "+#{delta}", else: "#{delta}"
    color = if delta > 0, do: IO.ANSI.yellow(), else: IO.ANSI.green()

    Mix.shell().info(
      String.pad_trailing(name, 18) <>
        String.pad_leading("#{baseline}", 10) <>
        String.pad_leading("#{current}", 10) <>
        "  " <> color <> String.pad_leading(delta_str, 8) <> IO.ANSI.reset()
    )
  end
end

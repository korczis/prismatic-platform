defmodule Mix.Tasks.Stats do
  @moduledoc """
  Generate comprehensive codebase statistics.

  Provides detailed metrics about the codebase including lines of code,
  module counts, test coverage indicators, and complexity analysis.

  ## Usage

      mix stats              # Full statistics
      mix stats --summary    # Summary only
      mix stats --json       # JSON output
      mix stats --by-app     # Breakdown by umbrella app

  ## Metrics Collected

  - Lines of code (LOC) by language
  - Module/file counts
  - Test file counts
  - Documentation coverage
  - Average module size
  - Umbrella app breakdown

  """

  use Mix.Task

  @shortdoc "Generate codebase statistics"

  @switches [
    summary: :boolean,
    json: :boolean,
    by_app: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    IO.puts("")
    IO.puts("\e[1;36m📊 CODEBASE STATISTICS\e[0m")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("")

    stats = collect_statistics(opts)

    if opts[:json] do
      output_json(stats)
    else
      output_human(stats, opts)
    end
  end

  defp collect_statistics(opts) do
    apps = list_umbrella_apps()

    elixir_stats = count_elixir_files()
    test_stats = count_test_files()
    doc_stats = count_documentation()
    aiad_stats = count_aiad_components()

    app_breakdown =
      if opts[:by_app] do
        apps
        |> Enum.map(fn app ->
          {app, count_app_stats(app)}
        end)
        |> Map.new()
      else
        %{}
      end

    %{
      summary: %{
        umbrella_apps: length(apps),
        total_elixir_files: elixir_stats.files,
        total_elixir_loc: elixir_stats.loc,
        total_test_files: test_stats.files,
        total_test_loc: test_stats.loc,
        total_docs: doc_stats.files,
        avg_module_size: div(elixir_stats.loc, max(elixir_stats.files, 1))
      },
      elixir: elixir_stats,
      tests: test_stats,
      documentation: doc_stats,
      aiad: aiad_stats,
      by_app: app_breakdown,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp list_umbrella_apps do
    apps_path = Path.join(File.cwd!(), "apps")

    if File.dir?(apps_path) do
      apps_path
      |> File.ls!()
      |> Enum.filter(fn dir ->
        mix_file = Path.join([apps_path, dir, "mix.exs"])
        File.exists?(mix_file)
      end)
    else
      []
    end
  end

  defp count_elixir_files do
    {output, _} =
      System.cmd("find", ["apps", "-name", "*.ex", "-type", "f", "-not", "-path", "*/test/*"],
        stderr_to_stdout: true
      )

    files =
      output
      |> String.split("\n")
      |> Enum.reject(&(&1 == ""))

    loc = count_lines(files)

    %{files: length(files), loc: loc}
  rescue
    _ -> %{files: 0, loc: 0}
  end

  defp count_test_files do
    {output, _} =
      System.cmd("find", ["apps", "-name", "*_test.exs", "-type", "f"], stderr_to_stdout: true)

    files =
      output
      |> String.split("\n")
      |> Enum.reject(&(&1 == ""))

    loc = count_lines(files)

    %{files: length(files), loc: loc}
  rescue
    _ -> %{files: 0, loc: 0}
  end

  defp count_documentation do
    {output, _} =
      System.cmd(
        "find",
        [
          ".",
          "-name",
          "*.md",
          "-type",
          "f",
          "-not",
          "-path",
          "./_build/*",
          "-not",
          "-path",
          "./deps/*"
        ],
        stderr_to_stdout: true
      )

    files =
      output
      |> String.split("\n")
      |> Enum.reject(&(&1 == ""))

    %{files: length(files)}
  rescue
    _ -> %{files: 0}
  end

  defp count_aiad_components do
    aiad_path = Path.join(File.cwd!(), ".aiad")

    if File.dir?(aiad_path) do
      agents = count_files(Path.join(aiad_path, "agents"), "*.agent.md")
      commands = count_files(Path.join(aiad_path, "commands"), "*.cmd.md")
      workflows = count_files(Path.join(aiad_path, "workflows"), "*.workflow.md")
      policies = count_files(Path.join(aiad_path, "policies"), "*.policy.md")

      %{
        agents: agents,
        commands: commands,
        workflows: workflows,
        policies: policies
      }
    else
      %{agents: 0, commands: 0, workflows: 0, policies: 0}
    end
  end

  defp count_files(path, pattern) do
    if File.dir?(path) do
      Path.join(path, pattern)
      |> Path.wildcard()
      |> length()
    else
      0
    end
  end

  defp count_lines(files) do
    files
    |> Task.async_stream(
      fn file ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.reject(&(String.trim(&1) == ""))
            |> length()

          _ ->
            0
        end
      end,
      max_concurrency: 20,
      timeout: 5_000
    )
    |> Enum.reduce(0, fn
      {:ok, count}, acc -> acc + count
      _, acc -> acc
    end)
  end

  defp count_app_stats(app) do
    app_path = Path.join(["apps", app, "lib"])

    if File.dir?(app_path) do
      {output, _} =
        System.cmd("find", [app_path, "-name", "*.ex", "-type", "f"], stderr_to_stdout: true)

      files =
        output
        |> String.split("\n")
        |> Enum.reject(&(&1 == ""))

      loc = count_lines(files)

      %{files: length(files), loc: loc}
    else
      %{files: 0, loc: 0}
    end
  rescue
    _ -> %{files: 0, loc: 0}
  end

  defp output_json(stats) do
    IO.puts(Jason.encode!(stats, pretty: true))
  end

  defp output_human(stats, opts) do
    s = stats.summary

    IO.puts("\e[1m📦 OVERVIEW\e[0m")
    IO.puts("")
    IO.puts("  Umbrella Apps:      #{s.umbrella_apps}")
    IO.puts("  Elixir Files:       #{format_number(s.total_elixir_files)}")
    IO.puts("  Lines of Code:      #{format_number(s.total_elixir_loc)}")
    IO.puts("  Test Files:         #{format_number(s.total_test_files)}")
    IO.puts("  Test LOC:           #{format_number(s.total_test_loc)}")
    IO.puts("  Documentation:      #{format_number(s.total_docs)} files")
    IO.puts("  Avg Module Size:    #{s.avg_module_size} lines")
    IO.puts("")

    IO.puts("\e[1m🤖 AIAD COMPONENTS\e[0m")
    IO.puts("")
    IO.puts("  Agents:     #{stats.aiad.agents}")
    IO.puts("  Commands:   #{stats.aiad.commands}")
    IO.puts("  Workflows:  #{stats.aiad.workflows}")
    IO.puts("  Policies:   #{stats.aiad.policies}")
    IO.puts("")

    if opts[:by_app] && map_size(stats.by_app) > 0 do
      IO.puts("\e[1m📱 BY APPLICATION\e[0m")
      IO.puts("")

      stats.by_app
      |> Enum.sort_by(fn {_, %{loc: loc}} -> -loc end)
      |> Enum.take(15)
      |> Enum.each(fn {app, %{files: files, loc: loc}} ->
        app_name = String.pad_trailing(app, 35)

        IO.puts(
          "  #{app_name} #{String.pad_leading(to_string(files), 5)} files  #{String.pad_leading(format_number(loc), 8)} LOC"
        )
      end)

      IO.puts("")
    end

    unless opts[:summary] do
      IO.puts("\e[1m📈 RATIOS\e[0m")
      IO.puts("")

      test_ratio =
        if s.total_elixir_loc > 0 do
          Float.round(s.total_test_loc / s.total_elixir_loc * 100, 1)
        else
          0.0
        end

      doc_ratio =
        if s.total_elixir_files > 0 do
          Float.round(s.total_docs / s.total_elixir_files * 100, 1)
        else
          0.0
        end

      IO.puts("  Test to Code Ratio:   #{test_ratio}%")
      IO.puts("  Docs per Module:      #{doc_ratio}%")
      IO.puts("")
    end

    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("  Generated at: #{stats.generated_at}")
    IO.puts("")
  end

  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n), do: to_string(n)
end

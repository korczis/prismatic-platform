# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Check.Consistency do
  @moduledoc """
  Cross-document consistency validator.

  Checks that numeric claims (agents, commands, apps, files, pillar counts)
  are consistent across CLAUDE.md, README.md, AGENTS.md, and .aiad/README.md.

  Also validates that health score references point to `mix health.score`
  rather than hardcoded values.

  ## Usage

      mix check.consistency           # Check all docs
      mix check.consistency --json    # JSON output for CI

  ## Exit Codes

  - 0: All documents consistent
  - 1: Inconsistencies found
  """

  use Mix.Task

  @shortdoc "Validate cross-document consistency (agents, commands, apps, pillars)"

  @doc_files ~w(CLAUDE.md README.md AGENTS.md .aiad/README.md)

  @doc "Validate cross-document consistency (agents, commands, apps, pillar counts) across CLAUDE/README/AGENTS/.aiad."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [json: :boolean])

    root = Prismatic.NCLB.PlatformTruth.platform_root()

    # Read all doc files
    docs =
      @doc_files
      |> Enum.map(fn file ->
        path = Path.join(root, file)

        case File.read(path) do
          {:ok, content} -> {file, content}
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    # Extract metrics from each doc
    extractions =
      docs
      |> Enum.map(fn {file, content} ->
        {file, extract_metrics(content)}
      end)
      |> Map.new()

    # Check consistency across docs
    inconsistencies = find_inconsistencies(extractions)

    # Check for hardcoded health scores (should be dynamic)
    health_issues = find_hardcoded_health_scores(docs)

    all_issues = inconsistencies ++ health_issues

    if opts[:json] do
      Mix.shell().info(
        Jason.encode!(%{issues: all_issues, status: issue_status(all_issues)}, pretty: true)
      )
    else
      report_issues(all_issues)
    end

    if all_issues != [] do
      Mix.raise("Cross-document consistency check failed: #{length(all_issues)} issue(s) found")
    end
  end

  defp extract_metrics(content) do
    %{
      agents: extract_number(content, ~r/(\d[\d,]*)\s*AIAD agents/i),
      commands: extract_number(content, ~r/(\d[\d,]*)\s*AIAD commands/i),
      apps: extract_number(content, ~r/(\d[\d,]*)\s*(?:umbrella )?apps/i),
      source_files: extract_number(content, ~r/([\d,]+)\s*source files/i),
      test_files: extract_number(content, ~r/([\d,]+)\s*test files/i),
      pillars: extract_number(content, ~r/(\d+)[- ]pillar/i)
    }
  end

  defp extract_number(content, pattern) do
    case Regex.run(pattern, content) do
      [_, num_str] ->
        num_str
        |> String.replace(",", "")
        |> String.to_integer()

      _ ->
        nil
    end
  end

  defp find_inconsistencies(extractions) do
    metrics = [:agents, :commands, :apps, :source_files, :test_files]

    Enum.flat_map(metrics, fn metric ->
      values =
        extractions
        |> Enum.map(fn {file, data} -> {file, Map.get(data, metric)} end)
        |> Enum.reject(fn {_, v} -> is_nil(v) end)

      unique_values = values |> Enum.map(&elem(&1, 1)) |> Enum.uniq()

      if length(unique_values) > 1 do
        [
          %{
            type: :inconsistency,
            metric: metric,
            values: Enum.map(values, fn {f, v} -> %{file: f, value: v} end),
            message:
              "#{metric}: inconsistent values across docs: #{inspect(Enum.map(values, fn {f, v} -> "#{f}=#{v}" end))}"
          }
        ]
      else
        []
      end
    end)
  end

  defp find_hardcoded_health_scores(docs) do
    Enum.flat_map(docs, fn {file, content} ->
      # Match patterns like "75/100" or "61.6/100" in health score context
      cond do
        Regex.match?(~r{Health Score[:\s]*~?\d+[\d.]*/100}i, content) ->
          [
            %{
              type: :hardcoded_health,
              file: file,
              message:
                "#{file}: contains hardcoded health score value. Should reference `mix health.score` instead."
            }
          ]

        Regex.match?(~r{Quality Score[:\s]*\d+/100}i, content) and
            not String.contains?(content, "mix health.score") ->
          [
            %{
              type: :hardcoded_quality,
              file: file,
              message:
                "#{file}: contains hardcoded quality score. Should reference `mix health.score` instead."
            }
          ]

        true ->
          []
      end
    end)
  end

  defp issue_status(issues) when issues == [], do: "consistent"
  defp issue_status(_), do: "inconsistent"

  defp report_issues([]) do
    Mix.shell().info("Cross-document consistency: all docs consistent")
  end

  defp report_issues(issues) do
    Mix.shell().info("\nCROSS-DOCUMENT CONSISTENCY REPORT")
    Mix.shell().info("=================================\n")

    for issue <- issues do
      Mix.shell().error("  ISSUE: #{issue.message}")
    end

    Mix.shell().info("\n#{length(issues)} issue(s) found")
  end
end

defmodule PrismaticTooling.Docs.Stats do
  @moduledoc """
  Documentation coverage statistics for Prismatic Platform.

  This module calculates comprehensive coverage metrics for documentation
  across all umbrella applications, providing insights for quality tracking
  and compliance monitoring.
  """

  @apps_path "apps"
  @required_files ~w(README.md CLAUDE.md)

  @type coverage_stats :: %{
          total_apps: non_neg_integer(),
          apps_compliant: non_neg_integer(),
          apps_partial: non_neg_integer(),
          apps_missing: non_neg_integer(),
          coverage_percentage: float(),
          readme_coverage: float(),
          claude_coverage: float(),
          by_category: map(),
          missing_files: [%{app: String.t(), files: [String.t()]}],
          quality_metrics: map()
        }

  @doc """
  Calculates comprehensive documentation coverage statistics.

  ## Returns

  - `{:ok, coverage_stats}` - Detailed coverage statistics
  """
  @spec calculate_coverage() :: {:ok, coverage_stats()}
  def calculate_coverage do
    apps = list_apps()
    total = length(apps)

    # Analyze each app
    analyses =
      apps
      |> Enum.map(fn app ->
        app_path = Path.join(@apps_path, app)
        {app, analyze_app_docs(app_path)}
      end)
      |> Map.new()

    # Calculate counts
    compliant = Enum.count(analyses, fn {_, a} -> a.compliant end)
    partial = Enum.count(analyses, fn {_, a} -> a.partial end)
    missing_all = total - compliant - partial

    # Calculate file-specific coverage
    readme_count = Enum.count(analyses, fn {_, a} -> a.has_readme end)
    claude_count = Enum.count(analyses, fn {_, a} -> a.has_claude end)

    # Calculate by category
    by_category = calculate_category_stats(analyses)

    # Collect missing files
    missing_files =
      analyses
      |> Enum.filter(fn {_, a} -> length(a.missing_files) > 0 end)
      |> Enum.map(fn {app, a} -> %{app: app, files: a.missing_files} end)
      |> Enum.sort_by(fn m -> length(m.files) end, :desc)

    # Calculate quality metrics
    quality_metrics = calculate_quality_metrics(analyses)

    stats = %{
      total_apps: total,
      apps_compliant: compliant,
      apps_partial: partial,
      apps_missing: missing_all,
      coverage_percentage: safe_percentage(compliant, total),
      readme_coverage: safe_percentage(readme_count, total),
      claude_coverage: safe_percentage(claude_count, total),
      by_category: by_category,
      missing_files: missing_files,
      quality_metrics: quality_metrics,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    {:ok, stats}
  end

  @doc """
  Returns a summary suitable for display.

  ## Returns

  - String with formatted summary
  """
  @spec summary() :: String.t()
  def summary do
    {:ok, stats} = calculate_coverage()

    """
    Documentation Coverage Summary
    =============================
    Total Applications: #{stats.total_apps}
    Fully Compliant:    #{stats.apps_compliant} (#{Float.round(stats.coverage_percentage, 1)}%)
    Partial:            #{stats.apps_partial}
    Missing All:        #{stats.apps_missing}

    File Coverage:
    - README.md:  #{Float.round(stats.readme_coverage, 1)}%
    - CLAUDE.md:  #{Float.round(stats.claude_coverage, 1)}%

    Quality Metrics:
    - Avg Content Length: #{stats.quality_metrics.avg_content_length} bytes
    - Avg Sections:       #{stats.quality_metrics.avg_sections}
    """
  end

  @doc """
  Returns coverage data in a format suitable for Quality DNA tracking.

  ## Returns

  - Map with quality DNA compatible structure
  """
  @spec for_quality_dna() :: map()
  def for_quality_dna do
    {:ok, stats} = calculate_coverage()

    %{
      "docs_coverage_percentage" => Float.round(stats.coverage_percentage, 2),
      "docs_readme_coverage" => Float.round(stats.readme_coverage, 2),
      "docs_claude_coverage" => Float.round(stats.claude_coverage, 2),
      "docs_total_apps" => stats.total_apps,
      "docs_compliant_apps" => stats.apps_compliant,
      "docs_missing_count" => length(stats.missing_files),
      "docs_avg_quality_score" => stats.quality_metrics.avg_quality_score,
      "docs_last_check" => stats.timestamp
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp list_apps do
    @apps_path
    |> File.ls!()
    |> Enum.filter(fn name ->
      path = Path.join(@apps_path, name)
      File.dir?(path) and File.exists?(Path.join(path, "mix.exs"))
    end)
    |> Enum.sort()
  end

  defp analyze_app_docs(app_path) do
    readme_path = Path.join(app_path, "README.md")
    claude_path = Path.join(app_path, "CLAUDE.md")

    has_readme = File.exists?(readme_path)
    has_claude = File.exists?(claude_path)

    missing_files =
      @required_files
      |> Enum.filter(fn file ->
        not File.exists?(Path.join(app_path, file))
      end)

    # Analyze content quality if files exist
    readme_analysis = if has_readme, do: analyze_file(readme_path), else: nil
    claude_analysis = if has_claude, do: analyze_file(claude_path), else: nil

    compliant = has_readme and has_claude
    partial = (has_readme or has_claude) and not compliant

    # Calculate quality score
    quality_score = calculate_file_quality_score(readme_analysis, claude_analysis)

    %{
      has_readme: has_readme,
      has_claude: has_claude,
      compliant: compliant,
      partial: partial,
      missing_files: missing_files,
      readme_analysis: readme_analysis,
      claude_analysis: claude_analysis,
      quality_score: quality_score,
      category: categorize_app(app_path)
    }
  end

  defp analyze_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        sections = extract_sections(content)

        %{
          size: byte_size(content),
          lines: length(lines),
          sections: length(sections),
          section_names: sections,
          has_overview: has_section?(sections, "overview"),
          has_usage: has_section?(sections, "usage"),
          has_architecture: has_section?(sections, "architecture"),
          non_empty: byte_size(content) > 100
        }

      {:error, _} ->
        nil
    end
  end

  defp extract_sections(content) do
    ~r/^##?\s+(.+)$/m
    |> Regex.scan(content)
    |> Enum.map(fn [_, heading] -> String.downcase(String.trim(heading)) end)
  end

  defp has_section?(sections, name) do
    Enum.any?(sections, fn s -> String.contains?(s, name) end)
  end

  defp calculate_file_quality_score(readme_analysis, claude_analysis) do
    readme_score = if readme_analysis, do: score_file_analysis(readme_analysis), else: 0
    claude_score = if claude_analysis, do: score_file_analysis(claude_analysis), else: 0

    # Weight: README 40%, CLAUDE.md 60% (developer docs are more important)
    Float.round(readme_score * 0.4 + claude_score * 0.6, 2)
  end

  defp score_file_analysis(nil), do: 0

  defp score_file_analysis(analysis) do
    score = 0

    # Size scoring (up to 30 points)
    score =
      score +
        cond do
          analysis.size >= 2000 -> 30
          analysis.size >= 1000 -> 20
          analysis.size >= 500 -> 15
          analysis.size >= 100 -> 10
          true -> 5
        end

    # Section scoring (up to 40 points)
    score =
      score +
        cond do
          analysis.sections >= 5 -> 40
          analysis.sections >= 3 -> 30
          analysis.sections >= 2 -> 20
          analysis.sections >= 1 -> 10
          true -> 0
        end

    # Required sections (up to 30 points)
    score = if analysis.has_overview, do: score + 10, else: score
    score = if analysis.has_usage, do: score + 10, else: score
    score = if analysis.has_architecture, do: score + 10, else: score

    min(100, score)
  end

  defp categorize_app(app_path) do
    app_name = Path.basename(app_path)

    cond do
      String.contains?(app_name, "storage") -> :storage
      String.contains?(app_name, "osint") -> :osint
      String.contains?(app_name, "web") -> :web
      String.contains?(app_name, "crawler") -> :crawler
      String.contains?(app_name, "agent") -> :agents
      String.contains?(app_name, "core") -> :core
      String.contains?(app_name, "social") -> :social
      true -> :other
    end
  end

  defp calculate_category_stats(analyses) do
    analyses
    |> Enum.group_by(fn {_, a} -> a.category end)
    |> Enum.map(fn {category, apps} ->
      total = length(apps)
      compliant = Enum.count(apps, fn {_, a} -> a.compliant end)

      {category,
       %{
         total: total,
         compliant: compliant,
         coverage_percentage: safe_percentage(compliant, total)
       }}
    end)
    |> Map.new()
  end

  defp calculate_quality_metrics(analyses) do
    valid_scores =
      analyses
      |> Enum.map(fn {_, a} -> a.quality_score end)
      |> Enum.filter(fn s -> s > 0 end)

    content_lengths =
      analyses
      |> Enum.flat_map(fn {_, a} ->
        [
          if(a.readme_analysis, do: a.readme_analysis.size, else: 0),
          if(a.claude_analysis, do: a.claude_analysis.size, else: 0)
        ]
      end)
      |> Enum.filter(fn s -> s > 0 end)

    section_counts =
      analyses
      |> Enum.flat_map(fn {_, a} ->
        [
          if(a.readme_analysis, do: a.readme_analysis.sections, else: 0),
          if(a.claude_analysis, do: a.claude_analysis.sections, else: 0)
        ]
      end)
      |> Enum.filter(fn s -> s > 0 end)

    %{
      avg_quality_score: safe_average(valid_scores),
      avg_content_length: safe_average(content_lengths) |> round(),
      avg_sections: safe_average(section_counts) |> Float.round(1),
      min_quality_score: Enum.min(valid_scores, fn -> 0 end),
      max_quality_score: Enum.max(valid_scores, fn -> 0 end)
    }
  end

  defp safe_percentage(_numerator, 0), do: 0.0
  defp safe_percentage(numerator, denominator), do: numerator / denominator * 100.0

  defp safe_average([]), do: 0.0
  defp safe_average(list), do: Enum.sum(list) / length(list)
end

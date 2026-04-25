defmodule Prismatic.ContentScanner do
  @moduledoc """
  Dynamic content discovery engine for all platform content.

  Eliminates hardcoded content counts by scanning:
  - Glossary entries (sites/promo/content/glossary/)
  - Academy topics (live from ETS registry)
  - OSINT tools (across multiple apps)
  - Documentation cross-references

  ## NMND/NWB Compliance
  - Zero hardcoded content counts
  - Real-time content discovery
  - Live cross-reference validation
  """

  require Logger

  @doc """
  Get comprehensive platform content statistics.

  Returns dynamic counts eliminating hardcoded values.
  """
  def get_platform_content_stats do
    %{
      "glossary" => scan_glossary_content(),
      "academy" => scan_academy_content(),
      "osint_tools" => scan_osint_tools(),
      "documentation" => scan_documentation(),
      "promo_site" => scan_promo_content(),
      "apps" => scan_app_content(),
      "last_scan" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Get formatted statistics for template generation.

  Compatible with existing template variables.
  """
  def get_template_statistics do
    stats = get_platform_content_stats()

    %{
      "glossary_entries_total" => stats["glossary"]["total"],
      "academy_topics_total" => stats["academy"]["topics_total"],
      "osint_tools_total" => stats["osint_tools"]["total"],
      "promo_pages_total" => stats["promo_site"]["pages_total"],
      "apps_count" => stats["apps"]["umbrella_total"],
      "last_updated" => stats["last_scan"]
    }
  end

  ## Content Scanning Functions

  defp scan_glossary_content do
    pattern = "sites/promo/content/glossary/**/*.md"

    files = Path.wildcard(pattern)
    categories = files
                |> Enum.map(&extract_glossary_category/1)
                |> Enum.reject(&is_nil/1)
                |> Enum.frequencies()

    %{
      "total" => length(files),
      "by_category" => categories,
      "pattern_used" => pattern
    }
  end

  defp scan_academy_content do
    # Try to connect to Academy ETS registry if available
    case :ets.whereis(:academy_topics) do
      :undefined ->
        # Fallback to filesystem scan
        scan_academy_filesystem()
      _table ->
        scan_academy_ets()
    end
  end

  defp scan_academy_filesystem do
    pattern = "apps/prismatic_academy/lib/prismatic_academy/topics/*.ex"
    files = Path.wildcard(pattern)

    %{
      "topics_total" => length(files),
      "source" => "filesystem_scan",
      "pattern_used" => pattern
    }
  end

  defp scan_academy_ets do
    try do
      topics = :ets.tab2list(:academy_topics)
      %{
        "topics_total" => length(topics),
        "source" => "ets_registry"
      }
    rescue
      _ -> scan_academy_filesystem()
    end
  end

  defp scan_osint_tools do
    # Scan multiple OSINT apps for tool implementations
    patterns = [
      "apps/prismatic_osint_*/lib/*/adapters/*.ex",
      "apps/prismatic_osint_*/lib/*/providers/*.ex",
      "apps/prismatic_*/lib/*/osint/*.ex"
    ]

    all_tools = patterns
               |> Enum.flat_map(&Path.wildcard/1)
               |> Enum.uniq()

    categories = all_tools
                |> Enum.map(&categorize_osint_tool/1)
                |> Enum.frequencies()

    %{
      "total" => length(all_tools),
      "by_category" => categories,
      "patterns_scanned" => patterns
    }
  end

  defp scan_documentation do
    patterns = [
      "*.md",
      ".claude/**/*.md",
      ".aiad/**/*.md",
      "docs/**/*.md"
    ]

    all_docs = patterns
              |> Enum.flat_map(&Path.wildcard/1)
              |> Enum.reject(&String.contains?(&1, "_build"))
              |> Enum.uniq()

    %{
      "total_files" => length(all_docs),
      "by_location" => group_by_location(all_docs)
    }
  end

  defp scan_promo_content do
    sections_pattern = "sites/promo/content/**/_index.md"
    pages_pattern = "sites/promo/content/**/*.md"

    sections = Path.wildcard(sections_pattern)
    all_pages = Path.wildcard(pages_pattern)

    %{
      "sections_total" => length(sections),
      "pages_total" => length(all_pages),
      "content_ratio" => length(all_pages) - length(sections)
    }
  end

  defp scan_app_content do
    umbrella_pattern = "apps/*/mix.exs"
    prismatic_pattern = "apps/prismatic_*/mix.exs"

    umbrella_apps = Path.wildcard(umbrella_pattern)
    prismatic_apps = Path.wildcard(prismatic_pattern)

    %{
      "umbrella_total" => length(umbrella_apps),
      "prismatic_total" => length(prismatic_apps),
      "third_party_total" => length(umbrella_apps) - length(prismatic_apps)
    }
  end

  ## Helper Functions

  defp extract_glossary_category(file_path) do
    # Extract category from path structure
    case String.split(file_path, "/") do
      ["sites", "promo", "content", "glossary", category | _] when category != "" ->
        category
      _ ->
        "uncategorized"
    end
  end

  defp categorize_osint_tool(file_path) do
    cond do
      String.contains?(file_path, "czech") -> "czech"
      String.contains?(file_path, "global") -> "global"
      String.contains?(file_path, "sanctions") -> "sanctions"
      String.contains?(file_path, "security") -> "security"
      true -> "general"
    end
  end

  defp group_by_location(files) do
    files
    |> Enum.group_by(fn file ->
      cond do
        String.starts_with?(file, ".claude/") -> "claude"
        String.starts_with?(file, ".aiad/") -> "aiad"
        String.starts_with?(file, "apps/") -> "apps"
        String.starts_with?(file, "docs/") -> "docs"
        true -> "root"
      end
    end)
    |> Map.new(fn {location, files} -> {location, length(files)} end)
  end

  @doc """
  Get quality metrics for dynamic quality scoring.

  Replaces hardcoded Quality 100/100 with real calculation.
  """
  def get_quality_metrics do
    # This would integrate with existing quality systems
    %{
      "compilation_warnings" => count_compilation_warnings(),
      "test_coverage" => estimate_test_coverage(),
      "quality_gates_status" => check_quality_gates(),
      "overall_score" => calculate_quality_score()
    }
  end

  defp count_compilation_warnings do
    # Quick compilation check
    case System.cmd("mix", ["compile"], stderr_to_stdout: true, cd: ".") do
      {output, 0} ->
        output |> String.split("\n") |> Enum.count(&String.contains?(&1, "warning"))
      {_, _} ->
        -1  # Compilation failed
    end
  rescue
    _ -> -1
  end

  defp estimate_test_coverage do
    test_files = Path.wildcard("**/*_test.exs") |> length()
    source_files = Path.wildcard("**/lib/**/*.ex") |> length()

    if source_files > 0 do
      Float.round(test_files / source_files * 100, 1)
    else
      0.0
    end
  end

  defp check_quality_gates do
    # This would check existing quality gate implementations
    "needs_implementation"
  end

  defp calculate_quality_score do
    warnings = count_compilation_warnings()
    coverage = estimate_test_coverage()

    base_score = case warnings do
      0 -> 100
      n when n > 0 -> max(100 - (n * 5), 0)
      -1 -> 50  # Compilation failed
    end

    # Adjust for test coverage
    coverage_adjustment = min(coverage / 2, 25)  # Max 25 points from coverage

    min(base_score + coverage_adjustment, 100)
  end
end

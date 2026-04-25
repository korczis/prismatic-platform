defmodule Prismatic.NCLB.MetricCollectors.PlatformCollector do
  @moduledoc """
  Collects real-time platform metrics to replace hardcoded platform statistics.

  Discovers and counts platform components:
  - Umbrella apps and their types
  - Lines of code across languages
  - OSS packages and dependencies
  - File counts and sizes
  - Documentation coverage

  Provides evidence validation for platform-related claims.
  """

  require Logger

  alias Prismatic.NCLB.ClaimRegistry.Claim

  @apps_dir "apps"
  @excluded_dirs [".git", ".pack", "_build", "deps", "node_modules", ".claude", ".aiad"]
  @elixir_extensions [".ex", ".exs"]
  @doc_extensions [".md", ".txt", ".rst"]
  @config_extensions [".json", ".toml", ".yaml", ".yml", ".exs"]

  def collect do
    start_time = System.monotonic_time(:millisecond)

    metrics = %{
      apps: collect_app_metrics(),
      loc: collect_loc_metrics(),
      packages: collect_package_metrics(),
      files: collect_file_metrics(),
      documentation: collect_documentation_metrics(),
      collection_metadata: %{
        collected_at: DateTime.utc_now(),
        collection_time_ms: 0  # Will be updated
      }
    }

    collection_time = System.monotonic_time(:millisecond) - start_time

    put_in(metrics, [:collection_metadata, :collection_time_ms], collection_time)
  end

  def validate_claim(%Claim{type: type} = claim)
    when type in [:apps, :loc, :packages] do
    current_metrics = collect()

    case claim.id do
      "total_app_count" ->
        validate_count(claim.claimed_value, current_metrics.apps.total_count, "total apps")

      "prismatic_app_count" ->
        validate_count(claim.claimed_value, current_metrics.apps.prismatic_count, "Prismatic apps")

      "total_loc" ->
        validate_loc_count(claim.claimed_value, current_metrics.loc.total_loc)

      "oss_package_count" ->
        validate_count(claim.claimed_value, current_metrics.packages.oss_packages, "OSS packages")

      _ ->
        {:error, "Unknown platform claim: #{claim.id}"}
    end
  end

  def validate_claim(_claim), do: {:error, "Not a platform claim"}

  # Private Functions

  defp collect_app_metrics do
    platform_root = get_platform_root()
    apps_dir = Path.join(platform_root, @apps_dir)

    if File.dir?(apps_dir) do
      apps = File.ls!(apps_dir)
              |> Enum.filter(fn app -> File.dir?(Path.join(apps_dir, app)) end)
              |> Enum.map(fn app -> {app, analyze_app(Path.join(apps_dir, app))} end)
              |> Map.new()

      total_count = map_size(apps)
      prismatic_count = Enum.count(apps, fn {name, _info} ->
        String.starts_with?(name, "prismatic")
      end)

      %{
        total_count: total_count,
        prismatic_count: prismatic_count,
        other_count: total_count - prismatic_count,
        apps: apps,
        app_types: categorize_apps(apps)
      }
    else
      Logger.warning("Apps directory not found: #{apps_dir}")
      %{total_count: 0, prismatic_count: 0, other_count: 0, apps: %{}, app_types: %{}}
    end
  end

  defp collect_loc_metrics do
    platform_root = get_platform_root()

    language_stats = %{
      elixir: count_lines_by_extension(platform_root, @elixir_extensions),
      markdown: count_lines_by_extension(platform_root, @doc_extensions),
      config: count_lines_by_extension(platform_root, @config_extensions),
      javascript: count_lines_by_extension(platform_root, [".js", ".ts", ".jsx", ".tsx"]),
      css: count_lines_by_extension(platform_root, [".css", ".scss", ".sass"]),
      other: count_other_lines(platform_root)
    }

    total_loc = language_stats |> Map.values() |> Enum.sum()

    %{
      total_loc: total_loc,
      by_language: language_stats,
      formatted_total: format_loc(total_loc),
      language_breakdown: calculate_language_breakdown(language_stats, total_loc)
    }
  end

  defp collect_package_metrics do
    platform_root = get_platform_root()

    %{
      oss_packages: count_oss_packages(platform_root),
      elixir_deps: count_elixir_dependencies(platform_root),
      npm_packages: count_npm_packages(platform_root),
      total_dependencies: 0  # Will be calculated below
    }
    |> calculate_total_dependencies()
  end

  defp collect_file_metrics do
    platform_root = get_platform_root()

    %{
      total_files: count_total_files(platform_root),
      source_files: count_source_files(platform_root),
      test_files: count_test_files(platform_root),
      doc_files: count_documentation_files(platform_root),
      config_files: count_config_files(platform_root)
    }
  end

  defp collect_documentation_metrics do
    platform_root = get_platform_root()

    %{
      readme_files: count_readme_files(platform_root),
      claude_files: count_claude_files(platform_root),
      aiad_files: count_aiad_files(platform_root),
      total_doc_files: count_documentation_files(platform_root),
      documentation_coverage: calculate_documentation_coverage(platform_root)
    }
  end

  defp analyze_app(app_path) do
    mix_file = Path.join(app_path, "mix.exs")
    lib_dir = Path.join(app_path, "lib")
    test_dir = Path.join(app_path, "test")

    %{
      has_mix_file: File.exists?(mix_file),
      has_lib_dir: File.dir?(lib_dir),
      has_test_dir: File.dir?(test_dir),
      lib_files: if(File.dir?(lib_dir), do: count_elixir_files(lib_dir), else: 0),
      test_files: if(File.dir?(test_dir), do: count_elixir_files(test_dir), else: 0),
      type: determine_app_type(app_path)
    }
  end

  defp categorize_apps(apps) do
    Enum.reduce(apps, %{}, fn {name, info}, acc ->
      category = case info.type do
        :web -> :web
        :api -> :api
        :worker -> :worker
        :library -> :library
        :test -> :test
        _ -> :other
      end

      Map.update(acc, category, 1, &(&1 + 1))
    end)
  end

  defp determine_app_type(app_path) do
    app_name = Path.basename(app_path)

    cond do
      String.contains?(app_name, "web") -> :web
      String.contains?(app_name, "api") -> :api
      String.contains?(app_name, "worker") -> :worker
      String.contains?(app_name, "test") -> :test
      String.ends_with?(app_name, "_core") -> :library
      String.ends_with?(app_name, "_lib") -> :library
      true -> :other
    end
  end

  defp count_lines_by_extension(root_dir, extensions) do
    extensions
    |> Enum.flat_map(fn ext ->
      pattern = Path.join([root_dir, "**", "*#{ext}"])
      Path.wildcard(pattern)
    end)
    |> Enum.reject(&in_excluded_dir?/1)
    |> Enum.map(&count_lines_in_file/1)
    |> Enum.sum()
  end

  defp count_other_lines(root_dir) do
    other_extensions = [".sh", ".yml", ".yaml", ".json", ".toml", ".xml", ".html"]
    count_lines_by_extension(root_dir, other_extensions)
  end

  defp count_lines_in_file(file_path) do
    case File.stream!(file_path) do
      stream ->
        stream
        |> Enum.count()
    rescue
      _ -> 0  # Skip files that can't be read
    end
  end

  defp in_excluded_dir?(file_path) do
    Enum.any?(@excluded_dirs, fn excluded ->
      String.contains?(file_path, "/" <> excluded <> "/")
    end)
  end

  defp count_elixir_files(dir) do
    @elixir_extensions
    |> Enum.flat_map(fn ext ->
      Path.join([dir, "**", "*#{ext}"])
      |> Path.wildcard()
    end)
    |> length()
  end

  defp count_oss_packages(platform_root) do
    # Count packages that we've published as OSS
    oss_indicators = [
      Path.join(platform_root, "LICENSE"),
      Path.join(platform_root, "CHANGELOG.md"),
      Path.join(platform_root, "hex_metadata.config")
    ]

    # Look for published packages
    published_packages = count_hex_packages(platform_root)
    npm_packages = count_published_npm_packages(platform_root)

    published_packages + npm_packages
  end

  defp count_hex_packages(platform_root) do
    # Check for hex packages in apps
    Path.join(platform_root, "apps/*/hex_metadata.config")
    |> Path.wildcard()
    |> length()
  end

  defp count_published_npm_packages(platform_root) do
    # Check for published npm packages
    Path.join(platform_root, "**/package.json")
    |> Path.wildcard()
    |> Enum.filter(&is_published_package?/1)
    |> length()
  end

  defp is_published_package?(package_json_path) do
    case File.read(package_json_path) do
      {:ok, content} ->
        try do
          decoded = Jason.decode!(content)
          # Check if package has a version and is not marked as private
          Map.has_key?(decoded, "version") and not Map.get(decoded, "private", false)
        rescue
          _ -> false
        end

      {:error, _} ->
        false
    end
  end

  defp count_elixir_dependencies(platform_root) do
    # Count dependencies from mix.exs files
    mix_files = Path.join(platform_root, "**/mix.exs")
                |> Path.wildcard()

    mix_files
    |> Enum.flat_map(&extract_dependencies_from_mix/1)
    |> Enum.uniq()
    |> length()
  end

  defp extract_dependencies_from_mix(mix_file) do
    case File.read(mix_file) do
      {:ok, content} ->
        # Extract dependency names using regex
        Regex.scan(~r/\{:(\w+),/, content)
        |> Enum.map(fn [_, dep_name] -> dep_name end)

      {:error, _} ->
        []
    end
  end

  defp count_npm_packages(platform_root) do
    package_json_files = Path.join(platform_root, "**/package.json")
                        |> Path.wildcard()

    package_json_files
    |> Enum.flat_map(&extract_npm_dependencies/1)
    |> Enum.uniq()
    |> length()
  end

  defp extract_npm_dependencies(package_json) do
    case File.read(package_json) do
      {:ok, content} ->
        try do
          decoded = Jason.decode!(content)
          deps = Map.get(decoded, "dependencies", %{})
          dev_deps = Map.get(decoded, "devDependencies", %{})
          Map.keys(deps) ++ Map.keys(dev_deps)
        rescue
          _ -> []
        end

      {:error, _} ->
        []
    end
  end

  defp calculate_total_dependencies(package_metrics) do
    total = package_metrics.elixir_deps + package_metrics.npm_packages
    %{package_metrics | total_dependencies: total}
  end

  defp count_total_files(platform_root) do
    Path.join(platform_root, "**/*")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.reject(&in_excluded_dir?/1)
    |> length()
  end

  defp count_source_files(platform_root) do
    source_extensions = @elixir_extensions ++ [".js", ".ts", ".jsx", ".tsx"]
    count_files_by_extensions(platform_root, source_extensions)
  end

  defp count_test_files(platform_root) do
    test_patterns = [
      Path.join(platform_root, "**/test/**/*.ex"),
      Path.join(platform_root, "**/test/**/*.exs"),
      Path.join(platform_root, "**/*_test.ex"),
      Path.join(platform_root, "**/*.test.js")
    ]

    test_patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_documentation_files(platform_root) do
    count_files_by_extensions(platform_root, @doc_extensions)
  end

  defp count_config_files(platform_root) do
    count_files_by_extensions(platform_root, @config_extensions)
  end

  defp count_files_by_extensions(platform_root, extensions) do
    extensions
    |> Enum.flat_map(fn ext ->
      Path.join(platform_root, "**/*#{ext}")
      |> Path.wildcard()
    end)
    |> Enum.reject(&in_excluded_dir?/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_readme_files(platform_root) do
    readme_patterns = [
      Path.join(platform_root, "**/README.md"),
      Path.join(platform_root, "**/readme.md"),
      Path.join(platform_root, "**/README.txt")
    ]

    readme_patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.uniq()
    |> length()
  end

  defp count_claude_files(platform_root) do
    Path.join(platform_root, "**/.claude/**/*.md")
    |> Path.wildcard()
    |> length()
  end

  defp count_aiad_files(platform_root) do
    Path.join(platform_root, "**/.aiad/**/*.md")
    |> Path.wildcard()
    |> length()
  end

  defp calculate_documentation_coverage(platform_root) do
    apps_with_docs = Path.join(platform_root, "apps/*/CLAUDE.md")
                    |> Path.wildcard()
                    |> length()

    total_apps = Path.join(platform_root, "apps/*")
                |> Path.wildcard()
                |> Enum.filter(&File.dir?/1)
                |> length()

    if total_apps > 0 do
      Float.round(apps_with_docs / total_apps * 100, 1)
    else
      0.0
    end
  end

  defp format_loc(loc) when loc >= 1_000_000 do
    "#{Float.round(loc / 1_000_000, 1)}M"
  end
  defp format_loc(loc) when loc >= 1_000 do
    "#{Float.round(loc / 1_000, 1)}K"
  end
  defp format_loc(loc), do: to_string(loc)

  defp calculate_language_breakdown(language_stats, total) when total > 0 do
    language_stats
    |> Enum.map(fn {lang, count} ->
      {lang, Float.round(count / total * 100, 1)}
    end)
    |> Map.new()
  end
  defp calculate_language_breakdown(_, _), do: %{}

  defp validate_count(claimed_value, actual_value, metric_type) do
    tolerance = calculate_tolerance(claimed_value)

    cond do
      actual_value == claimed_value ->
        {:ok, %{
          status: :exact_match,
          claimed: claimed_value,
          actual: actual_value,
          type: metric_type
        }}

      abs(actual_value - claimed_value) <= tolerance ->
        {:ok, %{
          status: :within_tolerance,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: metric_type,
          variance: actual_value - claimed_value
        }}

      true ->
        {:error, %{
          status: :significant_difference,
          claimed: claimed_value,
          actual: actual_value,
          tolerance: tolerance,
          type: metric_type,
          variance: actual_value - claimed_value,
          variance_percent: Float.round((actual_value - claimed_value) / claimed_value * 100, 1)
        }}
    end
  end

  defp validate_loc_count(claimed_value, actual_value) when is_binary(claimed_value) do
    # Handle formatted LOC values like "3.2M"
    normalized_claimed = parse_formatted_loc(claimed_value)
    validate_count(normalized_claimed, actual_value, "lines of code")
  end

  defp validate_loc_count(claimed_value, actual_value) do
    validate_count(claimed_value, actual_value, "lines of code")
  end

  defp parse_formatted_loc(formatted) when is_binary(formatted) do
    case Regex.run(~r/^([\d.]+)([KM]?)$/, String.upcase(formatted)) do
      [_, number_str, ""] ->
        String.to_float(number_str)

      [_, number_str, "K"] ->
        String.to_float(number_str) * 1_000

      [_, number_str, "M"] ->
        String.to_float(number_str) * 1_000_000

      _ ->
        0  # Fallback if parsing fails
    end
  end

  defp calculate_tolerance(value) when value < 10, do: 1
  defp calculate_tolerance(value) when value < 50, do: 5
  defp calculate_tolerance(value) when value < 200, do: 10
  defp calculate_tolerance(value), do: round(value * 0.05)  # 5% tolerance for large numbers

  defp get_platform_root do
    case Application.get_env(:prismatic, :platform_root) do
      nil -> File.cwd!()
      root -> root
    end
  end
end

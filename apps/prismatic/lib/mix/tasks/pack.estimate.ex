defmodule Mix.Tasks.Pack.Estimate do
  @moduledoc """
  Estimates archive size before creating it.

  Analyzes the files that would be included and provides size estimates
  for different compression levels. Useful for planning before creating
  large archives.

  ## Usage

      mix pack.estimate
      mix pack.estimate --fast
      mix pack.estimate --full
      mix pack.estimate --focus agents

  ## Options

  Same options as `mix pack` - the estimate will reflect those choices.

  ## Output

  Shows:
  - Uncompressed size
  - Estimated compressed size
  - File count by category
  - Largest directories
  - ChatGPT/Claude compatibility assessment
  """

  use Mix.Task

  @shortdoc "Estimate archive size before creating"

  @chatgpt_limit 512 * 1024 * 1024
  @claude_limit 200 * 1024 * 1024

  @impl Mix.Task
  def run(args) do
    Mix.shell().info("\n#{IO.ANSI.cyan()}Prismatic Pack Size Estimator#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("━", 50))

    # Parse options to understand what would be included
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          fast: :boolean,
          full: :boolean,
          no_git: :boolean,
          garden: :boolean,
          mycelial: :boolean,
          osint: :boolean,
          focus: :string
        ]
      )

    mode = determine_mode(opts)
    Mix.shell().info("Mode: #{IO.ANSI.bright()}#{mode}#{IO.ANSI.reset()}\n")

    # Collect file statistics
    stats = collect_stats(opts)

    # Display results
    display_size_breakdown(stats)
    display_category_breakdown(stats)
    display_largest_dirs(stats)
    display_compatibility(stats)

    Mix.shell().info("")
  end

  defp determine_mode(opts) do
    cond do
      Map.get(opts, :fast) -> "fast (~50MB)"
      Map.get(opts, :full) -> "full (~400MB)"
      opts[:focus] -> "focused (#{opts[:focus]})"
      true -> "standard (~250MB)"
    end
  end

  defp collect_stats(opts) do
    # Define patterns based on mode
    include_patterns = build_include_patterns(opts)
    exclude_patterns = build_exclude_patterns(opts)

    # Collect all files
    files =
      include_patterns
      |> Enum.flat_map(&Path.wildcard/1)
      |> Enum.reject(fn path ->
        Enum.any?(exclude_patterns, fn pattern ->
          String.contains?(path, pattern)
        end)
      end)
      |> Enum.filter(&File.regular?/1)

    # Calculate sizes
    file_stats =
      files
      |> Enum.map(fn path ->
        stat = File.stat!(path)
        ext = Path.extname(path)
        category = categorize_file(path, ext)

        %{
          path: path,
          size: stat.size,
          ext: ext,
          category: category,
          dir: Path.dirname(path)
        }
      end)

    total_size = file_stats |> Enum.map(& &1.size) |> Enum.sum()

    # Group by category
    by_category =
      file_stats
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {cat, files} ->
        {cat, %{count: length(files), size: files |> Enum.map(& &1.size) |> Enum.sum()}}
      end)
      |> Enum.into(%{})

    # Group by directory (top level)
    by_dir =
      file_stats
      |> Enum.group_by(fn f ->
        f.dir
        |> String.split("/")
        |> Enum.take(2)
        |> Enum.join("/")
      end)
      |> Enum.map(fn {dir, files} ->
        {dir, files |> Enum.map(& &1.size) |> Enum.sum()}
      end)
      |> Enum.sort_by(fn {_dir, size} -> size end, :desc)
      |> Enum.take(10)

    %{
      total_files: length(files),
      total_size: total_size,
      estimated_compressed: estimate_compression(total_size, file_stats),
      by_category: by_category,
      by_dir: by_dir,
      opts: opts
    }
  end

  defp build_include_patterns(opts) do
    base = [
      "apps/*/lib/**/*.ex",
      "apps/*/lib/**/*.eex",
      "apps/*/lib/**/*.heex",
      "config/**/*.exs",
      "mix.exs",
      "CLAUDE.md",
      "README.md",
      ".aiad/**/*.md",
      ".claude/**/*.md"
    ]

    full_additions =
      if Map.get(opts, :full) do
        [
          "apps/*/test/**/*.exs",
          "docs/**/*",
          ".git/objects/**/*"
        ]
      else
        []
      end

    garden_additions =
      if Map.get(opts, :garden) do
        ["garden/**/*"]
      else
        []
      end

    base ++ full_additions ++ garden_additions
  end

  defp build_exclude_patterns(opts) do
    base = [
      "_build",
      "deps",
      "node_modules",
      ".elixir_ls",
      "*.beam"
    ]

    fast_exclusions =
      if Map.get(opts, :fast) do
        [".git", "docs", "test"]
      else
        []
      end

    base ++ fast_exclusions
  end

  defp categorize_file(path, ext) do
    cond do
      String.contains?(path, "test") -> :test
      String.contains?(path, ".aiad") -> :aiad
      String.contains?(path, ".claude") -> :claude
      String.contains?(path, "docs") -> :docs
      String.contains?(path, ".git") -> :git
      String.contains?(path, "garden") -> :garden
      ext in [".ex", ".exs"] -> :elixir
      ext in [".eex", ".heex"] -> :templates
      ext in [".md"] -> :markdown
      ext in [".json", ".yaml", ".yml"] -> :config
      ext in [".js", ".ts", ".css"] -> :frontend
      true -> :other
    end
  end

  defp estimate_compression(_total_size, file_stats) do
    # Different file types compress differently
    compression_ratios = %{
      elixir: 0.25,
      templates: 0.20,
      markdown: 0.30,
      config: 0.25,
      frontend: 0.30,
      git: 0.70,
      test: 0.25,
      aiad: 0.30,
      claude: 0.30,
      docs: 0.30,
      garden: 0.35,
      other: 0.50
    }

    weighted_estimate =
      file_stats
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {cat, files} ->
        size = files |> Enum.map(& &1.size) |> Enum.sum()
        ratio = Map.get(compression_ratios, cat, 0.50)
        size * ratio
      end)
      |> Enum.sum()

    round(weighted_estimate)
  end

  defp display_size_breakdown(stats) do
    Mix.shell().info("#{IO.ANSI.bright()}Size Breakdown#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("─", 40))

    Mix.shell().info("  Uncompressed:     #{format_size(stats.total_size)}")
    Mix.shell().info("  Est. Compressed:  #{format_size(stats.estimated_compressed)}")
    Mix.shell().info("  Total Files:      #{stats.total_files}")
    Mix.shell().info("")
  end

  defp display_category_breakdown(stats) do
    Mix.shell().info("#{IO.ANSI.bright()}By Category#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("─", 40))

    stats.by_category
    |> Enum.sort_by(fn {_cat, %{size: size}} -> size end, :desc)
    |> Enum.each(fn {cat, %{count: count, size: size}} ->
      cat_name = cat |> Atom.to_string() |> String.pad_trailing(12)
      size_str = format_size(size) |> String.pad_leading(10)
      Mix.shell().info("  #{cat_name} #{size_str}  (#{count} files)")
    end)

    Mix.shell().info("")
  end

  defp display_largest_dirs(stats) do
    Mix.shell().info("#{IO.ANSI.bright()}Largest Directories#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("─", 40))

    stats.by_dir
    |> Enum.take(5)
    |> Enum.each(fn {dir, size} ->
      dir_name = dir |> String.slice(0, 30) |> String.pad_trailing(32)
      size_str = format_size(size) |> String.pad_leading(10)
      Mix.shell().info("  #{dir_name} #{size_str}")
    end)

    Mix.shell().info("")
  end

  defp display_compatibility(stats) do
    Mix.shell().info("#{IO.ANSI.bright()}LLM Compatibility#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("─", 40))

    chatgpt_ok = stats.estimated_compressed < @chatgpt_limit
    claude_ok = stats.estimated_compressed < @claude_limit

    chatgpt_icon =
      if chatgpt_ok,
        do: "#{IO.ANSI.green()}✓#{IO.ANSI.reset()}",
        else: "#{IO.ANSI.red()}✗#{IO.ANSI.reset()}"

    claude_icon =
      if claude_ok,
        do: "#{IO.ANSI.green()}✓#{IO.ANSI.reset()}",
        else: "#{IO.ANSI.red()}✗#{IO.ANSI.reset()}"

    Mix.shell().info("  #{chatgpt_icon} ChatGPT (512MB limit)")
    Mix.shell().info("  #{claude_icon} Claude (200MB recommended)")

    if !chatgpt_ok do
      Mix.shell().info("")

      Mix.shell().info(
        "  #{IO.ANSI.yellow()}Tip: Use --fast or --focus to reduce size#{IO.ANSI.reset()}"
      )
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_size(bytes) when bytes < 1024 * 1024 * 1024,
    do: "#{Float.round(bytes / (1024 * 1024), 1)} MB"

  defp format_size(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
end

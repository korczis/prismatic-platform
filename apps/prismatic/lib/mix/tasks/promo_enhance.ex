defmodule Mix.Tasks.Promo.Enhance do
  @moduledoc """
  Analyze and report on promo site content quality.

  Scans all markdown files in `sites/promo/content/`, analyzes each file for
  word count, section structure, frontmatter completeness, and cross-references,
  then outputs a quality report with per-file scores and overall statistics.

  ## Usage

      mix promo.enhance                          # Full quality report
      mix promo.enhance --section agents         # Filter by section
      mix promo.enhance --section technologies   # Filter by section
      mix promo.enhance --dry-run                # Show enhancement needs without changes
      mix promo.enhance --json                   # JSON output
      mix promo.enhance --verbose                # Include per-file detail breakdown
      mix promo.enhance --threshold 70           # Custom pass threshold (default: 60)

  ## Quality Scoring Formula (100 points total)

    * **Word count** (50 points): 1500+ words = full score, proportional below
    * **Section structure** (25 points): 8+ `##` headers = full score, proportional below
    * **Frontmatter completeness** (15 points): `[extra]` block with 5+ keys = full score
    * **Cross-references** (10 points): 3+ `@/` links = full score, proportional below

  ## Output

  Formatted table showing file path, word count, section count, quality score,
  and status (PASS / NEEDS_WORK). Files scoring below the threshold (default 60)
  are marked as NEEDS_WORK.

  ## Examples

      # Show all files needing improvement in the agents section
      mix promo.enhance --section agents --dry-run

      # Export full report as JSON for CI integration
      mix promo.enhance --json > promo_quality.json
  """

  use Mix.Task

  @shortdoc "Analyze promo site content quality"

  @promo_content_path "sites/promo/content"

  @word_count_target 1500
  @word_count_max_points 50
  @section_count_target 8
  @section_max_points 25
  @frontmatter_keys_target 5
  @frontmatter_max_points 15
  @crossref_target 3
  @crossref_max_points 10
  @default_threshold 60

  @switches [
    section: :string,
    dry_run: :boolean,
    json: :boolean,
    verbose: :boolean,
    threshold: :integer
  ]

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    threshold = Keyword.get(opts, :threshold, @default_threshold)
    content_root = resolve_content_path()

    case scan_content(content_root) do
      {:ok, []} ->
        Mix.shell().info("No markdown files found in #{content_root}")

      {:ok, files} ->
        analyses =
          files
          |> filter_by_section(Map.get(opts, :section))
          |> analyze_files()

        if Map.get(opts, :json) do
          output_json(analyses, threshold)
        else
          output_table(analyses, threshold, opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to scan content: #{reason}")
        exit({:shutdown, 1})
    end
  end

  # --- File Discovery ---

  @spec resolve_content_path() :: String.t()
  defp resolve_content_path do
    Path.join(File.cwd!(), @promo_content_path)
  end

  @spec scan_content(String.t()) :: {:ok, list(String.t())} | {:error, String.t()}
  defp scan_content(root) do
    if File.dir?(root) do
      files =
        Path.join(root, "**/*.md")
        |> Path.wildcard()
        |> Enum.filter(&File.regular?/1)
        |> Enum.sort()

      {:ok, files}
    else
      {:error, "Directory not found: #{root}"}
    end
  end

  @spec filter_by_section(list(String.t()), String.t() | nil) :: list(String.t())
  defp filter_by_section(files, nil), do: files

  defp filter_by_section(files, section) do
    content_root = resolve_content_path()
    section_prefix = Path.join(content_root, section)

    Enum.filter(files, fn file ->
      String.starts_with?(file, section_prefix)
    end)
  end

  # --- Analysis ---

  @type analysis :: %{
          file: String.t(),
          relative_path: String.t(),
          word_count: non_neg_integer(),
          section_count: non_neg_integer(),
          frontmatter_extra_keys: non_neg_integer(),
          has_extra_block: boolean(),
          crossref_count: non_neg_integer(),
          score: float(),
          score_breakdown: %{
            word_count: float(),
            sections: float(),
            frontmatter: float(),
            crossrefs: float()
          }
        }

  @spec analyze_files(list(String.t())) :: list(analysis())
  defp analyze_files(files) do
    files
    |> Task.async_stream(
      &analyze_file/1,
      max_concurrency: System.schedulers_online() * 2,
      timeout: 10_000
    )
    |> Enum.flat_map(fn
      {:ok, {:ok, analysis}} -> [analysis]
      {:ok, {:error, _reason}} -> []
      {:exit, _reason} -> []
    end)
    |> Enum.sort_by(& &1.relative_path)
  end

  @spec analyze_file(String.t()) :: {:ok, analysis()} | {:error, String.t()}
  defp analyze_file(file) do
    case File.read(file) do
      {:ok, content} ->
        {frontmatter_raw, body} = split_frontmatter(content)
        word_count = count_words(body)
        section_count = count_sections(body)
        {has_extra, extra_keys} = analyze_frontmatter(frontmatter_raw)
        crossref_count = count_crossrefs(content)

        score_breakdown =
          calculate_score_breakdown(
            word_count,
            section_count,
            has_extra,
            extra_keys,
            crossref_count
          )

        total_score =
          score_breakdown.word_count + score_breakdown.sections + score_breakdown.frontmatter +
            score_breakdown.crossrefs

        content_root = resolve_content_path()
        relative = Path.relative_to(file, content_root)

        {:ok,
         %{
           file: file,
           relative_path: relative,
           word_count: word_count,
           section_count: section_count,
           frontmatter_extra_keys: extra_keys,
           has_extra_block: has_extra,
           crossref_count: crossref_count,
           score: Float.round(total_score, 1),
           score_breakdown: %{
             word_count: Float.round(score_breakdown.word_count, 1),
             sections: Float.round(score_breakdown.sections, 1),
             frontmatter: Float.round(score_breakdown.frontmatter, 1),
             crossrefs: Float.round(score_breakdown.crossrefs, 1)
           }
         }}

      {:error, reason} ->
        {:error, "Cannot read #{file}: #{inspect(reason)}"}
    end
  end

  @spec split_frontmatter(String.t()) :: {String.t(), String.t()}
  defp split_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)\z/s, content) do
      [_, frontmatter, body] -> {frontmatter, body}
      _ -> {"", content}
    end
  end

  @spec count_words(String.t()) :: non_neg_integer()
  defp count_words(text) do
    text
    |> String.replace(~r/```.*?```/s, "")
    |> String.replace(~r/`[^`]+`/, "")
    |> String.replace(~r/\[([^\]]*)\]\([^\)]*\)/, "\\1")
    |> String.replace(~r/[#*_\-\|>]/, " ")
    |> String.split(~r/\s+/, trim: true)
    |> length()
  end

  @spec count_sections(String.t()) :: non_neg_integer()
  defp count_sections(text) do
    text
    |> String.split("\n")
    |> Enum.count(fn line -> Regex.match?(~r/^##\s+/, line) end)
  end

  @spec analyze_frontmatter(String.t()) :: {boolean(), non_neg_integer()}
  defp analyze_frontmatter(frontmatter) do
    has_extra = String.contains?(frontmatter, "[extra]")

    if has_extra do
      extra_section =
        case Regex.run(~r/\[extra\]\n(.*)\z/s, frontmatter) do
          [_, section] -> section
          _ -> ""
        end

      key_count =
        extra_section
        |> String.split("\n")
        |> Enum.count(fn line ->
          trimmed = String.trim(line)

          trimmed != "" and not String.starts_with?(trimmed, "#") and
            not String.starts_with?(trimmed, "[") and String.contains?(trimmed, "=")
        end)

      {true, key_count}
    else
      {false, 0}
    end
  end

  @spec count_crossrefs(String.t()) :: non_neg_integer()
  defp count_crossrefs(content) do
    Regex.scan(~r/@\//, content) |> length()
  end

  @spec calculate_score_breakdown(
          non_neg_integer(),
          non_neg_integer(),
          boolean(),
          non_neg_integer(),
          non_neg_integer()
        ) ::
          %{word_count: float(), sections: float(), frontmatter: float(), crossrefs: float()}
  defp calculate_score_breakdown(word_count, section_count, has_extra, extra_keys, crossref_count) do
    word_score = min(word_count / @word_count_target, 1.0) * @word_count_max_points
    section_score = min(section_count / @section_count_target, 1.0) * @section_max_points

    frontmatter_score =
      if has_extra do
        min(extra_keys / @frontmatter_keys_target, 1.0) * @frontmatter_max_points
      else
        0.0
      end

    crossref_score = min(crossref_count / @crossref_target, 1.0) * @crossref_max_points

    %{
      word_count: word_score,
      sections: section_score,
      frontmatter: frontmatter_score,
      crossrefs: crossref_score
    }
  end

  # --- Output: Table ---

  @spec output_table(list(analysis()), number(), keyword()) :: :ok
  defp output_table(analyses, threshold, opts) do
    dry_run? = Keyword.get(opts, :dry_run, false)
    verbose? = Keyword.get(opts, :verbose, false)

    pass_count = Enum.count(analyses, fn a -> a.score >= threshold end)
    needs_work_count = Enum.count(analyses, fn a -> a.score < threshold end)
    total_count = length(analyses)

    Mix.shell().info("")
    Mix.shell().info("\e[1;36mPROMO CONTENT QUALITY REPORT\e[0m")
    Mix.shell().info("\e[90m#{String.duplicate("=", 96)}\e[0m")
    Mix.shell().info("")

    if dry_run? do
      Mix.shell().info("\e[33m[DRY RUN] Showing files that need enhancement\e[0m")
      Mix.shell().info("")
    end

    display_list =
      if dry_run? do
        Enum.filter(analyses, fn a -> a.score < threshold end)
      else
        analyses
      end

    print_table_header()

    Enum.each(display_list, fn analysis ->
      print_table_row(analysis, threshold)

      if verbose? do
        print_verbose_breakdown(analysis)
      end
    end)

    print_table_separator()
    Mix.shell().info("")

    output_summary(analyses, pass_count, needs_work_count, total_count, threshold)

    :ok
  end

  @spec print_table_header() :: :ok
  defp print_table_header do
    Mix.shell().info(
      "  #{pad_right("File", 48)} #{pad_left("Words", 7)} #{pad_left("Sects", 5)} #{pad_left("XRefs", 5)} #{pad_left("Score", 7)}  Status"
    )

    print_table_separator()
  end

  @spec print_table_separator() :: :ok
  defp print_table_separator do
    Mix.shell().info("  \e[90m#{String.duplicate("-", 94)}\e[0m")
  end

  @spec print_table_row(analysis(), number()) :: :ok
  defp print_table_row(analysis, threshold) do
    status = if analysis.score >= threshold, do: "\e[32mPASS\e[0m", else: "\e[31mNEEDS_WORK\e[0m"

    truncated_path = truncate_path(analysis.relative_path, 46)

    score_color =
      cond do
        analysis.score >= 80 -> "32"
        analysis.score >= threshold -> "33"
        true -> "31"
      end

    Mix.shell().info(
      "  #{pad_right(truncated_path, 48)} #{pad_left(to_string(analysis.word_count), 7)} #{pad_left(to_string(analysis.section_count), 5)} #{pad_left(to_string(analysis.crossref_count), 5)} \e[#{score_color}m#{pad_left(to_string(analysis.score), 7)}\e[0m  #{status}"
    )
  end

  @spec print_verbose_breakdown(analysis()) :: :ok
  defp print_verbose_breakdown(analysis) do
    b = analysis.score_breakdown

    Mix.shell().info(
      "  \e[90m    Words: #{b.word_count}/#{@word_count_max_points}  Sections: #{b.sections}/#{@section_max_points}  Frontmatter: #{b.frontmatter}/#{@frontmatter_max_points}  XRefs: #{b.crossrefs}/#{@crossref_max_points}\e[0m"
    )
  end

  @spec output_summary(
          list(analysis()),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          number()
        ) :: :ok
  defp output_summary(analyses, pass_count, needs_work_count, total_count, threshold) do
    avg_score =
      if total_count > 0 do
        total = Enum.reduce(analyses, 0.0, fn a, acc -> acc + a.score end)
        Float.round(total / total_count, 1)
      else
        0.0
      end

    avg_words =
      if total_count > 0 do
        total = Enum.reduce(analyses, 0, fn a, acc -> acc + a.word_count end)
        div(total, total_count)
      else
        0
      end

    total_words = Enum.reduce(analyses, 0, fn a, acc -> acc + a.word_count end)

    sections_by_dir =
      analyses
      |> Enum.group_by(fn a ->
        a.relative_path |> Path.dirname() |> Path.split() |> List.first() || "root"
      end)
      |> Enum.map(fn {section, items} ->
        section_avg =
          if length(items) > 0 do
            total = Enum.reduce(items, 0.0, fn a, acc -> acc + a.score end)
            Float.round(total / length(items), 1)
          else
            0.0
          end

        {section, length(items), section_avg}
      end)
      |> Enum.sort_by(fn {_, _, avg} -> -avg end)

    Mix.shell().info("\e[1mSUMMARY\e[0m")
    Mix.shell().info("\e[90m#{String.duplicate("-", 50)}\e[0m")
    Mix.shell().info("  Files scanned:    #{total_count}")
    Mix.shell().info("  \e[32mPASS:             #{pass_count}\e[0m")
    Mix.shell().info("  \e[31mNEEDS_WORK:       #{needs_work_count}\e[0m")

    Mix.shell().info(
      "  Pass rate:        #{if total_count > 0, do: Float.round(pass_count / total_count * 100, 1), else: 0.0}%"
    )

    Mix.shell().info("  Average score:    #{avg_score} / 100")
    Mix.shell().info("  Average words:    #{avg_words}")
    Mix.shell().info("  Total words:      #{format_number(total_words)}")
    Mix.shell().info("  Threshold:        #{threshold}")
    Mix.shell().info("")

    Mix.shell().info("\e[1mSCORES BY SECTION\e[0m")
    Mix.shell().info("\e[90m#{String.duplicate("-", 50)}\e[0m")

    Enum.each(sections_by_dir, fn {section, count, avg} ->
      section_color = if avg >= threshold, do: "32", else: "31"

      Mix.shell().info(
        "  #{pad_right(section, 24)} #{pad_left(to_string(count), 5)} files  avg \e[#{section_color}m#{avg}\e[0m"
      )
    end)

    Mix.shell().info("")

    if needs_work_count > 0 do
      worst =
        analyses
        |> Enum.sort_by(& &1.score)
        |> Enum.take(5)

      Mix.shell().info("\e[1mLOWEST SCORING FILES\e[0m")
      Mix.shell().info("\e[90m#{String.duplicate("-", 50)}\e[0m")

      Enum.each(worst, fn a ->
        Mix.shell().info("  \e[31m#{pad_left(to_string(a.score), 6)}\e[0m  #{a.relative_path}")
      end)

      Mix.shell().info("")
    end
  end

  # --- Output: JSON ---

  @spec output_json(list(analysis()), number()) :: :ok
  defp output_json(analyses, threshold) do
    pass_count = Enum.count(analyses, fn a -> a.score >= threshold end)
    needs_work_count = Enum.count(analyses, fn a -> a.score < threshold end)
    total_count = length(analyses)

    avg_score =
      if total_count > 0 do
        total = Enum.reduce(analyses, 0.0, fn a, acc -> acc + a.score end)
        Float.round(total / total_count, 1)
      else
        0.0
      end

    report = %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      threshold: threshold,
      summary: %{
        total_files: total_count,
        pass_count: pass_count,
        needs_work_count: needs_work_count,
        pass_rate:
          if(total_count > 0, do: Float.round(pass_count / total_count * 100, 1), else: 0.0),
        average_score: avg_score,
        total_words: Enum.reduce(analyses, 0, fn a, acc -> acc + a.word_count end)
      },
      files:
        Enum.map(analyses, fn a ->
          %{
            path: a.relative_path,
            word_count: a.word_count,
            section_count: a.section_count,
            crossref_count: a.crossref_count,
            frontmatter_extra_keys: a.frontmatter_extra_keys,
            has_extra_block: a.has_extra_block,
            score: a.score,
            score_breakdown: a.score_breakdown,
            status: if(a.score >= threshold, do: "PASS", else: "NEEDS_WORK")
          }
        end)
    }

    Mix.shell().info(Jason.encode!(report, pretty: true))
    :ok
  end

  # --- Helpers ---

  @spec pad_right(String.t(), non_neg_integer()) :: String.t()
  defp pad_right(str, width) do
    String.pad_trailing(str, width)
  end

  @spec pad_left(String.t(), non_neg_integer()) :: String.t()
  defp pad_left(str, width) do
    String.pad_leading(str, width)
  end

  @spec truncate_path(String.t(), non_neg_integer()) :: String.t()
  defp truncate_path(path, max_length) do
    if String.length(path) > max_length do
      "..." <> String.slice(path, (String.length(path) - max_length + 3)..-1//1)
    else
      path
    end
  end

  @spec format_number(non_neg_integer()) :: String.t()
  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n), do: to_string(n)
end

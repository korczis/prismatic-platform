defmodule Prismatic.OSINT.Enrichment.FileScanner do
  @moduledoc """
  Scans the OSINT source directory tree and creates an inventory of all sources.

  Identifies file structure: `{country}/{category}/{subcategory}/{file}.md`
  Categorizes files by completion status (stub vs complete).
  """

  require Logger

  alias Prismatic.OSINT.Enrichment.MetadataParser

  @type inventory :: %{
          files: [file_entry()],
          countries: [String.t()],
          categories: [String.t()],
          stub_count: non_neg_integer(),
          incomplete_count: non_neg_integer(),
          complete_count: non_neg_integer(),
          high_quality_count: non_neg_integer(),
          total_size_bytes: non_neg_integer(),
          scanned_at: DateTime.t()
        }

  @type file_entry :: %{
          path: String.t(),
          country: String.t(),
          category: String.t(),
          subcategory: String.t(),
          application: String.t(),
          size: non_neg_integer(),
          char_count: non_neg_integer(),
          quality: :stub | :incomplete | :complete | :high_quality,
          has_url: boolean(),
          has_api: boolean(),
          has_examples: boolean(),
          has_code: boolean()
        }

  @doc """
  Scans the base directory and returns a comprehensive inventory.

  ## Examples

      iex> FileScanner.scan("/path/to/osint/sources")
      %{
        files: [...],
        countries: ["CZ", "US", "UK", ...],
        categories: ["01-government", "02-business", ...],
        stub_count: 15000,
        complete_count: 5000,
        ...
      }
  """
  @spec scan(String.t()) :: inventory()
  def scan(base_dir) do
    Logger.info("Scanning OSINT source directory: #{base_dir}")

    start_time = System.monotonic_time(:millisecond)

    {:ok, file_list} = PrismaticCore.GitTrees.list_files(base_dir, extension: ".md")

    files =
      file_list
      |> Enum.reject(&String.contains?(&1, [".backup.md", "README.md", "STRUCTURE.md"]))
      |> Task.async_stream(&analyze_file(&1, base_dir),
        max_concurrency: 100,
        timeout: 30_000,
        ordered: false
      )
      |> Enum.reduce([], fn
        {:ok, result}, acc when is_map(result) ->
          [result | acc]

        {:error, reason}, acc ->
          Logger.warning("Failed to analyze file: #{inspect(reason)}")
          acc
      end)

    elapsed_time = System.monotonic_time(:millisecond) - start_time

    inventory = build_inventory(files, elapsed_time)

    Logger.info("""
    Scan complete in #{elapsed_time}ms:
      Total files: #{length(files)}
      Countries: #{length(inventory.countries)}
      Categories: #{length(inventory.categories)}
      Stub: #{inventory.stub_count}
      Incomplete: #{inventory.incomplete_count}
      Complete: #{inventory.complete_count}
      High Quality: #{inventory.high_quality_count}
    """)

    inventory
  end

  @doc """
  Filters inventory by quality level.
  """
  @spec filter_by_quality(inventory(), :stub | :incomplete | :complete | :high_quality) :: [
          file_entry()
        ]
  @spec filter_by_quality(term(), term()) :: term()
  def filter_by_quality(%{files: files}, quality) do
    Enum.filter(files, &(&1.quality == quality))
  end

  @doc """
  Filters inventory by country code.
  """
  @spec filter_by_country(inventory(), String.t()) :: [file_entry()]
  def filter_by_country(%{files: files}, country_code) do
    Enum.filter(files, &(&1.country == country_code))
  end

  @doc """
  Filters inventory by category.
  """
  @spec filter_by_category(inventory(), String.t()) :: [file_entry()]
  def filter_by_category(%{files: files}, category) do
    Enum.filter(files, &(&1.category == category))
  end

  # Private Functions

  defp analyze_file(file_path, base_dir) do
    with {:ok, content} <- File.read(file_path),
         {:ok, metadata} <- MetadataParser.parse_path(file_path, base_dir),
         {:ok, stats} <- File.stat(file_path) do
      char_count = String.length(content)
      quality = categorize_quality(content, char_count)

      %{
        path: file_path,
        relative_path: Path.relative_to(file_path, base_dir),
        country: metadata.country,
        category: metadata.category,
        subcategory: metadata.subcategory,
        application: metadata.application,
        size: stats.size,
        char_count: char_count,
        quality: quality,
        has_url: String.contains?(content, "http"),
        has_api: String.contains?(content, ["API", "api", "endpoint"]),
        has_examples: String.contains?(content, ["Example", "example", "```"]),
        has_code: String.contains?(content, ["```elixir", "```ex", "defmodule"]),
        line_count: count_lines(content)
      }
    else
      {:error, reason} ->
        Logger.warning("Failed to analyze #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp categorize_quality(_content, char_count) when char_count < 500, do: :stub

  defp categorize_quality(content, char_count)
       when char_count > 5000 and byte_size(content) > 0 do
    if has_all_sections?(content), do: :high_quality, else: :complete
  end

  defp categorize_quality(content, char_count)
       when char_count > 2000 and byte_size(content) > 0 do
    if has_all_sections?(content), do: :complete, else: :incomplete
  end

  defp categorize_quality(_content, _char_count), do: :incomplete

  defp has_all_sections?(content) do
    required_sections = [
      "## Overview",
      "## Access",
      "## Data Structure",
      "## Use Cases"
    ]

    Enum.all?(required_sections, &String.contains?(content, &1))
  end

  defp count_lines(content) do
    content
    |> String.split("\n")
    |> length()
  end

  defp build_inventory(files, elapsed_time) do
    countries = files |> Enum.map(& &1.country) |> Enum.uniq() |> Enum.sort()
    categories = files |> Enum.map(& &1.category) |> Enum.uniq() |> Enum.sort()

    quality_counts =
      Enum.reduce(files, %{stub: 0, incomplete: 0, complete: 0, high_quality: 0}, fn file, acc ->
        Map.update!(acc, file.quality, &(&1 + 1))
      end)

    total_size = Enum.reduce(files, 0, fn file, acc -> acc + file.size end)

    %{
      files: files,
      countries: countries,
      categories: categories,
      stub_count: quality_counts.stub,
      incomplete_count: quality_counts.incomplete,
      complete_count: quality_counts.complete,
      high_quality_count: quality_counts.high_quality,
      total_count: length(files),
      total_size_bytes: total_size,
      total_size_mb: Float.round(total_size / 1_024 / 1024, 2),
      scan_duration_ms: elapsed_time,
      scanned_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end

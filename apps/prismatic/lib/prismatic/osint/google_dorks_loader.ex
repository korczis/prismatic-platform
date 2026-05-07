defmodule Prismatic.OSINT.GoogleDorksLoader do
  @moduledoc """
  Comprehensive loader for Google Dorks from markdown files with YAML frontmatter.

  This module handles the loading of the 25,000+ Google Dorks database from
  hierarchically organized markdown files stored in data/dorks/categories/.

  Features:
  - YAML frontmatter parsing
  - Hierarchical directory traversal
  - Comprehensive validation
  - Batch processing with progress tracking
  - Error handling and logging
  - Performance optimization
  """

  require Logger
  alias Prismatic.OSINT.{GoogleDork, GoogleDorks}
  alias Prismatic.Repo

  # Get the umbrella root directory (two levels up from apps/prismatic)
  @dorks_base_path Path.join([File.cwd!(), "..", "..", "data", "dorks", "categories"])
                   |> Path.expand()
  @batch_size 100
  @supported_extensions [".md", ".markdown"]

  defstruct [
    :total_files,
    :processed_files,
    :successful_imports,
    :failed_imports,
    :skipped_files,
    :errors,
    :start_time,
    :categories_processed
  ]

  @type load_result :: %__MODULE__{
          total_files: non_neg_integer(),
          processed_files: non_neg_integer(),
          successful_imports: non_neg_integer(),
          failed_imports: non_neg_integer(),
          skipped_files: non_neg_integer(),
          errors: [map()],
          start_time: DateTime.t(),
          categories_processed: [String.t()]
        }

  @doc """
  Loads all Google Dorks from markdown files in the data/dorks/categories directory.

  Options:
  - `:force_reload` - If true, clears existing dorks before loading (default: false)
  - `:categories` - List of category names to load (default: all)
  - `:batch_size` - Number of dorks to process in each batch (default: 100)
  - `:validate` - Whether to validate each dork before importing (default: true)
  - `:dry_run` - If true, validates without importing (default: false)

  Returns `{:ok, load_result}` or `{:error, reason}`.
  """
  @spec load_all_dorks(keyword()) :: {:ok, load_result()} | {:error, term()}
  def load_all_dorks(opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    categories = Keyword.get(opts, :categories, [])
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    validate = Keyword.get(opts, :validate, true)
    dry_run = Keyword.get(opts, :dry_run, false)

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    Logger.info("Starting Google Dorks loading process", %{
      force_reload: force_reload,
      categories: categories,
      batch_size: batch_size,
      validate: validate,
      dry_run: dry_run
    })

    result = %__MODULE__{
      total_files: 0,
      processed_files: 0,
      successful_imports: 0,
      failed_imports: 0,
      skipped_files: 0,
      errors: [],
      start_time: start_time,
      categories_processed: []
    }

    with {:ok, result} <- maybe_clear_existing_dorks(result, force_reload, dry_run),
         {:ok, result} <-
           discover_and_process_files(result, categories, batch_size, validate, dry_run) do
      duration =
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), start_time, :millisecond)

      Logger.info("Google Dorks loading completed", %{
        total_files: result.total_files,
        successful_imports: result.successful_imports,
        failed_imports: result.failed_imports,
        skipped_files: result.skipped_files,
        duration_ms: duration,
        categories: result.categories_processed
      })

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Google Dorks loading failed", %{reason: reason})
        error
    end
  end

  @doc """
  Loads Google Dorks from a specific category directory.
  """
  @spec load_category(String.t(), keyword()) :: {:ok, load_result()} | {:error, term()}
  def load_category(category_name, opts \\ []) do
    opts = Keyword.put(opts, :categories, [category_name])
    load_all_dorks(opts)
  end

  @doc """
  Parses a single markdown file and extracts the Google Dork data.
  """
  @spec parse_markdown_file(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_markdown_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, frontmatter, _body} <- parse_frontmatter(content),
         {:ok, validated_data} <- validate_frontmatter(frontmatter, file_path) do
      # Add metadata about the file
      data_with_metadata =
        Map.merge(validated_data, %{
          "source_file" => file_path,
          "file_modified_at" => get_file_modified_time(file_path),
          "category_path" => extract_category_path(file_path)
        })

      {:ok, data_with_metadata}
    else
      {:error, :enoent} ->
        {:error, "File not found: #{file_path}"}

      {:error, reason} ->
        {:error, "Failed to parse #{file_path}: #{inspect(reason)}"}
    end
  end

  @doc """
  Validates that a directory structure exists and contains markdown files.
  """
  @spec validate_dorks_directory() :: {:ok, map()} | {:error, term()}
  def validate_dorks_directory do
    if File.exists?(@dorks_base_path) do
      stats = analyze_directory_structure()
      {:ok, stats}
    else
      {:error, "Dorks directory not found at #{@dorks_base_path}"}
    end
  end

  @doc """
  Returns statistics about the dorks directory structure.
  """
  @spec get_directory_stats() :: map()
  def get_directory_stats do
    if File.exists?(@dorks_base_path) do
      analyze_directory_structure()
    else
      %{
        exists: false,
        base_path: @dorks_base_path,
        total_files: 0,
        categories: [],
        structure: %{}
      }
    end
  end

  # Private functions

  defp maybe_clear_existing_dorks(result, false, _dry_run), do: {:ok, result}

  defp maybe_clear_existing_dorks(result, true, true) do
    Logger.info("Dry run: Would clear existing Google Dorks")
    {:ok, result}
  end

  defp maybe_clear_existing_dorks(result, true, false) do
    Logger.info("Clearing existing Google Dorks")

    case Repo.delete_all(GoogleDork) do
      {count, _} ->
        Logger.info("Cleared #{count} existing Google Dorks")
        {:ok, result}

      error ->
        Logger.error("Failed to clear existing dorks: #{inspect(error)}")
        {:error, "Failed to clear existing dorks"}
    end
  end

  defp discover_and_process_files(result, categories, batch_size, validate, dry_run) do
    target_dirs =
      if Enum.empty?(categories) do
        list_all_category_directories()
      else
        filter_category_directories(categories)
      end

    case target_dirs do
      [] ->
        {:error, "No category directories found"}

      dirs ->
        total_files = count_markdown_files(dirs)
        result = %{result | total_files: total_files}

        Logger.info("Found #{total_files} markdown files across #{length(dirs)} categories")

        process_directories(result, dirs, batch_size, validate, dry_run)
    end
  end

  defp process_directories(result, directories, batch_size, validate, dry_run) do
    Enum.reduce_while(directories, {:ok, result}, fn dir, {:ok, acc_result} ->
      category_name = Path.basename(dir)
      Logger.info("Processing category: #{category_name}")

      case process_category_directory(acc_result, dir, batch_size, validate, dry_run) do
        {:ok, updated_result} ->
          updated_result = %{
            updated_result
            | categories_processed: [category_name | updated_result.categories_processed]
          }

          {:cont, {:ok, updated_result}}

        {:error, reason} ->
          Logger.error("Failed to process category #{category_name}: #{reason}")
          {:halt, {:error, reason}}
      end
    end)
  end

  defp process_category_directory(result, dir_path, batch_size, validate, dry_run) do
    markdown_files = find_markdown_files(dir_path)

    # Process files in batches
    markdown_files
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce_while({:ok, result}, fn batch, {:ok, acc_result} ->
      case process_file_batch(acc_result, batch, validate, dry_run) do
        {:ok, updated_result} -> {:cont, {:ok, updated_result}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp process_file_batch(result, file_batch, validate, dry_run) do
    batch_results =
      Task.async_stream(
        file_batch,
        fn file_path ->
          process_single_file(file_path, validate, dry_run)
        end,
        max_concurrency: 4,
        timeout: 30_000
      )
      |> Enum.to_list()

    # Aggregate results
    Enum.reduce(batch_results, {:ok, result}, fn
      {:ok, {:ok, :imported}}, {:ok, acc} ->
        {:ok,
         %{
           acc
           | processed_files: acc.processed_files + 1,
             successful_imports: acc.successful_imports + 1
         }}

      {:ok, {:ok, :skipped}}, {:ok, acc} ->
        {:ok,
         %{acc | processed_files: acc.processed_files + 1, skipped_files: acc.skipped_files + 1}}

      {:ok, {:error, error}}, {:ok, acc} ->
        updated_errors = [error | acc.errors]

        {:ok,
         %{
           acc
           | processed_files: acc.processed_files + 1,
             failed_imports: acc.failed_imports + 1,
             errors: updated_errors
         }}

      {:exit, reason}, {:ok, acc} ->
        error = %{type: :task_exit, reason: reason, file: "unknown"}
        updated_errors = [error | acc.errors]

        {:ok,
         %{
           acc
           | processed_files: acc.processed_files + 1,
             failed_imports: acc.failed_imports + 1,
             errors: updated_errors
         }}

      _, {:error, _} = error ->
        error
    end)
  end

  defp process_single_file(file_path, validate, dry_run) do
    with {:ok, dork_data} <- parse_markdown_file(file_path),
         {:ok, _validated_data} <- maybe_validate_dork(dork_data, validate) do
      if dry_run do
        {:ok, :skipped}
      else
        case import_dork(dork_data) do
          {:ok, _dork} -> {:ok, :imported}
          {:error, reason} -> {:error, %{type: :import_error, reason: reason, file: file_path}}
        end
      end
    else
      {:error, reason} ->
        {:error, %{type: :parse_error, reason: reason, file: file_path}}
    end
  end

  defp maybe_validate_dork(dork_data, false), do: {:ok, dork_data}

  defp maybe_validate_dork(dork_data, true) do
    # Additional validation beyond what's in the schema
    case GoogleDork.changeset(%GoogleDork{}, normalize_dork_data(dork_data)) do
      %{valid?: true} = changeset -> {:ok, changeset.changes}
      %{valid?: false} = changeset -> {:error, "Validation failed: #{inspect(changeset.errors)}"}
    end
  end

  defp import_dork(dork_data) do
    normalized_data = normalize_dork_data(dork_data)

    # Check if dork already exists
    case GoogleDorks.get_google_dork_by_slug(GoogleDork.slug_from_name(normalized_data.name)) do
      nil ->
        GoogleDorks.create_google_dork(normalized_data)

      existing_dork ->
        # Update existing dork
        GoogleDorks.update_google_dork(existing_dork, normalized_data)
    end
  end

  defp normalize_dork_data(data) do
    %{
      id: Map.get(data, "id"),
      name: Map.get(data, "name"),
      description: Map.get(data, "description"),
      category: Map.get(data, "category"),
      query_template: Map.get(data, "query_template"),
      variables: Map.get(data, "variables", []),
      tags: Map.get(data, "tags", []),
      difficulty: Map.get(data, "difficulty"),
      use_case: Map.get(data, "use_case"),
      example_results: Map.get(data, "example_results"),
      author: Map.get(data, "author"),
      source_url: Map.get(data, "source_url"),
      popularity_score: Map.get(data, "popularity_score", 0),
      metadata: extract_metadata(data)
    }
  end

  defp extract_metadata(data) do
    # Extract additional metadata not covered by main schema
    metadata_keys = [
      "risk_level",
      "legal_status",
      "effectiveness",
      "false_positive_rate",
      "intelligence_value",
      "data_sensitivity",
      "collection_method",
      "attribution_risk",
      "qa_status",
      "version",
      "created_date",
      "last_updated",
      "category_path",
      "source_file"
    ]

    Enum.reduce(metadata_keys, %{}, fn key, acc ->
      case Map.get(data, key) do
        nil -> acc
        value -> Map.put(acc, key, value)
      end
    end)
  end

  defp parse_frontmatter(content) do
    case String.split(content, ~r/^---\s*$/m, parts: 3) do
      ["", frontmatter_yaml, body] ->
        case YamlElixir.read_from_string(frontmatter_yaml) do
          {:ok, frontmatter} -> {:ok, frontmatter, body}
          {:error, reason} -> {:error, "YAML parsing failed: #{inspect(reason)}"}
        end

      [frontmatter_yaml, body] ->
        # Handle case where content doesn't start with ---
        case YamlElixir.read_from_string(frontmatter_yaml) do
          {:ok, frontmatter} -> {:ok, frontmatter, body}
          {:error, _} -> {:error, "No valid frontmatter found"}
        end

      _ ->
        {:error, "Invalid frontmatter format"}
    end
  end

  defp validate_frontmatter(frontmatter, file_path) do
    required_fields = ["name", "query_template"]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        case Map.get(frontmatter, field) do
          nil -> true
          "" -> true
          _ -> false
        end
      end)

    if Enum.empty?(missing_fields) do
      {:ok, frontmatter}
    else
      {:error, "Missing required fields in #{file_path}: #{Enum.join(missing_fields, ", ")}"}
    end
  end

  defp list_all_category_directories do
    if File.exists?(@dorks_base_path) do
      case System.cmd("git", ["ls-tree", "--name-only", "-d", "HEAD", "--", @dorks_base_path]) do
        {output, 0} ->
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&Path.expand/1)

        {_output, _code} ->
          []
      end
    else
      []
    end
  end

  defp filter_category_directories(categories) do
    list_all_category_directories()
    |> Enum.filter(fn dir ->
      dir_name = Path.basename(dir)
      dir_name in categories
    end)
  end

  defp find_markdown_files(directory) do
    {:ok, files} = PrismaticCore.GitTrees.list_files(directory)

    files
    |> Enum.filter(fn file ->
      File.regular?(file) and Path.extname(file) in @supported_extensions
    end)
  end

  defp count_markdown_files(directories) do
    Enum.reduce(directories, 0, fn dir, acc ->
      acc + length(find_markdown_files(dir))
    end)
  end

  defp analyze_directory_structure do
    if File.exists?(@dorks_base_path) do
      categories = list_all_category_directories()

      structure =
        Enum.reduce(categories, %{}, fn category_dir, acc ->
          category_name = Path.basename(category_dir)
          files = find_markdown_files(category_dir)

          subcategories = analyze_subcategories(category_dir)

          Map.put(acc, category_name, %{
            path: category_dir,
            files: length(files),
            subcategories: subcategories
          })
        end)

      total_files =
        structure
        |> Map.values()
        |> Enum.reduce(0, fn %{files: count}, acc -> acc + count end)

      %{
        exists: true,
        base_path: @dorks_base_path,
        total_files: total_files,
        categories: Map.keys(structure),
        structure: structure
      }
    else
      %{exists: false}
    end
  end

  defp analyze_subcategories(category_dir) do
    case System.cmd("git", ["ls-tree", "--name-only", "-d", "HEAD", "--", category_dir]) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.reduce(%{}, fn item_path, acc ->
          item = Path.basename(item_path)
          files = find_markdown_files(item_path)
          Map.put(acc, item, %{files: length(files), path: item_path})
        end)

      {_output, _code} ->
        %{}
    end
  end

  defp extract_category_path(file_path) do
    @dorks_base_path
    |> Path.relative_to(file_path)
    |> Path.dirname()
    |> String.replace("../", "")
  end

  defp get_file_modified_time(file_path) do
    case File.stat(file_path) do
      {:ok, %{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> DateTime.from_naive!("Etc/UTC")

      {:error, _} ->
        DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end
end

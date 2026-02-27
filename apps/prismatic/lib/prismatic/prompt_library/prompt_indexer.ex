defmodule Prismatic.PromptLibrary.PromptIndexer do
  @moduledoc """
  Indexes prompt library files from priv/prompts into Meilisearch.

  Parses TOML-frontmatter markdown files from `apps/prismatic/priv/prompts/`
  and provides full-text search, filtering, and retrieval via Meilisearch.

  ## Architecture

  ```
  apps/prismatic/priv/prompts/{category}/{slug}.md (TOML frontmatter)
      |
  PromptIndexer.load_all_prompts/1 (parse + batch index)
      |
  Meilisearch Index: "prompt_library"
      |
  PromptLibraryContext (read API for LiveView)
  ```
  """

  require Logger

  @index_name "prompt_library"
  @batch_size 100

  @doc """
  Loads all prompt files from the prompts directory into Meilisearch.

  Parses TOML-frontmatter markdown files, maps them to documents,
  and batch-indexes into the `prompt_library` Meilisearch index.

  ## Options

  - `:force_reload` - Reload even if index already has documents (default: false)
  - `:prompts_dir` - Override prompts directory path
  """
  @spec load_all_prompts(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all_prompts(opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    prompts_dir = Keyword.get(opts, :prompts_dir, default_prompts_dir())
    start_time = System.monotonic_time()

    with {:ok, adapter} <- get_adapter(),
         :ok <- maybe_skip_if_loaded(adapter, force_reload),
         {:ok, prompts} <- parse_prompts_directory(prompts_dir),
         {:ok, stats} <- index_prompts(adapter, prompts) do
      duration =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      result = %{
        total_parsed: length(prompts),
        indexed: stats.indexed,
        failed: stats.failed,
        duration_ms: duration
      }

      Logger.info(
        "[PromptLibrary] Indexed #{stats.indexed}/#{length(prompts)} prompts in #{duration}ms"
      )

      {:ok, result}
    else
      {:skip, count} ->
        Logger.info("[PromptLibrary] Index already has #{count} prompts, skipping reload")
        {:ok, %{total_parsed: 0, indexed: 0, failed: 0, duration_ms: 0, skipped: true}}

      {:error, reason} = error ->
        Logger.error("[PromptLibrary] Failed to load prompts: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Searches prompts using Meilisearch full-text search.

  ## Options

  - `:limit` - Maximum results (default: 100)
  - `:offset` - Offset for pagination (default: 0)
  - `:filters` - List of `{field, value}` filter tuples
  """
  @spec search(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)
    filters = Keyword.get(opts, :filters, [])

    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.query(adapter, {:search, query},
        limit: limit,
        offset: offset,
        filters: filters
      )
    end
  end

  @doc """
  Lists all prompts with optional filtering.

  ## Options

  - `:category` - Filter by category
  - `:prompt_type` - Filter by prompt type
  - `:provider` - Filter by AI provider
  - `:complexity` - Filter by complexity level
  - `:limit` - Maximum results (default: 1000)
  """
  @spec list_all(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_all(opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)
    category = Keyword.get(opts, :category)
    prompt_type = Keyword.get(opts, :prompt_type)
    provider = Keyword.get(opts, :provider)
    complexity = Keyword.get(opts, :complexity)

    filters =
      []
      |> maybe_add_filter("category", category)
      |> maybe_add_filter("prompt_type", prompt_type)
      |> maybe_add_filter("provider", provider)
      |> maybe_add_filter("complexity", complexity)

    with {:ok, adapter} <- get_adapter() do
      if filters == [] do
        PrismaticStorageMeilisearch.query(adapter, :all, limit: limit)
      else
        PrismaticStorageMeilisearch.query(adapter, {:filter, filters}, limit: limit)
      end
    end
  end

  @doc """
  Gets a single prompt by its slug/id.
  """
  @spec get_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_by_slug(slug) when is_binary(slug) do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.get(adapter, slug)
    end
  end

  @doc """
  Returns the total count of indexed prompts.
  """
  @spec count() :: {:ok, non_neg_integer()} | {:error, term()}
  def count do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.count(adapter, :all)
    end
  end

  @doc """
  Returns the default prompts directory path, release-safe.
  """
  @spec default_prompts_dir() :: String.t()
  def default_prompts_dir do
    Application.app_dir(:prismatic, "priv/prompts")
  end

  # ---------------------------------------------------------------------------
  # Adapter Management
  # ---------------------------------------------------------------------------

  @spec get_adapter() :: {:ok, PrismaticStorageMeilisearch.t()} | {:error, term()}
  defp get_adapter do
    config = Application.get_env(:prismatic, :meilisearch, [])

    adapter =
      PrismaticStorageMeilisearch.new(
        host: Keyword.get(config, :host, "http://localhost:7700"),
        api_key: Keyword.get(config, :api_key),
        index_name: @index_name,
        primary_key: "id",
        searchable_attributes: [
          "title",
          "description",
          "content",
          "tags",
          "category",
          "variables"
        ],
        filterable_attributes: [
          "category",
          "prompt_type",
          "complexity",
          "provider",
          "source",
          "stability"
        ],
        sortable_attributes: ["title", "weight", "date_updated", "token_estimate"]
      )

    {:ok, adapter}
  end

  @spec maybe_skip_if_loaded(PrismaticStorageMeilisearch.t(), boolean()) ::
          :ok | {:skip, non_neg_integer()}
  defp maybe_skip_if_loaded(_adapter, true), do: :ok

  defp maybe_skip_if_loaded(adapter, false) do
    case PrismaticStorageMeilisearch.count(adapter, :all) do
      {:ok, count} when count > 50 -> {:skip, count}
      _ -> :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Parsing
  # ---------------------------------------------------------------------------

  @spec parse_prompts_directory(String.t()) :: {:ok, [map()]} | {:error, term()}
  defp parse_prompts_directory(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        prompts =
          entries
          |> Enum.flat_map(fn entry ->
            full_path = Path.join(dir, entry)

            cond do
              File.dir?(full_path) ->
                parse_category_dir(full_path, entry)

              String.ends_with?(entry, ".md") and entry != "_index.md" ->
                case parse_prompt_file(full_path, "general") do
                  {:ok, prompt} -> [prompt]
                  _ -> []
                end

              true ->
                []
            end
          end)

        {:ok, prompts}

      {:error, :enoent} ->
        Logger.warning("[PromptLibrary] Directory #{dir} not found")
        {:ok, []}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  @spec parse_category_dir(String.t(), String.t()) :: [map()]
  defp parse_category_dir(dir, category) do
    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)
        |> Enum.map(fn f -> parse_prompt_file(Path.join(dir, f), category) end)
        |> Enum.filter(fn
          {:ok, _} -> true
          _ -> false
        end)
        |> Enum.map(fn {:ok, prompt} -> prompt end)

      {:error, _} ->
        []
    end
  end

  @spec parse_prompt_file(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_prompt_file(file_path, default_category) do
    with {:ok, content} <- File.read(file_path),
         {:ok, {frontmatter_str, markdown}} <- split_toml_frontmatter(content),
         {:ok, frontmatter} <- parse_toml(frontmatter_str) do
      slug = file_path |> Path.basename() |> Path.rootname(".md")
      extra = Map.get(frontmatter, "extra", %{})

      prompt = %{
        "id" => slug,
        "title" => Map.get(frontmatter, "title", humanize_slug(slug)),
        "description" => Map.get(extra, "description", Map.get(frontmatter, "description", "")),
        "content" => String.trim(markdown),
        "category" => Map.get(extra, "category", default_category),
        "prompt_type" => Map.get(extra, "prompt_type", "template"),
        "tags" => Map.get(extra, "tags", []),
        "source" => Map.get(extra, "source", "platform"),
        "source_file" => Map.get(extra, "source_file", ""),
        "provider" => Map.get(extra, "provider", "any"),
        "variables" => Map.get(extra, "variables", extract_variables(markdown)),
        "complexity" => normalize_complexity(Map.get(extra, "complexity", "intermediate")),
        "stability" => Map.get(extra, "stability", "stable"),
        "token_estimate" => Map.get(extra, "token_estimate", estimate_tokens(markdown)),
        "use_cases" => Map.get(extra, "use_cases", []),
        "related_prompts" => Map.get(extra, "related_prompts", []),
        "weight" => Map.get(frontmatter, "weight", 50),
        "output_type" => Map.get(extra, "output_type", "object"),
        "output_properties" => Map.get(extra, "output_properties", %{}),
        "date_created" => Map.get(extra, "date_created", ""),
        "date_updated" => Map.get(extra, "date_updated", ""),
        "content_length" => String.length(String.trim(markdown)),
        "indexed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      {:ok, prompt}
    else
      {:error, reason} ->
        Logger.warning("[PromptLibrary] Failed to parse #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # TOML Frontmatter Parsing
  # ---------------------------------------------------------------------------

  @spec split_toml_frontmatter(String.t()) :: {:ok, {String.t(), String.t()}} | {:error, term()}
  defp split_toml_frontmatter(content) do
    case String.split(content, ~r/^\+\+\+\s*$/m, parts: 3) do
      ["", frontmatter, markdown] ->
        {:ok, {String.trim(frontmatter), String.trim(markdown)}}

      [_no_frontmatter] ->
        {:ok, {"", String.trim(content)}}

      _ ->
        {:error, :invalid_toml_frontmatter}
    end
  end

  @spec parse_toml(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_toml(""), do: {:ok, %{}}

  defp parse_toml(toml_str) do
    try do
      result =
        toml_str
        |> String.split("\n")
        |> Enum.reduce({%{}, nil}, fn line, {acc, current_section} ->
          line = String.trim(line)
          parse_toml_line(line, acc, current_section)
        end)
        |> elem(0)

      {:ok, result}
    rescue
      e -> {:error, {:toml_parse_error, Exception.message(e)}}
    end
  end

  defp parse_toml_line("", acc, section), do: {acc, section}
  defp parse_toml_line("#" <> _rest, acc, section), do: {acc, section}

  defp parse_toml_line("[" <> rest, acc, _section) do
    section_name = rest |> String.trim_trailing("]") |> String.trim()
    acc = Map.put_new(acc, section_name, %{})
    {acc, section_name}
  end

  defp parse_toml_line(line, acc, section) do
    case String.split(line, "=", parts: 2) do
      [key, value] ->
        key = String.trim(key)
        value = String.trim(value) |> parse_toml_value()

        if section do
          section_map = Map.get(acc, section, %{})
          {Map.put(acc, section, Map.put(section_map, key, value)), section}
        else
          {Map.put(acc, key, value), section}
        end

      _ ->
        {acc, section}
    end
  end

  defp parse_toml_value("true"), do: true
  defp parse_toml_value("false"), do: false

  defp parse_toml_value("\"" <> _ = str) do
    str |> String.trim("\"")
  end

  defp parse_toml_value("[" <> _ = str) do
    str
    |> String.trim("[")
    |> String.trim("]")
    |> String.split(",")
    |> Enum.map(fn item ->
      item |> String.trim() |> String.trim("\"")
    end)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_toml_value(str) do
    case Integer.parse(str) do
      {int, ""} -> int
      _ -> str
    end
  end

  # ---------------------------------------------------------------------------
  # Indexing
  # ---------------------------------------------------------------------------

  @spec index_prompts(PrismaticStorageMeilisearch.t(), [map()]) :: {:ok, map()} | {:error, term()}
  defp index_prompts(adapter, prompts) do
    total = length(prompts)

    stats =
      prompts
      |> Enum.chunk_every(@batch_size)
      |> Enum.with_index(1)
      |> Enum.reduce(%{indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
        case index_batch(adapter, batch) do
          :ok ->
            indexed = acc.indexed + length(batch)
            progress = Float.round(indexed / total * 100, 1)

            Logger.info(
              "[PromptLibrary] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num}"
            )

            %{acc | indexed: indexed}

          {:error, reason} ->
            Logger.error("[PromptLibrary] Batch #{batch_num} failed: #{inspect(reason)}")
            %{acc | failed: acc.failed + length(batch)}
        end
      end)

    {:ok, stats}
  end

  @spec index_batch(PrismaticStorageMeilisearch.t(), [map()]) :: :ok | {:error, term()}
  defp index_batch(adapter, batch) do
    results =
      Enum.map(batch, fn prompt ->
        PrismaticStorageMeilisearch.put(adapter, prompt["id"], prompt)
      end)

    if Enum.all?(results, &(&1 == :ok)) do
      :ok
    else
      failures = Enum.count(results, &(&1 != :ok))
      {:error, {:partial_failure, failures}}
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp maybe_add_filter(filters, _field, nil), do: filters
  defp maybe_add_filter(filters, _field, ""), do: filters
  defp maybe_add_filter(filters, field, value), do: [{field, value} | filters]

  @spec extract_variables(String.t()) :: [String.t()]
  defp extract_variables(content) do
    ~r/\{\{(\w+)\}\}/
    |> Regex.scan(content)
    |> Enum.map(fn [_, var] -> var end)
    |> Enum.uniq()
  end

  @spec estimate_tokens(String.t()) :: non_neg_integer()
  defp estimate_tokens(content) do
    # Rough estimate: ~4 characters per token
    div(String.length(content), 4)
  end

  @spec humanize_slug(String.t()) :: String.t()
  defp humanize_slug(slug) do
    slug
    |> String.replace(~r/[_-]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp normalize_complexity("basic"), do: "beginner"
  defp normalize_complexity("beginner"), do: "beginner"
  defp normalize_complexity("intermediate"), do: "intermediate"
  defp normalize_complexity("advanced"), do: "advanced"
  defp normalize_complexity("expert"), do: "expert"
  defp normalize_complexity("high"), do: "advanced"
  defp normalize_complexity("low"), do: "beginner"
  defp normalize_complexity(_), do: "intermediate"
end

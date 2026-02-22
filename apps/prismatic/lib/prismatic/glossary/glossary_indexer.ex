defmodule Prismatic.Glossary.GlossaryIndexer do
  @moduledoc """
  Indexes glossary terms from promo site markdown files into Meilisearch.

  Parses 600+ TOML-frontmatter glossary files from `sites/promo/content/glossary/`
  and provides full-text search, filtering, and retrieval via Meilisearch.

  ## Architecture

  ```
  sites/promo/content/glossary/*.md (TOML frontmatter)
      |
  GlossaryIndexer.load_all_terms/1 (parse + batch index)
      |
  Meilisearch Index: "glossary_terms"
      |
  GlossaryContext (read API for LiveView)
  ```
  """

  require Logger

  @glossary_dir "sites/promo/content/glossary"
  @index_name "glossary_terms"
  @batch_size 100

  @doc """
  Loads all glossary terms from the promo site into Meilisearch.

  Parses TOML-frontmatter markdown files, maps them to documents,
  and batch-indexes into the `glossary_terms` Meilisearch index.

  ## Options

  - `:force_reload` - Reload even if index already has documents (default: false)
  - `:glossary_dir` - Override glossary directory path
  """
  @spec load_all_terms(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all_terms(opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    glossary_dir = Keyword.get(opts, :glossary_dir, @glossary_dir)
    start_time = System.monotonic_time()

    with {:ok, adapter} <- get_adapter(),
         :ok <- maybe_skip_if_loaded(adapter, force_reload),
         {:ok, terms} <- parse_glossary_directory(glossary_dir),
         {:ok, stats} <- index_terms(adapter, terms) do
      duration =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      result = %{
        total_parsed: length(terms),
        indexed: stats.indexed,
        failed: stats.failed,
        duration_ms: duration
      }

      Logger.info(
        "[Glossary] Indexed #{stats.indexed}/#{length(terms)} terms in #{duration}ms"
      )

      {:ok, result}
    else
      {:skip, count} ->
        Logger.info("[Glossary] Index already has #{count} terms, skipping reload")
        {:ok, %{total_parsed: 0, indexed: 0, failed: 0, duration_ms: 0, skipped: true}}

      {:error, reason} = error ->
        Logger.error("[Glossary] Failed to load terms: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Searches glossary terms using Meilisearch full-text search.

  Returns a list of term maps matching the query with optional filtering.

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
  Lists all glossary terms with optional filtering.

  ## Options

  - `:domain` - Filter by domain
  - `:complexity` - Filter by complexity level
  - `:limit` - Maximum results (default: 1000)
  """
  @spec list_all(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_all(opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)
    domain = Keyword.get(opts, :domain)
    complexity = Keyword.get(opts, :complexity)

    filters =
      []
      |> maybe_add_filter("domain", domain)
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
  Gets a single glossary term by its slug/id.
  """
  @spec get_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_by_slug(slug) when is_binary(slug) do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.get(adapter, slug)
    end
  end

  @doc """
  Returns the total count of indexed glossary terms.
  """
  @spec count() :: {:ok, non_neg_integer()} | {:error, term()}
  def count do
    with {:ok, adapter} <- get_adapter() do
      PrismaticStorageMeilisearch.count(adapter, :all)
    end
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
          "category"
        ],
        filterable_attributes: [
          "category",
          "complexity",
          "domain",
          "stability",
          "beam_related",
          "security_relevant"
        ],
        sortable_attributes: ["title", "weight", "date_updated"]
      )

    {:ok, adapter}
  end

  @spec maybe_skip_if_loaded(PrismaticStorageMeilisearch.t(), boolean()) ::
          :ok | {:skip, non_neg_integer()}
  defp maybe_skip_if_loaded(_adapter, true), do: :ok

  defp maybe_skip_if_loaded(adapter, false) do
    case PrismaticStorageMeilisearch.count(adapter, :all) do
      {:ok, count} when count > 100 -> {:skip, count}
      _ -> :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Parsing
  # ---------------------------------------------------------------------------

  @spec parse_glossary_directory(String.t()) :: {:ok, [map()]} | {:error, term()}
  defp parse_glossary_directory(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        terms =
          files
          |> Enum.filter(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)
          |> Enum.map(fn f -> parse_glossary_file(Path.join(dir, f)) end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, term} -> term end)

        {:ok, terms}

      {:error, :enoent} ->
        Logger.warning("[Glossary] Directory #{dir} not found")
        {:ok, []}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  @spec parse_glossary_file(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_glossary_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, {frontmatter_str, markdown}} <- split_toml_frontmatter(content),
         {:ok, frontmatter} <- parse_toml(frontmatter_str) do
      slug = file_path |> Path.basename() |> Path.rootname(".md")
      extra = Map.get(frontmatter, "extra", %{})

      term = %{
        "id" => slug,
        "title" => Map.get(frontmatter, "title", slug),
        "description" => Map.get(extra, "description", ""),
        "content" => String.trim(markdown),
        "category" => Map.get(extra, "category", "general"),
        "domain" => Map.get(extra, "domain", Map.get(extra, "category", "general")),
        "complexity" => normalize_complexity(Map.get(extra, "complexity", Map.get(extra, "difficulty", "intermediate"))),
        "stability" => Map.get(extra, "stability", "stable"),
        "tags" => Map.get(extra, "tags", []),
        "related_terms" => Map.get(extra, "related_terms", []),
        "weight" => Map.get(frontmatter, "weight", 50),
        "date_created" => Map.get(extra, "date_created", ""),
        "date_updated" => Map.get(extra, "date_updated", ""),
        "beam_related" => Map.get(extra, "beam_related", false),
        "security_relevant" => Map.get(extra, "security_relevant", false),
        "content_length" => String.length(String.trim(markdown)),
        "indexed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      {:ok, term}
    else
      {:error, reason} ->
        Logger.warning("[Glossary] Failed to parse #{file_path}: #{inspect(reason)}")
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

  @spec index_terms(PrismaticStorageMeilisearch.t(), [map()]) :: {:ok, map()} | {:error, term()}
  defp index_terms(adapter, terms) do
    total = length(terms)

    stats =
      terms
      |> Enum.chunk_every(@batch_size)
      |> Enum.with_index(1)
      |> Enum.reduce(%{indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
        case index_batch(adapter, batch) do
          :ok ->
            indexed = acc.indexed + length(batch)
            progress = Float.round(indexed / total * 100, 1)
            Logger.info("[Glossary] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num}")
            %{acc | indexed: indexed}

          {:error, reason} ->
            Logger.error("[Glossary] Batch #{batch_num} failed: #{inspect(reason)}")
            %{acc | failed: acc.failed + length(batch)}
        end
      end)

    {:ok, stats}
  end

  @spec index_batch(PrismaticStorageMeilisearch.t(), [map()]) :: :ok | {:error, term()}
  defp index_batch(adapter, batch) do
    results =
      Enum.map(batch, fn term ->
        PrismaticStorageMeilisearch.put(adapter, term["id"], term)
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

  defp normalize_complexity("basic"), do: "beginner"
  defp normalize_complexity("beginner"), do: "beginner"
  defp normalize_complexity("intermediate"), do: "intermediate"
  defp normalize_complexity("advanced"), do: "advanced"
  defp normalize_complexity("expert"), do: "expert"
  defp normalize_complexity("high"), do: "advanced"
  defp normalize_complexity("low"), do: "beginner"
  defp normalize_complexity(_), do: "intermediate"
end

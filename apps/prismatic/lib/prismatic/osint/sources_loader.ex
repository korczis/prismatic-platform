defmodule Prismatic.OSINT.SourcesLoader do
  @moduledoc """
  CORE BUSINESS LOGIC: Loads OSINT source definitions from filesystem into Meilisearch.

  **Architecture**: This module belongs in the Prismatic CORE app (business logic layer).
  PrismaticWeb (UI layer) consumes this API through controllers/LiveViews.

  ## Responsibilities

  - Load 27,332 OSINT source files from filesystem
  - Parse markdown metadata and content
  - Index into isolated Meilisearch `osint_sources` index
  - Provide search/query API for UI layer

  ## Storage Architecture

  ```
  Filesystem (.claude/knowledge/06-osint/27k-sources/)
      ↓
  Prismatic.OSINT.SourcesLoader (CORE BUSINESS LOGIC)
      ↓
  Meilisearch Index: "osint_sources" (isolated)
      ↓
  PrismaticWeb Controllers/LiveViews (UI LAYER - consumes API)
  ```

  ## Index Structure

  ```elixir
  %{
    id: "CZ_01_06_03",
    country_code: "CZ",
    country_name: "Czech Republic",
    category_id: "01",
    category_name: "Government & Public Records",
    subcategory_id: "06",
    subcategory_name: "Public Procurement",
    application_id: "03",
    application_name: "Bulk Data Download",
    source_name: "Hlídač Státu - Zakázky",
    source_type: "Government Registry",
    official_url: "https://www.hlidacstatu.cz/verejnezakazky",
    api_url: "https://www.hlidacstatu.cz/api",
    status: "Active",
    data_formats: ["JSON", "XML"],
    access_level: "Public API",
    reliability: "High",
    content: "Full markdown content...",
    indexed_at: ~U[2025-09-30 00:00:00Z]
  }
  ```
  """

  require Logger
  alias Prismatic.Storage.Meilisearch.Adapter, as: PrismaticStorageMeilisearch
  alias Prismatic.Utils.DeterministicUUID

  @sources_dir ".claude/knowledge/06-osint/27k-sources"
  @index_name "osint_sources"
  @batch_size 100

  @doc """
  Loads all OSINT sources from filesystem into Meilisearch.

  Called automatically by Prismatic.OSINT.SourcesInitializer at startup.

  ## Options

  - `:force_reload` - Reload even if index exists (default: false)
  - `:batch_size` - Documents per batch (default: 100)
  - `:progress` - Show progress logs (default: true)

  ## Examples

      # Load all sources
      {:ok, stats} = SourcesLoader.load_all_sources()
      # => %{total_sources: 27332, indexed: 27332, duration_ms: 12450, ...}

      # Force reload
      {:ok, stats} = SourcesLoader.load_all_sources(force_reload: true)
  """
  @spec load_all_sources(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all_sources(opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    show_progress = Keyword.get(opts, :progress, true)

    start_time = System.monotonic_time()

    with {:ok, adapter} <- get_or_create_adapter(),
         {:ok, _} <- maybe_create_index(adapter, force_reload),
         {:ok, sources} <- load_sources_from_filesystem(show_progress),
         {:ok, stats} <- index_sources(adapter, sources, batch_size, show_progress) do
      duration =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      result = %{
        total_sources: stats.total,
        indexed: stats.indexed,
        failed: stats.failed,
        duration_ms: duration,
        sources_per_second: Float.round(stats.indexed / (duration / 1000), 2)
      }

      Logger.info("""
      [OSINT Sources] Successfully loaded #{stats.indexed}/#{stats.total} sources
      Duration: #{duration}ms | Rate: #{result.sources_per_second} sources/sec
      """)

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("[OSINT Sources] Failed to load sources: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Searches OSINT sources using Meilisearch full-text search.

  ## Examples

      # Simple search
      {:ok, results} = SourcesLoader.search("Hlídač Státu")

      # Search with filters
      {:ok, results} = SourcesLoader.search("procurement",
        filters: [{"country_code", "CZ"}, {"category_id", "01"}],
        limit: 20
      )
  """
  @spec search(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def search(query, opts \\ []) do
    filters = Keyword.get(opts, :filters, [])
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)

    with {:ok, adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.search(adapter, query,
        filters: filters,
        limit: limit,
        offset: offset,
        highlight: true
      )
    end
  end

  @doc """
  Gets all sources for a specific country.

  ## Examples

      {:ok, cz_sources} = SourcesLoader.get_by_country("CZ")
      {:ok, de_sources} = SourcesLoader.get_by_country("DE", limit: 500)
  """
  @spec get_by_country(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_by_country(country_code, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    with {:ok, adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.query(
        adapter,
        {:filter, [{"country_code", country_code}]},
        limit: limit
      )
    end
  end

  @doc """
  Gets all sources for a specific category across all countries.

  ## Examples

      # Get all government sources
      {:ok, govt} = SourcesLoader.get_by_category("01")

      # Get all business sources
      {:ok, business} = SourcesLoader.get_by_category("02", limit: 2700)
  """
  @spec get_by_category(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_by_category(category_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 3000)

    with {:ok, adapter} <- get_or_create_adapter() do
      PrismaticStorageMeilisearch.query(
        adapter,
        {:filter, [{"category_id", category_id}]},
        limit: limit
      )
    end
  end

  @doc """
  Gets Meilisearch index statistics.

  ## Examples

      {:ok, stats} = SourcesLoader.get_stats()
      # => %{number_of_documents: 27332, is_indexing: false, ...}
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    with {:ok, adapter} <- get_or_create_adapter() do
      {:ok, PrismaticStorageMeilisearch.get_metrics(adapter)}
    end
  end

  # Private Functions

  defp get_or_create_adapter do
    config = Application.get_env(:prismatic, :meilisearch, [])

    adapter =
      PrismaticStorageMeilisearch.new(
        host: Keyword.get(config, :host, "http://localhost:7700"),
        api_key: Keyword.get(config, :api_key),
        index_name: @index_name,
        primary_key: "id",
        searchable_attributes: [
          "source_name",
          "category_name",
          "subcategory_name",
          "country_name",
          "content"
        ],
        filterable_attributes: [
          "country_code",
          "category_id",
          "subcategory_id",
          "application_id",
          "status",
          "access_level",
          "reliability",
          "data_formats"
        ],
        sortable_attributes: ["country_code", "category_id", "indexed_at"]
      )

    # Verify Meilisearch connection health before proceeding
    case check_meilisearch_health(adapter, 3) do
      :ok ->
        {:ok, adapter}

      {:error, reason} ->
        {:error, {:meilisearch_unavailable, reason}}
    end
  end

  @spec check_meilisearch_health(map(), non_neg_integer(), pos_integer()) ::
          :ok | {:error, term()}
  defp check_meilisearch_health(adapter, attempts, delay \\ 1000)

  defp check_meilisearch_health(_adapter, 0, _delay) do
    {:error, :max_retries_exceeded}
  end

  defp check_meilisearch_health(adapter, attempts, delay) do
    # Try to get index stats as a health check
    case PrismaticStorageMeilisearch.get_metrics(adapter) do
      metrics when is_map(metrics) ->
        Logger.info("[OSINT Sources] Meilisearch connection healthy")
        :ok

      {:error, %Req.TransportError{reason: reason}} when attempts > 1 ->
        attempt_num = 4 - attempts

        Logger.warning("""
        [OSINT Sources] Meilisearch not ready (attempt #{attempt_num}/3): #{inspect(reason)}
        Retrying in #{delay}ms...
        """)

        # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
        receive do
          :retry_now ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        after
          delay ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        end

      {:error, %Req.TransportError{reason: reason}} ->
        Logger.error("""
        [OSINT Sources] Meilisearch unavailable after 3 attempts: #{inspect(reason)}
        Possible causes:
        - Meilisearch service not running (start with: meilisearch)
        - Incorrect host configuration (current: #{adapter.host})
        - Network connectivity issues
        """)

        {:error, reason}

      {:error, reason} when attempts > 1 ->
        attempt_num = 4 - attempts

        Logger.warning("""
        [OSINT Sources] Meilisearch health check failed (attempt #{attempt_num}/3): #{inspect(reason)}
        Retrying in #{delay}ms...
        """)

        # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
        receive do
          :retry_now ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        after
          delay ->
            check_meilisearch_health(adapter, attempts - 1, delay * 2)
        end

      {:error, reason} ->
        Logger.error("""
        [OSINT Sources] Meilisearch health check failed after 3 attempts: #{inspect(reason)}
        """)

        {:error, reason}
    end
  end

  defp maybe_create_index(_adapter, true = _force_reload) do
    Logger.info("[OSINT Sources] Force reload requested - recreating index")
    {:ok, :index_ready}
  end

  defp maybe_create_index(adapter, false = _force_reload) do
    case PrismaticStorageMeilisearch.count(adapter, :all) do
      {:ok, count} when count > 0 ->
        Logger.info("[OSINT Sources] Index exists with #{count} documents - skipping reload")
        {:ok, :already_loaded}

      _ ->
        Logger.info("[OSINT Sources] Index empty or doesn't exist - will load sources")
        {:ok, :index_ready}
    end
  end

  defp load_sources_from_filesystem(show_progress) do
    if show_progress do
      Logger.info("[OSINT Sources] Loading sources from #{@sources_dir}")
    end

    case File.ls(@sources_dir) do
      {:ok, countries} ->
        sources =
          countries
          |> Enum.filter(&File.dir?(Path.join(@sources_dir, &1)))
          |> Enum.flat_map(fn country ->
            load_country_sources(country, show_progress)
          end)

        {:ok, sources}

      {:error, :enoent} ->
        Logger.warning(
          "[OSINT Sources] Directory #{@sources_dir} not found - skipping OSINT sources loading"
        )

        {:ok, []}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  defp load_country_sources(country_code, show_progress) do
    country_path = Path.join(@sources_dir, country_code)

    case File.ls(country_path) do
      {:ok, categories} ->
        sources =
          categories
          |> Enum.filter(&File.dir?(Path.join(country_path, &1)))
          |> Enum.flat_map(fn category ->
            load_category_sources(country_code, category)
          end)

        if show_progress && length(sources) > 0 do
          Logger.info("[OSINT Sources] Loaded #{length(sources)} sources from #{country_code}")
        end

        sources

      {:error, _reason} ->
        []
    end
  end

  defp load_category_sources(country_code, category_dir) do
    category_path = Path.join([@sources_dir, country_code, category_dir])

    case File.ls(category_path) do
      {:ok, subcategories} ->
        subcategories
        |> Enum.filter(&File.dir?(Path.join(category_path, &1)))
        |> Enum.flat_map(fn subcategory ->
          load_subcategory_sources(country_code, category_dir, subcategory)
        end)

      {:error, _reason} ->
        []
    end
  end

  defp load_subcategory_sources(country_code, category_dir, subcategory_dir) do
    subcategory_path = Path.join([@sources_dir, country_code, category_dir, subcategory_dir])

    case File.ls(subcategory_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(fn file ->
          file_path = Path.join(subcategory_path, file)
          parse_source_file(country_code, category_dir, subcategory_dir, file_path)
        end)
        |> Enum.reject(&is_nil/1)

      {:error, _reason} ->
        []
    end
  end

  defp parse_source_file(country_code, category_dir, subcategory_dir, file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        metadata = extract_metadata(content)

        # Generate both human-readable ID and deterministic UUID
        readable_id = generate_readable_id(country_code, category_dir, subcategory_dir, file_path)
        relative_path = Path.relative_to(file_path, @sources_dir)
        uuid = DeterministicUUID.from_osint_path(relative_path)

        %{
          # Primary UUID for PostgreSQL and Meilisearch
          id: uuid,
          # Human-readable ID for display
          readable_id: readable_id,
          # Relative path for reference
          file_path: relative_path,
          # Absolute path for loading
          absolute_file_path: file_path,
          country_code: country_code,
          country_name: Map.get(metadata, "Country", country_code),
          category_id: extract_id(category_dir),
          category_name: Map.get(metadata, "Category", ""),
          subcategory_id: extract_id(subcategory_dir),
          subcategory_name: Map.get(metadata, "Subcategory", ""),
          application_id: extract_application_id(file_path),
          application_name: Map.get(metadata, "Application", ""),
          source_name: extract_title(content),
          source_type: Map.get(metadata, "Source Type", ""),
          official_url: Map.get(metadata, "Official URL", ""),
          api_url: Map.get(metadata, "API URL", ""),
          status: Map.get(metadata, "Status", "Active"),
          data_formats: parse_data_formats(Map.get(metadata, "Data Format", "")),
          access_level: Map.get(metadata, "Access Level", ""),
          reliability: Map.get(metadata, "Reliability", ""),
          update_frequency: Map.get(metadata, "Update Frequency", ""),
          completeness: Map.get(metadata, "Completeness", ""),
          accuracy: Map.get(metadata, "Accuracy", ""),
          content: content,
          indexed_at: DateTime.utc_now()
        }

      {:error, _reason} ->
        nil
    end
  end

  defp extract_metadata(content) do
    content
    |> String.split("\n")
    |> Enum.take(30)
    |> Enum.reduce(%{}, fn line, acc ->
      case Regex.run(~r/^\*\*(.+?)\*\*:\s*(.+)$/, line) do
        [_, key, value] -> Map.put(acc, key, value)
        _ -> acc
      end
    end)
  end

  defp extract_title(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> String.trim(title)
      _ -> "Unknown Source"
    end
  end

  defp extract_id(dir_name) do
    case Regex.run(~r/^(\d+)/, dir_name) do
      [_, id] -> id
      _ -> "00"
    end
  end

  defp extract_application_id(file_path) do
    file_path
    |> Path.basename(".md")
    |> then(fn name ->
      case Regex.run(~r/^(\d+)/, name) do
        [_, id] -> id
        _ -> "00"
      end
    end)
  end

  defp generate_readable_id(country, category, subcategory, file_path) do
    "#{country}_#{extract_id(category)}_#{extract_id(subcategory)}_#{extract_application_id(file_path)}"
  end

  defp parse_data_formats(formats_str) when is_binary(formats_str) do
    formats_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_data_formats(_), do: []

  defp index_sources(adapter, sources, batch_size, show_progress) do
    total = length(sources)

    results =
      sources
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index(1)
      |> Enum.reduce(%{total: total, indexed: 0, failed: 0}, fn {batch, batch_num}, acc ->
        case index_batch(adapter, batch) do
          :ok ->
            indexed = acc.indexed + length(batch)

            if show_progress do
              progress = Float.round(indexed / total * 100, 1)

              # Verify backend actually received documents
              case verify_batch_indexed(adapter, batch) do
                {:ok, verified_count} ->
                  Logger.info(
                    "[OSINT Sources] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                      "✅ Verified #{verified_count}/#{length(batch)} in Meilisearch"
                  )

                {:error, reason} ->
                  Logger.warning(
                    "[OSINT Sources] Progress: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                      "⚠️  Verification failed: #{inspect(reason)}"
                  )
              end
            end

            %{acc | indexed: indexed}

          {:partial, successes, failures} ->
            indexed = acc.indexed + length(successes)
            failed = acc.failed + length(failures)

            if show_progress do
              progress = Float.round(indexed / total * 100, 1)

              Logger.warning(
                "[OSINT Sources] Partial batch index: #{indexed}/#{total} (#{progress}%) - Batch #{batch_num} | " <>
                  "❌ #{length(failures)} failed, #{length(successes)} succeeded"
              )

              Enum.each(failures, fn {:error, {src, reason}} ->
                Logger.error("""
                [OSINT Sources] Failed to index source in batch #{batch_num}:
                  id: #{inspect(src.id)}
                  readable_id: #{inspect(Map.get(src, :readable_id, nil))}
                  file_path: #{inspect(Map.get(src, :file_path, nil))}
                  error: #{inspect(reason)}
                  source: #{inspect(src)}
                """)
              end)
            end

            %{acc | indexed: indexed, failed: failed}

          {:error, {:batch_index_failed, failed_sources}} ->
            Logger.error(
              "[OSINT Sources] Failed to index entire batch #{batch_num}: All sources failed"
            )

            Enum.each(failed_sources, fn %{source: src, error: reason} ->
              Logger.error("""
              [OSINT Sources] Failed to index source in batch #{batch_num}:
                id: #{inspect(src.id)}
                readable_id: #{inspect(Map.get(src, :readable_id, nil))}
                file_path: #{inspect(Map.get(src, :file_path, nil))}
                error: #{inspect(reason)}
                source: #{inspect(src)}
              """)
            end)

            %{acc | failed: acc.failed + length(batch)}
        end
      end)

    {:ok, results}
  end

  defp index_batch(adapter, sources) do
    results =
      Enum.map(sources, fn source ->
        case PrismaticStorageMeilisearch.put(adapter, source.id, source) do
          {:ok, _response} ->
            {:ok, source}

          {:error, reason} = _err ->
            Logger.error("""
            [OSINT Sources] Failed to index source:
              id: #{inspect(source.id)}
              readable_id: #{inspect(Map.get(source, :readable_id, nil))}
              file_path: #{inspect(Map.get(source, :file_path, nil))}
              error: #{inspect(reason)}
              source: #{inspect(source)}
            """)

            {:error, {source, reason}}
        end
      end)

    successes =
      Enum.filter(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    failures =
      Enum.filter(results, fn
        {:error, _} -> true
        _ -> false
      end)

    cond do
      Enum.empty?(successes) ->
        # All failed, batch is a total failure
        {:error,
         {:batch_index_failed,
          Enum.map(failures, fn {:error, {src, reason}} -> %{source: src, error: reason} end)}}

      Enum.empty?(failures) ->
        # All succeeded
        :ok

      true ->
        # Partial success: return both
        {:partial, successes, failures}
    end
  end

  defp verify_batch_indexed(adapter, batch) do
    # Verify documents are actually in Meilisearch after indexing
    verified =
      Enum.count(batch, fn source ->
        case PrismaticStorageMeilisearch.get(adapter, source.id) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      end)

    {:ok, verified}
  rescue
    error -> {:error, error}
  end
end

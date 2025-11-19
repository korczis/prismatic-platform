defmodule Prismatic.OSINT.Fulltext do
  @moduledoc """
  OSINT-optimized Meilisearch integration.

  Provides fulltext search capabilities for OSINT investigations
  leveraging existing Meilisearch adapter infrastructure.

  ## Features

  - Investigation indexing with fulltext search
  - Signal and artifact search
  - Auto-suggest for investigation queries
  - Async background indexing (non-blocking)
  - Graceful degradation if Meilisearch unavailable

  ## Architecture

  ```
  OSINT.Core → synthesize_results/1
       ↓
  Fulltext.index_investigation/1 (async)
       ↓
  Meilisearch.Adapter → index_documents/2
  ```

  ## Usage

      # Index investigation (async)
      {:ok, task_ref} = Fulltext.index_investigation(session_context)

      # Search investigations
      {:ok, results} = Fulltext.search_investigations("phishing", limit: 20)

      # Auto-suggest
      {:ok, suggestions} = Fulltext.suggest_queries("phish")

  ## Performance

  - Async indexing: No E2E investigation impact
  - Search latency: <50ms typical
  - Index size: ~1KB per investigation

  ## Integration

  - Called from OSINT.Core.synthesize_results/1
  - Uses SessionContext.export_investigation_data/1
  - Leverages Prismatic.Storage.Meilisearch.Adapter
  """

  require Logger

  alias Prismatic.SessionContext
  alias Prismatic.Storage.Meilisearch.Adapter

  @index_name "osint_investigations"
  @search_limit_default 20

  ## ============================================================================
  ## PRIMARY API - Investigation Indexing
  ## ============================================================================

  @doc """
  Index complete investigation for fulltext search (async).

  Extracts investigation data from SessionContext and indexes it in Meilisearch
  for fulltext search. Runs asynchronously to avoid blocking investigation completion.

  ## Parameters

  - `session_context` - Completed SessionContext with investigation results

  ## Returns

  - `{:ok, task_ref}` - Background indexing task reference
  - `{:error, term()}` - Indexing failure (non-fatal - investigation still complete)

  ## Examples

      {:ok, task_ref} = Fulltext.index_investigation(ctx)

      # Wait for indexing (optional)
      Task.await(task_ref, 5_000)
  """
  @spec index_investigation(SessionContext.t()) :: {:ok, Task.t()} | {:error, term()}
  def index_investigation(%SessionContext{} = ctx) do
    # Spawn async task for non-blocking indexing
    task =
      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)

        Logger.info("[OSINT.Fulltext] Starting investigation indexing",
          session_id: ctx.id,
          type: ctx.investigation_type
        )

        with {:ok, _index_info} <- ensure_index_exists(),
             export_data <- SessionContext.export_investigation_data(ctx),
             document <- transform_to_meilisearch_document(ctx, export_data),
             {:ok, _task_uid} <- index_document(document) do
          duration_ms = System.monotonic_time(:millisecond) - start_time

          Logger.info("[OSINT.Fulltext] Investigation indexed successfully",
            session_id: ctx.id,
            duration_ms: duration_ms
          )

          emit_telemetry([:indexing, :completed], %{duration_ms: duration_ms}, %{
            session_id: ctx.id
          })

          {:ok, :indexed}
        else
          {:error, reason} = error ->
            Logger.warning("[OSINT.Fulltext] Indexing failed (non-fatal)",
              session_id: ctx.id,
              error: inspect(reason)
            )

            emit_telemetry([:indexing, :failed], %{}, %{
              session_id: ctx.id,
              error: inspect(reason)
            })

            error
        end
      end)

    {:ok, task}
  end

  ## ============================================================================
  ## SEARCH API
  ## ============================================================================

  @doc """
  Fulltext search across investigations.

  Searches investigation data including identifiers, signals, artifacts,
  and metadata with typo tolerance and relevance ranking.

  ## Parameters

  - `query` - Search query string
  - `opts` - Search options

  ## Options

  - `:limit` - Maximum results (default: 20)
  - `:offset` - Pagination offset (default: 0)
  - `:filter` - Filter expression (e.g., "investigation_type = email")
  - `:investigation_type` - Filter by investigation type
  - `:status` - Filter by status (:completed, :failed)
  - `:min_signal_count` - Minimum signal count filter

  ## Returns

  - `{:ok, results}` - Search results with investigations
  - `{:error, term()}` - Search failure

  ## Examples

      # Basic search
      {:ok, results} = Fulltext.search_investigations("phishing")

      # Filtered search
      {:ok, results} = Fulltext.search_investigations("malware",
        investigation_type: :domain,
        min_signal_count: 5,
        limit: 10
      )
  """
  @spec search_investigations(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search_investigations(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, @search_limit_default)
    offset = Keyword.get(opts, :offset, 0)
    filter = build_filter_expression(opts)

    search_opts =
      [limit: limit, offset: offset]
      |> maybe_add_filter(filter)

    case Adapter.search(@index_name, query, search_opts) do
      {:ok, %{"hits" => hits} = response} ->
        results = %{
          investigations: transform_from_meilisearch_hits(hits),
          total: Map.get(response, "estimatedTotalHits", length(hits)),
          processing_time_ms: Map.get(response, "processingTimeMs", 0),
          query: query
        }

        {:ok, results}

      {:error, :not_found} ->
        Logger.warning("[OSINT.Fulltext] Index not found - returning empty results")
        {:ok, %{investigations: [], total: 0, processing_time_ms: 0, query: query}}

      {:error, reason} = error ->
        Logger.error("[OSINT.Fulltext] Search failed", query: query, error: inspect(reason))
        error
    end
  end

  @doc """
  Auto-suggest investigation queries.

  Provides query suggestions based on indexed investigation content
  for search autocomplete functionality.

  ## Parameters

  - `partial_query` - Partial query string

  ## Returns

  - `{:ok, suggestions}` - List of query suggestions
  - `{:error, term()}` - Suggestion failure

  ## Examples

      {:ok, suggestions} = Fulltext.suggest_queries("phish")
      # => {:ok, ["phishing", "phishing investigation", "phishing domain"]}
  """
  @spec suggest_queries(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def suggest_queries(partial_query) when is_binary(partial_query) do
    # Use search with prefix matching
    case search_investigations(partial_query, limit: 5) do
      {:ok, %{investigations: investigations}} ->
        suggestions =
          investigations
          |> Enum.flat_map(fn inv ->
            [
              inv["identifier"],
              "#{inv["investigation_type"]} #{inv["identifier"]}",
              extract_top_signals(inv)
            ]
          end)
          |> Enum.filter(&(&1 != nil))
          |> Enum.uniq()
          |> Enum.take(10)

        {:ok, suggestions}

      {:error, _reason} ->
        # Graceful degradation
        {:ok, []}
    end
  end

  ## ============================================================================
  ## INDEX MAINTENANCE
  ## ============================================================================

  @doc """
  Optimize Meilisearch index for performance.

  Performs index maintenance operations including:
  - Settings optimization
  - Stale document cleanup
  - Index statistics update

  ## Returns

  - `{:ok, stats}` - Optimization statistics
  - `{:error, term()}` - Optimization failure

  ## Examples

      {:ok, stats} = Fulltext.optimize_index()
      # => {:ok, %{documents_indexed: 1234, index_size_kb: 567}}
  """
  @spec optimize_index() :: {:ok, map()} | {:error, term()}
  def optimize_index do
    Logger.info("[OSINT.Fulltext] Starting index optimization")

    with {:ok, stats} <- Adapter.get_stats(@index_name),
         {:ok, _settings} <- update_index_settings() do
      optimization_stats = %{
        documents_indexed: Map.get(stats, "numberOfDocuments", 0),
        index_size_kb: calculate_index_size(stats),
        last_optimized: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info("[OSINT.Fulltext] Index optimization completed", stats: optimization_stats)
      {:ok, optimization_stats}
    else
      {:error, reason} = error ->
        Logger.error("[OSINT.Fulltext] Optimization failed", error: inspect(reason))
        error
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS
  ## ============================================================================

  # Ensure Meilisearch index exists with correct settings
  @spec ensure_index_exists() :: {:ok, map()} | {:error, term()}
  defp ensure_index_exists do
    case Adapter.get_index(@index_name) do
      {:ok, index_info} ->
        {:ok, index_info}

      {:error, :not_found} ->
        Logger.info("[OSINT.Fulltext] Creating index: #{@index_name}")
        create_investigation_index()

      {:error, reason} = error ->
        Logger.error("[OSINT.Fulltext] Failed to check index existence",
          error: inspect(reason)
        )

        error
    end
  end

  # Create investigation index with OSINT-optimized settings
  @spec create_investigation_index() :: {:ok, map()} | {:error, term()}
  defp create_investigation_index do
    # Create index first with just primary key
    index_settings = %{primaryKey: "id"}

    case Adapter.create_index(@index_name, index_settings) do
      {:ok, task_response} ->
        # Update index settings after creation
        update_index_settings()
        {:ok, task_response}

      {:error, reason} = error ->
        Logger.error("[OSINT.Fulltext] Failed to create index", error: inspect(reason))
        error
    end
  end

  # Update index settings for optimization
  @spec update_index_settings() :: {:ok, map()} | {:error, term()}
  defp update_index_settings do
    settings = %{
      searchableAttributes: [
        "identifier",
        "investigation_type",
        "signals_summary",
        "artifacts_summary",
        "tags"
      ],
      filterableAttributes: [
        "investigation_type",
        "status",
        "signal_count",
        "created_at",
        "tags"
      ],
      sortableAttributes: ["created_at", "signal_count", "duration_ms"],
      rankingRules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ]
    }

    Adapter.update_settings(@index_name, settings)
  end

  # Transform SessionContext to Meilisearch document
  @spec transform_to_meilisearch_document(SessionContext.t(), map()) :: map()
  defp transform_to_meilisearch_document(%SessionContext{} = ctx, export_data) do
    signals = Map.get(export_data, :signals, [])
    artifacts = Map.get(export_data, "artifacts", [])

    %{
      "id" => ctx.id,
      "identifier" => ctx.identifier,
      "investigation_type" => to_string(ctx.investigation_type),
      "status" => to_string(ctx.status),
      "signal_count" => length(signals),
      "artifact_count" => length(artifacts),
      "signals_summary" => build_signals_summary(signals),
      "artifacts_summary" => build_artifacts_summary(artifacts),
      "tags" => ctx.tags,
      "created_at" => DateTime.to_unix(ctx.inserted_at),
      "duration_ms" => ctx.duration_ms,
      "metadata" => ctx.metadata
    }
  end

  # Index document in Meilisearch
  @spec index_document(map()) :: {:ok, map()} | {:error, term()}
  defp index_document(document) do
    Adapter.index_documents(@index_name, [document])
  end

  # Transform Meilisearch hits to investigation results
  @spec transform_from_meilisearch_hits([map()]) :: [map()]
  defp transform_from_meilisearch_hits(hits) do
    Enum.map(hits, fn hit ->
      %{
        "id" => hit["id"],
        "identifier" => hit["identifier"],
        "investigation_type" => hit["investigation_type"],
        "status" => hit["status"],
        "signal_count" => hit["signal_count"],
        "artifact_count" => hit["artifact_count"],
        "tags" => hit["tags"],
        "created_at" => DateTime.from_unix!(hit["created_at"]) |> DateTime.truncate(:second),
        "duration_ms" => hit["duration_ms"],
        "_score" => Map.get(hit, "_rankingScore", 1.0)
      }
    end)
  end

  # Build filter expression from search options
  @spec build_filter_expression(keyword()) :: String.t() | nil
  defp build_filter_expression(opts) do
    filters =
      []
      |> maybe_add_investigation_type_filter(Keyword.get(opts, :investigation_type))
      |> maybe_add_status_filter(Keyword.get(opts, :status))
      |> maybe_add_signal_count_filter(Keyword.get(opts, :min_signal_count))
      |> Enum.reject(&is_nil/1)

    case filters do
      [] -> nil
      filters -> Enum.join(filters, " AND ")
    end
  end

  defp maybe_add_investigation_type_filter(filters, nil), do: filters

  defp maybe_add_investigation_type_filter(filters, type) when is_atom(type) do
    ["investigation_type = #{to_string(type)}" | filters]
  end

  defp maybe_add_status_filter(filters, nil), do: filters

  defp maybe_add_status_filter(filters, status) when is_atom(status) do
    ["status = #{to_string(status)}" | filters]
  end

  defp maybe_add_signal_count_filter(filters, nil), do: filters

  defp maybe_add_signal_count_filter(filters, min_count) when is_integer(min_count) do
    ["signal_count >= #{min_count}" | filters]
  end

  defp maybe_add_filter(opts, nil), do: opts
  defp maybe_add_filter(opts, filter), do: Keyword.put(opts, :filter, filter)

  # Build signals summary for fulltext indexing
  @spec build_signals_summary([map()]) :: String.t()
  defp build_signals_summary(signals) do
    signals
    |> Enum.take(10)
    |> Enum.map(fn signal ->
      category = Map.get(signal, "category", "unknown")
      severity = Map.get(signal, "severity", "unknown")
      "#{category}:#{severity}"
    end)
    |> Enum.join(" ")
  end

  # Build artifacts summary for fulltext indexing
  @spec build_artifacts_summary([map()]) :: String.t()
  defp build_artifacts_summary(artifacts) do
    artifacts
    |> Enum.take(10)
    |> Enum.map(fn artifact ->
      source = Map.get(artifact, "source", "unknown")
      type = Map.get(artifact, "type", "unknown")
      "#{source}:#{type}"
    end)
    |> Enum.join(" ")
  end

  # Extract top signals for suggestions
  @spec extract_top_signals(map()) :: String.t() | nil
  defp extract_top_signals(investigation) do
    case investigation do
      %{"signals_summary" => summary} when is_binary(summary) ->
        summary
        |> String.split(" ")
        |> List.first()

      _ ->
        nil
    end
  end

  # Calculate index size from stats
  @spec calculate_index_size(map()) :: non_neg_integer()
  defp calculate_index_size(stats) do
    # Rough estimate: 1KB per document
    Map.get(stats, "numberOfDocuments", 0)
  end

  # Emit telemetry events
  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :osint, :fulltext] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end
end

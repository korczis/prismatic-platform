defmodule Prismatic.Search.VectorAdapter do
  @moduledoc """
  Vector similarity search adapter for Meilisearch.

  Since Meilisearch doesn't have native vector search (yet), implements:
  1. Store embeddings as metadata (array of floats)
  2. Pre-filter candidates with Meilisearch filters
  3. Post-process with cosine similarity scoring
  4. Return top-k results

  ## Features
  - Hybrid search (full-text + vector similarity)
  - Candidate set reduction for performance
  - Configurable similarity algorithms (cosine, euclidean, dot product)
  - RBAC filter integration
  - Comprehensive metrics

  ## Configuration

      config :prismatic, Prismatic.Search.Meili,
        performance: %{
          search_timeout_ms: 5000,
          max_candidates: 1000
        }

  ## Examples

      # Vector search with filters
      {:ok, results} = VectorAdapter.vector_search(
        "mcp_blackboard",
        query_embedding,
        filter: "frame = 'agents'",
        limit: 20
      )

      # Hybrid search (full-text + vector)
      {:ok, results} = VectorAdapter.hybrid_search(
        "llm_memory",
        "database optimization",
        query_embedding,
        limit: 10
      )
  """

  require Logger

  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  @type embedding :: [float()]
  @type search_result :: %{
          id: String.t(),
          score: float(),
          document: map()
        }

  @default_similarity :cosine
  @default_max_candidates 1000

  @doc """
  Performs vector similarity search on specified index.

  ## Options
  - `:limit` - Number of results to return (default: 20)
  - `:filter` - Meilisearch filter string for candidate reduction
  - `:similarity` - Similarity metric (:cosine, :euclidean, :dot_product)
  - `:threshold` - Minimum similarity score (0.0 - 1.0)
  - `:timeout` - Search timeout in milliseconds

  ## Examples

      query_embedding = [0.123, -0.456, 0.789, ...]

      {:ok, results} = VectorAdapter.vector_search("societies", query_embedding,
        filter: "org_id = 'org-123'",
        limit: 10,
        threshold: 0.7
      )

      # Results format:
      [
        %{id: "doc-1", score: 0.92, document: %{...}},
        %{id: "doc-2", score: 0.87, document: %{...}}
      ]
  """
  @spec vector_search(String.t(), embedding(), keyword()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec vector_search(term(), term(), term()) :: term()
  def vector_search(index_name, query_embedding, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    filter = Keyword.get(opts, :filter)
    similarity = Keyword.get(opts, :similarity, @default_similarity)
    threshold = Keyword.get(opts, :threshold, 0.0)
    timeout = Keyword.get(opts, :timeout, 5_000)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, candidates} <- fetch_candidates(index_name, filter, limit, timeout),
         scored_results <- score_candidates(candidates, query_embedding, similarity),
         filtered_results <- apply_threshold(scored_results, threshold),
         top_results <- take_top_k(filtered_results, limit) do
      duration = System.monotonic_time(:millisecond) - start_time

      emit_telemetry(:vector_search, %{
        index: index_name,
        duration_ms: duration,
        candidates: length(candidates),
        results: length(top_results),
        similarity: similarity
      })

      {:ok, top_results}
    else
      {:error, reason} = error ->
        Logger.error("[VectorAdapter] Vector search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Performs hybrid search combining full-text and vector similarity.

  More powerful than pure vector search as it leverages Meilisearch's
  excellent full-text capabilities while also considering semantic similarity.

  ## Examples

      {:ok, results} = VectorAdapter.hybrid_search(
        "llm_memory",
        "database optimization techniques",
        query_embedding,
        limit: 10,
        text_weight: 0.3,
        vector_weight: 0.7
      )
  """
  @spec hybrid_search(String.t(), String.t(), embedding(), keyword()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec hybrid_search(term(), term(), term(), term()) :: term()
  def hybrid_search(index_name, query_text, query_embedding, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    filter = Keyword.get(opts, :filter)
    similarity = Keyword.get(opts, :similarity, @default_similarity)
    text_weight = Keyword.get(opts, :text_weight, 0.3)
    vector_weight = Keyword.get(opts, :vector_weight, 0.7)
    timeout = Keyword.get(opts, :timeout, 5_000)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, text_results} <- text_search(index_name, query_text, filter, limit * 5, timeout),
         scored_results <- score_candidates(text_results, query_embedding, similarity),
         hybrid_results <-
           calculate_hybrid_scores(text_results, scored_results, text_weight, vector_weight),
         top_results <- take_top_k(hybrid_results, limit) do
      duration = System.monotonic_time(:millisecond) - start_time

      emit_telemetry(:hybrid_search, %{
        index: index_name,
        duration_ms: duration,
        text_results: length(text_results),
        final_results: length(top_results)
      })

      {:ok, top_results}
    end
  end

  @doc """
  Finds similar documents based on a reference document embedding.

  Useful for "find similar" functionality.

  ## Examples

      # Find documents similar to doc-123
      {:ok, doc} = get_document("societies", "doc-123")
      {:ok, similar} = VectorAdapter.find_similar(
        "societies",
        doc["embedding"],
        exclude_ids: ["doc-123"],
        limit: 5
      )
  """
  @spec find_similar(String.t(), embedding(), keyword()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec find_similar(term(), term(), term()) :: term() | nil
  def find_similar(index_name, reference_embedding, opts \\ []) do
    exclude_ids = Keyword.get(opts, :exclude_ids, [])

    # Perform vector search
    case vector_search(index_name, reference_embedding, opts) do
      {:ok, results} ->
        # Filter out excluded IDs
        filtered =
          Enum.reject(results, fn result ->
            result.id in exclude_ids
          end)

        {:ok, filtered}

      {:error, _} = error ->
        error
    end
  end

  # Private Functions

  defp fetch_candidates(index_name, nil, limit, timeout) do
    # No filter - fetch larger candidate set
    max_candidates = min(limit * 50, @default_max_candidates)

    search_params = %{
      q: "",
      limit: max_candidates,
      attributesToRetrieve: ["*"]
    }

    case MeiliAdapter.search(index_name, search_params, timeout: timeout) do
      {:ok, %{"hits" => hits}} -> {:ok, hits}
      {:error, reason} -> {:error, reason}
    end
  end

  defp fetch_candidates(index_name, filter, limit, timeout) when is_binary(filter) do
    # With filter - pre-filter candidates
    max_candidates = min(limit * 20, @default_max_candidates)

    search_params = %{
      q: "",
      filter: filter,
      limit: max_candidates,
      attributesToRetrieve: ["*"]
    }

    case MeiliAdapter.search(index_name, search_params, timeout: timeout) do
      {:ok, %{"hits" => hits}} -> {:ok, hits}
      {:error, reason} -> {:error, reason}
    end
  end

  defp text_search(index_name, query_text, filter, limit, timeout) do
    search_params =
      %{
        q: query_text,
        filter: filter,
        limit: limit,
        attributesToRetrieve: ["*"]
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Enum.into(%{})

    case MeiliAdapter.search(index_name, search_params, timeout: timeout) do
      {:ok, %{"hits" => hits}} -> {:ok, hits}
      {:error, reason} -> {:error, reason}
    end
  end

  defp score_candidates(candidates, query_embedding, similarity_metric) do
    Enum.map(candidates, fn candidate ->
      doc_embedding = Map.get(candidate, "embedding")

      score =
        if doc_embedding && is_list(doc_embedding) do
          calculate_similarity(query_embedding, doc_embedding, similarity_metric)
        else
          0.0
        end

      %{
        id: Map.get(candidate, "id"),
        score: score,
        document: candidate
      }
    end)
  end

  defp calculate_similarity(vec_a, vec_b, :cosine) do
    cosine_similarity(vec_a, vec_b)
  end

  defp calculate_similarity(vec_a, vec_b, :euclidean) do
    # Convert Euclidean distance to similarity score (0-1 range)
    distance = euclidean_distance(vec_a, vec_b)
    1.0 / (1.0 + distance)
  end

  defp calculate_similarity(vec_a, vec_b, :dot_product) do
    dot_product(vec_a, vec_b)
  end

  defp cosine_similarity(vec_a, vec_b) do
    dot = dot_product(vec_a, vec_b)
    magnitude_a = vector_magnitude(vec_a)
    magnitude_b = vector_magnitude(vec_b)

    if magnitude_a > 0 and magnitude_b > 0 do
      dot / (magnitude_a * magnitude_b)
    else
      0.0
    end
  end

  defp euclidean_distance(vec_a, vec_b) do
    vec_a
    |> Enum.zip(vec_b)
    |> Enum.reduce(0.0, fn {a, b}, acc ->
      diff = a - b
      acc + diff * diff
    end)
    |> :math.sqrt()
  end

  defp dot_product(vec_a, vec_b) do
    vec_a
    |> Enum.zip(vec_b)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  defp vector_magnitude(vec) do
    vec
    |> Enum.reduce(0.0, fn x, acc -> acc + x * x end)
    |> :math.sqrt()
  end

  defp calculate_hybrid_scores(text_results, vector_results, text_weight, vector_weight) do
    # Create maps for fast lookup
    text_scores =
      text_results
      |> Enum.with_index()
      |> Enum.into(%{}, fn {doc, index} ->
        id = Map.get(doc, "id")
        # Text score based on rank (normalized)
        score = 1.0 - index / length(text_results)
        {id, score}
      end)

    vector_scores =
      vector_results
      |> Enum.into(%{}, fn result ->
        {result.id, result.score}
      end)

    # Combine scores
    all_ids =
      MapSet.union(
        MapSet.new(Map.keys(text_scores)),
        MapSet.new(Map.keys(vector_scores))
      )

    Enum.map(all_ids, fn id ->
      text_score = Map.get(text_scores, id, 0.0)
      vector_score = Map.get(vector_scores, id, 0.0)

      hybrid_score = text_score * text_weight + vector_score * vector_weight

      # Get document from either result set
      document =
        Enum.find_value(text_results ++ Enum.map(vector_results, & &1.document), fn doc ->
          if Map.get(doc, "id") == id, do: doc
        end)

      %{
        id: id,
        score: hybrid_score,
        document: document
      }
    end)
  end

  defp apply_threshold(results, threshold) when threshold > 0.0 do
    Enum.filter(results, fn result -> result.score >= threshold end)
  end

  defp apply_threshold(results, _threshold), do: results

  defp take_top_k(results, k) do
    results
    |> Enum.sort_by(& &1.score, :desc)
    |> Enum.take(k)
  end

  # Telemetry

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :search, :vector_adapter, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end

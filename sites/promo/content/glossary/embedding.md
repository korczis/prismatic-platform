+++
title = "Embedding"
weight = 26
[extra]
category = "technology"
description = "Dense vector representation of data for semantic similarity computation"
related_terms = ["vector-database", "meilisearch", "ollama", "knowledge-graph", "entity-resolution", "osint"]
+++

## Definition

An embedding is a dense vector representation of data -- text, images, code, audio, or structured records -- in a continuous, high-dimensional space where semantic similarity maps to geometric proximity. Embedding models, typically neural networks, transform discrete input tokens into fixed-length floating-point vectors (commonly 256 to 4096 dimensions), enabling mathematical operations that capture meaning rather than surface form. Two pieces of text with similar meaning produce vectors that are close together in the embedding space, even if they share no common words. This property enables semantic search, clustering, recommendation systems, anomaly detection, and entity resolution without requiring exact keyword matching.

The mathematical foundation of embeddings rests on the distributional hypothesis: words (or concepts) that appear in similar contexts have similar meanings. Modern transformer-based models extend this principle beyond individual words to sentences, paragraphs, and entire documents, producing embeddings that capture complex semantic relationships including negation, analogy, and compositional meaning.

## Overview

Embeddings represent a fundamental shift from symbolic to distributed representations of meaning. In traditional information retrieval, documents are represented as sparse vectors in a vocabulary-sized space (bag-of-words, TF-IDF), where each dimension corresponds to a specific word. This representation suffers from the vocabulary mismatch problem: "automobile" and "car" occupy entirely different dimensions despite being synonyms. Embeddings solve this by learning dense representations where synonyms, paraphrases, and semantically related concepts cluster together.

The embedding pipeline typically operates in three phases:

| Phase | Operation | Output |
|-------|-----------|--------|
| **Encoding** | Input text/data processed by embedding model | Fixed-length float vector (e.g., 768 dimensions) |
| **Indexing** | Vectors stored in specialized index structures (HNSW, IVF) | Searchable vector index with sub-linear lookup time |
| **Retrieval** | Query vector compared against index using distance metric | Ranked list of nearest neighbors by semantic similarity |

### Distance Metrics

The choice of distance metric determines how similarity is measured in the embedding space:

| Metric | Formula | Range | Best For |
|--------|---------|-------|----------|
| **Cosine similarity** | cos(a,b) = a . b / (\|a\| \|b\|) | [-1, 1] | Text similarity (direction matters, not magnitude) |
| **Euclidean (L2)** | sqrt(sum((a_i - b_i)^2)) | [0, inf) | Spatial clustering, anomaly detection |
| **Dot product** | sum(a_i * b_i) | (-inf, inf) | When vectors are normalized (equivalent to cosine) |
| **Manhattan (L1)** | sum(\|a_i - b_i\|) | [0, inf) | Sparse embeddings, robust to outliers |

Cosine similarity is the default choice for text embeddings because it focuses on the direction of vectors (semantic orientation) rather than their magnitude, making it robust to differences in document length and embedding normalization.

## Technical Details

### Embedding Model Architecture

Modern embedding models are based on the transformer architecture, typically using the encoder portion of the transformer. The process works as follows:

1. **Tokenization**: Input text is split into subword tokens using BPE (Byte Pair Encoding) or SentencePiece
2. **Token embedding**: Each token is mapped to a learnable vector
3. **Positional encoding**: Position information is added to preserve word order
4. **Transformer layers**: Multiple self-attention layers capture contextual relationships
5. **Pooling**: Token-level representations are aggregated into a single vector (mean pooling, CLS token, or attention-weighted)

| Model | Dimensions | Context Window | Speed | Quality |
|-------|-----------|----------------|-------|---------|
| **all-MiniLM-L6** | 384 | 256 tokens | Very fast | Good |
| **all-mpnet-base-v2** | 768 | 384 tokens | Fast | Very good |
| **e5-large-v2** | 1024 | 512 tokens | Medium | Excellent |
| **text-embedding-3-large** | 3072 | 8191 tokens | Slow (API) | State-of-art |
| **nomic-embed-text** | 768 | 8192 tokens | Fast (local) | Very good |

### Vector Indexing Algorithms

Exact nearest-neighbor search in high-dimensional space is computationally expensive (O(n*d) for n vectors of dimension d). Approximate Nearest Neighbor (ANN) algorithms trade a small accuracy loss for dramatic speedup:

| Algorithm | Approach | Build Time | Query Time | Memory | Accuracy |
|-----------|----------|------------|------------|--------|----------|
| **HNSW** | Hierarchical graph | Medium | O(log n) | High | 95-99% |
| **IVF** | Inverted file index | Fast | O(n/k) | Medium | 90-98% |
| **Product Quantization** | Vector compression | Fast | O(n/k) | Low | 85-95% |
| **Flat (brute force)** | Exhaustive scan | None | O(n*d) | Medium | 100% |

HNSW (Hierarchical Navigable Small World) is the dominant algorithm for production embedding search, offering the best balance of accuracy and query speed.

### Embedding Operations

Embeddings support algebraic operations that capture semantic relationships:

```elixir
defmodule PrismaticIntelligence.Embedding do
  @moduledoc """
  Embedding operations for semantic similarity computation.
  Provides vector arithmetic, similarity scoring, and clustering.
  """

  @type vector :: [float()]

  @spec cosine_similarity(vector(), vector()) :: float()
  def cosine_similarity(vec_a, vec_b) when length(vec_a) == length(vec_b) do
    dot = dot_product(vec_a, vec_b)
    norm_a = :math.sqrt(dot_product(vec_a, vec_a))
    norm_b = :math.sqrt(dot_product(vec_b, vec_b))

    case norm_a * norm_b do
      0.0 -> 0.0
      denominator -> dot / denominator
    end
  end

  @spec dot_product(vector(), vector()) :: float()
  def dot_product(vec_a, vec_b) do
    vec_a
    |> Enum.zip(vec_b)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  @spec find_nearest(vector(), [{term(), vector()}], non_neg_integer()) :: [{term(), float()}]
  def find_nearest(query_vec, candidates, k \\ 10) do
    candidates
    |> Enum.map(fn {id, vec} ->
      {id, cosine_similarity(query_vec, vec)}
    end)
    |> Enum.sort_by(fn {_id, sim} -> sim end, :desc)
    |> Enum.take(k)
  end

  @spec centroid([vector()]) :: vector()
  def centroid(vectors) when length(vectors) > 0 do
    dim = length(hd(vectors))
    count = length(vectors)

    vectors
    |> Enum.reduce(List.duplicate(0.0, dim), fn vec, acc ->
      Enum.zip_with(acc, vec, &(&1 + &2))
    end)
    |> Enum.map(&(&1 / count))
  end
end
```

## Implementation in Prismatic Platform

The Prismatic Platform uses embeddings across multiple intelligence and search capabilities:

### Meilisearch Hybrid Search

Meilisearch provides hybrid keyword-vector search over the platform's 11,308 documentation files, combining traditional BM25 keyword scoring with semantic embedding similarity:

```elixir
defmodule PrismaticStorage.Meilisearch.EmbeddingSearch do
  @moduledoc """
  Hybrid search combining keyword matching with embedding similarity.
  """

  @spec hybrid_search(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def hybrid_search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    semantic_ratio = Keyword.get(opts, :semantic_ratio, 0.5)

    body = %{
      q: query,
      limit: limit,
      hybrid: %{
        semanticRatio: semantic_ratio,
        embedder: "default"
      }
    }

    PrismaticStorage.Meilisearch.Client.search("documents", body)
  end
end
```

### OSINT Entity Resolution

The OSINT framework generates entity embeddings for cross-source intelligence correlation:

| Embedding Use Case | Model | Dimensions | Purpose |
|-------------------|-------|-----------|---------|
| Document search | nomic-embed-text | 768 | Semantic search over 11,308 docs |
| Code similarity | qwen3-coder | 768 | Finding similar Elixir patterns |
| Entity resolution | e5-large-v2 | 1024 | Cross-source entity matching |
| Knowledge graph | node2vec (custom) | 128 | Graph node embeddings for KuzuDB |
| Anomaly detection | all-MiniLM-L6 | 384 | Detecting unusual OSINT signals |

### Ollama Local Embedding

The platform runs local embedding models through Ollama, avoiding external API dependencies:

```elixir
defmodule PrismaticAI.Ollama.Embeddings do
  @moduledoc """
  Local embedding generation through Ollama.
  Supports multiple models for different use cases.
  """

  @spec embed(String.t(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def embed(text, opts \\ []) do
    model = Keyword.get(opts, :model, "nomic-embed-text")

    body = %{model: model, prompt: text}

    case Req.post("#{ollama_url()}/api/embeddings", json: body) do
      {:ok, %{status: 200, body: %{"embedding" => vector}}} ->
        {:ok, vector}

      {:error, reason} ->
        {:error, {:embedding_failed, reason}}
    end
  end

  @spec embed_batch([String.t()], keyword()) :: {:ok, [[float()]]} | {:error, term()}
  def embed_batch(texts, opts \\ []) do
    texts
    |> Task.async_stream(
      fn text -> embed(text, opts) end,
      max_concurrency: 4,
      timeout: :timer.seconds(30)
    )
    |> Enum.reduce_while({:ok, []}, fn
      {:ok, {:ok, vec}}, {:ok, acc} -> {:cont, {:ok, [vec | acc]}}
      {:ok, {:error, reason}}, _ -> {:halt, {:error, reason}}
      {:exit, reason}, _ -> {:halt, {:error, {:task_exit, reason}}}
    end)
    |> case do
      {:ok, vecs} -> {:ok, Enum.reverse(vecs)}
      error -> error
    end
  end

  defp ollama_url do
    Application.get_env(:prismatic_ai, :ollama_url, "http://localhost:11434")
  end
end
```

## Comparison with Alternatives

| Representation | Semantic Awareness | Storage Size | Query Speed | Best For |
|---------------|-------------------|--------------|-------------|----------|
| **Dense embeddings** | High (learned) | Medium (768-4096 floats) | Fast (ANN) | Semantic search, similarity |
| **Sparse embeddings (TF-IDF)** | None (keyword) | Large (vocabulary-sized) | Fast (inverted index) | Exact keyword matching |
| **Hybrid (BM25 + embeddings)** | High | Large | Medium | Production search systems |
| **Knowledge graph** | Structured | Variable | Medium (traversal) | Explicit relationships |
| **Bag of words** | None | Large | Fast | Simple classification |

## Best Practices

1. **Choose Models by Use Case**: Use smaller, faster models (MiniLM) for real-time search and larger models (e5-large) for batch entity resolution where accuracy matters more than latency.

2. **Normalize Vectors**: Always normalize embeddings to unit length before storing in vector indices. This ensures cosine similarity equals dot product, simplifying computation.

3. **Chunk Long Documents**: Embedding models have context window limits. Split long documents into overlapping chunks (512-1024 tokens with 10-20% overlap) and embed each chunk separately.

4. **Cache Embeddings**: Embedding computation is expensive. Cache vectors in ETS or Meilisearch and re-embed only when source content changes.

5. **Monitor Embedding Quality**: Track retrieval precision and recall metrics. Embedding quality degrades for domains far from the model's training data distribution.

6. **Use Local Models for Privacy**: Ollama enables local embedding generation without sending data to external APIs, critical for OSINT and security-sensitive content.

## Use Cases

- **Semantic Documentation Search**: Finding relevant documentation across 11,308 files using meaning-based queries rather than exact keyword matching.

- **OSINT Entity Resolution**: Matching entities across intelligence sources (company names, person names, addresses) that may be written differently but refer to the same entity.

- **Code Similarity Detection**: Finding similar Elixir patterns and implementations across the platform's 6,652 source files for refactoring and deduplication.

- **Anomaly Detection**: Identifying unusual signals in OSINT data streams by measuring distance from cluster centroids in the embedding space.

- **Knowledge Graph Enrichment**: Generating node embeddings for KuzuDB graph nodes to predict missing relationships and detect anomalous graph structures.

## Related Concepts

- [Vector Database](@/glossary/vector-database.md) - Storage system optimized for embedding similarity search
- [Meilisearch](@/glossary/meilisearch.md) - Search engine providing hybrid keyword-vector retrieval
- [Ollama](@/glossary/ollama.md) - Local AI runtime generating embeddings from platform models
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph structure enriched by entity embeddings
- [Entity Resolution](@/glossary/entity-resolution.md) - Identity matching using embedding similarity
- [OSINT](@/glossary/osint.md) - Intelligence operations leveraging embedding-based correlation
- [KuzuDB](@/glossary/kuzudb.md) - Graph database with node embedding integration

## See Also

- [prismatic_ollama](../../../apps/prismatic_ollama/README.md) -- Local embedding generation via Ollama models
- [prismatic_storage_meilisearch](../../../apps/prismatic_storage_meilisearch/README.md) -- Hybrid keyword-vector search using embeddings
- [prismatic_storage_kuzudb](../../../apps/prismatic_storage_kuzudb/README.md) -- Graph node embeddings for relationship prediction
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT entity resolution using embedding similarity
- [prismatic_mycelial_nx](../../../apps/prismatic_mycelial_nx/README.md) -- Nx-based tensor operations for embedding computation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
+++
title = "Vector Database"
weight = 48
[extra]
category = "storage"
description = "Database optimized for storing and querying high-dimensional vector embeddings"
related_terms = ["knowledge-graph", "ontology", "ollama", "postgresql", "entity-resolution", "confidence-scoring"]
+++

## Definition

A vector database is a specialized storage system optimized for indexing and querying high-dimensional vector embeddings -- dense numeric arrays that encode the semantic meaning of text, images, code, or other data into a geometric space where similar items are located near each other. In a vector space, the sentence "the server is vulnerable to SQL injection" is represented as a point in (typically) 384 to 4,096 dimensional space. Other sentences about SQL injection vulnerabilities will be nearby in this space, even if they use completely different words. This property -- that semantic similarity maps to geometric proximity -- is what makes vector databases transformative for search, recommendation, and retrieval-augmented generation (RAG).

Traditional keyword-based search engines match exact terms: a query for "SQL injection" finds documents containing those exact words. Vector search operates on meaning: a query about "database input sanitization flaws" would find documents about SQL injection even without the exact term, because the embeddings of semantically related concepts are geometrically close. This semantic matching is particularly valuable for OSINT intelligence synthesis, where the same vulnerability, threat actor, or infrastructure pattern may be described using vastly different terminology across sources.

The Prismatic Platform integrates vector capabilities through two complementary systems. Meilisearch provides hybrid search combining keyword matching (BM25) with semantic vector similarity, enabling searches that benefit from both exact term matching and semantic understanding. [PostgreSQL](@/glossary/postgresql.md) with the pgvector extension provides vector storage and similarity search within the relational database, enabling combined relational-and-vector queries. The [Ollama](@/glossary/ollama.md) integration generates embeddings locally using models like qwen3-coder, enabling privacy-preserving semantic search without sending data to external APIs.

## Vector Embeddings

### How Embeddings Work

An embedding model (a neural network) transforms input data into a fixed-length vector. The model is trained so that semantically similar inputs produce similar vectors:

```
Input: "HTTPS certificate expired"     -> [0.12, -0.34, 0.78, ..., 0.56]  (384 dims)
Input: "SSL cert past expiry date"     -> [0.11, -0.33, 0.79, ..., 0.55]  (similar!)
Input: "Elixir GenServer pattern"      -> [-0.45, 0.67, -0.12, ..., 0.89] (different)
```

### Embedding Models in Prismatic

| Model | Dimensions | Speed | Use Case |
|-------|-----------|-------|----------|
| `nomic-embed-text` | 768 | ~50ms | General text embedding |
| `all-minilm` | 384 | ~20ms | Lightweight semantic search |
| `qwen3-coder` (embedding mode) | 1,024 | ~100ms | Code and technical content |
| `mxbai-embed-large` | 1,024 | ~80ms | High-quality multilingual |

All embedding generation runs locally through [Ollama](@/glossary/ollama.md), ensuring that sensitive OSINT data, security assessments, and agent specifications never leave the platform's infrastructure.

```elixir
defmodule PrismaticSearch.Embeddings do
  @moduledoc "Generate vector embeddings using local Ollama models."

  @default_model "nomic-embed-text"

  @spec embed(String.t(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def embed(text, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)

    case Ollama.embeddings(model, text) do
      {:ok, %{embedding: vector}} -> {:ok, vector}
      {:error, reason} -> {:error, {:embedding_failed, reason}}
    end
  end

  @spec embed_batch([String.t()], keyword()) :: {:ok, [[float()]]} | {:error, term()}
  def embed_batch(texts, opts \\ []) do
    texts
    |> Task.async_stream(&embed(&1, opts), max_concurrency: 4)
    |> Enum.reduce_while({:ok, []}, fn
      {:ok, {:ok, vec}}, {:ok, acc} -> {:cont, {:ok, [vec | acc]}}
      {:ok, {:error, _} = err}, _acc -> {:halt, err}
    end)
    |> case do
      {:ok, vecs} -> {:ok, Enum.reverse(vecs)}
      error -> error
    end
  end
end
```

## Similarity Metrics

Vector databases support multiple distance/similarity metrics for comparing embeddings:

| Metric | Formula | Properties | When to Use |
|--------|---------|-----------|-------------|
| **Cosine similarity** | cos(A,B) = (A.B) / (\|A\|\|B\|) | Direction-based; magnitude-invariant | Most text embeddings (default) |
| **Euclidean distance** | L2(A,B) = sqrt(sum((ai-bi)^2)) | Magnitude-sensitive | When vector magnitude matters |
| **Dot product** | A.B = sum(ai*bi) | Fastest; assumes normalized vectors | Pre-normalized embeddings |
| **Manhattan distance** | L1(A,B) = sum(\|ai-bi\|) | Robust to outlier dimensions | Sparse feature vectors |

The Prismatic Platform uses cosine similarity as its default metric because most text embedding models are trained to optimize cosine similarity between semantically related texts. For specialized use cases (e.g., comparing embedding magnitudes for [confidence scoring](@/glossary/confidence-scoring.md)), Euclidean distance is available.

## Approximate Nearest Neighbor (ANN) Algorithms

Exact nearest neighbor search in high-dimensional spaces is computationally prohibitive (O(n*d) for n vectors of d dimensions). Vector databases use approximate algorithms that trade a small accuracy loss for dramatic speed improvements:

| Algorithm | Approach | Speed | Accuracy | Memory |
|-----------|----------|-------|----------|--------|
| **HNSW** | Hierarchical navigable small world graph | Very fast | ~95-99% recall | High (graph overhead) |
| **IVF** | Inverted file index with quantization | Fast | ~90-95% recall | Medium |
| **PQ** | Product quantization | Moderate | ~85-90% recall | Low (compressed) |
| **Flat** | Brute-force exact search | Slow | 100% recall | Low (no index) |

Meilisearch uses HNSW internally for its vector search, providing sub-millisecond query times on collections of millions of documents. PostgreSQL's pgvector extension supports both HNSW and IVF-Flat index types:

```sql
-- Create a vector column in PostgreSQL
ALTER TABLE osint_documents ADD COLUMN embedding vector(768);

-- Create HNSW index for fast similarity search
CREATE INDEX ON osint_documents
  USING hnsw (embedding vector_cosine_ops)
  WITH (m = 16, ef_construction = 64);

-- Find 10 most similar documents
SELECT id, title, 1 - (embedding <=> query_embedding) AS similarity
FROM osint_documents
ORDER BY embedding <=> query_embedding
LIMIT 10;
```

## Hybrid Search Architecture

The Prismatic Platform combines vector similarity with keyword matching for optimal search quality:

```
Query: "expired SSL certificates on example.com"
    |
    +---> Keyword Search (BM25)
    |     Matches: "SSL", "certificates", "example.com"
    |     Score: relevance based on term frequency
    |
    +---> Vector Search (Cosine Similarity)
    |     Matches: semantically similar documents
    |     Score: embedding distance to query embedding
    |
    +---> Fusion (Reciprocal Rank Fusion)
          Combines both rankings into final result set
          Benefits: exact matches + semantic understanding
```

### Meilisearch Hybrid Search Integration

```elixir
defmodule PrismaticSearch.Hybrid do
  @moduledoc "Hybrid keyword + semantic search via Meilisearch."

  def search(index, query, opts \\ []) do
    # Generate query embedding
    {:ok, query_vector} = PrismaticSearch.Embeddings.embed(query)

    # Hybrid search: combines BM25 keyword + vector similarity
    Meilisearch.search(index, query,
      vector: query_vector,
      hybrid: %{
        semantic_ratio: Keyword.get(opts, :semantic_ratio, 0.5),
        embedder: "default"
      },
      limit: Keyword.get(opts, :limit, 20),
      filter: Keyword.get(opts, :filter, nil)
    )
  end
end
```

## Use Cases in Prismatic

### OSINT Intelligence Search

Vector search enables analysts to find relevant intelligence using natural language queries rather than exact keyword matching:

| Query | Keyword Result | Vector Result |
|-------|---------------|---------------|
| "database injection vulnerabilities" | Documents with those exact terms | Also finds SQLi, NoSQLi, LDAP injection docs |
| "expired cryptographic certificates" | Documents with "expired certificates" | Also finds TLS expiry, SSL renewal, cert rotation docs |
| "suspicious network traffic patterns" | Exact term matches only | Also finds anomaly detection, C2 communication, beaconing docs |

### Agent Specification Similarity

With 400+ [agents](@/glossary/agent.md) in the platform, vector search enables finding agents with similar capabilities:

```elixir
# Find agents similar to a given agent's specification
def find_similar_agents(agent_id, top_k \\ 5) do
  agent_spec = load_agent_spec(agent_id)
  {:ok, embedding} = PrismaticSearch.Embeddings.embed(agent_spec.description)

  PrismaticSearch.Hybrid.search("agents",
    agent_spec.description,
    limit: top_k + 1,  # +1 to exclude self
    filter: "id != #{agent_id}"
  )
end
```

### Semantic Deduplication

Vector similarity detects near-duplicate content that keyword matching misses, supporting [entity resolution](@/glossary/entity-resolution.md):

```elixir
def detect_near_duplicates(documents, threshold \\ 0.92) do
  embeddings = Enum.map(documents, fn doc ->
    {:ok, vec} = PrismaticSearch.Embeddings.embed(doc.content)
    {doc.id, vec}
  end)

  for {id_a, vec_a} <- embeddings,
      {id_b, vec_b} <- embeddings,
      id_a < id_b,
      cosine_similarity(vec_a, vec_b) >= threshold do
    {id_a, id_b, cosine_similarity(vec_a, vec_b)}
  end
end
```

## Vector Storage Architecture

```
+-------------------------------------------------+
|              Prismatic Vector Layer               |
|                                                   |
|  +-------------+  +-----------+  +-------------+ |
|  | Meilisearch |  | pgvector  |  |   Ollama    | |
|  | (Hybrid     |  | (SQL +    |  | (Embedding  | |
|  |  Search)    |  |  Vector)  |  |  Generation)| |
|  +------+------+  +-----+-----+  +------+------+ |
|         |               |               |         |
|  Full-text +      Relational +     Local AI       |
|  semantic search  vector queries   embedding      |
+-------------------------------------------------+
```

| Component | Role | Strengths |
|-----------|------|-----------|
| **Meilisearch** | Primary search engine | Hybrid search, typo tolerance, faceted filtering |
| **pgvector** | Relational vector queries | SQL joins with vector similarity, ACID transactions |
| **Ollama** | Embedding generation | Local execution, privacy preservation, multiple models |

## Trade-offs and Limitations

| Trade-off | Description | Mitigation |
|-----------|-------------|------------|
| **Embedding quality** | Results are only as good as the embedding model | Use domain-appropriate models; fine-tune if needed |
| **Dimensionality curse** | High dimensions make distance metrics less discriminative | Dimensionality reduction (PCA); appropriate dimension count |
| **Index build time** | HNSW index construction is expensive | Incremental updates; offline index rebuilding |
| **Memory overhead** | 768-dim float32 vectors: ~3KB per document | Quantization; pgvector's halfvec (float16) |
| **Semantic drift** | Embedding models have training cutoffs | Regular model updates; domain-specific fine-tuning |

## Comparison with Knowledge Graphs

Vector databases and [knowledge graphs](@/glossary/knowledge-graph.md) serve complementary roles:

| Dimension | Vector Database | Knowledge Graph |
|-----------|----------------|-----------------|
| **Representation** | Dense numeric vectors | Nodes, edges, properties |
| **Query type** | "Find similar items" | "Find connected items" |
| **Relationships** | Implicit (geometric proximity) | Explicit (typed edges) |
| **Reasoning** | Statistical similarity | Logical traversal and inference |
| **Best for** | Semantic search, deduplication | Relationship discovery, path analysis |

The Prismatic Platform uses both: vector search for finding semantically relevant intelligence, and knowledge graphs for mapping structural relationships between entities.

## Related Terms

- [Knowledge Graph](@/glossary/knowledge-graph.md) -- Complementary structured knowledge representation using explicit relationships
- [Ontology](@/glossary/ontology.md) -- Formal entity type definitions that guide vector embedding strategies
- [Ollama](@/glossary/ollama.md) -- Local AI runtime generating vector embeddings for privacy-preserving search
- [PostgreSQL](@/glossary/postgresql.md) -- Relational database with pgvector extension for combined SQL and vector queries
- [Entity Resolution](@/glossary/entity-resolution.md) -- Deduplication enhanced by vector similarity detection
- [Confidence Scoring](@/glossary/confidence-scoring.md) -- Similarity scores used as confidence signals in entity matching
- [Agent](@/glossary/agent.md) -- AIAD agents whose specifications are vector-indexed for similarity search
- [Shodan](@/glossary/shodan.md) -- OSINT source whose intelligence is vector-indexed for semantic search
- [Censys](@/glossary/censys.md) -- OSINT source feeding the vector-searchable intelligence corpus
- [Attack Surface](@/glossary/attack-surface.md) -- Security domain whose intelligence benefits from semantic search

## See Also

- [Technologies](@/technologies/_index.md) -- Storage technology stack including vector capabilities
- [Architecture](@/architecture/_index.md) -- Search and retrieval architecture design

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
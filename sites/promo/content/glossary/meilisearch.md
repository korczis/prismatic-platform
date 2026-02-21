+++
title = "Meilisearch"
weight = 47
[extra]
description = "Full-text search engine with typo tolerance and instant results"
category = "storage"
related_terms = ["adapter-pattern", "ets", "kuzudb", "osint", "elixir"]
+++

## Definition

Meilisearch is an open-source, full-text search engine designed to provide instant, typo-tolerant search experiences with sub-50 millisecond response times. Built in Rust for performance and safety, Meilisearch indexes documents as schemaless JSON objects and returns relevance-ranked results using a configurable ranking pipeline that considers word proximity, typo distance, attribute weight, and exact match status. The engine automatically detects document languages, handles synonym expansion, supports faceted filtering, and provides prefix search -- enabling "search-as-you-type" interfaces where results appear before the user finishes typing.

Unlike Elasticsearch, which targets log analytics, distributed search at scale, and complex query DSLs, Meilisearch is optimized for a specific use case: instant, user-facing search across document collections of moderate size (millions of documents). This focus enables a dramatically simpler API (RESTful HTTP, no query DSL), zero-configuration deployment (single binary, no cluster management), and built-in features that Elasticsearch requires plugins for (typo tolerance, language detection, faceted search). The tradeoff is that Meilisearch does not support the complex aggregation pipelines, distributed sharding, or real-time log ingestion workflows that Elasticsearch handles.

Meilisearch's architecture uses a custom inverted index implementation optimized for prefix matching and typo tolerance. Documents are tokenized, and each token's prefixes are stored in a finite-state transducer (FST) that enables constant-time lookup of all tokens within a configurable edit distance. This data structure is what makes sub-50ms typo-tolerant search possible -- even when a user misspells a query term, the FST efficiently identifies all matching terms within the allowed edit distance without scanning the entire vocabulary.

## Overview

Full-text search is a fundamental capability for any platform that manages textual content at scale. The Prismatic Platform, with its 11,308 documentation files, 434 agent definitions, OSINT intelligence products, asset inventories, and glossary entries, requires search infrastructure that can handle diverse content types, multiple languages, and approximate matching for entity names that frequently appear in variant spellings, transliterations, and abbreviations.

### Search Pipeline

```
User Query: "prsmatic permeter"
         |
         v
    Query Analysis
    - Tokenization: ["prsmatic", "permeter"]
    - Language detection: English
         |
         v
    Typo Tolerance (FST lookup)
    - "prsmatic" -> "prismatic" (edit distance 1)
    - "permeter" -> "perimeter" (edit distance 1)
         |
         v
    Index Lookup (inverted index)
    - Documents containing "prismatic" AND "perimeter"
         |
         v
    Ranking Pipeline
    1. Words: both terms present
    2. Typo: penalty for 2 corrections
    3. Proximity: terms adjacent score higher
    4. Attribute: title matches rank above body
    5. Sort: relevance score descending
         |
         v
    Results (< 50ms)
```

### Ranking Rules

Meilisearch applies ranking rules in configurable priority order:

| Rule | Description | Default Priority |
|------|-------------|-----------------|
| **Words** | Documents containing more query terms rank higher | 1 (highest) |
| **Typo** | Documents matched with fewer typo corrections rank higher | 2 |
| **Proximity** | Documents where query terms appear closer together rank higher | 3 |
| **Attribute** | Matches in higher-priority attributes (title > body) rank higher | 4 |
| **Sort** | Custom sort criteria (date, relevance score) | 5 |
| **Exactness** | Documents with exact (non-typo-corrected) matches rank higher | 6 |

## Technical Details

### Document Indexing

Meilisearch indexes schemaless JSON documents into typed indexes:

```json
{
  "uid": "agents",
  "primaryKey": "id",
  "searchableAttributes": ["name", "description", "specialization", "domain"],
  "filterableAttributes": ["tier", "domain", "status", "classification"],
  "sortableAttributes": ["name", "tier", "updated_at"],
  "displayedAttributes": ["*"],
  "typoTolerance": {
    "enabled": true,
    "minWordSizeForTypos": {
      "oneTypo": 4,
      "twoTypos": 8
    }
  }
}
```

### Index Configuration

| Setting | Purpose | Example Value |
|---------|---------|---------------|
| **searchableAttributes** | Fields included in search, ordered by priority | `["name", "description", "tags"]` |
| **filterableAttributes** | Fields available for faceted filtering | `["category", "status", "tier"]` |
| **sortableAttributes** | Fields available for custom sorting | `["name", "updated_at", "score"]` |
| **synonyms** | Term equivalences for search expansion | `{"EASM": ["attack surface"], "NM/ND": ["no mercy"]}` |
| **stopWords** | Common words excluded from search | `["the", "a", "an", "is", "at"]` |
| **distinctAttribute** | Deduplicate results by field | `"entity_id"` |

### API Interface

| Operation | Method | Endpoint | Description |
|-----------|--------|----------|-------------|
| **Search** | POST | `/indexes/{uid}/search` | Full-text search with filters |
| **Add documents** | POST | `/indexes/{uid}/documents` | Index new documents |
| **Update documents** | PUT | `/indexes/{uid}/documents` | Update existing documents |
| **Delete documents** | DELETE | `/indexes/{uid}/documents/{id}` | Remove documents |
| **Get settings** | GET | `/indexes/{uid}/settings` | Retrieve index configuration |
| **Update settings** | PATCH | `/indexes/{uid}/settings` | Modify index configuration |
| **Get task** | GET | `/tasks/{uid}` | Check async operation status |

## Implementation in Prismatic Platform

Meilisearch is integrated through the `prismatic_storage_meilisearch` adapter, providing full-text search capabilities across the platform's content domains:

```elixir
defmodule PrismaticStorage.Meilisearch.Adapter do
  @moduledoc """
  Meilisearch storage adapter implementing the PrismaticStorage behaviour
  for full-text search with typo tolerance and faceted filtering.
  """

  @behaviour PrismaticStorage.Behaviour

  alias PrismaticStorage.Meilisearch.Client
  alias PrismaticStorage.Meilisearch.IndexManager

  @default_limit 20
  @search_timeout_ms 5_000

  @type search_opts :: %{
    filter: String.t() | nil,
    sort: list(String.t()) | nil,
    limit: pos_integer(),
    offset: non_neg_integer(),
    facets: list(String.t()) | nil
  }

  @spec search(String.t(), String.t(), search_opts()) :: {:ok, map()} | {:error, term()}
  def search(index, query, opts \\ %{}) do
    start_time = System.monotonic_time()

    params = %{
      q: query,
      limit: Map.get(opts, :limit, @default_limit),
      offset: Map.get(opts, :offset, 0),
      filter: Map.get(opts, :filter),
      sort: Map.get(opts, :sort),
      facets: Map.get(opts, :facets),
      attributesToHighlight: ["*"],
      highlightPreTag: "<mark>",
      highlightPostTag: "</mark>"
    }

    result = Client.post("/indexes/#{index}/search", params)

    :telemetry.execute(
      [:prismatic, :storage, :meilisearch, :search],
      %{duration: System.monotonic_time() - start_time},
      %{index: index, query_length: String.length(query)}
    )

    result
  end

  @spec index_documents(String.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def index_documents(index, documents) do
    Client.post("/indexes/#{index}/documents", documents)
  end

  @spec configure_index(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def configure_index(index, settings) do
    Client.patch("/indexes/#{index}/settings", settings)
  end
end
```

### OSINT Entity Search

```elixir
defmodule PrismaticStorage.Meilisearch.OSINTSearch do
  @moduledoc """
  OSINT-specific search operations leveraging Meilisearch's typo
  tolerance for entity matching across name variations and transliterations.
  """

  alias PrismaticStorage.Meilisearch.Adapter

  @spec search_entities(String.t(), keyword()) :: {:ok, list(map())}
  def search_entities(query, opts \\ []) do
    entity_type = Keyword.get(opts, :type)
    filter = if entity_type, do: "entity_type = #{entity_type}", else: nil

    Adapter.search("osint_entities", query, %{
      filter: filter,
      limit: Keyword.get(opts, :limit, 20),
      facets: ["entity_type", "source", "risk_level"]
    })
  end

  @spec fuzzy_entity_match(String.t(), float()) :: {:ok, list(map())}
  def fuzzy_entity_match(entity_name, min_score \\ 0.7) do
    case search_entities(entity_name, limit: 50) do
      {:ok, %{"hits" => hits}} ->
        matches =
          hits
          |> Enum.filter(&(&1["_rankingScore"] >= min_score))
          |> Enum.map(&normalize_match/1)

        {:ok, matches}

      error ->
        error
    end
  end
end
```

## Comparison with Alternatives

| Feature | Meilisearch | Elasticsearch | Algolia | Typesense | PostgreSQL FTS |
|---------|-------------|---------------|---------|-----------|----------------|
| **Typo tolerance** | Built-in, automatic | Plugin-dependent | Built-in | Built-in | None (manual) |
| **Response time** | < 50ms | 50-200ms | < 50ms | < 50ms | 100-500ms |
| **Setup complexity** | Single binary | JVM cluster, configuration | Cloud SaaS | Single binary | Existing DB |
| **Query language** | Simple REST API | Complex Query DSL | REST API | REST API | SQL |
| **Scalability** | Single node (millions) | Distributed (billions) | Cloud-managed | Single + replica | Table-limited |
| **Cost** | Free (self-hosted) | Free (self-hosted) + ops | Per-search pricing | Free (self-hosted) | Free (existing) |
| **Language** | Rust | Java | Proprietary | C++ | C |
| **Best for** | User-facing instant search | Log analytics, complex queries | SaaS search | User-facing search | Simple search needs |

## Best Practices

1. **Prioritize Searchable Attributes**: Order searchable attributes by importance (title first, description second, tags third). Meilisearch uses attribute position as a ranking signal, so matches in higher-priority attributes score higher.

2. **Configure Synonyms for Domain Terms**: Define synonyms for domain-specific abbreviations and alternate terms. Map "EASM" to "external attack surface management", "NM/ND" to "no mercy no doubts", and "OSINT" to "open source intelligence" to ensure users find content regardless of terminology preference.

3. **Use Filterable Attributes Sparingly**: Only mark attributes as filterable when faceted search is needed. Each filterable attribute increases index size and indexing time. For the platform, category, status, tier, and domain are essential filters.

4. **Batch Document Updates**: Index documents in batches rather than individually. Meilisearch processes document additions asynchronously, and batch operations reduce API call overhead and improve indexing throughput.

5. **Monitor Index Health**: Track index size, document count, and search latency as telemetry metrics. Set alerts for search latency exceeding 50ms, which indicates index optimization is needed.

6. **Implement Search Analytics**: Log search queries and click-through patterns to identify missing content, poorly ranking documents, and common misspellings that should be added as synonyms.

## Use Cases

- **Agent Documentation Search**: The 11,308 platform documentation files are indexed in Meilisearch, providing instant search across agent definitions, command references, architecture documents, and glossary entries with typo tolerance for technical terms.

- **OSINT Entity Matching**: Entity names from sanctions lists, business registries, and intelligence reports are matched using Meilisearch's typo tolerance to handle name variations, transliterations (Cyrillic to Latin), and abbreviations common in multi-language OSINT data.

- **Asset Inventory Search**: Prismatic Perimeter's asset inventory (domains, IP addresses, certificates, services) is searchable through Meilisearch, enabling rapid asset lookup during investigation workflows.

- **Platform-Wide Content Discovery**: A unified search interface indexes content across all platform sections -- agents, commands, applications, capabilities, teams -- providing a single entry point for finding any platform resource.

- **Glossary Term Lookup**: The glossary (127+ terms) is indexed with synonyms and related term expansion, ensuring that searching for "OTP" also surfaces "Open Telecom Platform" and "supervision tree" entries.

## Related Concepts

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Unified storage interface including Meilisearch adapter
- [ETS](@/glossary/ets.md) - Complementary in-memory caching layer
- [KuzuDB](@/glossary/kuzudb.md) - Complementary graph database for relationship queries
- [OSINT](@/glossary/osint.md) - Domain benefiting from typo-tolerant entity search
- [Elixir](@/glossary/elixir.md) - Platform language with native Meilisearch client integration
- [PostgreSQL](@/glossary/postgresql.md) - Relational database with basic full-text search capabilities
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Graph representation complemented by full-text search

## See Also

- [prismatic_storage_meilisearch](../../../apps/prismatic_storage_meilisearch/README.md) -- Meilisearch storage adapter
- [prismatic_storage_core](../../../apps/prismatic_storage_core/README.md) -- Searchable behaviour definition
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT data indexed for full-text search
- [prismatic_web](../../../apps/prismatic_web/README.md) -- Web interface with search-powered dashboards
- [Architecture](@/architecture/_index.md) -- Search architecture and storage layer integration
- [Capabilities](@/capabilities/_index.md) -- Search and content discovery capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
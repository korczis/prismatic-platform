+++
title = "Full-Text Index"
description = "A specialized data structure that enables efficient searching of text content by tokenizing documents into terms and building inverted indexes that map terms to their containing documents."
weight = 50

[extra]
category = "database"
tags = ["full-text-index", "search", "inverted-index", "tokenization", "meilisearch", "elasticsearch", "tfidf", "bm25", "stemming", "text-search"]
date_created = "2026-02-23"
date_updated = "2026-02-23"
difficulty = "intermediate"
audience = ["developers", "data-engineers", "architects", "search-engineers"]
related_terms = ["faceted-search", "meilisearch", "index", "tokenization", "inverted-index", "bm25", "elasticsearch"]
key_concepts = ["inverted-index", "tokenization", "stemming", "relevance-scoring", "bm25", "tfidf", "analyzers"]
platforms = ["meilisearch", "elasticsearch", "postgresql", "solr", "beam"]
prerequisites = ["database-indexing", "text-processing", "information-retrieval"]
use_cases = ["document-search", "product-search", "log-search", "osint-data-search", "knowledge-base"]
complexity = "medium"
stability = "mature"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
word_count = 1100
date_modified = "2026-02-23"
keywords = ["Full-Text Index", "search", "inverted index", "glossary", "Prismatic Platform"]
quality_score = 82
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Full-Text Index - Prismatic Platform"
+++

## Definition and Overview

A full-text index is a data structure optimized for searching natural language text content within databases and search engines. Unlike standard database indexes that match exact values or numeric ranges, full-text indexes decompose text documents into individual terms (tokens), apply linguistic transformations (stemming, lowercasing, stop-word removal), and build an inverted index that maps each term to the set of documents containing it. This enables efficient retrieval of documents matching keyword queries, phrase searches, and relevance-ranked results.

The core data structure underlying full-text search is the inverted index (also called a posting list). In a forward index, the mapping goes from document to terms (document -> [term1, term2, ...]). An inverted index reverses this mapping: from term to documents (term -> [doc1, doc3, doc7, ...]). This inversion is what makes search fast -- to find documents containing a term, the engine looks up the term in the inverted index and immediately obtains the list of matching documents without scanning every document.

Full-text indexes are essential for applications that search over unstructured or semi-structured text: document management systems, e-commerce product catalogs, knowledge bases, log analysis tools, and OSINT intelligence platforms. The difference between a naive text search (sequential scan with string matching) and an indexed search can be orders of magnitude: scanning 10 million documents takes seconds, while an inverted index lookup returns results in milliseconds regardless of collection size.

## Technical Deep Dive

### Indexing Pipeline

| Stage | Operation | Example |
|-------|-----------|---------|
| **Tokenization** | Split text into individual terms | "full-text search" -> ["full", "text", "search"] |
| **Normalization** | Lowercase, remove diacritics | "Praha" -> "praha", "cafe" -> "cafe" |
| **Stop-word removal** | Remove common words | "the", "is", "at" removed |
| **Stemming/Lemmatization** | Reduce to root form | "searching" -> "search", "companies" -> "company" |
| **Index building** | Create inverted index entries | "search" -> [doc1:pos3, doc5:pos1, doc8:pos7] |

### Inverted Index Structure

```
Term Dictionary:
  "prismatic"  -> PostingList[doc1(tf=3), doc4(tf=1), doc9(tf=5)]
  "osint"      -> PostingList[doc2(tf=2), doc4(tf=4), doc7(tf=1)]
  "security"   -> PostingList[doc1(tf=1), doc2(tf=3), doc9(tf=2)]

Each posting entry contains:
  - Document ID
  - Term frequency (tf) in that document
  - Field positions (for phrase queries)
  - Field weights (title matches scored higher)
```

### Relevance Scoring Algorithms

| Algorithm | Formula Basis | Characteristics |
|-----------|--------------|----------------|
| **TF-IDF** | Term frequency * Inverse document frequency | Classic, simple, well-understood |
| **BM25** | Okapi probabilistic model | Industry standard, handles document length normalization |
| **BM25F** | BM25 with field weights | Different weights for title vs body vs tags |
| **Language Model** | Probabilistic language model with smoothing | Theoretically principled, computationally heavier |

### PostgreSQL vs Dedicated Search Engine

| Feature | PostgreSQL `tsvector` | Meilisearch | Elasticsearch |
|---------|----------------------|-------------|---------------|
| **Typo tolerance** | No | Yes (default) | With fuzzy queries |
| **Faceted search** | Manual | Built-in | Built-in |
| **Real-time indexing** | Immediate | Near real-time | Near real-time |
| **Relevance tuning** | Limited | Rule-based | Extensive DSL |
| **Scalability** | Single node | Single node | Distributed |
| **Czech language** | `czech` dictionary | Language detection | Czech analyzer |
| **Operational complexity** | Already running | Moderate | High |

## Architecture and Implementation

Full-text index architecture involves three runtime components: the indexer (which processes documents and builds the inverted index), the searcher (which processes queries and retrieves matching documents), and the ranker (which scores and orders results by relevance).

The indexer applies the same analysis pipeline to documents as the searcher applies to queries, ensuring that terms are normalized consistently. For example, if the indexer stems "running" to "run", the searcher must also stem the query term "running" to "run" so that the inverted index lookup finds the match. This symmetry is called "index-time/query-time analysis alignment."

For multi-language collections (common in OSINT platforms processing Czech, English, German, and other texts), the analyzer must either detect the language per document and apply the appropriate stemmer, or use a language-agnostic approach (character n-grams, for example) that works across languages with reduced precision.

## Usage in Prismatic Platform

The Prismatic Platform uses Meilisearch as its primary full-text search engine, with PostgreSQL full-text search as a fallback for transactional queries. The Meilisearch adapter provides sub-10ms search with typo tolerance across OSINT tools, DD entities, Academy topics, and glossary terms.

```elixir
defmodule PrismaticStorageMeilisearch.Index do
  @moduledoc """
  Full-text index management for Meilisearch.
  Handles index creation, document ingestion, and
  search configuration for platform content.
  """

  alias PrismaticStorageMeilisearch.Client

  @type index_config :: %{
    uid: String.t(),
    primary_key: String.t(),
    searchable_attributes: list(String.t()),
    filterable_attributes: list(String.t()),
    sortable_attributes: list(String.t()),
    ranking_rules: list(String.t())
  }

  @spec create_index(index_config()) :: {:ok, map()} | {:error, term()}
  def create_index(config) do
    with {:ok, _} <- Client.create_index(config.uid, config.primary_key),
         {:ok, _} <- configure_searchable(config.uid, config.searchable_attributes),
         {:ok, _} <- configure_filterable(config.uid, config.filterable_attributes),
         {:ok, _} <- configure_sortable(config.uid, config.sortable_attributes) do
      {:ok, %{index: config.uid, status: :created}}
    end
  end

  @spec index_documents(String.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def index_documents(index_uid, documents) when is_list(documents) do
    Client.add_documents(index_uid, documents)
  end

  @spec search(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search(index_uid, query, opts \\ []) do
    search_params = %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      offset: Keyword.get(opts, :offset, 0),
      filter: Keyword.get(opts, :filter),
      facets: Keyword.get(opts, :facets),
      attributesToHighlight: Keyword.get(opts, :highlight, ["*"])
    }

    Client.search(index_uid, search_params)
  end

  defp configure_searchable(uid, attrs), do: Client.update_settings(uid, %{searchableAttributes: attrs})
  defp configure_filterable(uid, attrs), do: Client.update_settings(uid, %{filterableAttributes: attrs})
  defp configure_sortable(uid, attrs), do: Client.update_settings(uid, %{sortableAttributes: attrs})
end
```

The platform maintains Meilisearch indexes for OSINT tools (searchable by name, description, category), DD entities (searchable by name, external ID, attributes), and glossary terms (searchable by title, description, content). The OSINT toolbox LiveView connects to Meilisearch for instant search-as-you-type functionality with faceted filtering.

## Cross-References

- **Index** -- General database index concepts
- [Faceted Search](@/glossary/faceted-search.md) -- Multi-dimensional filtering over indexed data
- [Meilisearch](@/glossary/meilisearch.md) -- Search engine used by the platform
- [Tokenization](@/glossary/tokenization.md) -- Text splitting for index building
- **Livebooks**: `storage_data/` notebooks demonstrate full-text search operations
- **Academy**: Topics on information retrieval cover index architectures

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

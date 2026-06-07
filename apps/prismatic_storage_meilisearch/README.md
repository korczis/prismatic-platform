# PrismaticStorageMeilisearch — Fulltextové vyhledávání

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_meilisearch` je **fulltextový vyhledávací adaptér** nad Meilisearch — bleskově rychlým search engine optimalizovaným pro instant-search uživatelské zážitky. Na rozdíl od PostgreSQL `LIKE` nebo Ecto-FTS nabízí **sub-50 ms odezvy** nad miliony dokumentů, **typo tolerance** (uživatel napíše „elixr" a najde se „elixir"), **faceted search** s dynamickými filtry, automatické zvýrazňování shod, synonyma a konfigurovatelné ranking pravidla pro relevanci výsledků.

**Použití na platformě:** glossary search napříč 1500+ termíny, kompendium full-text vyhledávání nad články o EA (epistemické anihilaci), OSINT investigation findings discovery, dokumentační portály, search nad M&A deal artefakty (smlouvy, due diligence reports), katalogová vyhledávání. Adaptér implementuje traits `Storable` (indexace dokumentu), `Identifiable`, `Queryable` (search s filtry/facetami) a `Streamable` (bulk indexace přes 10 000 dokumentů/s).

**Klíčové schopnosti:** real-time „search-as-you-type" experience, fuzzy matching s konfigurovatelnou edit-distance, vícejazyčný analyzér s podporou 30+ jazyků (česky-friendly s diakritikou), stop-words listy per language, synonyma (`"js" => ["javascript"]`), customizable ranking rules (`words → typo → proximity → attribute → sort → exactness`), faceted aggregations s počty pro filtry kategorií.

**Operační kontext:** běží jako externí Meilisearch server (HTTP API, default `localhost:7700`), nasazení podporováno přes `/deploy-meilisearch` skill. V platform routingu funguje jako **search failover target** — primární je Meilisearch, fallback je ETS pro degradovaný režim. Konfigurace v `config :prismatic_storage_meilisearch` zahrnuje `host`, `api_key` ze System.get_env, `timeout` a `pool_size`. Doctrine NMND vyžaduje sub-50 ms odezvy a atomické index updates.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Original English content

# PrismaticStorageMeilisearch
## Abstract

Meilisearch search engine integration for full-text search, faceting, and relevance-ranked result discovery.

High-performance full-text search adapter using Meilisearch for instant search experiences.

---

## Overview

PrismaticStorageMeilisearch provides a storage adapter implementation for Meilisearch, a lightning-fast search engine optimized for instant search experiences. This adapter excels at full-text search, typo tolerance, and faceted search across large document collections. For example, it's ideal for e-commerce product search, documentation sites, and content discovery platforms.

## Traits Implemented

- **Storable**: Document indexing and storage with automatic schema inference
- **Identifiable**: Document ID management and existence checks
- **Queryable**: Full-text search with typo tolerance and filtering
- **Streamable**: Bulk document processing and streaming search results


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Usage Examples

### Basic Document Operations

```elixir
# Index a document for search
document = %{
  title: "Advanced Elixir Programming",
  content: "Learn about GenServers, OTP, and distributed systems",
  category: "programming",
  tags: ["elixir", "otp", "concurrency"]
}
{:ok, _} = PrismaticStorage.put(:meilisearch, "docs:123", document)

# Retrieve document by ID
{:ok, doc} = PrismaticStorage.get(:meilisearch, "docs:123")
```elixir

### Full-Text Search Example

```elixir
# Search with typo tolerance
search_query = %{
  q: "elixr programming",  # Note the typo in "elixir"
  limit: 20,
  attributesToHighlight: ["title", "content"]
}

{:ok, results} = PrismaticStorage.query(:meilisearch, search_query)

# Results will include documents matching "elixir programming"
# despite the typo, with highlighted search terms
```text

### Advanced Search with Filters Example

```elixir
# Faceted search with filters
search_query = %{
  q: "distributed systems",
  filter: "category = programming AND tags IN [elixir, otp]",
  facets: ["category", "tags"],
  sort: ["_score:desc", "created_at:desc"]
}

{:ok, results} = PrismaticStorage.query(:meilisearch, search_query)
```text

### Bulk Document Indexing Example

```elixir
# Stream large document collections for indexing
documents = [
  %{id: "doc1", title: "Introduction to Elixir", content: "..."},
  %{id: "doc2", title: "Phoenix Framework Guide", content: "..."},
  %{id: "doc3", title: "OTP Design Principles", content: "..."}
]

# Bulk index operation
{:ok, task_info} = PrismaticStorage.put_many(:meilisearch, documents)
```text

### Streaming Search Results Example

```elixir
# Stream search results for large result sets
search_stream = PrismaticStorage.stream(:meilisearch, %{
  q: "programming",
  limit: 1000,
  offset: 0
})

search_stream
|> Stream.chunk_every(100)
|> Stream.map(&process_search_batch/1)
|> Stream.run()
```text

## Performance Characteristics

- **Search Latency**: Sub-50ms search response times for millions of documents
- **Indexing Throughput**: >10,000 documents per second during bulk operations
- **Typo Tolerance**: Intelligent fuzzy matching with configurable edit distance
- **Memory Efficiency**: Optimized index structures with compression
- **Concurrent Search**: High concurrent read performance with minimal lock contention

## Search Features

- **Instant Search**: Real-time search as you type
- **Typo Tolerance**: Automatic correction of common spelling mistakes
- **Faceted Search**: Dynamic filtering with facet counts
- **Highlighting**: Search term highlighting in results
- **Synonyms**: Custom synonym support for improved relevance
- **Stop Words**: Configurable stop word lists per language
- **Ranking Rules**: Customizable relevance scoring

## Use Cases

- **E-commerce Search**: Product catalogs with faceted navigation
- **Documentation**: Searchable knowledge bases and help systems
- **Content Discovery**: Blog posts, articles, and media search
- **Enterprise Search**: Internal document and data discovery
- **Real-time Search**: Instant search experiences for web applications

## Configuration

```elixir
config :prismatic_storage_meilisearch,
  host: "http://localhost:7700",
  api_key: "your_master_key",
  index: "documents",
  timeout: 5000,
  pool_size: 10
```text

## Index Settings

```elixir
# Configure search behavior
settings = %{
  searchableAttributes: ["title", "content", "tags"],
  displayedAttributes: ["*"],
  rankingRules: ["words", "typo", "proximity", "attribute", "sort", "exactness"],
  stopWords: ["the", "a", "an"],
  synonyms: %{
    "js" => ["javascript"],
    "elixir" => ["elixir-lang"]
  }
}

PrismaticStorageMeilisearch.update_settings(settings)
```elixir

## Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_storage_meilisearch, "~> 1.0"},
    {:meilisearch, "~> 0.21"}
  ]
end
```text

## Testing

This adapter includes comprehensive integration tests using real Meilisearch instances:

```bash
# Run integration tests
cd apps/prismatic_storage_meilisearch
mix test test/integration/
```

## AIAD Integration

This adapter provides **instant full-text search** for the AIAD ecosystem with typo tolerance.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **search-architect** | Search strategy design | Domain Expertise |
| **indexing-specialist** | Index optimization | Tactical |
| **relevance-tuner** | Search ranking | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/search` | Full-text search operations |
| `/index` | Index management |
| `/health` | Search engine health check |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Sub-50ms search response times required
- Typo tolerance must work accurately
- Index updates must be atomic

---

_Prismatic Storage Meilisearch provides lightning-fast full-text search with intelligent typo handling._

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- `prismatic_storage_meilisearch` _(this app)_
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticStorageMeilisearch`
- `PrismaticStorageMeilisearch.Application`
<!-- /RDME:MODULE-INDEX -->

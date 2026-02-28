# CLAUDE.md - Prismatic Storage Meilisearch Adapter

## Overview

`prismatic_storage_meilisearch` is a full-text search adapter using Meilisearch, providing lightning-fast search capabilities with typo tolerance, faceting, and filtering.

## Purpose

- **Full-Text Search** - Fast, typo-tolerant text search
- **Faceted Search** - Filter by categories and attributes
- **Instant Results** - Sub-50ms search responses
- **Relevance Ranking** - Customizable ranking rules
- **Multi-Language** - Support for 30+ languages

## Implemented Traits

| Trait | Functions |
|-------|-----------|
| **Storable** | `get/3`, `put/3`, `delete/3` |
| **Identifiable** | `validate_key/1`, `generate_key/0` |
| **Queryable** | `query/2`, `search/3`, `count/2` |

## Usage

```elixir
# Create adapter
adapter = PrismaticStorageMeilisearch.new(
  url: "http://localhost:7700",
  index: "documents"
)

# Index document
:ok = PrismaticStorageMeilisearch.put(adapter, "doc:1", %{
  title: "Introduction to Elixir",
  content: "Elixir is a functional programming language..."
})

# Full-text search
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "elixir functional")

# Filtered search
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "programming",
  filter: "category = 'tutorials'",
  limit: 20
)
```

## Dependencies

- `prismatic_storage_core` - Core traits
- `meilisearch` - Meilisearch client
- `jason` - JSON encoding

## Configuration

```elixir
config :prismatic_storage_meilisearch,
  url: "http://localhost:7700",
  api_key: System.get_env("MEILISEARCH_API_KEY"),
  timeout: 5_000
```

## Testing

```bash
cd apps/prismatic_storage_meilisearch
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

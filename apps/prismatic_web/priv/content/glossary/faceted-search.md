+++
title = "Faceted Search"
description = "A search technique that enables users to filter results across multiple independent dimensions (facets) such as category, date range, status, and type, providing guided navigation through large datasets."
weight = 50

[extra]
category = "search"
tags = ["faceted-search", "meilisearch", "filtering", "navigation", "search", "ux", "multi-attribute", "taxonomy", "drill-down", "refinement"]
date_created = "2026-02-23"
date_updated = "2026-02-23"
difficulty = "intermediate"
audience = ["developers", "ux-designers", "architects", "data-engineers"]
related_terms = ["full-text-index", "meilisearch", "elasticsearch", "search", "filtering", "taxonomy"]
key_concepts = ["facet-extraction", "facet-counting", "conjunctive-filtering", "disjunctive-filtering", "hierarchical-facets"]
platforms = ["meilisearch", "elasticsearch", "solr", "beam", "elixir"]
prerequisites = ["search-fundamentals", "database-indexing", "ux-basics"]
use_cases = ["e-commerce-filtering", "osint-tool-discovery", "document-search", "entity-browsing", "catalog-navigation"]
complexity = "medium"
stability = "mature"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
word_count = 1050
date_modified = "2026-02-23"
keywords = ["Faceted Search", "filtering", "Meilisearch", "glossary", "Prismatic Platform"]
quality_score = 80
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Faceted Search - Prismatic Platform"
+++

## Definition and Overview

Faceted search (also known as faceted navigation or guided navigation) is a search and filtering technique that allows users to narrow search results by applying multiple independent filters (facets) simultaneously. Each facet represents a dimension of the data -- such as category, date range, author, status, or geographic region -- and displays the available values along with the count of matching results for each value. This combination of full-text search with multi-dimensional filtering provides a powerful exploration interface for large, heterogeneous datasets.

The key insight of faceted search is that users often do not know the exact query to type but do know the characteristics of what they are looking for. Rather than requiring users to formulate precise search queries, faceted search presents the structure of available data and lets users progressively refine results by selecting relevant attributes. This approach reduces the cognitive load of searching and virtually eliminates "zero results" scenarios by showing only filter values that produce results.

Faceted search originated in library science and information architecture, where faceted classification systems (developed by S.R. Ranganathan in the 1930s) organize knowledge along multiple independent dimensions rather than a single hierarchy. The technique was popularized in e-commerce (Amazon, eBay) and is now standard in any application that exposes large catalogs to users, including search engines, document management systems, and OSINT platforms.

## Technical Deep Dive

### Facet Types

| Facet Type | Description | Example | UI Pattern |
|-----------|-------------|---------|-----------|
| **Value facet** | Enumerated values with counts | Category: Security (45), OSINT (38) | Checkbox list |
| **Range facet** | Numeric or date ranges | Date: Last 7 days, Last 30 days | Slider or radio buttons |
| **Hierarchical facet** | Nested categories | Location > Europe > Czech Republic | Tree navigation |
| **Boolean facet** | Binary toggle | "Has API key required" | Toggle switch |
| **Tag facet** | Multi-value attribute | Tags: ["api", "free", "real-time"] | Tag cloud |

### Filtering Logic

| Logic | Behavior | SQL Equivalent | Use Case |
|-------|---------|---------------|----------|
| **Conjunctive (AND)** | All selected facets must match | `WHERE a AND b` | Cross-facet filtering |
| **Disjunctive (OR)** | Any selected value within facet matches | `WHERE a OR b` | Within-facet multi-select |
| **Mixed** | AND between facets, OR within facets | `WHERE (a1 OR a2) AND (b1 OR b2)` | Standard e-commerce pattern |

### Performance Considerations

| Technique | Purpose | Impact |
|-----------|---------|--------|
| **Pre-computed facet counts** | Avoid full recalculation on each query | ~10x faster facet rendering |
| **Facet caching** | Cache facet values for common queries | Sub-millisecond facet display |
| **Partial facet refresh** | Only recount affected facets on filter change | Smoother UX, less computation |
| **Facet sampling** | Approximate counts for very large datasets | Trades accuracy for speed |
| **Filtered facet counts** | Show counts considering current filters | Prevents selecting zero-result combinations |

## Architecture and Implementation

Faceted search architecture consists of three layers: the indexing layer that extracts and stores facet values during document ingestion, the query layer that combines full-text search with facet filtering, and the presentation layer that renders facet values with counts in the user interface.

The indexing layer must identify which document fields serve as facets and ensure they are stored in structures that support efficient counting and filtering. Search engines like Meilisearch and Elasticsearch use inverted indexes for full-text search and columnar doc-value stores for facet operations. The doc-value store enables O(1) access to a document's facet values, while posting lists enable efficient counting of documents matching each facet value.

The query layer processes a combined query consisting of a text query (optional) and zero or more facet filters. The engine first evaluates the text query to produce a candidate result set, then applies facet filters to narrow results, and finally computes facet counts over the filtered result set. Facet counts must be computed considering all filters except the current facet (to enable multi-select within a facet without reducing that facet's own visible options).

## Usage in Prismatic Platform

The Prismatic Platform implements faceted search for the OSINT toolbox (filtering 157 tools by category, API style, authentication requirements), the DD entity browser, and the Academy topic dashboard.

```elixir
defmodule Prismatic.Search.FacetedQuery do
  @moduledoc """
  Faceted search query builder for Meilisearch integration.
  Supports the OSINT toolbox, DD entity browser, and
  Academy topic discovery with multi-dimensional filtering.
  """

  @type facet_filter :: {String.t(), list(String.t())}
  @type facet_config :: %{
    attribute: String.t(),
    type: :value | :range | :boolean,
    label: String.t()
  }

  @type search_params :: %{
    query: String.t(),
    facet_filters: list(facet_filter()),
    facets_to_retrieve: list(String.t()),
    page: pos_integer(),
    per_page: pos_integer()
  }

  @spec build_meilisearch_query(search_params()) :: map()
  def build_meilisearch_query(params) do
    %{
      q: params.query,
      facets: params.facets_to_retrieve,
      filter: build_filter_expression(params.facet_filters),
      offset: (params.page - 1) * params.per_page,
      limit: params.per_page
    }
  end

  @spec build_filter_expression(list(facet_filter())) :: list(list(String.t()))
  def build_filter_expression(facet_filters) do
    Enum.map(facet_filters, fn {attribute, values} ->
      Enum.map(values, fn value ->
        "#{attribute} = \"#{value}\""
      end)
    end)
  end

  @doc """
  Searches the OSINT toolbox with faceted filtering.
  Supports filtering by category, API style, and auth requirement.
  """
  @spec search_osint_tools(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search_osint_tools(query, opts \\ []) do
    params = %{
      query: query,
      facet_filters: Keyword.get(opts, :filters, []),
      facets_to_retrieve: ["category", "api_style", "requires_auth"],
      page: Keyword.get(opts, :page, 1),
      per_page: Keyword.get(opts, :per_page, 20)
    }

    meilisearch_query = build_meilisearch_query(params)
    PrismaticStorageMeilisearch.search("osint_tools", meilisearch_query)
  end
end
```

The OSINT toolbox LiveView at `/osint/toolbox` provides a faceted interface with category chips (Czech, Global, Sanctions, EU, UK, US, Universal), API style filters, and authentication requirement toggles. As users select facets, the UI updates in real-time via LiveView's server-side rendering, with Meilisearch providing sub-10ms faceted search responses.

## Cross-References

- [Full-Text Index](@/glossary/full-text-index.md) -- Index structures supporting faceted search
- [Meilisearch](@/glossary/meilisearch.md) -- Search engine powering platform faceted search
- [Taxonomy](@/glossary/taxonomy.md) -- Classification systems providing facet hierarchies
- **Search** -- Broader search capabilities
- **Livebooks**: `api_integration/` notebooks demonstrate Meilisearch faceted queries
- **Academy**: Topics on information retrieval cover faceted search theory

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

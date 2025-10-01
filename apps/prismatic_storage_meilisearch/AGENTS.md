---
title: "Prismatic Storage Meilisearch - Agent Specifications"
application: "prismatic_storage_meilisearch"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, meilisearch, search, full-text, indexing, relevance, facets]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage Meilisearch - Agent Deployment Guide

## Overview

**Prismatic Storage Meilisearch** is a search engine adapter providing instant full-text search with typo tolerance, faceted filtering, and relevance ranking. It implements the storage trait system with Meilisearch-specific optimizations for search-intensive applications. This document specifies agent deployment patterns for Meilisearch adapter development and search optimization.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for search adapter architecture
- **`/px_architecture_coordinator`** - Platform integration and consistency
- **`/search_intelligence_platform_coordinator`** - Primary authority for search functionality

### Primary Agents (Tier 1 - Essential)

#### Search Expertise
- **`/search_intelligence_platform_coordinator`** - Lead agent for search architecture and optimization
  - **Focus**: Search relevance, indexing strategies, query optimization
  - **Authority**: Full authority over search functionality
  - **Primary Responsibility**: Meilisearch adapter search quality

- **`/elixir_core_specialist`** - Meilisearch client integration and OTP patterns
  - **Focus**: HTTP client patterns, async operations, GenServer patterns
  - **Authority**: Full authority over Elixir/Meilisearch integration

#### Storage Implementation
- **`/storage_architecture_expert`** - Trait implementation and adapter patterns
  - **Focus**: Trait compliance, search interface, indexing pipeline
  - **Authority**: High authority over trait implementation

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive testing strategy
  - **Focus**: Search quality testing, relevance testing, performance benchmarks
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Search quality, index configuration, query safety
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Indexing & Relevance
- **`/indexing_specialist`** - Index management and optimization
  - **Focus**: Index settings, searchable attributes, ranking rules
  - **Collaboration**: Works with search_intelligence_platform_coordinator

- **`/relevance_tuning_specialist`** - Search relevance and ranking
  - **Focus**: Relevance tuning, custom ranking, synonyms, stop words
  - **Collaboration**: Works with search_intelligence_platform_coordinator

#### Performance
- **`/backend_performance_engineer`** - Search performance optimization
  - **Focus**: Query performance, bulk indexing, resource optimization
  - **Collaboration**: Works with search_intelligence_platform_coordinator

#### Documentation
- **`/technical_documentation_specialist`** - Search adapter documentation
  - **Focus**: Search patterns, query examples, indexing guides

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical search issues
- **`/hit_and_run_specialist`** - Quick search relevance fixes
- **`/search_and_destroy_commando`** - Search performance issue hunting

## Deployment Patterns

### Pattern 1: Search Index Design and Configuration

**Objective**: Design and configure Meilisearch indexes for optimal search quality

**Agent Coordination Workflow**:

1. **Requirements Analysis** (Supreme Command)
   ```
   /storage_core_architect → Define search requirements within trait system
   /search_intelligence_platform_coordinator → Analyze search use cases
   ```

2. **Index Design** (Primary Agents)
   ```
   /search_intelligence_platform_coordinator → Design index structure and settings
   /indexing_specialist → Define searchable attributes and ranking
   /relevance_tuning_specialist → Configure relevance rules
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement Meilisearch client integration
   /search_intelligence_platform_coordinator → Implement index management
   /indexing_specialist → Configure index settings
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Test search quality and relevance
   /qa_review_specialist → Review index configuration
   ```

**Example Scenario**: Implementing product search index

```elixir
# Led by /search_intelligence_platform_coordinator and /indexing_specialist
defmodule PrismaticStorageMeilisearch.ProductIndex do
  @moduledoc """
  Product search index with optimized relevance ranking.
  Configured by /search_intelligence_platform_coordinator
  """

  def configure_index do
    index_name = "products"

    # Index settings optimized for product search
    settings = %{
      # Searchable attributes with priority
      searchableAttributes: [
        "name",          # Highest priority
        "brand",
        "category",
        "description",   # Lower priority for long text
        "tags"
      ],

      # Displayed attributes in search results
      displayedAttributes: [
        "id",
        "name",
        "brand",
        "price",
        "image_url",
        "rating",
        "in_stock"
      ],

      # Attributes for faceted filtering
      filterableAttributes: [
        "brand",
        "category",
        "price",
        "rating",
        "in_stock",
        "created_at"
      ],

      # Attributes for sorting
      sortableAttributes: [
        "price",
        "rating",
        "created_at",
        "popularity"
      ],

      # Custom ranking rules for relevance
      rankingRules: [
        "words",           # Number of matched words
        "typo",            # Typo tolerance
        "proximity",       # Word proximity
        "attribute",       # Attribute ranking order
        "sort",            # User-defined sorting
        "exactness",       # Exact match bonus
        "rating:desc",     # Custom: prefer higher ratings
        "popularity:desc"  # Custom: prefer popular products
      ],

      # Typo tolerance configuration
      typoTolerance: %{
        enabled: true,
        minWordSizeForTypos: %{
          oneTypo: 4,
          twoTypos: 8
        }
      },

      # Synonyms for better matching
      synonyms: %{
        "phone" => ["smartphone", "mobile", "cell"],
        "laptop" => ["notebook", "computer"],
        "tv" => ["television", "smart tv"]
      },

      # Stop words to ignore
      stopWords: ["the", "a", "an", "and", "or", "but"]
    }

    case Meilisearch.update_settings(index_name, settings) do
      {:ok, task} ->
        Logger.info("Index configuration updated: #{inspect(task)}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to configure index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def index_products(products, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)

    products
    |> Enum.chunk_every(batch_size)
    |> Enum.map(&index_batch/1)
    |> Enum.reduce({:ok, []}, &collect_results/2)
  end

  defp index_batch(products) do
    documents = Enum.map(products, &prepare_document/1)

    case Meilisearch.add_documents("products", documents) do
      {:ok, task} ->
        :telemetry.execute(
          [:prismatic_storage_meilisearch, :indexing, :batch],
          %{count: length(documents)},
          %{index: "products"}
        )
        {:ok, task}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp prepare_document(product) do
    %{
      id: product.id,
      name: product.name,
      brand: product.brand,
      category: product.category,
      description: product.description,
      tags: product.tags,
      price: product.price,
      rating: product.rating || 0,
      in_stock: product.stock_quantity > 0,
      popularity: calculate_popularity(product),
      image_url: product.image_url,
      created_at: DateTime.to_unix(product.inserted_at)
    }
  end

  defp calculate_popularity(product) do
    # Popularity score based on sales and reviews
    (product.sales_count || 0) * 0.7 + (product.review_count || 0) * 0.3
  end
end
```

### Pattern 2: Advanced Search Query Implementation

**Objective**: Implement complex search queries with faceted filtering

**Agent Coordination Workflow**:

1. **Query Design** (Search Experts)
   ```
   /search_intelligence_platform_coordinator → Design query interface
   /relevance_tuning_specialist → Design relevance adjustments
   ```

2. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement query builder
   /search_intelligence_platform_coordinator → Implement search logic
   ```

3. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test search quality and edge cases
   /relevance_tuning_specialist → Tune and verify relevance
   ```

**Example: Advanced Product Search**

```elixir
# Optimized by /search_intelligence_platform_coordinator
defmodule PrismaticStorageMeilisearch.ProductSearch do
  @moduledoc """
  Advanced product search with faceted filtering and custom ranking.
  """

  def search(query, opts \\ []) do
    search_params = build_search_params(query, opts)

    case Meilisearch.search("products", search_params) do
      {:ok, results} ->
        process_results(results, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_params(query, opts) do
    %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      offset: Keyword.get(opts, :offset, 0),
      filter: build_filters(opts),
      sort: build_sort(opts),
      facets: build_facets(opts),
      attributesToHighlight: ["name", "description"],
      highlightPreTag: "<mark>",
      highlightPostTag: "</mark>",
      cropLength: 200,
      showMatchesPosition: true
    }
  end

  defp build_filters(opts) do
    filters = []

    # Price range filter
    filters = case Keyword.get(opts, :price_range) do
      {min, max} -> ["price >= #{min} AND price <= #{max}" | filters]
      _ -> filters
    end

    # Brand filter
    filters = case Keyword.get(opts, :brands) do
      brands when is_list(brands) and length(brands) > 0 ->
        brand_filter = brands
        |> Enum.map(&"brand = '#{&1}'")
        |> Enum.join(" OR ")
        ["(#{brand_filter})" | filters]
      _ -> filters
    end

    # Category filter
    filters = case Keyword.get(opts, :category) do
      category when is_binary(category) ->
        ["category = '#{category}'" | filters]
      _ -> filters
    end

    # In stock filter
    filters = if Keyword.get(opts, :in_stock_only, false) do
      ["in_stock = true" | filters]
    else
      filters
    end

    # Minimum rating filter
    filters = case Keyword.get(opts, :min_rating) do
      rating when is_number(rating) ->
        ["rating >= #{rating}" | filters]
      _ -> filters
    end

    Enum.join(filters, " AND ")
  end

  defp build_sort(opts) do
    case Keyword.get(opts, :sort_by) do
      :price_asc -> ["price:asc"]
      :price_desc -> ["price:desc"]
      :rating -> ["rating:desc"]
      :popularity -> ["popularity:desc"]
      :newest -> ["created_at:desc"]
      _ -> []  # Use default ranking rules
    end
  end

  defp build_facets(opts) do
    if Keyword.get(opts, :include_facets, false) do
      ["brand", "category", "price", "rating", "in_stock"]
    else
      []
    end
  end

  defp process_results(results, opts) do
    %{
      hits: results["hits"],
      total: results["estimatedTotalHits"],
      offset: results["offset"],
      limit: results["limit"],
      processing_time_ms: results["processingTimeMs"],
      query: results["query"],
      facets: process_facets(results["facetDistribution"]),
      page: calculate_page_info(results, opts)
    }
  end

  defp process_facets(nil), do: %{}
  defp process_facets(facet_distribution) do
    # Convert Meilisearch facets to application format
    Map.new(facet_distribution, fn {facet, distribution} ->
      {facet, Enum.sort_by(distribution, fn {_value, count} -> -count end)}
    end)
  end

  defp calculate_page_info(results, opts) do
    limit = Keyword.get(opts, :limit, 20)
    offset = results["offset"]
    total = results["estimatedTotalHits"]

    %{
      current_page: div(offset, limit) + 1,
      total_pages: ceil(total / limit),
      has_next: offset + limit < total,
      has_previous: offset > 0
    }
  end

  # Auto-suggest implementation
  def suggest(query, opts \\ []) do
    search_params = %{
      q: query,
      limit: Keyword.get(opts, :limit, 5),
      attributesToSearchOn: ["name", "brand"],
      attributesToRetrieve: ["name", "brand"],
      sort: ["popularity:desc"]
    }

    case Meilisearch.search("products", search_params) do
      {:ok, results} ->
        suggestions = results["hits"]
        |> Enum.map(& &1["name"])
        |> Enum.uniq()

        {:ok, suggestions}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### Pattern 3: Real-Time Index Updates

**Objective**: Implement efficient real-time index updates with minimal latency

**Agent Coordination Workflow**:

1. **Update Strategy** (Search + Performance)
   ```
   /search_intelligence_platform_coordinator → Design update strategy
   /backend_performance_engineer → Optimize update throughput
   ```

2. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement update pipeline
   /indexing_specialist → Implement batch optimization
   ```

3. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test update latency and consistency
   /backend_performance_engineer → Benchmark throughput
   ```

**Example: Real-Time Product Updates**

```elixir
# Optimized by /backend_performance_engineer and /indexing_specialist
defmodule PrismaticStorageMeilisearch.RealTimeIndexer do
  use GenStage

  @moduledoc """
  Real-time indexing pipeline with batching and backpressure.
  Optimized for high-throughput updates.
  """

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def index_update(product_id, changes) do
    GenStage.cast(__MODULE__, {:update, product_id, changes})
  end

  def init(opts) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    flush_interval = Keyword.get(opts, :flush_interval, 1000)

    schedule_flush(flush_interval)

    {:producer_consumer, %{
      batch: [],
      batch_size: batch_size,
      flush_interval: flush_interval
    }}
  end

  def handle_cast({:update, product_id, changes}, state) do
    new_batch = [{product_id, changes} | state.batch]

    if length(new_batch) >= state.batch_size do
      # Batch full - flush immediately
      flush_batch(new_batch)
      {:noreply, [], %{state | batch: []}}
    else
      # Accumulate for batching
      {:noreply, [], %{state | batch: new_batch}}
    end
  end

  def handle_info(:flush, state) do
    unless Enum.empty?(state.batch) do
      flush_batch(state.batch)
    end

    schedule_flush(state.flush_interval)
    {:noreply, [], %{state | batch: []}}
  end

  defp flush_batch(batch) do
    Task.start(fn ->
      start_time = System.monotonic_time(:microsecond)

      # Fetch current documents for merging
      product_ids = Enum.map(batch, fn {id, _} -> id end)
      existing_docs = fetch_existing_documents(product_ids)

      # Merge changes with existing documents
      updated_docs = Enum.map(batch, fn {id, changes} ->
        existing = Map.get(existing_docs, id, %{})
        Map.merge(existing, changes)
      end)

      # Bulk update in Meilisearch
      case Meilisearch.add_or_update_documents("products", updated_docs) do
        {:ok, task} ->
          latency = System.monotonic_time(:microsecond) - start_time

          :telemetry.execute(
            [:prismatic_storage_meilisearch, :indexing, :realtime],
            %{count: length(batch), latency: latency},
            %{index: "products"}
          )

          Logger.debug("Indexed #{length(batch)} documents in #{latency}μs")

        {:error, reason} ->
          Logger.error("Failed to index batch: #{inspect(reason)}")
      end
    end)
  end

  defp fetch_existing_documents(product_ids) do
    # Fetch from database or cache
    # Return map of id => document
    %{}  # Placeholder
  end

  defp schedule_flush(interval) do
    Process.send_after(self(), :flush, interval)
  end
end
```

### Pattern 4: Search Analytics and Monitoring

**Objective**: Implement search analytics for query performance and relevance tracking

**Agent Coordination Workflow**:

1. **Analytics Design** (Search + Operations)
   ```
   /search_intelligence_platform_coordinator → Define metrics
   /devops_operations_engineer → Design telemetry integration
   ```

2. **Implementation** (Core + Supporting)
   ```
   /elixir_core_specialist → Implement analytics collection
   /search_intelligence_platform_coordinator → Implement relevance tracking
   ```

3. **Monitoring** (Operations)
   ```
   /devops_operations_engineer → Set up dashboards and alerts
   /relevance_tuning_specialist → Monitor search quality metrics
   ```

**Example: Search Analytics**

```elixir
defmodule PrismaticStorageMeilisearch.Analytics do
  @moduledoc """
  Search analytics and relevance tracking.
  """

  def track_search(query, results, user_id \\ nil) do
    :telemetry.execute(
      [:prismatic_storage_meilisearch, :search, :performed],
      %{
        result_count: length(results.hits),
        processing_time_ms: results.processing_time_ms
      },
      %{
        query: query,
        user_id: user_id,
        has_results: length(results.hits) > 0
      }
    )

    # Store for analysis
    store_search_log(%{
      query: query,
      result_count: length(results.hits),
      processing_time_ms: results.processing_time_ms,
      user_id: user_id,
      timestamp: DateTime.utc_now()
    })
  end

  def track_click(query, result_position, product_id, user_id \\ nil) do
    :telemetry.execute(
      [:prismatic_storage_meilisearch, :search, :click],
      %{position: result_position},
      %{query: query, product_id: product_id, user_id: user_id}
    )

    # Track for relevance tuning
    store_click_log(%{
      query: query,
      result_position: result_position,
      product_id: product_id,
      user_id: user_id,
      timestamp: DateTime.utc_now()
    })
  end

  def popular_queries(limit \\ 10) do
    # Analyze search logs for popular queries
    # Used by /relevance_tuning_specialist for optimization
    []
  end

  def zero_result_queries(limit \\ 10) do
    # Find queries returning no results
    # Used by /relevance_tuning_specialist for synonym/spelling improvements
    []
  end
end
```

## Coordination Workflows

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        SIP[/search_intelligence_platform_coordinator]
    end

    subgraph Primary Agents
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
    end

    subgraph Supporting Agents
        IS[/indexing_specialist]
        RT[/relevance_tuning_specialist]
        BP[/backend_performance_engineer]
    end

    SC -->|Strategic Direction| SIP
    SIP -->|Search Requirements| EC
    SA -->|Trait Requirements| EC

    EC -->|Implementation| QT
    IS -.->|Index Config| SIP
    RT -.->|Relevance| SIP
    BP -.->|Performance| EC
```

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Search Intelligence Platform Coordinator**: [../../.claude/agents/search-intelligence-platform-coordinator.md](../../.claude/agents/search-intelligence-platform-coordinator.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md) *(to be created)*
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Root Storage Docs**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)

## Best Practices

### When to Deploy Which Agents

#### Index Configuration
- **Always**: `/search_intelligence_platform_coordinator`, `/indexing_specialist`
- **Often**: `/relevance_tuning_specialist`, `/elixir_core_specialist`

#### Search Quality
- **Always**: `/search_intelligence_platform_coordinator`, `/relevance_tuning_specialist`
- **Often**: `/qa_testing_specialist`

#### Performance Optimization
- **Always**: `/backend_performance_engineer`, `/search_intelligence_platform_coordinator`
- **Often**: `/indexing_specialist`, `/elixir_core_specialist`

#### Production Issues
- **Immediate**: `/storage_commando`, `/search_intelligence_platform_coordinator`
- **Follow-up**: `/relevance_tuning_specialist`, `/backend_performance_engineer`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/search_intelligence_platform_coordinator` (Lead) → `/elixir_core_specialist` (Implementation)

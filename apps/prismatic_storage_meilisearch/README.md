# Prismatic Storage Meilisearch - Full-Text Search Adapter
## 📑 Navigation

- **[← Back to Apps](../README.md)** - All applications
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository



A powerful full-text search adapter for Prismatic Storage, built on Meilisearch. This adapter provides lightning-fast search capabilities with typo tolerance, faceted filtering, instant search, and advanced ranking features for your applications.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_meilisearch.svg)](https://hex.pm/packages/prismatic_storage_meilisearch)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_meilisearch/)

## Overview

Prismatic Storage Meilisearch leverages the speed and user-friendliness of Meilisearch to provide enterprise-grade search functionality with sub-50ms response times, intelligent typo tolerance, and rich filtering capabilities.

## Key Features

- **⚡ Lightning Fast** - Sub-50ms search response times
- **🎯 Typo Tolerance** - Intelligent handling of typos and misspellings
- **🔍 Faceted Search** - Advanced filtering and faceted navigation
- **🌐 Multi-language** - Support for multiple languages and custom dictionaries
- **👀 Highlighting** - Search term highlighting in results
- **📈 Analytics** - Built-in search analytics and insights
- **🚀 Real-time** - Instant search-as-you-type capabilities

## Installation

Add `prismatic_storage_meilisearch` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_meilisearch, "~> 0.1.0"},
    {:req, "~> 0.5"}
  ]
end
```

## Quick Start

### Meilisearch Setup

First, start a Meilisearch instance:

```bash
# Using Docker
docker run -it --rm \
  -p 7700:7700 \
  -e MEILI_ENV=development \
  getmeili/meilisearch:v1.6

# Or install locally
curl -L https://install.meilisearch.com | sh
./meilisearch --env development
```

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    search: {PrismaticStorageMeilisearch, [
      host: "http://localhost:7700",
      api_key: nil,  # Use API key in production
      index: "main",
      timeout: 5000
    ]}
  ]
```

### Basic Usage

```elixir
# Create adapter instance
adapter = PrismaticStorageMeilisearch.new([
  host: "http://localhost:7700",
  index: "products",
  primary_key: "id"
])

# Index a document
product = %{
  id: "123",
  name: "Organic Green Tea",
  description: "Premium organic green tea from Japan",
  category: "beverages",
  price: 24.99,
  tags: ["organic", "tea", "green", "japan"]
}

PrismaticStorageMeilisearch.put(adapter, "123", product)

# Search for documents
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "green tea")

# Advanced search with filters
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "tea", [
  filter: "category = beverages AND price < 30",
  facets: ["category", "tags"],
  limit: 20
])
```

## Configuration

### Adapter Configuration

```elixir
adapter = PrismaticStorageMeilisearch.new([
  # Required: Meilisearch server URL
  host: "http://localhost:7700",

  # Required: Index name
  index: "my_index",

  # Optional: API key for authentication
  api_key: "your_master_key_here",

  # Optional: Primary key field (default: "id")
  primary_key: "id",

  # Optional: Request timeout in milliseconds
  timeout: 5000,

  # Optional: HTTP headers
  headers: %{"User-Agent" => "MyApp/1.0"},

  # Optional: Index settings
  settings: %{
    searchable_attributes: ["name", "description", "tags"],
    filterable_attributes: ["category", "price", "in_stock"],
    sortable_attributes: ["price", "created_at"],
    displayed_attributes: ["*"],
    ranking_rules: [
      "words",
      "typo",
      "proximity",
      "attribute",
      "sort",
      "exactness"
    ],
    stop_words: ["the", "a", "an"],
    synonyms: %{
      "car" => ["automobile", "vehicle"],
      "phone" => ["mobile", "smartphone"]
    },
    typo_tolerance: %{
      enabled: true,
      min_word_size_for_typos: %{
        one_typo: 5,
        two_typos: 9
      }
    }
  }
])
```

### Production Configuration

```elixir
config :prismatic_storage_meilisearch,
  # Use environment variables for production
  host: System.get_env("MEILISEARCH_HOST") || "http://localhost:7700",
  api_key: System.get_env("MEILISEARCH_API_KEY"),
  timeout: String.to_integer(System.get_env("MEILISEARCH_TIMEOUT") || "10000"),

  # Connection pool settings
  pool_size: 10,
  pool_timeout: 5000,

  # Retry configuration
  retry_attempts: 3,
  retry_delay: 1000,

  # Health check settings
  health_check_interval: :timer.minutes(1)
```

## Core Operations

### Document Management

```elixir
# Add single document
document = %{
  id: "product_123",
  name: "Wireless Headphones",
  brand: "TechCorp",
  price: 199.99,
  category: "electronics",
  description: "High-quality wireless headphones with noise cancellation",
  features: ["wireless", "noise-cancellation", "bluetooth"],
  in_stock: true
}

:ok = PrismaticStorageMeilisearch.put(adapter, "product_123", document)

# Add multiple documents
documents = [
  {"product_124", %{name: "Gaming Mouse", category: "electronics", price: 79.99}},
  {"product_125", %{name: "Mechanical Keyboard", category: "electronics", price: 129.99}},
  {"product_126", %{name: "4K Monitor", category: "electronics", price: 399.99}}
]

:ok = PrismaticStorageMeilisearch.put_batch(adapter, documents)

# Retrieve document by ID
{:ok, document} = PrismaticStorageMeilisearch.get(adapter, "product_123")

# Update document (partial updates supported)
updates = %{price: 179.99, on_sale: true}
:ok = PrismaticStorageMeilisearch.put(adapter, "product_123", updates)

# Delete document
:ok = PrismaticStorageMeilisearch.delete(adapter, "product_123")
```

### Search Operations

```elixir
# Basic text search
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "wireless headphones")

# Search with options
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "headphones", [
  # Limit number of results
  limit: 20,
  offset: 0,

  # Filter results
  filter: "category = electronics AND price < 200",

  # Sort results
  sort: ["price:asc", "name:asc"],

  # Specify which attributes to retrieve
  attributes_to_retrieve: ["id", "name", "price", "category"],

  # Specify which attributes to highlight
  attributes_to_highlight: ["name", "description"],

  # Specify which attributes to crop
  attributes_to_crop: ["description"],
  crop_length: 100,

  # Enable faceted search
  facets: ["category", "brand", "price_range"],

  # Highlighting options
  highlight_pre_tag: "<mark>",
  highlight_post_tag: "</mark>"
])

# Process search results
case results do
  %{
    "hits" => hits,
    "query" => query,
    "processing_time_ms" => time,
    "hits_count" => count,
    "facet_distribution" => facets
  } ->
    IO.puts("Found #{count} results for '#{query}' in #{time}ms")

    # Process hits
    Enum.each(hits, fn hit ->
      IO.puts("#{hit["name"]} - $#{hit["price"]}")

      # Handle highlighting
      if formatted = hit["_formatted"] do
        IO.puts("Description: #{formatted["description"]}")
      end
    end)

    # Process facets
    if facets do
      IO.puts("Categories: #{inspect(facets["category"])}")
    end
end
```

### Advanced Querying

```elixir
# Complex filters
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "laptop", [
  filter: """
    (category = electronics OR category = computers) AND
    price >= 500 AND price <= 2000 AND
    in_stock = true AND
    (brand = Apple OR brand = Dell OR brand = HP)
  """
])

# Faceted search for e-commerce
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "smartphone", [
  facets: ["brand", "price_range", "color", "storage", "rating"],
  filter: "category = electronics",
  sort: ["popularity:desc", "price:asc"]
])

# Geo-location search (if coordinates are indexed)
{:ok, results} = PrismaticStorageMeilisearch.search(adapter, "restaurant", [
  filter: "_geoRadius(40.7128, -74.0060, 5000)",  # Within 5km of NYC
  sort: ["_geoPoint(40.7128, -74.0060):asc"]
])

# Multi-index search
query_params = %{
  queries: [
    %{index_uid: "products", q: "laptop", limit: 10},
    %{index_uid: "articles", q: "laptop review", limit: 5},
    %{index_uid: "users", q: "laptop", limit: 3}
  ]
}

{:ok, results} = PrismaticStorageMeilisearch.multi_search(adapter, query_params)
```

### Index Management

```elixir
# Get index information
{:ok, index_info} = PrismaticStorageMeilisearch.get_index_info(adapter)

# Update index settings
settings = %{
  searchable_attributes: ["title", "content", "tags"],
  filterable_attributes: ["category", "author", "published_date"],
  sortable_attributes: ["published_date", "title"],
  ranking_rules: [
    "words",
    "typo",
    "proximity",
    "attribute",
    "sort",
    "exactness",
    "published_date:desc"  # Custom ranking rule
  ],
  stop_words: ["the", "a", "an", "in", "on", "at"],
  synonyms: %{
    "js" => ["javascript"],
    "frontend" => ["front-end", "client-side"]
  }
}

:ok = PrismaticStorageMeilisearch.update_settings(adapter, settings)

# Get index statistics
{:ok, stats} = PrismaticStorageMeilisearch.get_stats(adapter)
# %{
#   "number_of_documents" => 1500,
#   "is_indexing" => false,
#   "field_distribution" => %{
#     "title" => 1500,
#     "content" => 1450,
#     "category" => 1500
#   }
# }
```

## Advanced Features

### Search Analytics

```elixir
defmodule MyApp.SearchAnalytics do
  def track_search(query, results_count, user_id \\ nil) do
    analytics_data = %{
      query: query,
      results_count: results_count,
      user_id: user_id,
      timestamp: DateTime.utc_now(),
      session_id: get_session_id()
    }

    # Store in analytics index
    PrismaticStorageMeilisearch.put(
      analytics_adapter(),
      "search_#{System.unique_integer([:positive])}",
      analytics_data
    )
  end

  def get_popular_searches(limit \\ 10) do
    # This would require aggregation - might be better done in a separate analytics DB
    # But can be queried from Meilisearch for recent trends
    {:ok, results} = PrismaticStorageMeilisearch.search(analytics_adapter(), "", [
      filter: "timestamp > #{DateTime.add(DateTime.utc_now(), -7, :day) |> DateTime.to_unix()}",
      limit: 1000
    ])

    results["hits"]
    |> Enum.group_by(& &1["query"])
    |> Enum.map(fn {query, searches} -> {query, length(searches)} end)
    |> Enum.sort_by(fn {_query, count} -> count end, :desc)
    |> Enum.take(limit)
  end

  defp analytics_adapter do
    PrismaticStorageMeilisearch.new([
      host: "http://localhost:7700",
      index: "search_analytics"
    ])
  end
end
```

### Auto-completion and Suggestions

```elixir
defmodule MyApp.SearchSuggestions do
  @suggestions_adapter PrismaticStorageMeilisearch.new([
    host: "http://localhost:7700",
    index: "suggestions"
  ])

  def get_suggestions(query, limit \\ 5) do
    # Search for suggestions based on partial query
    {:ok, results} = PrismaticStorageMeilisearch.search(@suggestions_adapter, query, [
      limit: limit,
      attributes_to_retrieve: ["suggestion", "popularity"],
      sort: ["popularity:desc"]
    ])

    Enum.map(results["hits"], & &1["suggestion"])
  end

  def build_suggestions_index(search_logs) do
    # Analyze search logs to build suggestions
    suggestions = search_logs
    |> Enum.group_by(& &1.query)
    |> Enum.map(fn {query, logs} ->
      %{
        id: Base.encode64(query),
        suggestion: query,
        popularity: length(logs),
        last_searched: Enum.max_by(logs, & &1.timestamp).timestamp
      }
    end)
    |> Enum.filter(fn suggestion -> suggestion.popularity >= 5 end)

    # Index suggestions
    suggestions_with_keys = Enum.map(suggestions, &{&1.id, &1})
    PrismaticStorageMeilisearch.put_batch(@suggestions_adapter, suggestions_with_keys)
  end
end
```

### Content Recommendation

```elixir
defmodule MyApp.ContentRecommendation do
  def get_similar_content(document_id, limit \\ 5) do
    # Get the original document
    {:ok, document} = PrismaticStorageMeilisearch.get(adapter(), document_id)

    # Use tags and category for similarity
    tags = document["tags"] || []
    category = document["category"]

    # Build a query from tags
    query = Enum.join(tags, " ")

    # Search for similar content
    {:ok, results} = PrismaticStorageMeilisearch.search(adapter(), query, [
      filter: "category = #{category} AND id != #{document_id}",
      limit: limit * 2,  # Get more to filter out exact matches
      attributes_to_retrieve: ["id", "title", "category", "tags", "similarity_score"]
    ])

    # Calculate similarity scores and return top matches
    results["hits"]
    |> Enum.map(&calculate_similarity(&1, document))
    |> Enum.sort_by(& &1["similarity_score"], :desc)
    |> Enum.take(limit)
  end

  defp calculate_similarity(candidate, original) do
    # Simple Jaccard similarity for tags
    original_tags = MapSet.new(original["tags"] || [])
    candidate_tags = MapSet.new(candidate["tags"] || [])

    intersection = MapSet.intersection(original_tags, candidate_tags) |> MapSet.size()
    union = MapSet.union(original_tags, candidate_tags) |> MapSet.size()

    similarity = if union > 0, do: intersection / union, else: 0.0

    Map.put(candidate, "similarity_score", similarity)
  end

  defp adapter do
    PrismaticStorageMeilisearch.new([
      host: "http://localhost:7700",
      index: "content"
    ])
  end
end
```

## Use Cases

### E-commerce Product Search

```elixir
defmodule MyApp.ProductSearch do
  @adapter PrismaticStorageMeilisearch.new([
    host: "http://localhost:7700",
    index: "products",
    settings: %{
      searchable_attributes: ["name", "description", "brand", "tags"],
      filterable_attributes: ["category", "brand", "price", "rating", "in_stock"],
      sortable_attributes: ["price", "rating", "popularity", "created_at"],
      facets: ["category", "brand", "price_range", "rating", "color", "size"]
    }
  ])

  def search_products(query, filters \\ %{}, options \\ []) do
    search_options = [
      limit: Keyword.get(options, :limit, 20),
      offset: Keyword.get(options, :offset, 0),
      facets: ["category", "brand", "price_range", "rating"],
      attributes_to_highlight: ["name", "description"],
      sort: build_sort_params(options[:sort])
    ]

    search_options = if filter_string = build_filter_string(filters) do
      Keyword.put(search_options, :filter, filter_string)
    else
      search_options
    end

    PrismaticStorageMeilisearch.search(@adapter, query, search_options)
  end

  def index_product(product) do
    enhanced_product = product
    |> add_price_range()
    |> add_search_tags()
    |> add_popularity_score()

    PrismaticStorageMeilisearch.put(@adapter, product.id, enhanced_product)
  end

  defp build_filter_string(filters) when map_size(filters) == 0, do: nil
  defp build_filter_string(filters) do
    filters
    |> Enum.map(fn
      {"price_min", min} -> "price >= #{min}"
      {"price_max", max} -> "price <= #{max}"
      {"category", category} -> "category = #{category}"
      {"brand", brand} -> "brand = #{brand}"
      {"in_stock", true} -> "in_stock = true"
      {"rating_min", rating} -> "rating >= #{rating}"
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" AND ")
  end

  defp build_sort_params(nil), do: ["popularity:desc"]
  defp build_sort_params("price_asc"), do: ["price:asc"]
  defp build_sort_params("price_desc"), do: ["price:desc"]
  defp build_sort_params("rating"), do: ["rating:desc", "popularity:desc"]
  defp build_sort_params("newest"), do: ["created_at:desc"]
  defp build_sort_params(_), do: ["popularity:desc"]

  defp add_price_range(product) do
    price_range = cond do
      product.price < 25 -> "0-25"
      product.price < 50 -> "25-50"
      product.price < 100 -> "50-100"
      product.price < 250 -> "100-250"
      product.price < 500 -> "250-500"
      true -> "500+"
    end

    Map.put(product, :price_range, price_range)
  end

  defp add_search_tags(product) do
    # Add computed search tags for better discoverability
    extra_tags = []
    extra_tags = if product.price < 50, do: ["budget", "affordable" | extra_tags], else: extra_tags
    extra_tags = if product.rating >= 4.5, do: ["top-rated", "popular" | extra_tags], else: extra_tags
    extra_tags = if product.discount > 0, do: ["on-sale", "discounted" | extra_tags], else: extra_tags

    existing_tags = product[:tags] || []
    Map.put(product, :tags, existing_tags ++ extra_tags)
  end

  defp add_popularity_score(product) do
    # Simple popularity calculation
    score = (product[:views] || 0) * 0.1 +
            (product[:purchases] || 0) * 2.0 +
            (product[:rating] || 0) * 10.0

    Map.put(product, :popularity, score)
  end
end
```

### Knowledge Base Search

```elixir
defmodule MyApp.KnowledgeBase do
  @adapter PrismaticStorageMeilisearch.new([
    host: "http://localhost:7700",
    index: "knowledge_base",
    settings: %{
      searchable_attributes: ["title", "content", "tags", "author"],
      filterable_attributes: ["category", "author", "published_date", "difficulty"],
      sortable_attributes: ["published_date", "title", "view_count"],
      ranking_rules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness",
        "view_count:desc"
      ]
    }
  ])

  def search_articles(query, options \\ []) do
    {:ok, results} = PrismaticStorageMeilisearch.search(@adapter, query, [
      limit: Keyword.get(options, :limit, 10),
      facets: ["category", "author", "difficulty"],
      attributes_to_highlight: ["title", "content"],
      attributes_to_crop: ["content"],
      crop_length: 200,
      sort: ["view_count:desc", "published_date:desc"]
    ])

    # Enhance results with snippets and relevance
    enhanced_hits = Enum.map(results["hits"], fn hit ->
      hit
      |> add_relevance_score(query)
      |> format_snippet()
    end)

    Map.put(results, "hits", enhanced_hits)
  end

  def index_article(article) do
    searchable_article = article
    |> extract_text_content()
    |> add_search_metadata()

    PrismaticStorageMeilisearch.put(@adapter, article.id, searchable_article)
  end

  defp extract_text_content(article) do
    # Remove HTML tags and extract plain text
    clean_content = article.content
    |> String.replace(~r/<[^>]+>/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()

    Map.put(article, :searchable_content, clean_content)
  end

  defp add_search_metadata(article) do
    metadata = %{
      word_count: count_words(article.content),
      estimated_read_time: calculate_read_time(article.content),
      last_updated: DateTime.utc_now()
    }

    Map.merge(article, metadata)
  end

  defp add_relevance_score(hit, query) do
    # Simple relevance scoring based on query matches
    title_matches = count_matches(hit["title"], query)
    content_matches = count_matches(hit["content"], query)

    relevance = title_matches * 3 + content_matches
    Map.put(hit, "relevance_score", relevance)
  end

  defp format_snippet(hit) do
    # Format the cropped content as a readable snippet
    if cropped = hit["_formatted"] && hit["_formatted"]["content"] do
      snippet = cropped
      |> String.trim()
      |> ensure_sentence_boundary()

      Map.put(hit, "snippet", snippet)
    else
      hit
    end
  end

  defp count_words(content) do
    content
    |> String.split(~r/\s+/)
    |> Enum.count()
  end

  defp calculate_read_time(content) do
    words = count_words(content)
    div(words, 200)  # Assume 200 WPM reading speed
  end

  defp count_matches(text, query) do
    query
    |> String.downcase()
    |> String.split()
    |> Enum.reduce(0, fn word, acc ->
      acc + (text |> String.downcase() |> String.contains?(word) && 1 || 0)
    end)
  end

  defp ensure_sentence_boundary(text) do
    # Ensure snippet ends at a sentence boundary
    if String.ends_with?(text, [".", "!", "?"]) do
      text
    else
      case String.split(text, ~r/[.!?]/, include_captures: true) do
        [complete | _] -> complete <> "..."
        _ -> text <> "..."
      end
    end
  end
end
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticStorageMeilisearchTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageMeilisearch,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Queryable
    ]

  setup do
    # Use test index
    adapter = PrismaticStorageMeilisearch.new([
      host: "http://localhost:7700",
      index: "test_index_#{System.unique_integer()}"
    ])

    # Clean up after test
    on_exit(fn ->
      PrismaticStorageMeilisearch.delete_index(adapter)
    end)

    {:ok, adapter: adapter}
  end

  test "indexes and searches documents", %{adapter: adapter} do
    # Index test documents
    documents = [
      {"1", %{title: "Elixir Programming", content: "Learn Elixir programming language"}},
      {"2", %{title: "Phoenix Framework", content: "Build web applications with Phoenix"}},
      {"3", %{title: "LiveView Guide", content: "Interactive UIs with Phoenix LiveView"}}
    ]

    assert :ok = PrismaticStorageMeilisearch.put_batch(adapter, documents)

    # Wait for indexing to complete
    :timer.sleep(100)

    # Search for documents
    {:ok, results} = PrismaticStorageMeilisearch.search(adapter, "Phoenix")

    assert results["hits_count"] == 2
    hit_titles = Enum.map(results["hits"], & &1["title"])
    assert "Phoenix Framework" in hit_titles
    assert "LiveView Guide" in hit_titles
  end

  test "supports filtering and facets", %{adapter: adapter} do
    # Setup index with filterable attributes
    settings = %{
      filterable_attributes: ["category", "price"],
      facets: ["category"]
    }
    PrismaticStorageMeilisearch.update_settings(adapter, settings)

    # Index products
    products = [
      {"1", %{name: "Laptop", category: "electronics", price: 999}},
      {"2", %{name: "Book", category: "books", price: 20}},
      {"3", %{name: "Phone", category: "electronics", price: 599}}
    ]

    PrismaticStorageMeilisearch.put_batch(adapter, products)
    :timer.sleep(100)

    # Search with filter
    {:ok, results} = PrismaticStorageMeilisearch.search(adapter, "", [
      filter: "category = electronics AND price < 800",
      facets: ["category"]
    ])

    assert results["hits_count"] == 1
    assert hd(results["hits"])["name"] == "Phone"
    assert results["facet_distribution"]["category"]["electronics"] == 1
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticStorageMeilisearchIntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  setup_all do
    # Ensure Meilisearch is running
    case PrismaticStorageMeilisearch.health_check("http://localhost:7700") do
      {:ok, _} -> :ok
      {:error, _} -> raise "Meilisearch not available for integration tests"
    end
  end

  test "large dataset indexing and search performance" do
    adapter = PrismaticStorageMeilisearch.new([
      host: "http://localhost:7700",
      index: "performance_test"
    ])

    # Generate large dataset
    large_dataset = for i <- 1..10_000 do
      {"doc_#{i}", %{
        id: "doc_#{i}",
        title: "Document #{i}",
        content: "This is the content of document number #{i} with some random text.",
        category: Enum.random(["tech", "science", "business", "health"]),
        tags: Enum.take_random(["important", "draft", "published", "archived"], 2)
      }}
    end

    # Measure indexing time
    {indexing_time, :ok} = :timer.tc(fn ->
      PrismaticStorageMeilisearch.put_batch(adapter, large_dataset)
    end)

    IO.puts("Indexed 10,000 documents in #{indexing_time / 1_000} ms")

    # Wait for indexing to complete
    wait_for_indexing_completion(adapter)

    # Measure search performance
    {search_time, {:ok, results}} = :timer.tc(fn ->
      PrismaticStorageMeilisearch.search(adapter, "document", limit: 100)
    end)

    IO.puts("Search completed in #{search_time / 1_000} ms")
    IO.puts("Found #{results["hits_count"]} results")

    # Performance assertions
    assert indexing_time < 30_000_000  # Less than 30 seconds
    assert search_time < 100_000       # Less than 100ms
    assert results["hits_count"] > 0

    # Cleanup
    PrismaticStorageMeilisearch.delete_index(adapter)
  end

  defp wait_for_indexing_completion(adapter, max_wait \\ 30_000) do
    start_time = System.monotonic_time(:millisecond)

    Stream.repeatedly(fn ->
      case PrismaticStorageMeilisearch.get_stats(adapter) do
        {:ok, %{"is_indexing" => false}} -> :complete
        {:ok, %{"is_indexing" => true}} -> :indexing
        _ -> :error
      end
    end)
    |> Stream.take_while(fn status ->
      elapsed = System.monotonic_time(:millisecond) - start_time
      status == :indexing and elapsed < max_wait
    end)
    |> Enum.each(fn _ -> :timer.sleep(100) end)
  end
end
```

## Performance

### Benchmarks

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Single Document Index | ~1-5ms | ~200-1000 docs/sec |
| Batch Index (1000 docs) | ~50-200ms | ~5000-20000 docs/sec |
| Simple Search | ~1-10ms | ~100-1000 queries/sec |
| Complex Search + Facets | ~5-50ms | ~20-200 queries/sec |
| Search with Highlighting | ~10-30ms | ~50-100 queries/sec |

### Performance Optimization

```elixir
# Optimize index settings for your use case
settings = %{
  # Limit searchable attributes to improve indexing speed
  searchable_attributes: ["title", "description"],  # Not ["*"]

  # Only make necessary attributes filterable
  filterable_attributes: ["category", "price", "in_stock"],

  # Optimize ranking rules for your domain
  ranking_rules: [
    "words",
    "typo",
    "proximity",
    "attribute",
    "sort",
    "exactness",
    "published_date:desc"  # Custom business rule
  ],

  # Use stop words to improve relevance
  stop_words: ["the", "a", "an", "in", "on", "at", "to", "for"],

  # Configure typo tolerance
  typo_tolerance: %{
    enabled: true,
    min_word_size_for_typos: %{
      one_typo: 5,
      two_typos: 9
    },
    disable_on_attributes: ["id", "sku"]  # Exact match fields
  }
}
```

## Production Considerations

### Deployment and Scaling

- **Resource allocation**: 2-4 CPU cores, 4-8GB RAM for moderate loads
- **Storage**: SSD recommended for index storage
- **Index optimization**: Regular index optimization for large datasets
- **Horizontal scaling**: Multiple Meilisearch instances with load balancing

### Monitoring and Maintenance

- **Health checks**: Regular health monitoring and alerting
- **Index statistics**: Monitor index size and document count
- **Query performance**: Track search latency and throughput
- **Index updates**: Plan for index rebuilds and schema changes

### Security

- **API keys**: Use API keys for authentication in production
- **Network security**: Restrict access to Meilisearch ports
- **HTTPS**: Use HTTPS for all communications
- **Data privacy**: Consider data retention and privacy requirements

## Dependencies

- `prismatic_storage_core` - Core trait system and protocols
- `req` - HTTP client for Meilisearch API
- `jason` - JSON encoding/decoding

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Unified storage interface
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[Meilisearch Documentation](https://www.meilisearch.com/docs)** - Official Meilisearch docs

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage Meilisearch provides powerful full-text search capabilities with the speed and user-friendliness that makes search a delightful experience._


# ADR-0053: MeiliSearch Vector Search Integration

## Status

Accepted

## Context

Our existing OSINT platform uses MeiliSearch as one of three storage backends (alongside PostgreSQL and KuzuDB) within the unified `Sig.OSINT.Storage` abstraction. With the implementation of the advanced search system (ADR-0052), we need to extend MeiliSearch capabilities to support:

1. **Vector Embeddings Storage**: Efficient storage and retrieval of document embeddings
2. **Semantic Similarity Search**: Vector-based similarity matching
3. **Hybrid Search**: Combining traditional text search with semantic search
4. **Real-time Indexing**: Streaming updates for new provider data
5. **Performance Optimization**: Sub-second response times for 493+ providers

MeiliSearch v1.6+ includes experimental vector search capabilities that align perfectly with our requirements, allowing us to leverage our existing search infrastructure while adding advanced semantic capabilities.

## Decision

We will **fully integrate MeiliSearch vector search** as the primary semantic search engine within our existing storage architecture, with the following implementation:

### 1. Enhanced Storage Module Architecture

```elixir
defmodule Sig.OSINT.Storage.MeiliSearch do
  # Existing text search functionality (preserved)
  def search(query, opts \\ [])
  def store_entity(provider_id, entity)
  def get_entity(entity_id, opts \\ [])

  # NEW: Vector search capabilities
  def store_embeddings(entity_id, embeddings)
  def semantic_search(embedding, opts \\ [])
  def hybrid_search(query, embedding, opts \\ [])
  def similarity_search(entity_id, opts \\ [])
end
```

### 2. MeiliSearch Index Configuration

```json
{
  "osint_entities": {
    "primaryKey": "id",
    "searchableAttributes": [
      "name", "description", "content", "metadata.keywords"
    ],
    "filterableAttributes": [
      "provider", "country", "type", "status", "created_at"
    ],
    "embeddings": {
      "source": "content_embedding",
      "dimensions": 768,
      "metric": "cosine"
    }
  }
}
```

### 3. Integration with OSINT Coordinator

```elixir
defmodule Sig.OSINT.Coordinator do
  # Enhanced search with semantic capabilities
  def enhanced_search(query, providers, opts \\ []) do
    search_strategy = determine_search_strategy(query, opts)

    case search_strategy do
      :semantic -> semantic_search(query, providers, opts)
      :hybrid -> hybrid_search(query, providers, opts)
      :traditional -> search(query, providers, opts) # Existing functionality
    end
  end

  defp semantic_search(query, providers, opts) do
    # Generate embedding for query
    with {:ok, embedding} <- Embeddings.embed_text(query),
         {:ok, results} <- Storage.MeiliSearch.semantic_search(embedding, opts) do
      enrich_with_provider_data(results, providers)
    end
  end

  defp hybrid_search(query, providers, opts) do
    # Combine text and semantic search
    Task.async_stream([
      fn -> Storage.MeiliSearch.search(query, opts) end,
      fn -> semantic_search(query, providers, opts) end
    ])
    |> Enum.to_list()
    |> merge_search_results(opts[:fusion_strategy] || :weighted_rrf)
  end
end
```

## Implementation Plan

### Phase 1: MeiliSearch Vector Setup (Week 1)

#### Day 1-2: Infrastructure Setup
```bash
# Update MeiliSearch to v1.6+ with vector support
# Configure vector indexes for OSINT entities
# Test basic vector operations
```

#### Day 3-5: Storage Module Enhancement
```elixir
defmodule Sig.OSINT.Storage.MeiliSearch do
  @vector_dimensions 768
  @similarity_threshold 0.7

  def store_entity_with_embedding(provider_id, entity, embedding) do
    document = %{
      id: entity.id,
      provider: provider_id,
      content: entity.description || entity.name,
      content_embedding: embedding,
      metadata: entity.metadata,
      indexed_at: DateTime.utc_now()
    }

    case post_documents([document]) do
      {:ok, task} -> await_indexing(task)
      error -> error
    end
  end

  def semantic_search(query_embedding, opts \\ []) do
    search_params = %{
      vector: query_embedding,
      limit: Keyword.get(opts, :limit, 20),
      filter: build_filter(opts),
      hybrid: %{
        embeddings: %{weight: 0.7},
        semantic: %{weight: 0.3}
      }
    }

    case post("search", search_params) do
      {:ok, %{hits: hits}} -> {:ok, process_semantic_results(hits)}
      error -> error
    end
  end
end
```

### Phase 2: OSINT Coordinator Integration (Week 2)

#### Enhanced Provider Behavior
```elixir
defmodule Sig.OSINT.Behaviour do
  # Existing callbacks preserved
  @callback search(query :: String.t(), opts :: keyword()) :: {:ok, [map()]} | {:error, term()}

  # NEW: Semantic search capability
  @callback semantic_search(embedding :: list(float()), opts :: keyword()) ::
    {:ok, [map()]} | {:error, term()}

  @optional_callbacks [semantic_search: 2]
end
```

#### Provider Implementation Example
```elixir
defmodule Sig.OSINT.Providers.ARES do
  @behaviour Sig.OSINT.Behaviour

  # Existing search implementation preserved
  def search(query, opts \\ []), do: # ... existing code

  # NEW: Semantic search implementation
  def semantic_search(query_embedding, opts \\ []) do
    # Search semantically similar companies in ARES data
    Storage.MeiliSearch.semantic_search(query_embedding,
      filter: "provider = 'ares'",
      limit: Keyword.get(opts, :limit, 10)
    )
  end
end
```

### Phase 3: LiveView UI Integration (Week 3)

#### Enhanced Search Interface
```elixir
defmodule SigWeb.OSINTLive.Search do
  # Existing functionality preserved

  def handle_event("search", %{"query" => query, "search_type" => type}, socket) do
    search_opts = [
      providers: socket.assigns.active_providers,
      search_type: String.to_atom(type), # :traditional, :semantic, :hybrid
      max_results: 50
    ]

    case type do
      "semantic" -> perform_semantic_search(query, search_opts, socket)
      "hybrid" -> perform_hybrid_search(query, search_opts, socket)
      _ -> perform_traditional_search(query, search_opts, socket)
    end
  end

  defp perform_semantic_search(query, opts, socket) do
    Task.start(fn ->
      results = Sig.OSINT.Coordinator.enhanced_search(query, opts[:providers],
        search_type: :semantic, max_results: opts[:max_results])
      send(self(), {:search_results, results})
    end)

    {:noreply, assign(socket, loading: true, search_type: :semantic)}
  end
end
```

#### UI Template Enhancement
```heex
<!-- Enhanced search controls -->
<div class="search-controls mb-6">
  <div class="flex items-center space-x-4">
    <div class="flex-1">
      <input type="text"
             phx-keydown="search"
             phx-key="Enter"
             value={@query}
             placeholder="Search across 493 OSINT providers..."
             class="w-full px-4 py-2 border border-gray-300 rounded-lg" />
    </div>

    <div class="flex items-center space-x-2">
      <label class="text-sm font-medium">Search Type:</label>
      <select phx-change="change_search_type" class="border border-gray-300 rounded">
        <option value="traditional" selected={@search_type == :traditional}>Traditional</option>
        <option value="semantic" selected={@search_type == :semantic}>Semantic</option>
        <option value="hybrid" selected={@search_type == :hybrid}>Hybrid</option>
      </select>
    </div>
  </div>

  <%= if @search_type in [:semantic, :hybrid] do %>
    <div class="mt-2 flex items-center space-x-4">
      <label class="text-sm">Semantic Weight:</label>
      <input type="range" min="0" max="1" step="0.1"
             value={@semantic_weight}
             phx-change="adjust_semantic_weight"
             class="flex-1" />
      <span class="text-sm text-gray-600"><%= @semantic_weight %></span>
    </div>
  <% end %>
</div>

<!-- Results display with confidence scores -->
<div class="results-container">
  <%= for result <- @results do %>
    <div class="result-card p-4 border border-gray-200 rounded-lg mb-4">
      <div class="flex items-center justify-between">
        <h3 class="text-lg font-semibold"><%= result.name %></h3>
        <%= if result.confidence_score do %>
          <span class="confidence-badge px-2 py-1 rounded text-sm">
            <%= Float.round(result.confidence_score * 100, 1) %>% match
          </span>
        <% end %>
      </div>

      <p class="text-gray-600 mt-2"><%= result.description %></p>

      <div class="metadata mt-2 text-sm text-gray-500">
        Provider: <%= result.provider %> |
        Type: <%= result.type %> |
        <%= if @search_type == :semantic do %>
          Semantic Similarity: <%= Float.round(result.semantic_score || 0, 3) %>
        <% end %>
      </div>
    </div>
  <% end %>
</div>
```

## Testing Strategy

### Comprehensive Test Coverage

#### Unit Tests
```elixir
defmodule Sig.OSINT.Storage.MeiliSearchTest do
  use ExUnit.Case
  alias Sig.OSINT.Storage.MeiliSearch

  test "stores entity with embedding successfully" do
    entity = %{id: "test-1", name: "Test Company", description: "A test company"}
    embedding = List.duplicate(0.1, 768)

    assert {:ok, _task_id} = MeiliSearch.store_entity_with_embedding("ares", entity, embedding)
  end

  test "semantic search returns similar entities" do
    query_embedding = List.duplicate(0.1, 768)

    assert {:ok, results} = MeiliSearch.semantic_search(query_embedding, limit: 5)
    assert length(results) <= 5
    assert Enum.all?(results, &Map.has_key?(&1, :confidence_score))
  end

  test "hybrid search combines text and semantic results" do
    query = "technology company"
    embedding = List.duplicate(0.2, 768)

    assert {:ok, results} = MeiliSearch.hybrid_search(query, embedding)
    assert is_list(results)
  end
end
```

#### Integration Tests
```elixir
defmodule Sig.OSINT.CoordinatorIntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  test "enhanced search with semantic capabilities" do
    query = "software development company"
    providers = [:ares, :companies_house, :sec_edgar]

    # Test semantic search
    assert {:ok, semantic_results} =
      Coordinator.enhanced_search(query, providers, search_type: :semantic)
    assert length(semantic_results) > 0

    # Test hybrid search
    assert {:ok, hybrid_results} =
      Coordinator.enhanced_search(query, providers, search_type: :hybrid)
    assert length(hybrid_results) > 0
  end
end
```

#### LiveView Tests
```elixir
defmodule SigWeb.OSINTLive.SearchTest do
  use SigWeb.ConnCase
  import Phoenix.LiveViewTest

  test "semantic search interface works", %{conn: conn} do
    {:ok, view, html} = live(conn, "/osint/search")

    # Verify semantic search controls are present
    assert html =~ "Search Type"
    assert html =~ "Semantic"

    # Test semantic search interaction
    view
    |> form("#search-form", query: "technology startup")
    |> render_change(%{search_type: "semantic"})

    # Should trigger semantic search
    assert_push_event(view, "search_started", %{type: :semantic})
  end
end
```

### Performance Testing

#### Load Testing
```elixir
defmodule Sig.OSINT.LoadTest do
  use ExUnit.Case

  @tag :performance
  test "handles concurrent semantic searches" do
    queries = [
      "financial services company",
      "technology startup",
      "manufacturing business",
      "healthcare provider"
    ]

    # Test 100 concurrent searches
    tasks = for query <- queries, i <- 1..25 do
      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)
        {:ok, _results} = Coordinator.enhanced_search(query, [:ares], search_type: :semantic)
        end_time = System.monotonic_time(:millisecond)
        end_time - start_time
      end)
    end

    response_times = Task.await_many(tasks, 30_000)
    avg_response_time = Enum.sum(response_times) / length(response_times)

    # Should average under 500ms
    assert avg_response_time < 500
  end
end
```

## Monitoring and Observability

### Telemetry Events
```elixir
defmodule Sig.OSINT.Storage.MeiliSearch do
  def semantic_search(embedding, opts) do
    start_time = System.monotonic_time()

    result = perform_semantic_search(embedding, opts)

    duration = System.monotonic_time() - start_time

    :telemetry.execute([:osint, :semantic_search], %{duration: duration}, %{
      provider: opts[:provider],
      result_count: length(elem(result, 1) || []),
      query_type: :semantic
    })

    result
  end
end
```

### Performance Metrics Dashboard
- **Search latency** by type (traditional vs semantic vs hybrid)
- **Cache hit rates** for embeddings and results
- **Provider utilization** and success rates
- **Query patterns** and semantic clustering
- **Resource utilization** (memory, CPU, disk)

## Migration Strategy

### Zero-Downtime Deployment
1. **Parallel Index Setup**: Create new vector-enabled indexes alongside existing
2. **Gradual Migration**: Migrate entities with embeddings in batches
3. **Feature Flags**: Enable semantic search per provider gradually
4. **Fallback Mechanism**: Automatic fallback to traditional search on errors
5. **Rollback Plan**: Quick disable via feature flags if issues arise

### Data Migration
```elixir
defmodule Sig.OSINT.Migration.VectorSearch do
  def migrate_entities_to_vector_index do
    # Process entities in batches of 100
    Sig.OSINT.Storage.Postgres.stream_all_entities()
    |> Stream.chunk_every(100)
    |> Enum.each(&process_batch/1)
  end

  defp process_batch(entities) do
    # Generate embeddings for batch
    texts = Enum.map(entities, &extract_searchable_text/1)
    {:ok, embeddings} = Embeddings.embed_texts(texts)

    # Store in MeiliSearch with embeddings
    entities
    |> Enum.zip(embeddings)
    |> Enum.each(fn {entity, embedding} ->
      MeiliSearch.store_entity_with_embedding(entity.provider, entity, embedding)
    end)
  end
end
```

## Success Criteria

### Performance Metrics
- **Search latency**: <500ms for 95th percentile
- **Relevance improvement**: >20% increase in user satisfaction
- **Cache hit rate**: >80% for repeated queries
- **System availability**: >99.9% uptime during migration

### Functional Requirements
- **Backward compatibility**: All existing search functionality preserved
- **UI responsiveness**: Seamless switching between search types
- **Provider coverage**: Semantic search available for top 50 providers
- **Error handling**: Graceful degradation when vector search fails

## Consequences

### Positive
- **Enhanced search relevance** through semantic understanding
- **Improved user experience** with intelligent query matching
- **Scalable architecture** using proven MeiliSearch infrastructure
- **Cost efficiency** by leveraging existing storage layer
- **Future-proofing** for advanced AI capabilities

### Negative
- **Increased storage requirements** for embedding vectors
- **Higher computational costs** for embedding generation
- **Complex debugging** of semantic search relevance
- **Dependency on MeiliSearch** vector feature stability

### Risk Mitigation
- **Gradual rollout** with comprehensive monitoring
- **Automatic fallbacks** to traditional search
- **Extensive testing** across all provider types
- **Performance budgets** and alerting thresholds

## Related ADRs

- ADR-0052: Advanced Search System Architecture
- ADR-0050: Comprehensive OSINT System
- ADR-0025: Single Source of Truth

---

**Author**: Claude Code
**Date**: 2025-01-10
**Status**: Accepted
**Implementation**: 3-week phased approach

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

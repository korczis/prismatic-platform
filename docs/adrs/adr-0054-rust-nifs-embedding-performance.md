# ADR-0054: Rust NIFs for High-Performance Embedding Generation

## Status

Proposed

## Context

The advanced search system (ADR-0052) and MeiliSearch integration (ADR-0053) require high-performance embedding generation to support:

1. **Real-time search** across 493 OSINT providers with sub-second response times
2. **Batch processing** of large document volumes during ingestion
3. **Cost optimization** by avoiding external API calls for embedding generation
4. **Scalability** to handle enterprise-level query volumes
5. **Reliability** with offline operation capability

Current options for embedding generation have limitations:

### HTTP-based Services (OpenAI, HuggingFace)
- **Latency**: 200-500ms per request plus network overhead
- **Cost**: $0.0001-0.001 per 1K tokens
- **Rate limiting**: API quotas and throttling
- **Dependency**: External service availability required
- **Privacy**: Sensitive queries sent to third parties

### Pure Elixir Implementation
- **Performance**: 2-10x slower than optimized implementations
- **Memory usage**: Higher memory footprint for model loading
- **Model support**: Limited to smaller models
- **Maintenance**: Complex model loading and inference logic

### Rust NIFs Approach
- **Performance**: Native speed with BEAM safety
- **Cost**: Zero marginal cost after initial implementation
- **Privacy**: All processing on-premises
- **Reliability**: No external dependencies
- **Scalability**: Efficient memory management and threading

## Decision

We will implement **Rust NIFs for embedding generation** with the following architecture:

### 1. Core Rust NIF Module

```rust
// src/embeddings.rs
use rustler::{Atom, Binary, Env, NifResult, Term};
use candle_core::{Device, Tensor};
use candle_transformers::models::sentence_transformers::SentenceTransformer;
use candle_nn::VarBuilder;

#[rustler::nif]
fn embed_text(text: String) -> NifResult<Vec<f32>> {
    let device = Device::Cpu;
    let model = load_sentence_transformer(&device)?;

    let tokens = model.tokenize(&text)?;
    let embeddings = model.encode(&tokens)?;

    Ok(embeddings.to_vec1()?)
}

#[rustler::nif]
fn embed_texts_batch(texts: Vec<String>) -> NifResult<Vec<Vec<f32>>> {
    let device = Device::Cpu;
    let model = load_sentence_transformer(&device)?;

    let batch_embeddings = texts
        .into_iter()
        .map(|text| {
            let tokens = model.tokenize(&text)?;
            model.encode(&tokens)
        })
        .collect::<Result<Vec<_>, _>>()?;

    let embeddings = batch_embeddings
        .into_iter()
        .map(|tensor| tensor.to_vec1())
        .collect::<Result<Vec<_>, _>>()?;

    Ok(embeddings)
}

#[rustler::nif]
fn similarity_search(query_embedding: Vec<f32>, document_embeddings: Vec<Vec<f32>>, top_k: usize) -> NifResult<Vec<(usize, f32)>> {
    let query_tensor = Tensor::from_vec(query_embedding, (1, query_embedding.len()), &Device::Cpu)?;

    let mut similarities = Vec::new();

    for (idx, doc_embedding) in document_embeddings.iter().enumerate() {
        let doc_tensor = Tensor::from_vec(doc_embedding.clone(), (1, doc_embedding.len()), &Device::Cpu)?;
        let similarity = cosine_similarity(&query_tensor, &doc_tensor)?;
        similarities.push((idx, similarity));
    }

    similarities.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap());
    similarities.truncate(top_k);

    Ok(similarities)
}

fn cosine_similarity(a: &Tensor, b: &Tensor) -> candle_core::Result<f32> {
    let dot_product = (a * b)?.sum_all()?;
    let norm_a = a.sqr()?.sum_all()?.sqrt()?;
    let norm_b = b.sqr()?.sum_all()?.sqrt()?;

    let similarity = dot_product / (norm_a * norm_b);
    Ok(similarity.to_scalar::<f32>()?)
}
```

### 2. Elixir NIF Interface

```elixir
defmodule Sig.Search.Embeddings.Native do
  @moduledoc """
  High-performance embedding generation using Rust NIFs.

  Provides native-speed embedding generation with automatic fallback
  to pure Elixir implementation when NIFs are unavailable.
  """

  use Rustler, otp_app: :sig, crate: "sig_embeddings"

  # NIF function signatures
  def embed_text(_text), do: :erlang.nif_error(:nif_not_loaded)
  def embed_texts_batch(_texts), do: :erlang.nif_error(:nif_not_loaded)
  def similarity_search(_query, _docs, _top_k), do: :erlang.nif_error(:nif_not_loaded)

  # Model management
  def load_model(_model_path), do: :erlang.nif_error(:nif_not_loaded)
  def unload_model(), do: :erlang.nif_error(:nif_not_loaded)
  def model_info(), do: :erlang.nif_error(:nif_not_loaded)
end

defmodule Sig.Search.Embeddings do
  @moduledoc """
  Unified embedding interface with Rust NIFs and Elixir fallbacks.
  """

  alias Sig.Search.Embeddings.{Native, Fallback}
  require Logger

  @default_model "all-MiniLM-L6-v2"
  @embedding_dimensions 384

  def embed_text(text, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)

    case Native.embed_text(text) do
      {:ok, embedding} when is_list(embedding) ->
        {:ok, embedding}

      {:error, :nif_not_loaded} ->
        Logger.info("Rust NIFs not available, falling back to pure Elixir")
        Fallback.embed_text(text, opts)

      {:error, reason} = error ->
        Logger.warning("Rust NIF embedding failed, falling back to Elixir", reason: reason)
        Fallback.embed_text(text, opts)
    end
  end

  def embed_texts(texts, opts \\ []) when is_list(texts) do
    case Native.embed_texts_batch(texts) do
      {:ok, embeddings} when is_list(embeddings) ->
        {:ok, embeddings}

      {:error, _reason} ->
        # Fallback to sequential processing
        Logger.info("Batch embedding failed, falling back to sequential processing")

        results = Enum.map(texts, fn text ->
          case embed_text(text, opts) do
            {:ok, embedding} -> embedding
            {:error, reason} -> {:error, reason}
          end
        end)

        case Enum.find(results, &match?({:error, _}, &1)) do
          nil -> {:ok, results}
          error -> error
        end
    end
  end

  def similarity_search(query_embedding, document_embeddings, opts \\ []) do
    top_k = Keyword.get(opts, :top_k, 10)
    threshold = Keyword.get(opts, :threshold, 0.0)

    case Native.similarity_search(query_embedding, document_embeddings, top_k) do
      {:ok, results} ->
        filtered_results = Enum.filter(results, fn {_idx, score} -> score >= threshold end)
        {:ok, filtered_results}

      {:error, _reason} ->
        Fallback.similarity_search(query_embedding, document_embeddings, opts)
    end
  end
end
```

### 3. Performance Monitoring and Optimization

```elixir
defmodule Sig.Search.Embeddings.Metrics do
  @moduledoc """
  Performance monitoring and automatic optimization for embedding generation.
  """

  use GenServer
  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def record_embedding_metrics(operation, duration_ms, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metrics, operation, duration_ms, metadata})
  end

  def get_performance_stats(timeframe \\ :last_hour) do
    GenServer.call(__MODULE__, {:get_stats, timeframe})
  end

  def init(_opts) do
    # Initialize metrics storage
    :ets.new(:embedding_metrics, [:named_table, :ordered_set, :public])

    # Setup periodic optimization
    :timer.send_interval(:timer.minutes(5), :analyze_performance)
    :timer.send_interval(:timer.hours(1), :optimize_settings)

    {:ok, %{
      rust_nif_available: test_rust_nifs(),
      fallback_usage: 0,
      performance_baseline: %{}
    }}
  end

  def handle_cast({:record_metrics, operation, duration, metadata}, state) do
    timestamp = System.system_time(:millisecond)

    :ets.insert(:embedding_metrics, {timestamp, operation, duration, metadata})

    # Update fallback usage tracking
    fallback_usage = case metadata[:method] do
      :fallback -> state.fallback_usage + 1
      _ -> state.fallback_usage
    end

    # Alert if too many fallbacks
    if fallback_usage > 100 and rem(fallback_usage, 50) == 0 do
      Logger.warning("High fallback usage detected",
        fallback_count: fallback_usage,
        operation: operation
      )
    end

    {:noreply, %{state | fallback_usage: fallback_usage}}
  end

  def handle_info(:analyze_performance, state) do
    # Analyze recent performance
    recent_metrics = get_recent_metrics()

    rust_performance = calculate_rust_performance(recent_metrics)
    fallback_performance = calculate_fallback_performance(recent_metrics)

    # Compare performance
    performance_ratio = if fallback_performance.avg_duration > 0 do
      rust_performance.avg_duration / fallback_performance.avg_duration
    else
      1.0
    end

    Logger.info("Embedding performance analysis",
      rust_avg: rust_performance.avg_duration,
      fallback_avg: fallback_performance.avg_duration,
      speedup_ratio: Float.round(1 / performance_ratio, 1)
    )

    {:noreply, state}
  end

  defp test_rust_nifs() do
    case Sig.Search.Embeddings.Native.embed_text("test") do
      {:ok, _} -> true
      {:error, :nif_not_loaded} -> false
      _ -> false
    end
  end
end
```

## Integration with OSINT System

### Enhanced Provider Behavior

```elixir
defmodule Sig.OSINT.Providers.ARES do
  @behaviour Sig.OSINT.Behaviour

  # Existing functionality preserved
  def search(query, opts \\ []), do: # ... existing implementation

  # NEW: Semantic search with Rust NIFs
  def semantic_search(query, opts \\ []) do
    # Generate embedding using Rust NIFs
    case Sig.Search.Embeddings.embed_text(query) do
      {:ok, query_embedding} ->
        # Search ARES documents by semantic similarity
        search_by_embedding(query_embedding, opts)

      {:error, reason} ->
        Logger.warning("Embedding generation failed for ARES search", reason: reason)
        # Fallback to traditional text search
        search(query, opts)
    end
  end

  defp search_by_embedding(query_embedding, opts) do
    # Get pre-computed embeddings for ARES documents
    case get_document_embeddings(opts) do
      {:ok, doc_embeddings} ->
        # Use Rust NIF for similarity search
        case Sig.Search.Embeddings.similarity_search(query_embedding, doc_embeddings, opts) do
          {:ok, similar_docs} ->
            # Convert similarity results to OSINT entities
            convert_to_entities(similar_docs, opts)

          error -> error
        end

      error -> error
    end
  end
end
```

### Batch Processing Integration

```elixir
defmodule Sig.Search.Pipeline.EmbeddingStage do
  @moduledoc """
  Broadway processor for high-throughput embedding generation.
  """

  use GenStage
  alias Sig.Search.Embeddings

  def handle_events(events, _from, state) do
    # Extract texts from events
    texts = Enum.map(events, fn event ->
      extract_searchable_text(event.data)
    end)

    # Batch generate embeddings using Rust NIFs
    start_time = System.monotonic_time(:millisecond)

    case Embeddings.embed_texts(texts) do
      {:ok, embeddings} ->
        duration = System.monotonic_time(:millisecond) - start_time

        # Record performance metrics
        Embeddings.Metrics.record_embedding_metrics(
          :batch_embedding,
          duration,
          %{batch_size: length(texts), method: :rust_nif}
        )

        # Attach embeddings to events
        enriched_events = events
        |> Enum.zip(embeddings)
        |> Enum.map(fn {event, embedding} ->
          %{event | data: Map.put(event.data, :embedding, embedding)}
        end)

        {:noreply, enriched_events, state}

      {:error, reason} ->
        Logger.error("Batch embedding generation failed", reason: reason)
        {:noreply, [], state}
    end
  end
end
```

## Performance Benchmarks

### Expected Performance Improvements

| Operation | Current (HTTP API) | Rust NIFs | Improvement |
|-----------|-------------------|-----------|-------------|
| Single embedding | 200-500ms | 5-15ms | **10-100x faster** |
| Batch 100 texts | 20-50s | 200-500ms | **40-250x faster** |
| Similarity search | 50-200ms | 1-5ms | **10-200x faster** |
| Memory usage | High (model loading) | Low (shared model) | **60-80% reduction** |

### Benchmark Test Suite

```elixir
defmodule Sig.Search.Embeddings.BenchmarkTest do
  use ExUnit.Case

  @moduletag :benchmark

  test "single text embedding performance" do
    text = "A technology company specializing in artificial intelligence solutions"

    # Benchmark Rust NIFs
    {rust_time, {:ok, rust_embedding}} = :timer.tc(fn ->
      Sig.Search.Embeddings.embed_text(text)
    end)

    # Benchmark fallback
    {fallback_time, {:ok, fallback_embedding}} = :timer.tc(fn ->
      Sig.Search.Embeddings.Fallback.embed_text(text)
    end)

    # Verify embeddings are similar (within tolerance)
    similarity = cosine_similarity(rust_embedding, fallback_embedding)
    assert similarity > 0.95, "Embeddings should be very similar"

    # Assert performance improvement
    speedup = fallback_time / rust_time
    assert speedup >= 5.0, "Rust NIFs should be at least 5x faster"

    IO.puts("Single embedding speedup: #{Float.round(speedup, 1)}x")
  end

  test "batch embedding performance" do
    texts = [
      "Technology startup in Silicon Valley",
      "Manufacturing company in Germany",
      "Financial services provider in London",
      "Healthcare organization in Tokyo"
    ] |> List.duplicate(25) |> List.flatten() # 100 texts

    # Benchmark batch processing
    {rust_time, {:ok, rust_embeddings}} = :timer.tc(fn ->
      Sig.Search.Embeddings.embed_texts(texts)
    end)

    assert length(rust_embeddings) == 100

    # Should complete in under 1 second
    assert rust_time < 1_000_000, "Batch processing should be under 1 second"

    IO.puts("Batch embedding time: #{rust_time / 1000}ms for #{length(texts)} texts")
  end
end
```

## Deployment and Configuration

### Mix Configuration

```elixir
# mix.exs
defmodule Sig.MixProject do
  use Mix.Project

  def project do
    [
      # ... existing config
      compilers: [:rustler] ++ Mix.compilers(),
      rustler_crates: [
        sig_embeddings: [
          path: "native/sig_embeddings",
          mode: rustc_mode(Mix.env())
        ]
      ]
    ]
  end

  defp rustc_mode(:prod), do: :release
  defp rustc_mode(_), do: :debug

  defp deps do
    [
      # ... existing deps
      {:rustler, "~> 0.30.0"},
      {:candle_core, "~> 0.3.0"},  # Rust ML framework
      {:tokenizers, "~> 0.14.0"}   # HuggingFace tokenizers
    ]
  end
end
```

### Cargo Configuration

```toml
# native/sig_embeddings/Cargo.toml
[package]
name = "sig_embeddings"
version = "0.1.0"
edition = "2021"

[lib]
name = "sig_embeddings"
crate-type = ["cdylib"]

[dependencies]
rustler = "0.30.0"
candle-core = { version = "0.3.0", features = ["mkl"] }
candle-nn = "0.3.0"
candle-transformers = "0.3.0"
anyhow = "1.0"
serde = { version = "1.0", features = ["derive"] }

[features]
default = ["cpu"]
cpu = []
cuda = ["candle-core/cuda"]
metal = ["candle-core/metal"]
```

### Environment Configuration

```elixir
# config/config.exs
config :sig, Sig.Search.Embeddings,
  # Model configuration
  default_model: "sentence-transformers/all-MiniLM-L6-v2",
  model_cache_dir: System.get_env("EMBEDDING_MODEL_CACHE", "./priv/models"),

  # Performance settings
  batch_size: String.to_integer(System.get_env("EMBEDDING_BATCH_SIZE", "32")),
  max_concurrent_requests: String.to_integer(System.get_env("EMBEDDING_MAX_CONCURRENT", "4")),

  # Fallback configuration
  enable_fallback: true,
  fallback_timeout_ms: 30_000,

  # Monitoring
  enable_metrics: true,
  metrics_interval_ms: 60_000

# config/prod.exs
config :sig, Sig.Search.Embeddings,
  # Production optimizations
  batch_size: 64,
  max_concurrent_requests: 8,

  # Disable fallback in production for consistency
  enable_fallback: false,

  # Enhanced monitoring
  enable_metrics: true,
  alert_on_fallback: true
```

## Testing Strategy

### Unit Testing
- **NIF functionality**: Direct testing of Rust functions
- **Fallback behavior**: Ensure graceful degradation
- **Performance validation**: Benchmark against requirements
- **Memory usage**: Monitor memory consumption patterns

### Integration Testing
- **OSINT provider integration**: Test semantic search across providers
- **LiveView functionality**: Ensure UI works with new capabilities
- **Error handling**: Verify fallback mechanisms work correctly
- **Load testing**: Validate performance under concurrent load

### Production Deployment
- **Gradual rollout**: Enable for subset of users initially
- **A/B testing**: Compare performance against baseline
- **Monitoring**: Real-time performance and error tracking
- **Rollback plan**: Quick disable mechanism if issues arise

## Success Criteria

### Performance Targets
- **Embedding generation**: <50ms for 95th percentile
- **Batch processing**: >1000 embeddings/second
- **Memory usage**: <500MB for model and operations
- **CPU utilization**: <20% average during normal operations

### Reliability Targets
- **NIF stability**: <0.01% crash rate
- **Fallback success**: 100% fallback success when NIFs fail
- **Model accuracy**: >95% similarity with reference implementations
- **Production uptime**: No degradation in overall system availability

## Risk Mitigation

### Technical Risks
- **Rust compilation issues**: Pre-built binaries for common platforms
- **Model compatibility**: Extensive validation against reference models
- **Memory management**: Careful resource cleanup and monitoring
- **NIF crashes**: Comprehensive error handling and recovery

### Operational Risks
- **Deployment complexity**: Automated build and testing pipelines
- **Performance regression**: Comprehensive benchmarking and monitoring
- **Maintenance burden**: Clear documentation and team training
- **Dependency management**: Lock files and security scanning

## Related ADRs

- ADR-0052: Advanced Search System Architecture
- ADR-0053: MeiliSearch Vector Search Integration
- ADR-0050: Comprehensive OSINT System

---

**Author**: Claude Code
**Date**: 2025-01-10
**Status**: Proposed
**Implementation Priority**: High (Performance Critical)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

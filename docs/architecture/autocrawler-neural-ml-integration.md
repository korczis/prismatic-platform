# AutoCrawler Neural ML Integration

**Version**: 1.0.0
**Date**: 2025-01-02
**Author**: ARCHER SUPREME Alpha Squad
**Status**: Production Ready

## Executive Summary

This document describes the Axon neural network integration with the Prismatic AutoCrawler ML pipeline. The integration enhances the existing genetic algorithm-based crawler with neural network capabilities for intelligent URL prioritization, content classification, and adaptive learning from crawl results.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                        AUTOCRAWLER ML PIPELINE                                   │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                  │
│  ┌────────────────────┐   ┌────────────────────┐   ┌────────────────────┐       │
│  │  NEURAL PRIORITIZER │   │  CONTENT CLASSIFIER │   │  ADAPTIVE LEARNER │       │
│  │  ──────────────────│   │  ──────────────────│   │  ──────────────────│       │
│  │  - URL Scoring      │   │  - Page Type       │   │  - Experience      │       │
│  │  - Feature Extract  │   │  - Domain Classify │   │    Replay          │       │
│  │  - Priority Predict │   │  - Value Assess    │   │  - Neural-Genetic  │       │
│  │  - ETS Caching      │   │  - Czech NLP       │   │    Fusion          │       │
│  └─────────┬──────────┘   └─────────┬──────────┘   └─────────┬──────────┘       │
│            │                        │                        │                   │
│            └────────────────────────┼────────────────────────┘                   │
│                                     │                                            │
│  ┌──────────────────────────────────▼──────────────────────────────────────┐    │
│  │                        ML COORDINATOR                                    │    │
│  │  - Model Lifecycle Management                                           │    │
│  │  - Shared Embedding Service                                             │    │
│  │  - Performance Monitoring                                               │    │
│  │  - Czech Language Processing                                            │    │
│  └──────────────────────────────────┬──────────────────────────────────────┘    │
│                                     │                                            │
│  ┌──────────────────────────────────▼──────────────────────────────────────┐    │
│  │                      GENETIC ALGORITHM                                   │    │
│  │  - Population Evolution                                                 │    │
│  │  - Neural-Guided Mutation                                               │    │
│  │  - Fitness Evaluation                                                   │    │
│  └─────────────────────────────────────────────────────────────────────────┘    │
│                                                                                  │
└─────────────────────────────────────────────────────────────────────────────────┘
```

## Components

### 1. Neural Prioritizer (`NeuralPrioritizer`)

**Purpose**: Intelligent URL scoring for crawl frontier prioritization using Axon neural networks.

**Neural Architecture**:
```
URL Features (48-dim) -> Dense(128) -> ReLU -> Dropout(0.3)
                      -> Dense(64)  -> ReLU -> Dropout(0.2)
                      -> Dense(32)  -> ReLU
                      -> Dense(1)   -> Sigmoid -> Priority Score [0, 1]
```

**Feature Categories** (48 total features):

| Category | Features | Dimension |
|----------|----------|-----------|
| Structural | Path depth, query params, extension, etc. | 12 |
| Lexical | Character distributions, entropy, patterns | 16 |
| Contextual | Domain signals, discovery source | 12 |
| Temporal | Freshness, update frequency | 8 |

**Key Capabilities**:
- Real-time URL scoring with ETS caching
- Batch scoring for performance optimization
- Continuous learning from crawl outcomes
- Priority categorization (critical/high/normal/low)

**Usage**:
```elixir
{:ok, pid} = NeuralPrioritizer.start_link([])

# Score single URL
{:ok, result} = NeuralPrioritizer.score_url(pid, "https://example.com/article/123")
# => %{priority_score: 0.87, confidence: 0.92, category: :high, ...}

# Batch scoring
{:ok, results} = NeuralPrioritizer.score_batch(pid, urls, context)

# Report outcomes for learning
:ok = NeuralPrioritizer.report_outcome(pid, url, %{success: true, value: 0.9})
```

### 2. Content Classifier (`ContentClassifier`)

**Purpose**: Multi-label content classification for crawled pages with Czech language awareness.

**Neural Architecture** (Multi-Head):
```
Content Features (96-dim) -> Dense(128) -> ReLU -> Dropout(0.3)
                          -> Dense(64)  -> ReLU -> Dropout(0.2)
                          -> Dense(32)  -> ReLU
                          -> [Multi-Output Heads]
                             - Page Type: Dense(12) -> Softmax
                             - Domain: Dense(10) -> Softmax
                             - Value/Quality: Dense(2) -> Sigmoid
```

**Classification Categories**:

| Page Types | Content Domains |
|------------|-----------------|
| article | business |
| product | legal |
| category | news |
| profile | ecommerce |
| list | government |
| search | academic |
| error | technical |
| home | social |
| contact | entertainment |
| about | other |
| legal | |
| other | |

**Czech NLP Features**:
- Business entity detection (s.r.o., a.s., IČO, DIČ)
- Legal terminology recognition
- Government document patterns
- Czech language confidence scoring

**Usage**:
```elixir
{:ok, pid} = ContentClassifier.start_link([])

{:ok, result} = ContentClassifier.classify(pid, %{
  text: "...",
  html: "...",
  url: "https://example.cz/...",
  title: "..."
})
# => %{
#   page_type: :article,
#   domain: :business,
#   value_score: 0.87,
#   quality_score: 0.92,
#   czech_content_detected: true,
#   labels: [:company_info, :czech_language],
#   ...
# }
```

### 3. Adaptive Learner (`AdaptiveLearner`)

**Purpose**: Real-time learning from crawl results with neural-genetic algorithm fusion.

**Architecture**:
```
┌─────────────────────────────────────────────────────────────────┐
│                    ADAPTIVE LEARNER                              │
│  ┌─────────────────────────────────────────────────────────────┐ │
│  │                 NEURAL COMPONENT                            │ │
│  │  - Pattern Recognition Model (64 features -> 16-dim embed) │ │
│  │  - Fitness Prediction Model (48 features -> 1 score)       │ │
│  └─────────────────────────────────────────────────────────────┘ │
│                            ↕                                     │
│  ┌─────────────────────────────────────────────────────────────┐ │
│  │                 GENETIC COMPONENT                           │ │
│  │  - Population of Crawl Strategy Genomes                    │ │
│  │  - Tournament Selection + Crossover                        │ │
│  │  - Neural-Guided Mutation                                  │ │
│  └─────────────────────────────────────────────────────────────┘ │
│                            ↕                                     │
│  ┌─────────────────────────────────────────────────────────────┐ │
│  │                 EXPERIENCE BUFFER                           │ │
│  │  - Prioritized Replay (10,000 experiences)                 │ │
│  │  - Domain-Specific Statistics                              │ │
│  │  - Temporal Decay Weighting                                │ │
│  └─────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

**Genome Structure**:
```elixir
%{
  url_priority_weights: [0.3, 0.3, 0.2, 0.1, 0.1],
  domain_preferences: %{},
  depth_limits: %{default: 5, high_value: 10, low_value: 2},
  content_filters: [],
  rate_limits: %{default: 1.0, known_fast: 2.0, known_slow: 0.5},
  fitness: 0.0
}
```

**Learning Modes**:
- **Online Learning**: Real-time parameter updates from streaming results
- **Batch Learning**: Periodic training on accumulated experiences
- **Meta-Learning**: Adapt learning rates based on domain performance
- **Transfer Learning**: Apply learned patterns across similar domains

**Usage**:
```elixir
{:ok, pid} = AdaptiveLearner.start_link([])

# Record experience
:ok = AdaptiveLearner.record_experience(pid, %{
  url: "https://example.com/page",
  features: extracted_features,
  outcome: %{success: true, value: 0.85, discoveries: 12}
})

# Predict fitness before crawling
{:ok, prediction} = AdaptiveLearner.predict_fitness(pid, url, context)

# Get neural-guided mutation suggestions
{:ok, mutations} = AdaptiveLearner.suggest_mutations(pid, genome, context)

# Evolve population
{:ok, metrics} = AdaptiveLearner.evolve(pid)

# Trigger learning cycle
{:ok, metrics} = AdaptiveLearner.learn(pid)
```

## Integration with Existing Components

### ML Coordinator Integration

The new components integrate with the existing `ML.Coordinator`:

```elixir
# In Coordinator.analyze_page/3
def handle_call({:analyze_page, page_data, context}, _from, state) do
  # Existing classification
  classification = classify_page(page_data, state)
  relevance = score_relevance(page_data, context, state)

  # NEW: Neural prioritization for discovered URLs
  discovered_urls = extract_urls(page_data)
  {:ok, url_scores} = NeuralPrioritizer.score_batch(
    NeuralPrioritizer,
    discovered_urls,
    context
  )

  # NEW: Content classification
  {:ok, content_class} = ContentClassifier.classify(
    ContentClassifier,
    page_data
  )

  # Return enhanced analysis
  {:reply, {:ok, %{
    classification: classification,
    relevance: relevance,
    url_priorities: url_scores,
    content: content_class
  }}, state}
end
```

### Genetic Algorithm Enhancement

The Adaptive Learner enhances the existing `GeneticAlgorithm`:

```elixir
# Neural-guided mutation in genetic algorithm
defp mutate_with_neural_guidance(genome, context) do
  {:ok, suggestions} = AdaptiveLearner.suggest_mutations(
    AdaptiveLearner,
    genome,
    context
  )

  # Apply highest-confidence mutation
  case suggestions do
    [best | _] when best.confidence > 0.7 ->
      apply_mutation(genome, best)
    _ ->
      random_mutate(genome)
  end
end
```

### Planner Integration

Neural prioritization enhances URL frontier management:

```elixir
# In Planner, use neural scores for priority
defp determine_url_priority(url, source_url, context) do
  case NeuralPrioritizer.score_url(NeuralPrioritizer, url, context) do
    {:ok, %{category: category}} -> category
    _ -> heuristic_priority(url, source_url)
  end
end
```

## Configuration

### NeuralPrioritizer Configuration

```elixir
config :prismatic, Prismatic.AutoCrawler.ML.NeuralPrioritizer,
  model_version: "1.0.0",
  cache_size: 50_000,
  cache_ttl: :timer.minutes(15),
  learning_rate: 0.0005,
  batch_size: 64,
  priority_thresholds: %{
    critical: 0.9,
    high: 0.7,
    normal: 0.4,
    low: 0.0
  }
```

### ContentClassifier Configuration

```elixir
config :prismatic, Prismatic.AutoCrawler.ML.ContentClassifier,
  model_version: "1.0.0",
  cache_size: 10_000,
  cache_ttl: :timer.minutes(30),
  batch_size: 32,
  czech_nlp_enabled: true,
  min_text_length: 100,
  value_threshold: 0.6
```

### AdaptiveLearner Configuration

```elixir
config :prismatic, Prismatic.AutoCrawler.ML.AdaptiveLearner,
  experience_buffer_size: 10_000,
  min_experiences_for_learning: 50,
  learning_rate: 0.001,
  meta_learning_rate: 0.0001,
  batch_size: 64,
  genetic_population_size: 100,
  mutation_rate: 0.1,
  elite_fraction: 0.1,
  crossover_rate: 0.7,
  learning_interval: :timer.minutes(5),
  drift_detection_window: 100,
  drift_threshold: 0.1
```

## Performance Characteristics

### Latency

| Operation | Target | Typical |
|-----------|--------|---------|
| Single URL scoring | <10ms | ~2-5ms |
| Batch URL scoring (100 URLs) | <200ms | ~50-100ms |
| Content classification | <50ms | ~20-30ms |
| Fitness prediction | <5ms | ~1-2ms |
| Learning cycle | <5s | ~1-2s |
| Evolution generation | <2s | ~500ms |

### Memory Usage

| Component | Base Memory | Per-Item |
|-----------|-------------|----------|
| NeuralPrioritizer | ~50MB | ~1KB/cached URL |
| ContentClassifier | ~60MB | ~2KB/cached result |
| AdaptiveLearner | ~100MB | ~500B/experience |

### Scalability

- **Concurrent scoring**: Thread-safe with ETS caching
- **Batch processing**: Linear scaling with batch size
- **Experience buffer**: Fixed 10K limit with priority pruning
- **Population size**: Configurable 50-500 genomes

## Czech Language Support

### Business Entity Detection

| Pattern | Example | Type |
|---------|---------|------|
| `s.r.o.` | ABC s.r.o. | Company type |
| `a.s.` | XYZ a.s. | Company type |
| IČO | IČO: 12345678 | Business ID |
| DIČ | DIČ: CZ12345678 | Tax ID |
| jednatel | Jan Novák - jednatel | Statutory role |

### Legal Document Patterns

| Pattern | Example | Type |
|---------|---------|------|
| zákon | zákon č. 89/2012 Sb. | Law reference |
| rozsudek | rozsudek soudu | Court decision |
| exekuce | exekuční řízení | Execution |

### Government Patterns

| Pattern | Example | Type |
|---------|---------|------|
| ministerstvo | Ministerstvo průmyslu | Government org |
| datová schránka | DS: abc123 | Data box |
| veřejná správa | portál veřejné správy | Public admin |

## Testing

### Unit Tests

```bash
# Run all ML tests
mix test apps/prismatic/test/prismatic/autocrawler/ml/ --trace

# Run specific component tests
mix test apps/prismatic/test/prismatic/autocrawler/ml/neural_prioritizer_test.exs
mix test apps/prismatic/test/prismatic/autocrawler/ml/content_classifier_test.exs
mix test apps/prismatic/test/prismatic/autocrawler/ml/adaptive_learner_test.exs
```

### Integration Tests

```elixir
# Test full pipeline
defmodule AutoCrawler.ML.IntegrationTest do
  use ExUnit.Case

  test "full neural-genetic crawl cycle" do
    # 1. Score URLs
    {:ok, scores} = NeuralPrioritizer.score_batch(pid, urls)

    # 2. Classify content
    {:ok, classification} = ContentClassifier.classify(pid, content)

    # 3. Record experience
    :ok = AdaptiveLearner.record_experience(pid, experience)

    # 4. Evolve population
    {:ok, _} = AdaptiveLearner.evolve(pid)

    # 5. Get improved genome
    {:ok, genome} = AdaptiveLearner.get_best_genome(pid)

    assert genome.fitness > 0
  end
end
```

## Future Enhancements

### Planned Features

1. **Attention Mechanisms**: Add multi-head attention to content classifier
2. **Transfer Learning**: Pre-trained embeddings for Czech web content
3. **Reinforcement Learning**: RL-based crawl strategy optimization
4. **Distributed Training**: Multi-node training for large experience buffers
5. **Model Versioning**: Hot-swap model updates without service interruption

### Research Directions

1. **Graph Neural Networks**: Model website structure as graphs
2. **Transformer Models**: Use pre-trained Czech language models
3. **Meta-Learning**: Few-shot adaptation to new domains
4. **Curriculum Learning**: Progressive difficulty in training

## References

- [Axon Documentation](https://hexdocs.pm/axon)
- [Nx (Numerical Elixir)](https://hexdocs.pm/nx)
- [Polaris Optimizers](https://hexdocs.pm/polaris)
- [EXLA GPU Acceleration](https://hexdocs.pm/exla)
- [Genetic Algorithms in Elixir](https://pragprog.com/titles/smgaelixir)

---

*Part of the Prismatic Platform - Enterprise-grade AI Infrastructure*
*ARCHER SUPREME Alpha Squad Mission - January 2025*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

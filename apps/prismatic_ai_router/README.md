# Prismatic AI Router (`prismatic_ai_router`)

## Abstract

Prismatic AI Router is an intelligent request routing and load balancing system for AI model providers within the Prismatic Platform. It provides capability-based matching, adaptive provider selection using multi-armed bandit algorithms, real-time performance tracking, and analytics to route AI requests to the optimal provider (Ollama, Anthropic, OpenAI, OpenRouter) based on task requirements, latency, cost, and availability.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Platforms consuming multiple AI providers need intelligent routing that considers capability requirements, provider health, latency SLAs, and cost optimization. Static routing is brittle and cannot adapt to changing provider conditions or request characteristics.

### 1.2 Algorithmic Approach

- **Capability Matching**: Semantic matching of request requirements to provider capabilities (code generation, text processing, reasoning, domain-specific)
- **Adaptive Selection**: Multi-armed bandit, contextual bandit, collaborative filtering, and Q-learning algorithms
- **Performance Tracking**: Rolling-window latency and error rate tracking per provider with ETS storage
- **Cost Optimization**: Budget-aware routing with per-request pricing models

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[AI Router GenServer] --> B[Capability Matcher]
    A --> C[Adaptive Selector]
    A --> D[Provider Manager]
    A --> E[Performance Tracker]
    A --> F[Analytics]
    D --> G[Ollama]
    D --> H[Anthropic]
    D --> I[OpenAI]
    D --> J[OpenRouter]
```

### 2.2 Supervision Tree

```
PrismaticAiRouter.Application (Supervisor)
├── PerformanceTracker (GenServer + ETS)
├── AdaptiveSelector (GenServer)
├── ProviderManager (GenServer)
├── Analytics (GenServer)
├── Task.Supervisor
└── AIRouter (GenServer - central coordination)
```

### 2.3 Data Flow

1. AI request arrives with capability requirements and constraints
2. Capability Matcher identifies eligible providers based on requirements
3. Adaptive Selector ranks providers using ML algorithms and performance history
4. Request routed to selected provider with timeout and circuit breaker protection
5. Performance Tracker records latency, success/failure, and cost
6. Adaptive Selector updates learning models from outcome

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticAiRouter`: Main facade module with auto-discovered API endpoints
- `PrismaticAiRouter.AiRouter`: Central routing coordination GenServer
- `PrismaticAiRouter.CapabilityMatcher`: Semantic capability matching with context enhancement
- `PrismaticAiRouter.AdaptiveSelector`: ML-based model selection (bandit, Q-learning)
- `PrismaticAiRouter.ProviderManager`: Provider health monitoring with adaptive intervals
- `PrismaticAiRouter.PerformanceTracker`: ETS-backed real-time metrics (< 1ms lookups)
- `PrismaticAiRouter.Analytics`: Advanced reporting with predictive capabilities

### 3.2 State Management

- **Provider State**: ETS-cached provider health and capabilities (sub-millisecond access)
- **Performance State**: Rolling windows of latency and error data per provider
- **Selector State**: Exploration/exploitation weights and Q-values per provider

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec route_request(request :: map(), opts :: keyword()) :: {:ok, response()} | {:error, term()}
@spec get_status() :: {:ok, map()} | {:error, term()}
@spec get_analytics(opts :: keyword()) :: {:ok, map()} | {:error, term()}
@spec get_recommendations(task :: map()) :: {:ok, map()} | {:error, term()}
```

### 4.2 Routing Strategies

| Strategy | Cost Weight | Performance Weight | Quality Weight |
|----------|-----------|-------------------|---------------|
| `cost_optimized` | 0.7 | 0.2 | 0.1 |
| `performance` | 0.1 | 0.8 | 0.1 |
| `balanced` | 0.33 | 0.34 | 0.33 |
| `quality_first` | 0.1 | 0.2 | 0.7 |

---

## 5. Platform Integration

- **[Prismatic Core](../prismatic_core/README.md)**: Core utilities and patterns
- **[Prismatic Storage Core](../prismatic_storage_core/README.md)**: Persistence traits
- **[Prismatic Storage ETS](../prismatic_storage_ets/README.md)**: ETS-backed performance state
- **[Prismatic Ollama](../prismatic_ollama/README.md)**: Local AI model provider
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/ai_router/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_ai_router, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :prismatic_ai_router,
  providers: [:ollama, :anthropic, :openai, :openrouter],
  default_strategy: :balanced,
  adaptive_learning: true,
  health_check_interval_ms: 30_000
```

### 6.3 Examples

```elixir
request = %{
  type: :code_generation,
  prompt: "Create an Elixir GenServer",
  requirements: %{language: :elixir, complexity: :medium}
}

{:ok, response} = PrismaticAiRouter.route_request(request, strategy: :quality_first)
```

---

## 7. References

- [Multi-Armed Bandit Problem](https://en.wikipedia.org/wiki/Multi-armed_bandit)
- [Contextual Bandits](https://en.wikipedia.org/wiki/Multi-armed_bandit#Contextual_bandit)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

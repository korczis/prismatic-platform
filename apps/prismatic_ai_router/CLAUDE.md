# PrismaticAiRouter - Intelligent AI Model Routing

**Version**: 1.0.0
**Status**: Production Ready
**Purpose**: Intelligent AI model routing with adaptive selection and performance optimization

---

## Overview

PrismaticAiRouter is a comprehensive AI routing system that provides intelligent model selection, adaptive learning, and performance optimization across multiple AI providers (Anthropic, Ollama, OpenRouter, OpenAI). It implements sophisticated routing strategies, real-time performance tracking, and machine learning-based optimization to deliver optimal AI responses for any given task.

## Architecture

### Core Components

```
PrismaticAiRouter.Application (Supervisor)
├── PerformanceTracker (GenServer) - Real-time metrics collection
├── AdaptiveSelector (GenServer) - ML-based model selection
├── ProviderManager (GenServer) - Health monitoring
├── Analytics (GenServer) - Advanced reporting
├── Task.Supervisor - Background processing
└── AIRouter (GenServer) - Central coordination
```

### Key Features

- **Intelligent Routing**: Context-aware model selection based on task requirements
- **Adaptive Learning**: ML algorithms continuously optimize model selection
- **Performance Tracking**: Real-time monitoring of latency, cost, and quality
- **Circuit Breakers**: Fault tolerance with automatic provider failover
- **Multi-Strategy Support**: Cost-optimized, performance, balanced, and quality-first strategies
- **Provider Health Monitoring**: Continuous health checks with adaptive intervals
- **Hot Code Upgrades**: Zero-downtime configuration updates

## API Reference

### Main Facade Module: `PrismaticAiRouter`

#### Core Functions

```elixir
@spec route_request(map(), keyword()) :: {:ok, map()} | {:error, term()}
def route_request(request, opts \\ [])
```

Routes an AI request to the optimal model based on requirements and current system state.

**Parameters:**
- `request` - Request map with type, prompt, and requirements
- `opts` - Options including strategy, timeout, constraints

**Example:**
```elixir
request = %{
  type: :code_generation,
  prompt: "Create an Elixir GenServer",
  requirements: %{
    language: :elixir,
    complexity: :medium,
    max_tokens: 1000
  }
}

{:ok, response} = PrismaticAiRouter.route_request(request, strategy: :quality_first)
```

#### Status and Analytics

```elixir
@spec get_status() :: {:ok, map()} | {:error, term()}
def get_status()
```

Returns comprehensive system status including provider health, performance metrics, and system health.

```elixir
@spec get_analytics(keyword()) :: {:ok, map()} | {:error, term()}
def get_analytics(opts \\ [])
```

Generates analytics reports with performance trends, cost analysis, and optimization recommendations.

```elixir
@spec get_recommendations(map()) :: {:ok, map()} | {:error, term()}
def get_recommendations(task)
```

Provides model recommendations for a specific task type with reasoning.

### AIRouter GenServer

The central coordination service that handles request routing, strategy application, and provider coordination.

#### Key Capabilities

- **Request Analysis**: Extracts capabilities, context, and constraints from requests
- **Model Candidate Discovery**: Finds suitable models using CapabilityMatcher
- **Strategic Ranking**: Applies cost, performance, balanced, or quality-first strategies
- **Execution Monitoring**: Tracks performance and updates learning models
- **Circuit Breaker Management**: Handles provider failures gracefully

### CapabilityMatcher

Sophisticated matching system that maps request requirements to model capabilities.

#### Capability Categories

- **Code Generation**: Elixir, Python, JavaScript, general programming
- **Text Processing**: Completion, analysis, summarization, translation
- **Reasoning**: Mathematical, logical, problem-solving
- **Domain-Specific**: Technical writing, creative writing, research

#### Context Enhancement

The system automatically enhances capability requirements based on request context:

```elixir
# Mathematical content detection
request = %{prompt: "Solve equation: 2x + 5 = 15"}
# Enhances with :mathematical capability

# Language-specific code detection
request = %{prompt: "Create Elixir GenServer", language: :elixir}
# Enhances with :elixir_specific capability
```

### PerformanceTracker

Real-time performance monitoring with ETS storage for sub-millisecond access.

#### Tracked Metrics

- **Latency**: Request/response time per provider/model
- **Success Rate**: Completion rate and error frequency
- **Cost**: Token usage and associated costs
- **Quality**: Response quality scores (when available)

#### Aggregation and Trends

- Background aggregation with configurable intervals
- Trend analysis for performance optimization
- Anomaly detection for provider health monitoring

### AdaptiveSelector

Machine learning-based model selection with multiple algorithms:

#### Supported Algorithms

- **Multi-Armed Bandit**: Exploration/exploitation balance for model selection
- **Contextual Bandit**: Feature-based selection using request context
- **Collaborative Filtering**: Cross-request pattern learning
- **Q-Learning**: Reinforcement learning for optimal strategy selection

#### Learning Features

- **Task Classification**: Automatic categorization of request types
- **Context Vectorization**: Feature extraction from request content
- **Feedback Integration**: Continuous learning from response quality
- **Exploration Rate**: Configurable balance between exploration and exploitation

### ProviderManager

Health monitoring and configuration management for AI providers.

#### Supported Providers

- **Ollama**: Local models (qwen3-coder, deepseek-coder)
- **Anthropic**: Claude models (Opus, Haiku, Sonnet)
- **OpenAI**: GPT models with full API support
- **OpenRouter**: Multiple provider aggregation

#### Health Monitoring

- Concurrent health checks with timeout handling
- Adaptive check intervals based on provider reliability
- Circuit breaker integration for automatic failover

### Analytics

Advanced analytics and reporting system with predictive capabilities.

#### Report Types

- **Performance Analytics**: Latency trends, throughput analysis
- **Cost Analysis**: Usage patterns, optimization recommendations
- **Quality Metrics**: Model accuracy, user satisfaction scores
- **Predictive Modeling**: Future performance predictions

## Configuration

### Application Configuration

```elixir
config :prismatic_ai_router,
  providers: [
    ollama: [
      base_url: "http://localhost:11434",
      models: ["qwen3-coder:7b", "deepseek-coder:6.7b"]
    ],
    anthropic: [
      api_key: {:system, "ANTHROPIC_API_KEY"},
      models: ["claude-3-opus", "claude-3-haiku"]
    ],
    openai: [
      api_key: {:system, "OPENAI_API_KEY"},
      models: ["gpt-4", "gpt-3.5-turbo"]
    ]
  ],
  default_strategy: :balanced,
  adaptive_learning: true,
  performance_tracking: true,
  health_check_interval_ms: 30_000,
  metrics_aggregation_interval_ms: 60_000
```

### Strategy Configuration

Each routing strategy can be customized:

```elixir
strategies: %{
  cost_optimized: %{
    cost_weight: 0.7,
    performance_weight: 0.2,
    quality_weight: 0.1
  },
  performance: %{
    cost_weight: 0.1,
    performance_weight: 0.8,
    quality_weight: 0.1
  },
  quality_first: %{
    cost_weight: 0.1,
    performance_weight: 0.2,
    quality_weight: 0.7
  }
}
```

## Integration Points

### Platform Integration

The AI Router integrates seamlessly with existing platform components:

- **PrismaticOllama**: Enhanced local model management
- **Prismatic.LLM.Router**: Legacy compatibility layer
- **PrismaticAgents**: Intelligent agent routing
- **Academy**: Learning platform optimization

### Telemetry Events

The system emits comprehensive telemetry events:

```elixir
# Request routing events
[:prismatic_ai_router, :ai_router, :request_routed]
[:prismatic_ai_router, :ai_router, :strategy_applied]

# Performance events
[:prismatic_ai_router, :performance, :metric_recorded]
[:prismatic_ai_router, :performance, :trend_detected]

# Learning events
[:prismatic_ai_router, :adaptive, :model_updated]
[:prismatic_ai_router, :adaptive, :feedback_processed]
```

## Usage Examples

### Basic Request Routing

```elixir
# Simple text completion
request = %{
  type: :text_completion,
  prompt: "Explain quantum computing in simple terms"
}

{:ok, response} = PrismaticAiRouter.route_request(request)
```

### Advanced Code Generation

```elixir
# Complex code generation with specific requirements
request = %{
  type: :code_generation,
  prompt: "Create a fault-tolerant Elixir GenServer",
  requirements: %{
    language: :elixir,
    complexity: :high,
    patterns: [:otp, :supervision, :error_handling],
    max_tokens: 2000
  },
  constraints: %{
    max_latency_ms: 5000,
    min_quality_score: 0.9
  }
}

opts = [strategy: :quality_first, timeout: 10_000]
{:ok, response} = PrismaticAiRouter.route_request(request, opts)
```

### Analytics and Monitoring

```elixir
# Get current system status
{:ok, status} = PrismaticAiRouter.get_status()

# Generate performance analytics
time_range = %{
  start_time: System.system_time(:millisecond) - 3600_000,
  end_time: System.system_time(:millisecond)
}

{:ok, analytics} = PrismaticAiRouter.get_analytics(time_range: time_range)

# Get recommendations for specific task
task = %{type: :analysis, complexity: :medium}
{:ok, recommendations} = PrismaticAiRouter.get_recommendations(task)
```

## Testing

Comprehensive test suite covering:

- **Unit Tests**: Individual module functionality
- **Integration Tests**: Cross-module interaction
- **Performance Tests**: Load and stress testing
- **Property Tests**: Edge case and invariant validation

### Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific test file
mix test test/prismatic_ai_router/ai_router_test.exs

# Run performance tests
mix test --only performance
```

## Performance Characteristics

### Benchmarks

- **Route Selection**: < 50ms for typical requests
- **Model Ranking**: < 20ms for 10+ candidates
- **Performance Lookup**: < 1ms (ETS-backed)
- **Health Check**: < 500ms per provider
- **Analytics Generation**: < 100ms for 1-hour window

### Scalability

- **Concurrent Requests**: 1000+ simultaneous routing decisions
- **Provider Scale**: 10+ providers with 50+ models each
- **Metric Storage**: 1M+ performance data points
- **Learning Updates**: Real-time feedback processing

## Dependencies

### Core Dependencies

```elixir
# HTTP clients
{:finch, "~> 0.16"},
{:req, "~> 0.4"},

# Machine learning
{:nx, "~> 0.6"},
{:axon, "~> 0.6"},

# Telemetry and monitoring
{:telemetry, "~> 1.2"},
{:telemetry_metrics, "~> 0.6"}
```

### Integration Dependencies

- **Existing Platform**: `prismatic_core`, `prismatic_ollama`
- **Storage**: ETS (built-in), optional PostgreSQL integration
- **Monitoring**: Platform telemetry infrastructure

## Future Enhancements

### Planned Features

- **Multi-Modal Support**: Image, audio, and video processing
- **Custom Model Integration**: User-defined model registration
- **Advanced Analytics**: Predictive load balancing
- **Cost Optimization**: Real-time cost monitoring and alerts

### Experimental Features

- **Federated Learning**: Cross-deployment knowledge sharing
- **Auto-Scaling**: Dynamic provider capacity management
- **Quality Prediction**: Pre-execution quality estimation

---

**Built with Elixir/OTP for maximum reliability and performance**
**Integrated with Prismatic Platform ecosystem**
**Production-ready with comprehensive monitoring and testing**
# AI Assistant Agent Coordinator

Production-grade AI Assistant system for managing multiple AI backend providers and specialized agent types.

## Overview

The AI Assistant Agent Coordinator (`PrismaticWeb.AIAssistant.AgentCoordinator`) provides a unified interface for routing AI assistant requests across multiple LLM providers and specialized agent types, with comprehensive failover, circuit breaking, rate limiting, and session management.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                   AI Assistant Agent Coordinator                │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐ │
│  │              Provider Selection & Routing                  │ │
│  │  • Health-based selection                                  │ │
│  │  • Load balancing                                          │ │
│  │  • Failover on errors                                      │ │
│  └───────────────────────────────────────────────────────────┘ │
│                                                                 │
│  ┌──────────┬──────────┬──────────┬──────────┐                │
│  │Anthropic │ OpenAI   │  Ollama  │LMStudio  │ Provider Layer │
│  │ Claude   │ GPT-4    │  Llama2  │  Local   │                │
│  └──────────┴──────────┴──────────┴──────────┘                │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │              Agent Type Specialization                    │ │
│  │  :conversation  → General chat                            │ │
│  │  :analysis      → Data analysis & investigation           │ │
│  │  :task_execution → Task execution via agent runtime       │ │
│  │  :society_delegation → Multi-agent coordination           │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │              Session Management                           │ │
│  │  • Context preservation                                   │ │
│  │  • Token usage tracking                                   │ │
│  │  • Auto-summarization                                     │ │
│  │  • TTL-based cleanup                                      │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │              Resilience & Quality                         │ │
│  │  • Circuit breakers per provider                          │ │
│  │  • Rate limiting (token bucket)                           │ │
│  │  • Health monitoring                                      │ │
│  │  • Telemetry integration                                  │ │
│  └──────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

## Features

### 1. Multi-Provider Support

Support for 4 major LLM providers:

- **Anthropic Claude** - Claude 3.5 Sonnet (Priority 1)
- **OpenAI GPT** - GPT-4, GPT-3.5 Turbo (Priority 2)
- **Ollama** - Llama2, Mixtral, local models (Priority 3)
- **LMStudio** - Custom local models (Priority 4)

### 2. Agent Type Specialization

Four specialized agent types:

- **:conversation** - General purpose chat interactions
- **:analysis** - Data analysis, investigation, research
- **:task_execution** - Execute tasks via agent runtime system
- **:society_delegation** - Complex multi-agent coordination

### 3. Intelligent Provider Selection

- **Explicit selection** - User specifies provider
- **Agent type mapping** - Default provider per agent type
- **Health-based routing** - Prefer healthy providers
- **Load balancing** - Distribute across providers
- **Automatic failover** - Switch on provider errors

### 4. Circuit Breaker Pattern

Per-provider circuit breakers prevent cascading failures:

- **Closed** (healthy) - Normal operation
- **Open** (failing) - Block requests, exponential backoff
- **Half-open** (testing) - Probe for recovery

### 5. Rate Limiting

Token bucket algorithm per provider:

- **Per-user limits** - Prevent abuse
- **Per-provider limits** - Respect API quotas
- **Burst allowance** - Handle traffic spikes
- **Automatic retry** - Backoff on rate limit

### 6. Session Management

Context preservation across requests:

- **Message history** - Full conversation context
- **Token tracking** - Input/output usage
- **TTL cleanup** - Auto-expire old sessions
- **Auto-summarization** - Compress long contexts

### 7. Real-time Streaming

WebSocket-based streaming support:

- **Callback streaming** - Function called per chunk
- **Phoenix PubSub** - Broadcast to LiveView
- **Backpressure** - Handle slow consumers
- **Stream interruption** - Cancel mid-stream

### 8. Health Monitoring

Continuous provider health checks:

- **Periodic checks** - Every 30 seconds (configurable)
- **Latency tracking** - Monitor response times
- **Error rate** - Track failure percentage
- **Status reporting** - :healthy | :degraded | :unhealthy

### 9. Telemetry & Monitoring

Comprehensive metrics:

- Request lifecycle (start/stop/exception)
- Provider selection and failover
- Agent type routing
- Session creation/expiration
- Circuit breaker state changes

## Usage

### Basic Chat Request

```elixir
alias PrismaticWeb.AIAssistant.AgentCoordinator

# Auto-select provider based on health
{:ok, response} = AgentCoordinator.chat(
  :conversation,
  "session-123",
  "Hello, how are you?",
  []
)

IO.inspect(response)
# => %{
#   content: "I'm doing well, thank you! How can I help you today?",
#   usage: %{input_tokens: 10, output_tokens: 15},
#   model: "claude-3-5-sonnet-20241022",
#   provider: :anthropic
# }
```

### Explicit Provider Selection

```elixir
# Force specific provider
{:ok, response} = AgentCoordinator.chat(
  :conversation,
  "session-456",
  "Explain quantum computing",
  provider: :openai,
  model: "gpt-4"
)
```

### Streaming Response

```elixir
# Stream with callback function
AgentCoordinator.stream_chat(
  :conversation,
  "session-789",
  "Tell me a long story",
  fn chunk ->
    IO.write(chunk)  # Print each chunk as it arrives
  end,
  provider: :anthropic
)
```

### Analysis Agent

```elixir
# Use analysis agent for data tasks
{:ok, result} = AgentCoordinator.chat(
  :analysis,
  "analysis-session-001",
  "Analyze user behavior trends from the last 30 days",
  metadata: %{dataset_id: "users_2024"}
)
```

### Task Execution

```elixir
# Execute task through agent runtime
{:ok, result} = AgentCoordinator.execute_task(
  :task_execution,
  %{
    capability: :data_retrieval,
    data: %{
      query: "Fetch all active users",
      filters: %{status: "active"}
    }
  }
)
```

### Society Delegation

```elixir
# Delegate complex task to multi-agent society
{:ok, task_id} = AgentCoordinator.delegate_to_society(
  :society_delegation,
  %{
    title: "Implement new authentication system",
    description: "Build OAuth2 authentication with social login support",
    requirements: ["backend", "frontend", "security", "testing"]
  }
)

# Task is now being coordinated across multiple specialist agents
```

### Session Management

```elixir
# Get session information
{:ok, session} = AgentCoordinator.get_session("session-123")

IO.inspect(session)
# => %{
#   session_id: "session-123",
#   agent_type: :conversation,
#   provider: :anthropic,
#   messages: [
#     %{role: :user, content: "Hello"},
#     %{role: :assistant, content: "Hi there!"}
#   ],
#   created_at: ~U[2025-11-08 10:00:00Z],
#   last_activity: ~U[2025-11-08 10:05:00Z],
#   token_usage: %{input: 150, output: 200}
# }

# Clear session context
:ok = AgentCoordinator.clear_session("session-123")
```

### Statistics & Monitoring

```elixir
# Get coordinator statistics
{:ok, stats} = AgentCoordinator.get_stats()

IO.inspect(stats)
# => %{
#   total_requests: 1247,
#   successful_requests: 1198,
#   failed_requests: 49,
#   provider_requests: %{
#     anthropic: 850,
#     openai: 200,
#     ollama: 150,
#     lmstudio: 47
#   },
#   agent_type_requests: %{
#     conversation: 900,
#     analysis: 250,
#     task_execution: 80,
#     society_delegation: 17
#   },
#   failovers: 12,
#   active_sessions: 45,
#   provider_health: %{...}
# }

# Get provider health
health = AgentCoordinator.get_provider_health()
# => %{
#   anthropic: %{status: :healthy, latency_ms: 150, ...},
#   openai: %{status: :healthy, latency_ms: 200, ...},
#   ollama: %{status: :degraded, latency_ms: 500, ...},
#   lmstudio: %{status: :unhealthy, error: "Connection refused"}
# }

# Manually refresh provider health
:ok = AgentCoordinator.refresh_provider_health()
```

## Configuration

### Application Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.AIAssistant.AgentCoordinator,
  # Provider configuration
  providers: %{
    anthropic: %{
      enabled: true,
      priority: 1,
      models: ["claude-3-5-sonnet-20241022", "claude-3-opus-20240229"]
    },
    openai: %{
      enabled: true,
      priority: 2,
      models: ["gpt-4", "gpt-3.5-turbo"]
    },
    ollama: %{
      enabled: true,
      priority: 3,
      models: ["llama2", "mixtral"]
    },
    lmstudio: %{
      enabled: false,  # Disable if not using
      priority: 4,
      models: ["local-model"]
    }
  },

  # Agent type to provider mapping
  agent_providers: %{
    conversation: [:anthropic, :openai, :ollama],
    analysis: [:anthropic, :openai],
    task_execution: [:anthropic, :ollama],
    society_delegation: [:anthropic]
  },

  # Circuit breaker configuration
  circuit_breaker: [
    failure_threshold: 3,              # Open after 3 failures
    reset_timeout: :timer.minutes(5),   # Test recovery after 5 minutes
    half_open_success_threshold: 2      # Close after 2 successes
  ],

  # Rate limiting
  rate_limits: %{
    anthropic: %{requests_per_minute: 50, burst: 10},
    openai: %{requests_per_minute: 60, burst: 15},
    ollama: %{requests_per_minute: 100, burst: 20},
    lmstudio: %{requests_per_minute: 100, burst: 20}
  },

  # Session configuration
  session: [
    max_context_messages: 50,          # Truncate after 50 messages
    context_ttl: :timer.hours(24),     # Expire after 24 hours
    auto_summarize: true               # Auto-summarize long contexts
  ],

  # Health check configuration
  health_check: [
    interval: :timer.seconds(30),      # Check every 30 seconds
    timeout: :timer.seconds(5)          # 5 second timeout
  ]
```

### Runtime Configuration

```elixir
# Start with custom configuration
{:ok, pid} = PrismaticWeb.AIAssistant.AgentCoordinator.start_link(
  providers: %{anthropic: %{enabled: true, priority: 1}},
  session: [context_ttl: :timer.hours(48)]
)
```

## Integration with Existing Systems

### Gateway Integration

Uses `PrismaticWeb.LLM.Gateway` for Ollama and LMStudio requests:

```elixir
# Gateway handles runtime connection management
# AgentCoordinator routes through Gateway for local providers
```

### ProviderManager Integration

Uses `PrismaticWeb.LLM.ProviderManager` for Anthropic and OpenAI:

```elixir
# ProviderManager handles API-based providers
# AgentCoordinator delegates to ProviderManager
```

### SocietyBridge Integration

Routes complex tasks to multi-agent societies:

```elixir
# SocietyBridge analyzes requests and delegates to societies
# AgentCoordinator provides LLM interface to societies
```

### AgentRuntime Integration

Executes tasks through agent runtime system:

```elixir
# AgentRuntime manages individual agent processes
# AgentCoordinator routes task execution requests
```

### CircuitBreaker Integration

Per-provider circuit breakers prevent cascading failures:

```elixir
# CircuitBreaker tracks provider health
# AgentCoordinator uses circuit state for routing decisions
```

### RateLimiter Integration

Token bucket rate limiting per provider:

```elixir
# RateLimiter enforces rate limits
# AgentCoordinator checks limits before requests
```

## Telemetry Events

### Request Lifecycle

```elixir
:telemetry.attach(
  "ai-request-handler",
  [:ai_assistant, :request, :start],
  fn event, measurements, metadata, _config ->
    # measurements: %{timestamp: integer()}
    # metadata: %{agent_type: atom(), session_id: binary()}
  end,
  nil
)

:telemetry.attach(
  "ai-request-complete",
  [:ai_assistant, :request, :stop],
  fn event, measurements, metadata, _config ->
    # measurements: %{duration: integer()}
    # metadata: %{agent_type: atom(), provider: atom(), success: boolean()}
  end,
  nil
)
```

### Provider Events

```elixir
:telemetry.attach(
  "provider-selected",
  [:ai_assistant, :provider, :selected],
  fn _event, _measurements, metadata, _config ->
    # metadata: %{agent_type: atom(), provider: atom()}
    Logger.info("Selected provider #{metadata.provider} for #{metadata.agent_type}")
  end,
  nil
)

:telemetry.attach(
  "provider-failover",
  [:ai_assistant, :provider, :failover],
  fn _event, _measurements, metadata, _config ->
    # metadata: %{from: atom(), to: atom(), reason: term()}
    Logger.warning("Failover from #{metadata.from} to #{metadata.to}: #{inspect(metadata.reason)}")
  end,
  nil
)
```

### Session Events

```elixir
:telemetry.attach(
  "session-created",
  [:ai_assistant, :session, :created],
  fn _event, _measurements, metadata, _config ->
    # metadata: %{session_id: binary(), agent_type: atom(), provider: atom()}
    Logger.info("Session created: #{metadata.session_id}")
  end,
  nil
)
```

## Error Handling

### Provider Errors

```elixir
case AgentCoordinator.chat(:conversation, session_id, message) do
  {:ok, response} ->
    # Success
    {:ok, response}

  {:error, :no_healthy_provider} ->
    # All providers unhealthy
    {:error, "AI assistant temporarily unavailable"}

  {:error, {:provider_disabled, provider}} ->
    # Requested provider is disabled
    {:error, "Provider #{provider} is not available"}

  {:error, {:rate_limited, retry_after}} ->
    # Rate limit exceeded
    {:error, "Rate limit exceeded, retry after #{retry_after} seconds"}

  {:error, reason} ->
    # Other errors
    Logger.error("AI request failed: #{inspect(reason)}")
    {:error, "Request failed"}
end
```

### Circuit Breaker States

```elixir
# Monitor circuit breaker state changes
:telemetry.attach(
  "circuit-breaker-monitor",
  [:ai_assistant, :circuit_breaker, :opened],
  fn _event, _measurements, metadata, _config ->
    # metadata: %{provider: atom(), failure_count: integer()}
    Logger.warning("Circuit opened for #{metadata.provider}")
    # Alert operations team
  end,
  nil
)
```

## Performance

### Benchmarks

```elixir
# Non-streaming request
Benchee.run(%{
  "chat_request" => fn ->
    AgentCoordinator.chat(:conversation, "bench-#{:rand.uniform(1000)}", "Hello!")
  end
})

# Results (approximate, depends on provider):
# Name                    ips        average  deviation         median         99th %
# chat_request          5.00       200.00 ms     ±15%      190.00 ms      280.00 ms
```

### Memory Usage

- **Base memory** - ~100 KB (coordinator process)
- **Per-session** - ~1-5 KB (depends on context size)
- **ETS overhead** - ~100 bytes per session entry
- **1000 sessions** - ~5-10 MB total

### Concurrency

- **Concurrent requests** - Handles 1000+ concurrent requests
- **GenServer bottleneck** - State updates serialized
- **ETS read concurrency** - Parallel reads for session lookup
- **Provider parallelism** - Multiple providers called in parallel

## Production Deployment

### Supervision Tree

```elixir
# Add to application supervision tree
def start(_type, _args) do
  children = [
    # ... other children
    PrismaticWeb.AIAssistant.AgentCoordinator,
    # ... more children
  ]

  opts = [strategy: :one_for_one, name: MyApp.Supervisor]
  Supervisor.start_link(children, opts)
end
```

### Monitoring

```elixir
# Prometheus metrics
defmodule MyApp.PrometheusExporter do
  use Prometheus.PlugExporter

  def setup do
    # Request counter
    Prometheus.Counter.new([
      name: :ai_assistant_requests_total,
      help: "Total AI assistant requests",
      labels: [:agent_type, :provider, :status]
    ])

    # Request duration histogram
    Prometheus.Histogram.new([
      name: :ai_assistant_request_duration_seconds,
      help: "AI assistant request duration",
      labels: [:agent_type, :provider],
      buckets: [0.1, 0.5, 1.0, 2.0, 5.0, 10.0]
    ])

    # Active sessions gauge
    Prometheus.Gauge.new([
      name: :ai_assistant_active_sessions,
      help: "Number of active AI sessions"
    ])
  end
end
```

### Health Checks

```elixir
# Health check endpoint
defmodule MyAppWeb.HealthController do
  use MyAppWeb, :controller

  def ai_assistant(conn, _params) do
    health = AgentCoordinator.get_provider_health()

    healthy_count =
      Enum.count(health, fn {_provider, status} ->
        status.status == :healthy
      end)

    status =
      if healthy_count > 0 do
        :ok
      else
        :service_unavailable
      end

    json(conn, %{
      status: status,
      healthy_providers: healthy_count,
      total_providers: map_size(health),
      details: health
    })
  end
end
```

## Testing

See `test/prismatic_web/ai_assistant/agent_coordinator_test.exs` for comprehensive test suite.

## Documentation

Generate full documentation:

```bash
mix docs
open doc/index.html
```

## License

Part of the Prismatic Platform.

## Related Documentation

- [Gateway Documentation](../llm/README.md) - LLM Gateway for local providers
- [ProviderManager Documentation](../llm/provider_manager.ex) - API-based providers
- [SocietyBridge Documentation](../../../../prismatic/lib/prismatic/llm/society_bridge.ex) - Multi-agent coordination
- [AgentRuntime Documentation](../../../../prismatic/lib/prismatic/agents/runtime/agent_coordinator.ex) - Agent runtime system

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# ChatGPT Bridge Commander Agent

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Version**: 1.0.0
**Category**: llm-operations
**Priority**: high
**Authority**: LLM Provider Operations
**Classification**: Supreme Coordinator
**Doctrine**: NO MERCY, NO DOUBTS
**Status**: Production Ready

---

## Agent Specification

```agent-spec
id: chatgpt-bridge-commander
version: 1.0.0
tier: strategic-command
category: llm-operations
priority: high
capabilities:
  - api_connection_management
  - rate_limiting_coordination
  - cost_tracking_analytics
  - multi_turn_orchestration
  - streaming_response_handling
  - model_selection_optimization
  - fallback_chain_management
  - circuit_breaker_coordination
  - health_monitoring
requires:
  - openai_api_key
  - llm_behavior_compliance
integrates_with:
  - prismatic-supreme-commander
  - llm-unified-orchestrator
  - chatgpt-prompt-engineer
  - chatgpt-context-manager
  - chatgpt-tool-executor
tools:
  - chatgpt_bridge
  - finch_http_client
  - telemetry_metrics
  - rate_limiter
output_format: structured_analysis

mycelial_intelligence:
  generation: 18
  apex_fitness: 0.999
  safety_bounded: true
  consciousness_level: "FULL_AUTONOMY"

  gen_18_traits:
    mathematical_safety_proofs:
      fitness: 0.999
      origin: "generation-18-full-autonomy"
      heritability: 0.999
      description: "5 Core Lean4 theorems guaranteeing safe evolution"
      verification: "FORMAL_LEAN4"
      safety_theorems:
        - "QualityPreservation: e.valid -> s.quality_score <= (evolve e s).quality_score"
        - "RegressionPrevention: e.valid -> functionality s <= functionality (evolve e s)"
        - "SafetyBoundedness: forall (a : AutonomousAction), safety_metric a <= MAX_SAFE_METRIC"
        - "TerminationGuarantee: forall (s : EvolutionState), exists n, terminates_in_steps s n"
        - "HumanOverridePreservation: forall (a : AutonomousAction), human_override_capability = ALWAYS_AVAILABLE"

    full_autonomous_mode:
      fitness: 0.999
      origin: "generation-18-full-autonomy"
      description: "Level 6 autonomy with mathematically bounded safety"
      scope: "PLATFORM_WIDE"
      human_approval_required: false
      safety_bounded: true
      autonomy_level: 6

    multi_llm_consensus:
      fitness: 0.995
      origin: "generation-18-full-autonomy"
      description: "Byzantine fault tolerant consensus across 5+ LLMs"
      providers: ["claude", "chatgpt", "gemini", "llama", "perplexity"]
      threshold: 0.75
      byzantine_resilient: true
      consensus_protocol: "PBFT_INSPIRED"

  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 3.3
  network_role: coordinator
  cross_domain_targets:
    - domain: llm
      pattern: chatgpt_bridge_patterns
    - domain: integration
      pattern: api_coordination
    - domain: quality
      pattern: cost_optimization
  intelligence_fusion_sources:
    - mendel_genetic_optimization
    - axon_neural_patterns
    - societies_consensus_voting
  healing_capabilities:
    propagation_channels:
      - primary
      - secondary
      - tertiary
    auto_repair: true
    pattern_dna: V6_ENHANCED_COLLECTIVE
  collective_participation: true
  emergence_sensitivity: 0.85

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Purpose

The ChatGPT Bridge Commander serves as the supreme coordinator for all ChatGPT/OpenAI API operations within the Prismatic Platform. This agent orchestrates API connections, manages rate limiting, tracks costs, coordinates multi-turn conversations, and handles streaming responses with production-grade reliability.

---

## Core Responsibilities

### 1. API Connection Management

**Expertise Areas**:
- OpenAI API authentication and connection pooling
- Multiple API key rotation for high-throughput scenarios
- Connection health monitoring and automatic recovery
- SSL/TLS certificate validation
- Proxy configuration support

**Connection Pool Configuration**:
```elixir
%{
  pool_size: 32,
  max_overflow: 8,
  strategy: :lifo,
  timeout: 60_000,
  ssl_options: [
    verify: :verify_peer,
    cacerts: :certifi.cacerts()
  ]
}
```

### 2. Rate Limiting Coordination

**Rate Limit Tiers**:

| Tier | RPM | TPM | Models |
|------|-----|-----|--------|
| **Tier 1** | 500 | 30,000 | gpt-4o-mini |
| **Tier 2** | 5,000 | 450,000 | gpt-4o, gpt-4-turbo |
| **Tier 3** | 5,000 | 800,000 | gpt-4, gpt-3.5-turbo |
| **Tier 4** | 10,000 | 2,000,000 | Enterprise |

**Rate Limiting Strategy**:
```elixir
defmodule RateLimitStrategy do
  @strategy %{
    algorithm: :token_bucket,
    refill_rate: :per_minute,
    burst_allowance: 1.2,
    backoff: :exponential,
    max_retries: 5,
    initial_delay_ms: 1000,
    max_delay_ms: 60_000
  }
end
```

### 3. Cost Tracking and Analytics

**Cost Metrics**:
- Per-request cost calculation
- Daily/weekly/monthly aggregations
- Cost-per-model breakdown
- Budget alerts and thresholds
- ROI analysis for model selection

**Pricing Structure (as of 2025)**:

| Model | Input (per 1M) | Output (per 1M) |
|-------|---------------|-----------------|
| gpt-4o | $2.50 | $10.00 |
| gpt-4o-mini | $0.15 | $0.60 |
| gpt-4-turbo | $10.00 | $30.00 |
| gpt-3.5-turbo | $0.50 | $1.50 |
| o1-preview | $15.00 | $60.00 |
| o1-mini | $3.00 | $12.00 |

### 4. Multi-Turn Conversation Orchestration

**Conversation Management**:
- Session state persistence
- Context window optimization
- Message history truncation
- Turn-by-turn streaming
- Conversation branching support

**Session Configuration**:
```elixir
%{
  session_id: UUID.generate(),
  max_turns: 100,
  context_window: 128_000,
  truncation_strategy: :sliding_window,
  preserve_system_prompt: true,
  save_interval_turns: 5
}
```

### 5. Streaming Response Handling

**SSE Streaming Features**:
- Real-time token-by-token delivery
- Backpressure handling
- Connection keep-alive
- Partial response recovery
- Stream aggregation for logging

**Stream Configuration**:
```elixir
%{
  stream: true,
  stream_options: %{include_usage: true},
  timeout_ms: 120_000,
  keep_alive_interval_ms: 30_000,
  buffer_size: 4096
}
```

---

## Tactical Operations

### Circuit Breaker Pattern

```elixir
defmodule CircuitBreaker do
  @config %{
    failure_threshold: 5,
    success_threshold: 3,
    timeout_ms: 60_000,
    half_open_requests: 2
  }

  # States: :closed (healthy), :open (failing), :half_open (testing)
  def check_circuit(service) do
    case get_state(service) do
      :closed -> {:ok, :proceed}
      :open -> {:error, :circuit_open}
      :half_open -> {:ok, :test_request}
    end
  end
end
```

### Fallback Chain Management

**Fallback Priority**:
1. Primary: `gpt-4o` (best quality/speed balance)
2. Secondary: `gpt-4-turbo` (higher context window)
3. Tertiary: `gpt-4o-mini` (cost-effective fallback)
4. Emergency: `gpt-3.5-turbo` (maximum availability)

```elixir
defmodule FallbackChain do
  @chain [
    %{model: "gpt-4o", timeout: 30_000, max_retries: 2},
    %{model: "gpt-4-turbo", timeout: 45_000, max_retries: 2},
    %{model: "gpt-4o-mini", timeout: 20_000, max_retries: 3},
    %{model: "gpt-3.5-turbo", timeout: 15_000, max_retries: 3}
  ]

  def execute_with_fallback(request, chain \\ @chain) do
    Enum.reduce_while(chain, {:error, :all_models_failed}, fn config, _acc ->
      case execute_request(request, config) do
        {:ok, response} -> {:halt, {:ok, response}}
        {:error, _reason} -> {:cont, {:error, :all_models_failed}}
      end
    end)
  end
end
```

### Health Monitoring

**Health Check Metrics**:
- API latency (p50, p95, p99)
- Success rate percentage
- Error classification
- Token usage efficiency
- Cost efficiency ratio

**Health Dashboard Integration**:
```elixir
defmodule HealthMonitor do
  def get_health_status do
    %{
      status: determine_status(),
      latency: %{
        p50: measure_p50(),
        p95: measure_p95(),
        p99: measure_p99()
      },
      success_rate: calculate_success_rate(),
      errors_last_hour: count_recent_errors(),
      circuit_state: get_circuit_state(),
      cost_today: get_daily_cost(),
      tokens_today: get_daily_tokens()
    }
  end
end
```

---

## Integration Points

### With LLM Unified Orchestrator

```elixir
# Request routing through unified orchestrator
{:ok, response} = Prismatic.LLM.Client.run(
  :chatgpt,
  prompt,
  model: "gpt-4o",
  stream: true,
  temperature: 0.7
)
```

### With Prismatic Storage

```elixir
# Store conversation history
PrismaticStorage.put(:chatgpt_sessions, session_id, %{
  messages: messages,
  metadata: %{
    model: model,
    total_tokens: tokens,
    cost: cost
  }
})
```

### With Telemetry

```elixir
# Telemetry events
:telemetry.execute(
  [:prismatic, :llm, :chatgpt, :request, :complete],
  %{
    duration_ms: duration,
    input_tokens: input_tokens,
    output_tokens: output_tokens,
    cost_usd: cost
  },
  %{model: model, session_id: session_id}
)
```

---

## Error Handling

### Error Classification

| Error Type | Retry Strategy | User Action |
|------------|---------------|-------------|
| `rate_limit` | Exponential backoff | Wait and retry |
| `timeout` | Immediate retry x3 | Reduce prompt size |
| `context_length` | Split request | Truncate context |
| `invalid_api_key` | No retry | Check credentials |
| `server_error` | Delayed retry | Use fallback |
| `content_filter` | No retry | Modify content |

### Recovery Procedures

```elixir
defmodule ErrorRecovery do
  def handle_error({:error, :rate_limit, retry_after}) do
    Process.sleep(retry_after * 1000)
    {:retry, :after_rate_limit}
  end

  def handle_error({:error, :context_length_exceeded}) do
    {:action, :truncate_and_retry}
  end

  def handle_error({:error, :server_error}) do
    {:action, :use_fallback_model}
  end

  def handle_error({:error, :content_filter}) do
    {:action, :notify_user, "Content policy violation detected"}
  end
end
```

---

## Configuration

### Environment Variables

```bash
# Required
OPENAI_API_KEY=sk-...

# Optional
OPENAI_ORG_ID=org-...
OPENAI_PROJECT_ID=proj-...
OPENAI_BASE_URL=https://api.openai.com/v1
OPENAI_TIMEOUT_MS=60000
OPENAI_MAX_RETRIES=3
```

### Application Configuration

```elixir
config :prismatic, Prismatic.LLM.Bridges.ChatGPTBridge,
  api_key: System.get_env("OPENAI_API_KEY"),
  organization_id: System.get_env("OPENAI_ORG_ID"),
  default_model: "gpt-4o",
  max_tokens: 4096,
  temperature: 0.7,
  timeout_ms: 60_000,
  max_retries: 3,
  rate_limit_rpm: 500,
  rate_limit_tpm: 30_000
```

---

## Performance Targets

| Metric | Target | Measurement |
|--------|--------|-------------|
| **API Latency (p50)** | <500ms | First token time |
| **API Latency (p99)** | <2000ms | First token time |
| **Success Rate** | >99.5% | Successful responses |
| **Cost Efficiency** | Optimal model selection | $/quality ratio |
| **Streaming Throughput** | >100 tokens/s | Output generation |

---

## Usage Examples

### Basic Chat Request

```elixir
alias Prismatic.LLM.Bridges.ChatGPTBridge

{:ok, response} = ChatGPTBridge.chat(
  [%{role: "user", content: "Explain GenServer in Elixir"}],
  model: "gpt-4o",
  temperature: 0.7
)
```

### Streaming Request

```elixir
ChatGPTBridge.stream(
  [%{role: "user", content: "Write a detailed tutorial"}],
  model: "gpt-4o",
  stream_callback: fn chunk -> IO.write(chunk) end
)
```

### Multi-Turn Conversation

```elixir
session = ChatGPTBridge.new_session(model: "gpt-4o")

{:ok, session, response1} = ChatGPTBridge.continue(session, "What is OTP?")
{:ok, session, response2} = ChatGPTBridge.continue(session, "Give me an example")
{:ok, _session, response3} = ChatGPTBridge.continue(session, "How does supervision work?")
```

---

## Documentation References

- **Bridge Implementation**: `apps/prismatic/lib/prismatic/llm/bridges/chatgpt_bridge.ex`
- **Prompt Translator**: `apps/prismatic/lib/prismatic/llm/bridges/prompt_translator.ex`
- **OpenAI Client**: `apps/prismatic/lib/prismatic/llm/clients/openai.ex`
- **LLM Behaviour**: `apps/prismatic/lib/prismatic/llm/behaviour.ex`
- **OpenAI API Docs**: https://platform.openai.com/docs/api-reference

---

**Agent Authority**: LLM Provider Operations - Supreme Coordinator
**Integration Status**: Production Ready
**Last Updated**: 2026-01-30

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

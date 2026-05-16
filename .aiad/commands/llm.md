
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/llm`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# LLM Unified Command

**Version**: 1.0.0
**Type**: Multi-Provider LLM Operations
**Agent**: llm-unified-orchestrator

## Description

Unified command interface for all LLM providers with intelligent routing, streaming support, and comprehensive operations.

## Command Specification

```yaml
command-spec:
  name: llm
  version: "1.0.0"
  type: strategic-execution
  category: llm-operations
  agent: llm-unified-orchestrator

  parameters:
    # PRIMARY ROUTER: Action dispatch
    - name: action
      type: enum
      values: [
        "chat",           # Interactive conversation
        "complete",       # Single completion
        "stream",         # Test streaming capability
        "models",         # List available models
        "compare",        # Multi-provider comparison
        "estimate",       # Token/cost estimation
        "health",         # Provider health check
        "config",         # Configuration management
        "benchmark"       # Performance testing
      ]
      required: true
      description: "Primary operation to perform"

    # SECONDARY ROUTER: Provider selection
    - name: provider
      type: enum
      values: [
        "auto",           # Intelligent auto-selection (default)
        "claude",         # Anthropic Claude (direct)
        "openai",         # OpenAI GPT (direct)
        "openrouter",     # OpenRouter gateway (31+ models)
        "ollama",         # Local Ollama server
        "lmstudio",       # Local LM Studio
        "local"           # Any available local provider
      ]
      required: false
      default: "auto"
      description: "Provider selection strategy"

    # TERTIARY ROUTER: Profile presets
    - name: profile
      type: enum
      values: [
        "default",        # Balanced cost/quality
        "fast",           # Speed priority (haiku, gpt-4o-mini)
        "quality",        # Quality priority (opus, gpt-4)
        "code",           # Code-optimized (claude-3.5-sonnet)
        "reasoning",      # Deep reasoning (o1-preview, opus)
        "cost",           # Cost-optimized (local → cheap cloud)
        "local"           # Local-only models
      ]
      required: false
      default: "default"
      description: "Performance/cost profile preset"

    # CONTENT PARAMETERS
    - name: prompt
      type: string
      required: false
      description: "Input prompt for chat/complete/stream actions"

    - name: context
      type: enum
      values: ["minimal", "focused", "comprehensive", "auto"]
      required: false
      default: "auto"
      description: "Context detail level for conversation"

    - name: mode
      type: enum
      values: ["interactive", "rapid", "deep", "batch"]
      required: false
      default: "interactive"
      description: "Execution mode and pacing"

    # MODEL OVERRIDE
    - name: model
      type: string
      required: false
      description: "Explicit model override (e.g., 'gpt-4o', 'claude-3.5-sonnet')"

    # STREAMING OPTIONS
    - name: stream
      type: boolean
      required: false
      default: false
      description: "Enable real-time streaming response"

    # ADVANCED PARAMETERS
    - name: temperature
      type: float
      required: false
      range: [0.0, 2.0]
      description: "Sampling temperature for randomness"

    - name: max_tokens
      type: integer
      required: false
      description: "Maximum response tokens"

    - name: fallback
      type: array
      required: false
      description: "Fallback providers if primary fails"

    # OBSERVABILITY
    - name: trace_id
      type: string
      required: false
      description: "Correlation ID for logging/debugging"

    - name: verbose
      type: boolean
      required: false
      default: false
      description: "Enable detailed operation logging"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Operations

```bash
# Simple chat with auto provider selection
/llm chat "Hello, how can you help with Elixir development?"

# Fast response with specific provider
/llm chat --provider openai --profile fast "Quick code review needed"

# Quality-focused response
/llm chat --provider claude --profile quality "Explain functional programming concepts"

# Local-only processing
/llm chat --provider local --profile local "Private conversation"
```

### Streaming Operations

```bash
# Test real-time streaming
/llm stream --provider openrouter "Write a detailed explanation of GenServers"

# Stream with quality profile
/llm stream --provider claude --profile quality "Generate a comprehensive API documentation"
```

### Provider Management

```bash
# List all available models
/llm models

# List models from specific provider
/llm models --provider openrouter

# Check provider health
/llm health --verbose

# Compare providers for specific task
/llm compare --providers claude,openai,openrouter "code generation task"
```

### Cost and Performance

```bash
# Estimate cost before execution
/llm estimate "Large document summarization task with 10,000 words"

# Benchmark provider performance
/llm benchmark --providers claude,openai --iterations 10

# Configure cost-optimized routing
/llm config --profile cost --set-default
```

## Routing Logic

### 3-Layer Routing Architecture

```
USER INPUT: /llm chat --provider openrouter --profile code "Write async Elixir code"
    ↓
LAYER 1: ACTION DISPATCH (chat)
    ├── Validate parameters
    ├── Load conversation context (if needed)
    └── Route to ChatAction.execute/2
    ↓
LAYER 2: PROVIDER SELECTION (openrouter)
    ├── auto → IntelligentProviderSelector.choose/2
    ├── claude → ClaudeClient
    ├── openai → OpenAIClient
    ├── openrouter → OpenRouterClient
    ├── ollama → OllamaClient
    └── local → LocalLLMCoordinator
    ↓
LAYER 3: PROFILE/MODEL SELECTION (code)
    ├── default → balanced models (gpt-4o, claude-3.5-sonnet)
    ├── fast → speed models (gpt-4o-mini, claude-3-haiku)
    ├── quality → premium models (gpt-4, claude-3-opus)
    ├── code → code-optimized (claude-3.5-sonnet, gpt-4o)
    ├── reasoning → reasoning models (o1-preview, claude-3-opus)
    ├── cost → cost-optimized (local → gpt-3.5-turbo)
    └── local → local models only
    ↓
EXECUTION
    ├── Execute via selected provider + model
    ├── Apply streaming if requested
    ├── Track metrics (cost, latency, tokens)
    ├── Handle errors with fallback chain
    └── Return formatted response
```

### Provider Priority Matrix

| Profile | Primary | Secondary | Tertiary | Local Fallback |
|---------|---------|-----------|----------|----------------|
| **fast** | OpenAI (gpt-4o-mini) | Claude (haiku) | OpenRouter | Ollama |
| **quality** | Claude (opus) | OpenAI (gpt-4) | OpenRouter | - |
| **code** | Claude (3.5-sonnet) | OpenAI (gpt-4o) | OpenRouter | CodeLlama |
| **reasoning** | OpenAI (o1-preview) | Claude (opus) | OpenRouter | Llama3.1-70b |
| **cost** | Ollama | LM Studio | OpenAI (3.5-turbo) | - |
| **local** | Ollama | LM Studio | - | - |

### Intelligent Auto Selection

When `provider: "auto"`, the orchestrator uses:

1. **Complexity Analysis**: Token count, conversation length, required features
2. **Cost Optimization**: Route simple tasks to free local models
3. **Performance Requirements**: Latency vs quality trade-offs
4. **Provider Health**: Real-time availability and response time
5. **Usage Patterns**: Learn from user preferences and success rates

## Actions Detail

### Chat Action

**Purpose**: Interactive conversation with context persistence

**Parameters**:
- `prompt` (required): User input
- `context`: Conversation detail level
- `mode`: Interactive pacing

**Behavior**:
- Load conversation history (if available)
- Apply context compression for long conversations
- Route through quality gates
- Stream if requested
- Persist conversation state

### Complete Action

**Purpose**: Single completion without conversation state

**Parameters**:
- `prompt` (required): Input for completion
- `mode`: Completion style

**Behavior**:
- No conversation persistence
- Optimized for one-off requests
- Faster execution (no context loading)

### Models Action

**Purpose**: Enumerate available models with filtering

**Parameters**:
- `provider`: Filter by specific provider
- `category`: Filter by model category (code, reasoning, etc.)

**Output**:
```json
{
  "models": [
    {
      "id": "claude-3.5-sonnet-20241022",
      "provider": "claude",
      "category": ["general", "code"],
      "context_length": 200000,
      "cost_per_1k_tokens": 0.003
    }
  ],
  "total": 47
}
```

### Health Action

**Purpose**: Provider health monitoring

**Output**:
```json
{
  "providers": {
    "claude": {"status": "healthy", "latency_ms": 245, "success_rate": 0.99},
    "openai": {"status": "healthy", "latency_ms": 189, "success_rate": 0.98},
    "openrouter": {"status": "healthy", "latency_ms": 312, "success_rate": 0.97},
    "ollama": {"status": "degraded", "latency_ms": 1240, "success_rate": 0.85}
  },
  "overall": "healthy"
}
```

### Compare Action

**Purpose**: Multi-provider comparison for specific tasks

**Parameters**:
- `providers`: List of providers to compare
- `task`: Task description for comparison

**Behavior**:
- Execute same prompt across multiple providers
- Measure latency, cost, quality
- Return comparative analysis

## Integration Points

### MCP Integration

```yaml
mcp_tools:
  - "llm:chat"           # Direct LLM chat via MCP
  - "llm:models"         # Model enumeration
  - "llm:health"         # Provider health check
  - "llm:estimate"       # Token/cost estimation
  - "llm:config"         # Configuration management
```

### Blackboard Integration

```yaml
blackboard_keys:
  - "llm:session:#{session_id}"      # Conversation state
  - "llm:cost:tracking:#{user_id}"   # Cost tracking
  - "llm:provider:health"            # Health monitoring
  - "llm:model:cache"                # Model metadata cache
```

### Mycelial Integration

The orchestrator participates in mycelial network for:
- **Provider Performance Learning**: Share routing decisions across instances
- **Cost Optimization**: Network-wide cost tracking and budget coordination
- **Quality Feedback**: Response quality scores propagated for model selection
- **Failure Patterns**: Circuit breaker state shared across network

## Error Handling

### Graceful Degradation

1. **Provider Unavailable**: Automatic fallback to secondary provider
2. **Model Unavailable**: Fallback to equivalent model in same provider
3. **Streaming Failure**: Fall back to complete response
4. **Rate Limiting**: Queue request or route to alternative provider
5. **Network Issues**: Retry with exponential backoff

### Quality Gates Integration

All responses pass through quality validation:
- Content safety screening
- Completeness verification
- Confidence score assessment
- Format validation

Failed responses trigger automatic retry with different model/provider.

## Performance Targets

| Operation | Target Latency | Success Rate |
|-----------|----------------|--------------|
| Provider routing | <2ms | >99.9% |
| Action dispatch | <5ms | >99.9% |
| Health check | <100ms | >99% |
| Model enumeration | <200ms | >99% |
| Configuration ops | <50ms | >99% |

## Security Considerations

- **API Key Management**: Secure environment variable validation
- **Input Sanitization**: Prompt injection prevention
- **Output Filtering**: PII detection and removal
- **Rate Limiting**: Per-user and per-provider limits
- **Audit Logging**: Complete request/response logging for security analysis

## Monitoring and Telemetry

### Telemetry Events

```
[:prismatic, :llm, :unified, :action, :start]
[:prismatic, :llm, :unified, :action, :stop]
[:prismatic, :llm, :unified, :routing, :decision]
[:prismatic, :llm, :unified, :provider, :selected]
[:prismatic, :llm, :unified, :fallback, :triggered]
[:prismatic, :llm, :unified, :error]
```

### Metrics

- **Request volume** by action, provider, profile
- **Latency percentiles** (p50, p95, p99)
- **Error rates** by failure type
- **Cost tracking** per request and aggregated
- **Provider health scores** over time
- **User satisfaction** via quality feedback

## Implementation Status

- ✅ Command specification complete
- ⏳ Orchestrator agent (next)
- ⏳ Runtime implementation (next)
- ⏳ Testing and integration
- ⏳ Documentation and examples

---

**Next Steps**: Create llm-unified-orchestrator agent and runtime implementation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

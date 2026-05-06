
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-bridge`):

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


# /chatgpt-bridge - ChatGPT API Bridge Command

**Version**: 1.0.0
**Category**: llm-operations
**Status**: Production Ready
**Doctrine**: NO MERCY, NO DOUBTS

---

## Command Specification

```command-spec
id: chatgpt-bridge
name: chatgpt-bridge
version: 1.0.0
category: llm-operations
agent: chatgpt-bridge-commander

parameters:
  action:
    type: enum
    values: [chat, complete, stream, embed, models, cost, health, config, tools]
    required: true
    description: Action to perform

  prompt:
    type: string
    required: false
    description: User prompt for chat/complete/stream actions

  model:
    type: string
    required: false
    default: "gpt-4o"
    description: OpenAI model to use

  temperature:
    type: float
    required: false
    default: 0.7
    range: [0.0, 2.0]
    description: Sampling temperature

  max_tokens:
    type: integer
    required: false
    default: 4096
    description: Maximum response tokens

  stream:
    type: boolean
    required: false
    default: false
    description: Enable streaming response

  tools:
    type: array
    required: false
    description: List of tools to enable (for function calling)

  system:
    type: string
    required: false
    description: System prompt override

  session:
    type: string
    required: false
    description: Session ID for multi-turn conversations

  format:
    type: enum
    values: [text, json, markdown]
    required: false
    default: text
    description: Output format

examples:
  - "/chatgpt-bridge chat 'Explain GenServer'"
  - "/chatgpt-bridge chat --model gpt-4o-mini --stream 'Write a quick function'"
  - "/chatgpt-bridge complete --max-tokens 100 'Continue this code: def foo do'"
  - "/chatgpt-bridge models"
  - "/chatgpt-bridge cost --period week"
  - "/chatgpt-bridge health"
  - "/chatgpt-bridge tools --list"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Description

The `/chatgpt-bridge` command provides direct access to the ChatGPT/OpenAI API through the Prismatic Platform's unified LLM interface. It supports chat completion, streaming, embeddings, function calling, cost tracking, and health monitoring.

---

## Actions

### /chatgpt-bridge chat

Interactive chat with ChatGPT models.

**Usage**:
```bash
# Basic chat
/chatgpt-bridge chat "Explain pattern matching in Elixir"

# With model selection
/chatgpt-bridge chat --model gpt-4o-mini "Quick question about recursion"

# With streaming
/chatgpt-bridge chat --stream "Write a detailed explanation of OTP"

# With system prompt
/chatgpt-bridge chat --system "You are an Elixir expert" "How do I structure an umbrella app?"

# Multi-turn conversation
/chatgpt-bridge chat --session my-session "Let's discuss GenServers"
/chatgpt-bridge chat --session my-session "How do I add state?"
/chatgpt-bridge chat --session my-session "Show me a complete example"

# With tools/function calling
/chatgpt-bridge chat --tools file_search,grep_search "Find all GenServer modules in the codebase"
```

**Output**:
```
ChatGPT Response (gpt-4o):

Pattern matching is a powerful feature in Elixir that allows you to...

---
Model: gpt-4o | Tokens: 245 in / 512 out | Cost: $0.0023 | Latency: 1.2s
```

### /chatgpt-bridge complete

Single completion without conversation context.

**Usage**:
```bash
# Code completion
/chatgpt-bridge complete "def factorial(0), do: 1\ndef factorial(n) when n > 0, do:"

# With temperature for creativity
/chatgpt-bridge complete --temperature 0.9 "Write a haiku about Elixir"

# JSON output
/chatgpt-bridge complete --format json "Extract entities from: John lives in Prague"
```

**Output**:
```
Completion:
n * factorial(n - 1)

---
Model: gpt-4o | Tokens: 25 in / 8 out | Cost: $0.0001 | Latency: 0.3s
```

### /chatgpt-bridge stream

Test real-time streaming responses.

**Usage**:
```bash
# Stream a long response
/chatgpt-bridge stream "Write a comprehensive guide to supervision trees"

# Stream with model selection
/chatgpt-bridge stream --model gpt-4-turbo "Generate a detailed tutorial"
```

**Output**:
```
Streaming response...

[Token-by-token output appears in real-time]

---
Stream complete | 1,245 tokens | 4.2s total | ~296 tokens/sec
```

### /chatgpt-bridge embed

Generate text embeddings for semantic search.

**Usage**:
```bash
# Single text embedding
/chatgpt-bridge embed "GenServer state management"

# Multiple texts
/chatgpt-bridge embed "Text 1" "Text 2" "Text 3"

# Specify model
/chatgpt-bridge embed --model text-embedding-3-large "High-dimensional embedding"
```

**Output**:
```
Embedding generated:
  Model: text-embedding-3-small
  Dimensions: 1536
  Input tokens: 12

Vector preview: [0.0234, -0.0567, 0.1234, ...]
```

### /chatgpt-bridge models

List available models with capabilities.

**Usage**:
```bash
# List all models
/chatgpt-bridge models

# Filter by capability
/chatgpt-bridge models --capability vision
/chatgpt-bridge models --capability function_calling

# Show detailed info
/chatgpt-bridge models --verbose
```

**Output**:
```
Available OpenAI Models:

GPT-4 Family:
  gpt-4o              128K ctx | $2.50/$10.00 per 1M | Vision, Tools
  gpt-4o-mini         128K ctx | $0.15/$0.60 per 1M  | Vision, Tools
  gpt-4-turbo         128K ctx | $10.00/$30.00 per 1M | Vision, Tools
  gpt-4               8K ctx   | $30.00/$60.00 per 1M | Tools

GPT-3.5 Family:
  gpt-3.5-turbo       16K ctx  | $0.50/$1.50 per 1M  | Tools

Reasoning Models:
  o1-preview          128K ctx | $15.00/$60.00 per 1M | Reasoning
  o1-mini             128K ctx | $3.00/$12.00 per 1M  | Reasoning

Embedding Models:
  text-embedding-3-small  8K ctx  | $0.02 per 1M
  text-embedding-3-large  8K ctx  | $0.13 per 1M
```

### /chatgpt-bridge cost

Track and analyze API costs.

**Usage**:
```bash
# Current session cost
/chatgpt-bridge cost

# Cost over period
/chatgpt-bridge cost --period today
/chatgpt-bridge cost --period week
/chatgpt-bridge cost --period month

# Breakdown by model
/chatgpt-bridge cost --by-model

# Budget status
/chatgpt-bridge cost --budget
```

**Output**:
```
ChatGPT API Cost Summary (This Week):

Total Cost: $12.45

By Model:
  gpt-4o:         $8.20  (65.9%)  | 2.4M tokens
  gpt-4o-mini:    $2.15  (17.3%)  | 14.3M tokens
  gpt-4-turbo:    $1.80  (14.5%)  | 0.18M tokens
  gpt-3.5-turbo:  $0.30  (2.4%)   | 0.2M tokens

By Day:
  Mon: $1.20 | Tue: $2.45 | Wed: $1.80 | Thu: $3.00 | Fri: $2.50 | Sat: $0.80 | Sun: $0.70

Budget Status:
  Weekly Budget: $50.00
  Used: $12.45 (24.9%)
  Remaining: $37.55
```

### /chatgpt-bridge health

Check API health and connectivity.

**Usage**:
```bash
# Quick health check
/chatgpt-bridge health

# Verbose health status
/chatgpt-bridge health --verbose

# Test specific model
/chatgpt-bridge health --model gpt-4o
```

**Output**:
```
ChatGPT API Health Status:

Overall Status: HEALTHY

API Connectivity:
  [PASS] API Key Valid
  [PASS] Base URL Reachable (45ms)
  [PASS] Models Endpoint (78ms)
  [PASS] Chat Completion (234ms)

Model Availability:
  gpt-4o:         AVAILABLE  | 156ms latency
  gpt-4o-mini:    AVAILABLE  | 98ms latency
  gpt-4-turbo:    AVAILABLE  | 189ms latency
  gpt-3.5-turbo:  AVAILABLE  | 67ms latency

Rate Limits:
  Requests/min:   245/500 (49%)
  Tokens/min:     18,500/30,000 (62%)

Circuit Breaker: CLOSED (healthy)
```

### /chatgpt-bridge config

Manage ChatGPT bridge configuration.

**Usage**:
```bash
# Show current config
/chatgpt-bridge config

# Update default model
/chatgpt-bridge config --set default_model=gpt-4o-mini

# Update temperature
/chatgpt-bridge config --set temperature=0.5

# Reset to defaults
/chatgpt-bridge config --reset

# Validate configuration
/chatgpt-bridge config --validate
```

**Output**:
```
ChatGPT Bridge Configuration:

Current Settings:
  api_key:        sk-...***  (OPENAI_API_KEY)
  organization:   org-...*** (OPENAI_ORG_ID)
  default_model:  gpt-4o
  temperature:    0.7
  max_tokens:     4096
  timeout_ms:     60000
  max_retries:    3
  rate_limit_rpm: 500
  rate_limit_tpm: 30000

Validation:
  [PASS] API Key Format
  [PASS] Organization ID
  [PASS] Default Model Available
  [PASS] Rate Limits Configured

Status: VALID
```

### /chatgpt-bridge tools

Manage function calling tools.

**Usage**:
```bash
# List available tools
/chatgpt-bridge tools --list

# Show tool schema
/chatgpt-bridge tools --describe file_search

# Test tool execution
/chatgpt-bridge tools --test grep_search --args '{"query": "GenServer"}'

# Register MCP tool
/chatgpt-bridge tools --register-mcp blackboard_read
```

**Output**:
```
Available ChatGPT Tools:

Code & File Tools:
  file_search      Search for files by glob pattern
  grep_search      Search file contents
  read_file        Read file contents
  write_file       Write to file
  list_directory   List directory contents

Git Tools:
  git_status       Get repository status
  git_diff         Show changes

Execution Tools:
  run_command      Execute shell command

MCP Tools:
  blackboard_read  Read from MCP blackboard
  blackboard_write Write to MCP blackboard

Total: 10 tools available
```

---

## Model Selection Guide

| Use Case | Recommended Model | Notes |
|----------|-------------------|-------|
| **General Chat** | gpt-4o | Best balance of quality/speed/cost |
| **Quick Tasks** | gpt-4o-mini | Fast and cheap |
| **Complex Reasoning** | o1-preview | For multi-step reasoning |
| **Cost-Sensitive** | gpt-3.5-turbo | Budget option |
| **Long Context** | gpt-4-turbo | Up to 128K tokens |
| **Code Generation** | gpt-4o | Best code quality |
| **Vision Tasks** | gpt-4o | Image understanding |

---

## Error Handling

| Error | Message | Solution |
|-------|---------|----------|
| `no_api_key` | "OPENAI_API_KEY not configured" | Set environment variable |
| `rate_limit` | "Rate limit exceeded" | Wait and retry, or reduce frequency |
| `context_length` | "Maximum context length exceeded" | Reduce prompt size |
| `invalid_model` | "Model not available" | Use `/chatgpt-bridge models` |
| `timeout` | "Request timed out" | Increase timeout or simplify request |
| `content_filter` | "Content policy violation" | Modify prompt content |

---

## Integration Examples

### With Unified Orchestrator

```bash
# Route through unified LLM system
/orchestrate --provider chatgpt --model gpt-4o "Analyze this code"
```

### With Claude Collaboration

```bash
# Generate with ChatGPT, review with Claude
/chatgpt-bridge chat "Generate a GenServer implementation" > impl.ex
/claude review impl.ex
```

### With MCP Tools

```bash
# Use ChatGPT with MCP function calling
/chatgpt-bridge chat --tools blackboard_read,grep_search \
  "Find all TODO comments and store them in the blackboard"
```

---

## Performance Metrics

| Operation | Target Latency | Success Rate |
|-----------|----------------|--------------|
| Simple chat | <1s TTFT | >99.5% |
| Streaming | <200ms TTFT | >99% |
| Embedding | <500ms | >99.9% |
| Tool call | <2s total | >98% |

---

## Related Commands

- `/llm` - Unified LLM operations
- `/openrouter` - OpenRouter multi-model gateway
- `/ollama` - Local LLM operations
- `/chatgpt-convert` - Claude/GPT format conversion
- `/chatgpt-pack` - Archive for ChatGPT projects
- `/chatgpt-sync` - Project synchronization

---

## Related Agents

- `chatgpt-bridge-commander` - Supreme coordinator
- `chatgpt-prompt-engineer` - Prompt optimization
- `chatgpt-context-manager` - Context management
- `chatgpt-tool-executor` - Function calling
- `llm-unified-orchestrator` - Multi-provider orchestration

---

## Documentation

- **Bridge Implementation**: `apps/prismatic/lib/prismatic/llm/bridges/chatgpt_bridge.ex`
- **Agent Specification**: `.aiad/agents/chatgpt-bridge-commander.agent.md`
- **OpenAI API Docs**: https://platform.openai.com/docs/api-reference

---

**Command Version**: 1.0.0
**Last Updated**: 2026-01-30

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

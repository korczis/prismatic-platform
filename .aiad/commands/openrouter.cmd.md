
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

**MANDATORY FIRST ACTION** (binding for `/openrouter`):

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


# /openrouter Command

**Version**: 1.0.0
**Category**: llm-operations
**Status**: Production Ready

---

## Command Specification

```command-spec
id: openrouter
name: openrouter
version: 1.0.0
category: llm-operations
agent: openrouter-llm-specialist
parameters:
  action:
    type: enum
    values: [models, compare, estimate, test, benchmark, config]
    required: true
    description: Action to perform
  model:
    type: string
    required: false
    description: Model identifier (e.g., anthropic/claude-3.5-sonnet)
  task:
    type: string
    required: false
    description: Task description for model recommendation
  message:
    type: string
    required: false
    description: Message for token estimation
examples:
  - "/openrouter models"
  - "/openrouter compare claude-3.5-sonnet vs gpt-4o"
  - "/openrouter estimate 'Analyze this document'"
  - "/openrouter test anthropic/claude-3.5-sonnet"
  - "/openrouter benchmark token-estimation"
  - "/openrouter config"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Description

The `/openrouter` command provides interactive access to OpenRouter's multi-provider LLM gateway. Use it to explore models, compare pricing, estimate costs, test connectivity, run benchmarks, and configure settings.

---

## Actions

### /openrouter models

List all available models with pricing and capabilities.

**Usage**:
```
/openrouter models
/openrouter models openai
/openrouter models anthropic
/openrouter models --category creative
```

**Output**:
```
OpenRouter Available Models (31 total)

OpenAI Models:
  openai/gpt-4o           - GPT-4 Omni (128K ctx)    $5/$15 per 1M tokens
  openai/gpt-4o-mini      - GPT-4 Omni Mini          $0.15/$0.60 per 1M
  openai/gpt-4-turbo      - GPT-4 Turbo (128K ctx)   $10/$30 per 1M
  openai/gpt-3.5-turbo    - GPT-3.5 Turbo            $0.50/$1.50 per 1M

Anthropic Models:
  anthropic/claude-3.5-sonnet - Claude 3.5 Sonnet (200K) $3/$15 per 1M
  anthropic/claude-3-opus     - Claude 3 Opus (200K)     $15/$75 per 1M
  anthropic/claude-3-haiku    - Claude 3 Haiku (200K)    $0.25/$1.25 per 1M

[... additional providers ...]
```

### /openrouter compare

Compare two or more models for a specific use case.

**Usage**:
```
/openrouter compare anthropic/claude-3.5-sonnet vs openai/gpt-4o
/openrouter compare claude vs gpt for "code review task"
/openrouter compare --task creative --budget low
```

**Output**:
```
Model Comparison: Claude 3.5 Sonnet vs GPT-4o

| Metric           | Claude 3.5 Sonnet | GPT-4o      |
|------------------|-------------------|-------------|
| Context Length   | 200,000 tokens    | 128,000     |
| Input Price      | $3/1M tokens      | $5/1M       |
| Output Price     | $15/1M tokens     | $15/1M      |
| Streaming        | Yes               | Yes         |
| Function Calling | Yes               | Yes         |
| Vision           | Yes               | Yes         |

Recommendation for "code review":
  Claude 3.5 Sonnet - Better for nuanced code analysis
  Cost-effective with larger context window

For budget-sensitive: Use Claude 3.5 Sonnet ($3 input vs $5)
For speed priority: Use GPT-4o (slightly faster latency)
```

### /openrouter estimate

Estimate token count and cost for a message.

**Usage**:
```
/openrouter estimate "Your message or task description here"
/openrouter estimate --file path/to/document.txt
/openrouter estimate --model anthropic/claude-3.5-sonnet "message"
```

**Output**:
```
Token Estimation Results:

Message: "Analyze this quarterly report and provide insights..."
Characters: 2,450
Estimated Tokens: 612 tokens

Cost Estimates by Model:
  anthropic/claude-3.5-sonnet: $0.0018 (input only)
  openai/gpt-4o:               $0.0031 (input only)
  openai/gpt-3.5-turbo:        $0.0003 (input only)

Assuming 500 token response:
  anthropic/claude-3.5-sonnet: $0.0093 total
  openai/gpt-4o:               $0.0106 total
  openai/gpt-3.5-turbo:        $0.0011 total
```

### /openrouter test

Test connectivity and basic functionality for a model.

**Usage**:
```
/openrouter test anthropic/claude-3.5-sonnet
/openrouter test openai/gpt-4o
/openrouter test all
```

**Output**:
```
OpenRouter Connectivity Test: anthropic/claude-3.5-sonnet

Configuration:
  API Key: sk-or-v1-...***
  Base URL: https://openrouter.ai/api/v1
  Timeout: 60000ms
  Max Retries: 3

Tests:
  [PASS] API Key Valid
  [PASS] Model Available
  [PASS] Simple Chat Request
  [PASS] Token Estimation
  [PASS] Streaming Support

Latency: 234ms (first token), 1.2s (complete response)
Status: HEALTHY
```

### /openrouter benchmark

Run performance benchmarks.

**Usage**:
```
/openrouter benchmark token-estimation
/openrouter benchmark message-validation
/openrouter benchmark concurrent
/openrouter benchmark all
```

**Output**:
```
OpenRouter Performance Benchmark: Token Estimation

Running 1000 iterations...

Results:
  Mean:   0.45ms
  P50:    0.42ms
  P95:    0.68ms
  P99:    0.89ms
  Target: <1ms

Status: PASSED (all targets met)

Detailed Report: benchmark_results/token_estimation_2025-12-03.html
```

### /openrouter config

Display or validate current configuration.

**Usage**:
```
/openrouter config
/openrouter config --validate
/openrouter config --show-defaults
```

**Output**:
```
OpenRouter Configuration

Current Settings:
  api_key:     sk-or-v1-...*** (configured via OPENROUTER_API_KEY)
  base_url:    https://openrouter.ai/api/v1
  timeout:     60000ms
  max_retries: 3
  app_name:    PrismaticPlatform
  site_url:    https://prismatic.ai

Validation:
  [PASS] API Key Format Valid
  [PASS] Base URL Reachable
  [PASS] Timeout Within Range
  [PASS] Configuration Complete

Status: VALID
```

---

## Examples

### Quick Model Selection

```
User: /openrouter models --category fast

Response:
Fast Response Models:
  openai/gpt-3.5-turbo    - ~150ms latency, $0.50/$1.50 per 1M
  anthropic/claude-3-haiku - ~180ms latency, $0.25/$1.25 per 1M
  google/gemini-flash-1.5  - ~120ms latency, $0.35/$1.05 per 1M

Recommendation: google/gemini-flash-1.5 for fastest responses
```

### Cost Planning

```
User: /openrouter estimate "Process 100 customer support tickets, each ~500 tokens"

Response:
Bulk Estimation:
  Total Input: 50,000 tokens
  Estimated Output: 75,000 tokens (avg 750/ticket)

Monthly Cost Projection (100 tickets/day, 30 days):
  anthropic/claude-3.5-sonnet: $337.50/month
  openai/gpt-4o:               $525.00/month
  openai/gpt-3.5-turbo:        $56.25/month

Recommendation: openai/gpt-3.5-turbo for support tickets
  - Sufficient quality for standard responses
  - 6x cost savings vs GPT-4o
```

### Reliability Check

```
User: /openrouter test all

Response:
OpenRouter Provider Status (as of 2025-12-03 10:45:00 UTC)

Provider Health:
  OpenAI:     [HEALTHY] latency: 245ms
  Anthropic:  [HEALTHY] latency: 189ms
  Google:     [HEALTHY] latency: 312ms
  Meta:       [HEALTHY] latency: 278ms
  Mistral:    [HEALTHY] latency: 156ms

Overall Status: ALL PROVIDERS OPERATIONAL
```

---

## Error Handling

| Error | Message | Solution |
|-------|---------|----------|
| No API Key | "OPENROUTER_API_KEY not configured" | Set environment variable |
| Invalid Model | "Model 'xyz' not found in catalog" | Use `/openrouter models` to see valid options |
| Rate Limited | "Rate limit exceeded, retrying..." | Wait or reduce request frequency |
| Network Error | "Unable to reach OpenRouter API" | Check network connectivity |

---

## Related Commands

- `/orchestrate` - Use OpenRouter through unified orchestrator
- `/code` - Code generation with model selection
- `/brainstorm` - Creative tasks with optimal model
- `/investigate` - OSINT with LLM analysis

---

## Related Agents

- `openrouter-llm-specialist` - Expert guidance on OpenRouter usage
- `llm-orchestrator` - Multi-provider LLM coordination
- `prismatic-supreme-commander` - Platform-wide orchestration

---

## Documentation

- **Integration Guide**: `docs/llm/OPENROUTER_INTEGRATION.md`
- **Agent Specification**: `.aiad/agents/openrouter-llm-specialist.agent.md`
- **Adapter Implementation**: `apps/prismatic_web/lib/prismatic_web/llm/providers/openrouter_adapter.ex`

---

**Command Version**: 1.0.0
**Last Updated**: 2025-12-03

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

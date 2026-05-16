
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

**MANDATORY FIRST ACTION** (binding for `/local-llm`):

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


# Local LLM Command

Execute LLM requests using local providers (Ollama, LM Studio) with full IR/PVM observability.

## Command Specification

```yaml
command-spec:
  name: local-llm
  version: 1.0.0
  description: Execute LLM requests using local providers with zero API cost
  agent: local-llm-coordinator
  category: llm

parameters:
  - name: action
    type: string
    required: true
    description: Action to perform (chat, stream, status, models, switch)
  - name: profile
    type: string
    required: false
    default: default
    description: Provider profile to use (default, local_only, code_generation, reasoning)
  - name: model
    type: string
    required: false
    description: Specific model to use (overrides profile default)
  - name: prompt
    type: string
    required: false
    description: Direct prompt for chat/stream actions

examples:
  - command: /local-llm status
    description: Check local provider status
  - command: /local-llm chat --profile code_generation "Write a GenServer"
    description: Code generation with local model
  - command: /local-llm models
    description: List available local models
  - command: /local-llm switch local_only
    description: Switch to local-only profile

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage

### Check Provider Status

```bash
/local-llm status
```

Shows availability of:
- Ollama (http://localhost:11434)
- LM Studio (http://localhost:1234)
- Cloud providers (API key status)

### Chat with Local Provider

```bash
/local-llm chat "Your prompt here"
/local-llm chat --profile code_generation "Write an Elixir GenServer"
/local-llm chat --model llama3.1:70b "Complex reasoning task"
```

### Stream Response

```bash
/local-llm stream "Your prompt here"
```

### List Available Models

```bash
/local-llm models
/local-llm models --provider ollama
/local-llm models --provider lmstudio
```

### Switch Profile

```bash
/local-llm switch local_only
/local-llm switch code_generation
/local-llm switch reasoning
```

## Provider Profiles

| Profile | Description | Default Model | Fallback |
|---------|-------------|---------------|----------|
| `default` | Local-first with cloud fallback | llama3.2 | claude-3-haiku |
| `local_only` | Only local providers | llama3.2 | mistral |
| `code_generation` | Optimized for code | qwen2.5-coder:32b | claude-3-5-sonnet |
| `reasoning` | Complex reasoning | llama3.1:70b | claude-3-opus |

## Cost Tracking

All requests are logged with:
- Run ID for tracing
- Duration and latency
- Token usage
- Cost (zero for local providers)

View cost report:
```bash
/local-llm costs
/local-llm costs --period today
```

## Integration

### IR/PVM Integration

All requests are wrapped in IR/PVM run envelopes for:
- Full observability
- Workflow correlation
- Cost tracking
- Error recovery

### Blackboard Logging

Human evidence trail logged to:
- `llm_runs` namespace for execution history
- `llm_costs` namespace for cost tracking

### MCP Tool Integration

Available as MCP tool for agent orchestration:
```elixir
MCP.Tools.execute("local_llm_chat", %{
  profile: "code_generation",
  prompt: "Your prompt"
})
```

## Troubleshooting

### Ollama Not Available

```bash
# Check if Ollama is running
ollama list

# Start Ollama
ollama serve

# Pull a model
ollama pull llama3.2
```

### LM Studio Not Available

1. Open LM Studio application
2. Load a model
3. Start local server (port 1234)

### Model Not Found

```bash
# List available models
/local-llm models

# Pull specific model (Ollama)
ollama pull llama3.1:70b
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

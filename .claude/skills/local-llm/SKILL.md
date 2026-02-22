---
name: local-llm
description: Execute LLM requests using local providers (Ollama, LM Studio) with zero API cost and full observability.
---

# /local-llm - Local LLM Provider Command

Execute LLM requests using local providers (Ollama, LM Studio) with zero API cost and full observability.

## Synopsis

```
/local-llm <action> [options] [prompt]
```

## Actions

| Action | Description |
|--------|-------------|
| `status` | Check provider availability |
| `chat` | Execute chat completion |
| `stream` | Stream chat response |
| `models` | List available models |
| `switch` | Switch active profile |
| `costs` | View cost report |
| `health` | Detailed health dashboard |

## Options

| Option | Description | Default |
|--------|-------------|---------|
| `--profile` | Provider profile to use | `default` |
| `--model` | Specific model override | Profile default |
| `--temperature` | Sampling temperature | 0.7 |
| `--max-tokens` | Maximum response tokens | 4096 |

## Profiles

| Profile | Description | Default Model | Cost |
|---------|-------------|---------------|------|
| `default` | Local-first with cloud fallback | llama3.2 | $0.00+ |
| `local_only` | Only local providers | llama3.2 | $0.00 |
| `code_generation` | Optimized for code | qwen2.5-coder:32b | $0.00+ |
| `reasoning` | Complex reasoning tasks | llama3.1:70b | $0.00+ |

## Examples

### Check Status
```
/local-llm status
```

Output:
```
✅ ollama: available (llama3.2, qwen2.5-coder:32b)
✅ lmstudio: available (mistral-7b)
❌ openrouter: no API key
```

### Chat
```
/local-llm chat "Explain the actor model in Elixir"
/local-llm chat --profile code_generation "Write a GenServer for rate limiting"
/local-llm chat --model llama3.1:70b "Analyze the trade-offs of this architecture"
```

### List Models
```
/local-llm models
/local-llm models --provider ollama
```

### Switch Profile
```
/local-llm switch code_generation
/local-llm switch local_only
```

### Cost Report
```
/local-llm costs
/local-llm costs --period today
/local-llm costs --period week
```

## Integration

### AIAD Integration

This command is part of the AIAD standard and integrates with:
- `.aiad/commands/local-llm.cmd.md` - Command specification
- `.aiad/agents/local-llm-coordinator.agent.md` - Coordinator agent

### IR/PVM Integration

All requests are wrapped in IR/PVM run envelopes providing:
- Unique run ID for tracing
- Duration and latency metrics
- Token usage tracking
- Cost calculation (zero for local)
- Blackboard evidence logging

### Workflow Integration

Use in workflows:
```yaml
steps:
  - name: generate_code
    type: llm_execution
    profile: code_generation
    prompt: "{{task_description}}"
```

## Architecture

```
/local-llm command
    → Provider Profiles (selection)
    → IR/PVM Executor (observability)
    → Provider Adapter (Ollama/LMStudio)
    → Response
    → Blackboard (logging)
```

## Troubleshooting

### Ollama Not Running
```bash
# Start Ollama
ollama serve

# Pull models
ollama pull llama3.2
ollama pull qwen2.5-coder:32b
```

### LM Studio Not Running
1. Launch LM Studio application
2. Load a model
3. Start local server (Settings → Server → Start)

### No Local Providers Available
The system will fall back to cloud providers if:
- Both Ollama and LM Studio are unavailable
- Cloud API keys are configured

To force local-only:
```
/local-llm switch local_only
```

## Cost Savings

Using local providers eliminates API costs:

| Provider | Typical Cost/1K tokens |
|----------|------------------------|
| Ollama | $0.00 |
| LM Studio | $0.00 |
| Claude (via OpenRouter) | $0.003-0.015 |
| GPT-4 (via OpenRouter) | $0.01-0.03 |

Run `/local-llm costs --period month` to see accumulated savings.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

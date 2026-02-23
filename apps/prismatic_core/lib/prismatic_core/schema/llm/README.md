# schema/llm/ - LLM Domain Schemas

Ecto schemas for LLM provider configuration, memory management, and prompt templating.

## Modules

| Module | Purpose |
|--------|---------|
| `agent.ex` | LLM agent configuration -- provider, model, system prompt, memory policy, temperature |
| `memory.ex` | Memory management schema -- short-term, long-term, vector, episodic memory with retention policies |
| `prompt.ex` | Prompt template schema -- parameterized prompts with variable interpolation and versioning |

## LLM Agent Schema

Configures an LLM-backed agent:

- Provider (`:openai`, `:anthropic`, `:ollama`)
- Model identifier (`gpt-4`, `claude-3`, `qwen3-coder`)
- System prompt and context window settings
- Memory policy (type, max memories, similarity threshold)
- Generation parameters (temperature, top_p, max_tokens)

## Memory Schema

Supports four memory types:

| Type | Description |
|------|-------------|
| `:short_term` | Recent context, session-scoped |
| `:long_term` | Persistent knowledge across sessions |
| `:vector` | Embedding-based semantic memory with similarity search |
| `:episodic` | Event-based memory with temporal ordering |

## Prompt Schema

Parameterized prompt templates:

- Template body with `{{variable}}` placeholders
- Variable type definitions and validation
- Version tracking for prompt evolution
- Usage statistics and performance metrics

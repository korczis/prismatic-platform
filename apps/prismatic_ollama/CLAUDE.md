# CLAUDE.md - Prismatic Ollama

**Version**: 0.1.0
**Status**: Active
**Created**: 2026-02-01

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Prismatic API](../prismatic_api/CLAUDE.md) | REST API gateway (auto-discovers this module) |
| [Prismatic Labs](../prismatic_labs/CLAUDE.md) | Sandboxed lab environments (ollama lab type) |

---

## Overview

`prismatic_ollama` is a standalone OTP application providing a unified Elixir facade for interacting with local Ollama AI models. It wraps the Ollama HTTP API behind a clean, fully typed interface with telemetry, configurable HTTP clients, and mock-based testing.

### Design Principles

| Principle | Description |
|-----------|-------------|
| **Facade Pattern** | Single `PrismaticOllama` module exposes all 10 public functions |
| **Behaviour-Based HTTP** | `PrismaticOllama.HttpClient` behaviour enables mock injection in tests |
| **Zero External State** | No GenServers, no ETS -- pure functional delegation to Ollama |
| **Full Introspection** | Every public function has `@spec` and `@doc` for API auto-discovery |
| **Telemetry Instrumented** | All operations emit `[:prismatic_ollama, ...]` telemetry events |

---

## Architecture

```
                        PrismaticOllama (facade)
                               |
          +--------------------+--------------------+
          |          |         |         |          |
        Chat     Models   Embeddings  Health    Executor
          |          |         |         |          |
          +----------+---------+---------+          |
                     |                              |
              HttpClient (behaviour)          Labs Integration
                     |
          +----------+----------+
          |                     |
   HttpClient.Default    HttpClient.Mock
     (Req-based)         (test doubles)
```

### Module Map

| Module | Responsibility |
|--------|---------------|
| `PrismaticOllama` | Public facade -- 10 functions with full `@spec` and `@doc` |
| `PrismaticOllama.Chat` | Chat completions and text generation |
| `PrismaticOllama.Embeddings` | Vector embedding generation |
| `PrismaticOllama.Models` | Model listing, inspection, pulling |
| `PrismaticOllama.Health` | Ollama server health and version checks |
| `PrismaticOllama.Executor` | PrismaticLabs sandbox executor (receive loop) |
| `PrismaticOllama.HttpClient` | Behaviour definition + client resolution |
| `PrismaticOllama.HttpClient.Default` | Production HTTP client (Req-based) |
| `PrismaticOllama.HttpClient.Mock` | Deterministic mock for tests and doctests |
| `PrismaticOllama.Telemetry` | Telemetry event emission and span helpers |
| `PrismaticOllama.Application` | OTP application supervisor |

---

## API Reference

All functions are exposed via the `PrismaticOllama` facade module.

### Chat and Generation

```elixir
# Chat completion (multi-turn supported)
{:ok, response} = PrismaticOllama.chat("Explain GenServer")
response.content  #=> "A GenServer is..."

# Chat with options
{:ok, response} = PrismaticOllama.chat("Hello", model: "llama3", system: "Be concise", temperature: 0.5)

# Text generation (non-chat)
{:ok, response} = PrismaticOllama.generate("Once upon a time")
response.text  #=> "Once upon a time, in a land..."
```

### Embeddings

```elixir
# Generate vector embedding
{:ok, embedding} = PrismaticOllama.embed("hello world")
length(embedding)  #=> 10 (mock) or 1024+ (real model)

# With specific model
{:ok, embedding} = PrismaticOllama.embed("hello", model: "nomic-embed-text")
```

### Model Management

```elixir
# List available models
{:ok, models} = PrismaticOllama.list_models()
Enum.map(models, & &1.name)  #=> ["qwen2.5-coder:7b", "llama3:8b"]

# Get model details
{:ok, info} = PrismaticOllama.model_info("qwen2.5-coder:7b")
info.modelfile  #=> "FROM qwen2.5-coder:7b"

# Pull a model
{:ok, result} = PrismaticOllama.pull_model("llama3:8b")
result.status  #=> "success"
```

### Health and Introspection

```elixir
# Health check
{:ok, health} = PrismaticOllama.health()
health.status  #=> :healthy

# Server version
{:ok, version} = PrismaticOllama.version()
version  #=> "0.5.4"

# Supported operations list
PrismaticOllama.supported_operations()
#=> [:chat, :generate, :embed, :list_models, :model_info, :pull_model, :health, :version]

# Default model
PrismaticOllama.default_model()
#=> "qwen2.5-coder:7b"
```

---

## Labs Integration

`prismatic_ollama` registers as an `:ollama` lab type in PrismaticLabs. The `PrismaticOllama.Executor` module implements the sandbox execution pattern.

### Executor Operations

| Operation | Input Fields | Delegates To |
|-----------|-------------|--------------|
| `"chat"` | `prompt`, `model`, `system`, `temperature` | `PrismaticOllama.chat/2` |
| `"generate"` | `prompt`, `model`, `temperature` | `PrismaticOllama.generate/2` |
| `"embed"` | `text`, `model` | `PrismaticOllama.embed/2` |
| `"list_models"` | _(none)_ | `PrismaticOllama.list_models/0` |
| `"health"` | _(none)_ | `PrismaticOllama.health/0` |

```elixir
# Direct executor usage (normally called by SandboxManager)
{:ok, result} = PrismaticOllama.Executor.execute(%{"operation" => "chat", "prompt" => "Hi"}, %{})
result["content"]  #=> "Hello! I'm a local AI assistant."
```

---

## API Auto-Discovery

Because `PrismaticOllama` is a top-level Prismatic facade module with `@moduledoc`, `@doc`, and `@spec` on all 10 public functions, PrismaticApi's Scanner automatically exposes it via REST.

### Auto-Discovered Endpoints

| HTTP | Path | Function | Description |
|------|------|----------|-------------|
| POST | `/api/v1/prismatic_ollama/chat` | `chat/2` | Chat completion |
| POST | `/api/v1/prismatic_ollama/generate` | `generate/2` | Text generation |
| POST | `/api/v1/prismatic_ollama/embed` | `embed/2` | Vector embedding |
| GET | `/api/v1/prismatic_ollama/list_models` | `list_models/0` | List models |
| GET | `/api/v1/prismatic_ollama/model_info` | `model_info/1` | Model details |
| POST | `/api/v1/prismatic_ollama/pull_model` | `pull_model/1` | Pull model |
| GET | `/api/v1/prismatic_ollama/health` | `health/0` | Health check |
| GET | `/api/v1/prismatic_ollama/version` | `version/0` | Server version |
| GET | `/api/v1/prismatic_ollama/supported_operations` | `supported_operations/0` | List operations |
| GET | `/api/v1/prismatic_ollama/default_model` | `default_model/0` | Default model |

---

## Configuration

### config/config.exs

```elixir
config :prismatic_ollama,
  base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
  default_model: System.get_env("OLLAMA_DEFAULT_MODEL", "qwen2.5-coder:7b"),
  embedding_model: "bge-m3",
  timeout_ms: 120_000
```

### config/test.exs

```elixir
config :prismatic_ollama,
  http_client: PrismaticOllama.HttpClient.Mock,
  base_url: "http://localhost:0",
  timeout_ms: 5_000
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama server URL |
| `OLLAMA_DEFAULT_MODEL` | `qwen2.5-coder:7b` | Default chat/generate model |

---

## Testing

### Running Tests

```bash
# All tests
mix test apps/prismatic_ollama/test/ --trace

# Unit tests only
mix test apps/prismatic_ollama/test/prismatic_ollama/ --trace

# Integration tests
mix test apps/prismatic_ollama/test/integration/ --trace

# Doctests only
mix test apps/prismatic_ollama/test/ --only doctest

# With coverage
mix test apps/prismatic_ollama/test/ --cover
```

### Test Architecture

| Layer | Files | Focus |
|-------|-------|-------|
| **Unit** | `test/prismatic_ollama/*_test.exs` | Individual module logic |
| **Integration** | `test/integration/labs_integration_test.exs` | Executor + Labs registration |
| **Integration** | `test/integration/api_discovery_test.exs` | Facade introspection criteria |
| **Doctests** | Inline in all `lib/` modules | Usage examples as executable tests |

### Mock Strategy

All tests use `PrismaticOllama.HttpClient.Mock` (configured in `config/test.exs`). The mock implements the `PrismaticOllama.HttpClient` behaviour with deterministic responses matching the Ollama API contract. No live Ollama server needed.

---

## Telemetry Events

```elixir
# Chat lifecycle
[:prismatic_ollama, :chat, :start]     # Chat initiated
[:prismatic_ollama, :chat, :stop]      # Chat completed
[:prismatic_ollama, :chat, :error]     # Chat failed

# Generate lifecycle
[:prismatic_ollama, :generate, :start]
[:prismatic_ollama, :generate, :stop]
[:prismatic_ollama, :generate, :error]

# Embed lifecycle
[:prismatic_ollama, :embed, :start]
[:prismatic_ollama, :embed, :stop]
[:prismatic_ollama, :embed, :error]

# Model operations
[:prismatic_ollama, :models, :list]    # Model listing

# Health
[:prismatic_ollama, :health, :check]   # Health check
```

---

## Tooling

### scripts/claude-bridge.js

Node.js bridge script for Claude Code integration with local Ollama models. Provides the runtime layer for `.claude-local` configuration.

### .claude-local

Local Claude configuration file that can point Claude Code at the Ollama instance for local model usage:

```bash
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_BASE_URL=http://localhost:11434
```

---

## Dependencies

```elixir
{:jason, "~> 1.4"},        # JSON encoding/decoding
{:req, "~> 0.5"},          # HTTP client (production)
{:telemetry, "~> 1.2"},    # Instrumentation
{:bypass, "~> 2.1"},       # HTTP mocking (test only)
{:excoveralls, "~> 0.18"}  # Coverage (test only)
```

---

## Application Structure

```
apps/prismatic_ollama/
|-- lib/
|   |-- prismatic_ollama/
|   |   |-- application.ex          # OTP Application (empty supervisor)
|   |   |-- chat.ex                 # Chat + generate operations
|   |   |-- embeddings.ex           # Vector embedding operations
|   |   |-- models.ex               # Model list/info/pull
|   |   |-- health.ex               # Health and version checks
|   |   |-- executor.ex             # Labs sandbox executor
|   |   |-- http_client.ex          # HttpClient behaviour
|   |   |-- http_client/
|   |   |   `-- default.ex          # Req-based production client
|   |   `-- telemetry.ex            # Telemetry event helpers
|   `-- prismatic_ollama.ex         # Public facade (10 functions)
|-- test/
|   |-- prismatic_ollama/
|   |   |-- chat_test.exs
|   |   |-- embeddings_test.exs
|   |   |-- models_test.exs
|   |   |-- health_test.exs
|   |   |-- executor_test.exs
|   |   |-- http_client_test.exs
|   |   `-- telemetry_test.exs
|   |-- integration/
|   |   |-- labs_integration_test.exs
|   |   `-- api_discovery_test.exs
|   |-- support/
|   |   `-- mock_http_client.ex
|   |-- prismatic_ollama_test.exs
|   `-- test_helper.exs
`-- mix.exs
```

---

*Built with precision. Local AI, production-grade interface.*
*Version 0.1.0 | 2026-02-01*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

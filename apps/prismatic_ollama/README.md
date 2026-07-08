# Prismatic Ollama — Lokální AI modely (`prismatic_ollama`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace je sjednocená Elixir fasáda pro lokální Ollama AI modely. Wrapuje Ollama HTTP API za clean, fully typed rozhraním s telemetry, configurable HTTP clients a mock-based testing. Umožňuje on-prem AI inference pro privacy-sensitive use cases, kde nelze posílat data k cloud LLM providerům.

V praxi: aplikace běží jako standalone OTP module bez vlastního state (no GenServers, no ETS — pure functional delegation k Ollama). Public API přes `PrismaticOllama` facade exponuje 10 funkcí: chat, generate, embed, list_models, model_info, pull_model, health, version, supported_operations, default_model. Auto-discovered přes PrismaticAPI Scanner — všechny endpoints automaticky exposed jako REST `/api/v1/prismatic_ollama/*`.

Klíčové features: behaviour-based HTTP client (production Req-based + Mock pro tests), telemetry instrumentation (chat/generate/embed lifecycle events), PrismaticLabs sandbox integration (lab type `:ollama`). Default model qwen2.5-coder:7b, configurable přes ENV. Cross-pillar s prismatic_api (auto-discovery), prismatic_labs (sandbox executor), prismatic_telemetry (events).

> Unified Elixir facade for local Ollama AI models with behaviour-based HTTP clients, telemetry instrumentation, and Labs sandbox integration.

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-active-green.svg)](https://gitlab.com/korczis/prismatic-platform)
[![Domain](https://img.shields.io/badge/Domain-ai-blue.svg)](https://gitlab.com/korczis/prismatic-platform)

## Overview

`prismatic_ollama` is a standalone OTP application providing a clean, fully typed interface to local Ollama AI models. It wraps the Ollama HTTP API behind a facade pattern with 10 public functions, all introspectable by the Prismatic API auto-discovery system.

**Key capabilities:**

- Chat completions, text generation, and vector embedding via local Ollama models
- Model management -- listing, inspection, and pulling
- Health monitoring and version checking
- Labs sandbox integration for isolated AI execution environments
- Behaviour-based HTTP client enabling deterministic mock testing

**Design principles:**

- Single `PrismaticOllama` facade module exposes all 10 public functions
- `PrismaticOllama.HttpClient` behaviour enables mock injection in tests
- Zero external state -- no GenServers, no ETS, pure functional delegation
- Full `@spec` and `@doc` coverage for API auto-discovery
- All operations emit `[:prismatic_ollama, ...]` telemetry events

---

## Quick Start

```elixir
# Chat completion
{:ok, response} = PrismaticOllama.chat("Explain GenServer")
response.content  #=> "A GenServer is..."

# Chat with options
{:ok, response} = PrismaticOllama.chat("Hello",
  model: "llama3",
  system: "Be concise",
  temperature: 0.5
)

# Generate vector embedding
{:ok, embedding} = PrismaticOllama.embed("hello world")

# List available models
{:ok, models} = PrismaticOllama.list_models()

# Health check
{:ok, health} = PrismaticOllama.health()
health.status  #=> :healthy
```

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

### Key Modules

| Module | Responsibility |
|--------|---------------|
| `PrismaticOllama` | Public facade -- 10 functions with full `@spec` and `@doc` |
| `PrismaticOllama.Chat` | Chat completions and text generation |
| `PrismaticOllama.Embeddings` | Vector embedding generation |
| `PrismaticOllama.Models` | Model listing, inspection, pulling |
| `PrismaticOllama.Health` | Server health and version checks |
| `PrismaticOllama.Executor` | PrismaticLabs sandbox executor |
| `PrismaticOllama.HttpClient` | Behaviour definition + client resolution |
| `PrismaticOllama.HttpClient.Default` | Production HTTP client (Req-based) |
| `PrismaticOllama.HttpClient.Mock` | Deterministic mock for tests |
| `PrismaticOllama.Telemetry` | Telemetry event emission and span helpers |

### Auto-Discovered REST Endpoints

Because the facade has full `@spec`/`@doc` coverage, `PrismaticApi` automatically exposes:

| HTTP | Path | Function |
|------|------|----------|
| POST | `/api/v1/prismatic_ollama/chat` | `chat/2` |
| POST | `/api/v1/prismatic_ollama/generate` | `generate/2` |
| POST | `/api/v1/prismatic_ollama/embed` | `embed/2` |
| GET | `/api/v1/prismatic_ollama/list_models` | `list_models/0` |
| GET | `/api/v1/prismatic_ollama/model_info` | `model_info/1` |
| POST | `/api/v1/prismatic_ollama/pull_model` | `pull_model/1` |
| GET | `/api/v1/prismatic_ollama/health` | `health/0` |
| GET | `/api/v1/prismatic_ollama/version` | `version/0` |
| GET | `/api/v1/prismatic_ollama/supported_operations` | `supported_operations/0` |
| GET | `/api/v1/prismatic_ollama/default_model` | `default_model/0` |

---

## Configuration

```elixir
# config/config.exs
config :prismatic_ollama,
  base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
  default_model: System.get_env("OLLAMA_DEFAULT_MODEL", "qwen2.5-coder:7b"),
  embedding_model: "bge-m3",
  timeout_ms: 120_000

# config/test.exs
config :prismatic_ollama,
  http_client: PrismaticOllama.HttpClient.Mock,
  base_url: "http://localhost:0",
  timeout_ms: 5_000
```

| Variable | Default | Description |
|----------|---------|-------------|
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama server URL |
| `OLLAMA_DEFAULT_MODEL` | `qwen2.5-coder:7b` | Default chat/generate model |

---

## API Reference

### Chat and Generation

```elixir
{:ok, response} = PrismaticOllama.chat("Explain GenServer")
{:ok, response} = PrismaticOllama.chat("Hello", model: "llama3", temperature: 0.5)
{:ok, response} = PrismaticOllama.generate("Once upon a time")
```

### Embeddings

```elixir
{:ok, embedding} = PrismaticOllama.embed("hello world")
{:ok, embedding} = PrismaticOllama.embed("hello", model: "nomic-embed-text")
```

### Model Management

```elixir
{:ok, models} = PrismaticOllama.list_models()
{:ok, info} = PrismaticOllama.model_info("qwen2.5-coder:7b")
{:ok, result} = PrismaticOllama.pull_model("llama3:8b")
```

### Health and Introspection

```elixir
{:ok, health} = PrismaticOllama.health()
{:ok, version} = PrismaticOllama.version()
PrismaticOllama.supported_operations()  #=> [:chat, :generate, :embed, ...]
PrismaticOllama.default_model()         #=> "qwen2.5-coder:7b"
```

### Labs Executor

```elixir
# Normally called by SandboxManager
{:ok, result} = PrismaticOllama.Executor.execute(
  %{"operation" => "chat", "prompt" => "Hi"},
  %{}
)
```

---

## Telemetry Events

```elixir
[:prismatic_ollama, :chat, :start | :stop | :error]
[:prismatic_ollama, :generate, :start | :stop | :error]
[:prismatic_ollama, :embed, :start | :stop | :error]
[:prismatic_ollama, :models, :list]
[:prismatic_ollama, :health, :check]
```

---

## Testing

```bash
# All tests
mix test apps/prismatic_ollama/test/ --trace

# Unit tests only
mix test apps/prismatic_ollama/test/prismatic_ollama/ --trace

# Integration tests (Labs, API discovery)
mix test apps/prismatic_ollama/test/integration/ --trace

# With coverage
mix test apps/prismatic_ollama/test/ --cover
```

All tests use `PrismaticOllama.HttpClient.Mock` -- no live Ollama server needed. The mock implements the `HttpClient` behaviour with deterministic responses matching the Ollama API contract.

---

## Dependencies

| Dependency | Purpose |
|-----------|---------|
| `jason` | JSON encoding/decoding |
| `req` | HTTP client (production) |
| `telemetry` | Instrumentation |
| `bypass` | HTTP mocking (test only) |

---

## Cross-References

- [Full Documentation](CLAUDE.md)
- [Prismatic API](../prismatic_api/README.md) -- Auto-discovers this module's endpoints
- [Prismatic Labs](../prismatic_labs/README.md) -- Sandbox executor integration
- [Prismatic Core](../prismatic_core/README.md) -- Shared platform foundation
- [Back to Apps Overview](../README.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout

## Related Applications

### Used By

Apps that depend on this one:

- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_labs`](../prismatic_labs/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticOllama`
- `PrismaticOllama.Application`
- `PrismaticOllama.Chat`
- `PrismaticOllama.Embeddings`
- `PrismaticOllama.Executor`
- `PrismaticOllama.FailoverManager`
- `PrismaticOllama.Health`
- `PrismaticOllama.HttpClient`
- `PrismaticOllama.HttpClient.Default`
- `PrismaticOllama.IntelligentSelector`
- `PrismaticOllama.Models`
- `PrismaticOllama.PerformanceOptimizer`
- `PrismaticOllama.Telemetry`
<!-- /RDME:MODULE-INDEX -->

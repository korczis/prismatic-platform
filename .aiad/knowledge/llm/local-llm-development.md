# Local LLM Development Guide

**Version**: 1.0.0
**Created**: 2025-12-14
**Status**: Production Ready
**Purpose**: Vývoj bez Anthropic kreditů pomocí LM Studio

## Přehled

Prismatic Platform má plnou podporu pro lokální LLM inference přes:
- **LM Studio** (doporučeno) - Port 1234
- **Ollama** - Port 11434
- **llama.cpp** - Port 8080

## Quick Start: LM Studio

### 1. Instalace

```bash
# macOS
brew install --cask lm-studio

# Nebo stáhni z https://lmstudio.ai/
```

### 2. Spuštění serveru

1. Otevři LM Studio
2. Stáhni model (doporučeno: `llama-3.1-8b-instruct` nebo `mistral-7b-instruct`)
3. Klikni na **"Local Server"** tab
4. Klikni **"Start Server"** (default port: 1234)

### 3. Ověření

```bash
# Zkontroluj, že server běží
curl http://localhost:1234/v1/models

# Očekávaná odpověď:
# {"data": [{"id": "model-name", ...}]}
```

### 4. Použití v Prismatic

```elixir
# Gateway automaticky detekuje LM Studio
alias PrismaticWeb.LLM.Gateway

# Získej dostupné modely
{:ok, models} = Gateway.get_models(:lmstudio)

# Proveď inference
{:ok, response} = Gateway.execute_request(:lmstudio, %{
  prompt: "Explain Elixir GenServer in 3 sentences.",
  model: "llama-3.1-8b-instruct"
})
```

## Doporučené modely

### Pro běžný vývoj (8-16GB RAM)

| Model | Velikost | Kvalita | Rychlost |
|-------|----------|---------|----------|
| `llama-3.1-8b-instruct` | 8B | Výborná | Rychlý |
| `mistral-7b-instruct-v0.2` | 7B | Velmi dobrá | Velmi rychlý |
| `codellama-13b-instruct` | 13B | Výborná pro kód | Střední |

### Pro kódování

| Model | Velikost | Specialita |
|-------|----------|------------|
| `codellama-34b-instruct` | 34B | Nejlepší pro kód |
| `codellama-13b-instruct` | 13B | Balanced |
| `deepseek-coder-6.7b-instruct` | 6.7B | Rychlý pro kód |

### Pro rychlé prototypování (4-8GB RAM)

| Model | Velikost | Poznámka |
|-------|----------|----------|
| `phi-3-mini-128k-instruct` | 3.8B | Překvapivě kvalitní |
| `tinyllama-1.1b` | 1.1B | Ultra rychlý |

## Konfigurace

### Environment Variables

```bash
# .envrc.local
export LM_STUDIO_ENDPOINT="http://localhost:1234"
export LM_STUDIO_MODEL="llama-3.1-8b-instruct"
export LM_STUDIO_TIMEOUT="120000"
```

### Application Config

```elixir
# config/dev.exs
config :prismatic_web, PrismaticWeb.LLM.Gateway,
  health_check_interval_ms: 30_000,
  health_cache_ttl_ms: 5_000

config :prismatic_ir_pvm, :llm,
  lm_studio_endpoint: "http://localhost:1234/v1/chat/completions",
  lm_studio_model: "llama-3.1-8b-instruct",
  lm_studio_timeout: 120_000
```

## API Reference

### PrismaticWeb.LLM.Gateway

```elixir
# Získej dostupné runtimes
Gateway.get_available_runtimes()
# => [:ollama, :llamacpp, :lmstudio]

# Health check
Gateway.get_health_status(:lmstudio)
# => %{status: :healthy, latency_ms: 45, ...}

# Všechny health statusy
Gateway.get_all_health_status()
# => %{ollama: %{...}, llamacpp: %{...}, lmstudio: %{...}}

# Auto-select zdravý runtime
Gateway.execute_request(:auto, %{prompt: "Hello"})
# => Vybere první zdravý runtime

# Streaming
Gateway.stream_request(request, :lmstudio, fn chunk ->
  IO.write(chunk.content)
end)
```

### LLM.LMStudioClient (IR/PVM)

```elixir
alias LLM.LMStudioClient

# Test připojení
LMStudioClient.test_connection()
# => :ok | {:error, "...troubleshooting info..."}

# Seznam modelů
{:ok, models} = LMStudioClient.list_models()

# Aktuální model
{:ok, model_name} = LMStudioClient.current_model()

# Generování
{:ok, response} = LMStudioClient.generate("What is Elixir?")

# S parametry
{:ok, response} = LMStudioClient.generate(prompt,
  model: "codellama-13b-instruct",
  temperature: 0.7,
  max_tokens: 2048
)
```

## Fallback priorita

Gateway používá automatický fallback:

```
1. Ollama (port 11434) - Pokud běží
2. LM Studio (port 1234) - Pokud běží
3. llama.cpp (port 8080) - Pokud běží
4. Error - Žádný runtime není dostupný
```

Pro `:auto` režim Gateway vybere **první zdravý runtime**.

## Troubleshooting

### LM Studio neodpovídá

```bash
# Zkontroluj port
lsof -i :1234

# Zkontroluj proces
ps aux | grep -i lmstudio

# Testuj endpoint
curl -v http://localhost:1234/v1/models
```

### Pomalé inference

1. Použij menší model (7B místo 13B)
2. Sniž `max_tokens`
3. Zvyš GPU layers v LM Studio settings
4. Zkontroluj RAM/swap využití

### Model nenalezen

```elixir
# Zjisti aktuálně načtený model
LMStudioClient.list_models()

# Použij přesné ID modelu z výstupu
```

### Connection refused

```bash
# 1. Spusť LM Studio
# 2. Klikni "Local Server" tab
# 3. Klikni "Start Server"
# 4. Počkej na "Server started" zprávu
```

## Integrace s Claude Code

Když nemáš Anthropic kredity:

1. Spusť LM Studio s dobrým modelem (llama-3.1-8b+)
2. Použij Gateway pro inference v aplikaci
3. Pro Claude Code samotný - potřebuješ kredity (Claude Code = cloud služba)

## Porovnání kvalita vs. cloud

| Model | Kvalita vs GPT-4 | Kvalita vs Claude Sonnet |
|-------|------------------|--------------------------|
| 70B+ modely | ~85-90% | ~80-85% |
| 30B modely | ~70-75% | ~65-70% |
| 7-13B modely | ~55-65% | ~50-60% |
| <7B modely | ~40-50% | ~35-45% |

## Hardware požadavky

| Model Size | RAM | VRAM (GPU) | Apple Silicon |
|------------|-----|------------|---------------|
| 1-3B | 4GB | 2GB | M1/M2 Air OK |
| 7B | 8GB | 6GB | M1/M2 Pro OK |
| 13B | 16GB | 10GB | M1/M2 Pro 16GB+ |
| 30B+ | 32GB | 24GB | M1/M2 Max 32GB+ |
| 70B+ | 64GB | 48GB | M2 Ultra |

## Příklady použití

### Generování kódu

```elixir
{:ok, code} = LMStudioClient.generate("""
Write an Elixir GenServer that manages a simple counter with increment, decrement, and get_count operations.
Include @moduledoc, @doc, and typespecs.
""", model: "codellama-13b-instruct")
```

### UI komponenty s Flowbite

```elixir
{:ok, component} = Gateway.generate_flowbite_component(
  "Create a responsive navbar with dropdown menu",
  :lmstudio,
  model: "llama-3.1-8b-instruct"
)
```

### Streaming pro chat

```elixir
Gateway.stream_request(
  %{model: "llama-3.1-8b-instruct", prompt: "Explain OTP supervision trees"},
  :lmstudio,
  fn
    %{type: :content, content: text} -> IO.write(text)
    %{type: :done} -> IO.puts("\n[DONE]")
    %{type: :error, content: error} -> IO.puts("\n[ERROR] #{error}")
  end
)
```

## Další kroky

1. Stáhni a nainstaluj LM Studio
2. Stáhni `llama-3.1-8b-instruct` model
3. Spusť local server
4. Otestuj: `curl http://localhost:1234/v1/models`
5. Spusť aplikaci: `mix phx.server`
6. Použij Gateway pro inference

---

**Poznámka**: Pro Claude Code CLI samotný potřebuješ Anthropic kredity. Tato dokumentace pokrývá použití lokálních LLM v rámci Prismatic aplikace.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

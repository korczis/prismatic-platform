+++
title = "Local AI (Ollama)"
weight = 3
[extra]
icon = "cpu"
color = "purple"
description = "Air-gapped LLM inference with qwen3-coder, deepseek"
+++

## Overview

Prismatic integrates with Ollama for local, air-gapped LLM inference. This enables AI-powered features without sending data to external APIs - critical for security-sensitive intelligence operations.

## Supported Models

| Model | Parameters | Response Time | Use Case |
|-------|------------|---------------|----------|
| **qwen3-coder** | 7B | <3s | Code generation, analysis |
| **gpt-oss:20b** | 20B | <5s | Complex reasoning |
| **deepseek-coder** | 6.7B | <3s | Code completion |
| **llama3.2** | 8B | <4s | General purpose |
| **mistral** | 7B | <3s | Fast inference |

## Architecture

```
Prismatic Application
        ↓
  Ollama Coordinator Agent
        ↓
  ┌─────────────────────────────┐
  │     Ollama Server           │
  │  (localhost:11434)          │
  │                             │
  │  ┌─────────┐ ┌─────────┐   │
  │  │ qwen3   │ │deepseek │   │
  │  │ coder   │ │ coder   │   │
  │  └─────────┘ └─────────┘   │
  │                             │
  │  ┌─────────┐ ┌─────────┐   │
  │  │ gpt-oss │ │ mistral │   │
  │  │  :20b   │ │         │   │
  │  └─────────┘ └─────────┘   │
  └─────────────────────────────┘
```

## Configuration

### Environment Variables

```bash
# Point Claude Code to local Ollama
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_BASE_URL=http://localhost:11434

# Use with Claude Code CLI
claude --model qwen3-coder "Generate REST API endpoint"
```

### Elixir Integration

```elixir
defmodule Prismatic.AI.Ollama do
  @moduledoc """
  Ollama LLM integration for local inference.
  """

  @base_url "http://localhost:11434"

  def generate(prompt, opts \\ []) do
    model = Keyword.get(opts, :model, "qwen3-coder")

    {:ok, response} =
      Req.post("#{@base_url}/api/generate", json: %{
        model: model,
        prompt: prompt,
        stream: false
      })

    {:ok, response.body["response"]}
  end

  def chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, "qwen3-coder")

    {:ok, response} =
      Req.post("#{@base_url}/api/chat", json: %{
        model: model,
        messages: messages,
        stream: false
      })

    {:ok, response.body["message"]["content"]}
  end
end
```

## Use Cases

### Code Analysis

```elixir
# Analyze code for security issues
{:ok, analysis} = Prismatic.AI.Ollama.generate("""
Analyze this Elixir code for security vulnerabilities:

```elixir
def authenticate(conn, params) do
  user = Repo.get_by(User, email: params["email"])
  if user && Bcrypt.verify_pass(params["password"], user.password_hash) do
    {:ok, user}
  else
    {:error, :invalid_credentials}
  end
end
```
""", model: "qwen3-coder")
```

### Document Processing

```elixir
# Extract entities from document
{:ok, entities} = Prismatic.AI.Ollama.generate("""
Extract all company names, person names, and dates from this text:

#{document_text}

Return as JSON with keys: companies, people, dates
""", model: "gpt-oss:20b")
```

### Query Generation

```elixir
# Generate Cypher query from natural language
{:ok, cypher} = Prismatic.AI.Ollama.generate("""
Generate a KuzuDB Cypher query for:
"Find all companies owned by Jan Novák through any ownership chain"

Schema:
- Nodes: Company(ico, name), Person(name, birth_date)
- Relationships: OWNS(percentage), DIRECTOR(since, until)
""", model: "deepseek-coder")
```

## Performance

### Resource Requirements

| Model | VRAM | RAM | Disk |
|-------|------|-----|------|
| qwen3-coder (7B) | 4GB | 8GB | 4GB |
| deepseek-coder (6.7B) | 4GB | 8GB | 4GB |
| gpt-oss:20b | 12GB | 16GB | 12GB |
| llama3.2 (8B) | 5GB | 10GB | 5GB |

### Optimization

```elixir
# Connection pooling for Ollama requests
defmodule Prismatic.AI.Pool do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    children = [
      {Finch, name: OllamaFinch, pools: %{
        default: [size: 10, count: 2]
      }}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

## Cloud Fallback

Auto-fallback to cloud API when local Ollama is unavailable:

```elixir
def generate_with_fallback(prompt, opts \\ []) do
  case Prismatic.AI.Ollama.generate(prompt, opts) do
    {:ok, response} ->
      {:ok, response, :local}

    {:error, :connection_refused} ->
      # Fallback to Anthropic API
      Logger.warning("Ollama unavailable, falling back to cloud")
      {:ok, response} = Prismatic.AI.Anthropic.generate(prompt, opts)
      {:ok, response, :cloud}
  end
end
```

## Commands

| Command | Description |
|---------|-------------|
| `/ollama status` | Check Ollama server status |
| `/ollama models` | List available models |
| `/ollama install <model>` | Install new model |
| `/ollama config` | Show configuration |
| `/ollama test` | Run inference test |
| `/ollama optimize` | Optimize model loading |

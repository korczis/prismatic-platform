+++
title = "OpenAI"
weight = 43
[extra]
category = "ai-ml"
description = "GPT model integration for natural language processing, embeddings, and classification tasks"
url = "https://openai.com"
version = "GPT-4+"
icon = "openai"
color = "green"
+++

## Overview

OpenAI's GPT models serve as an alternative cloud AI provider in the Prismatic Platform, complementing the primary [Claude](@/technologies/claude.md) integration and local [Ollama](@/technologies/ollama.md) [inference](@/glossary/inference.md). The platform uses OpenAI primarily for [embedding](@/glossary/embedding.md) generation (text-embedding-3), classification tasks, and as a fallback provider when specialized model capabilities are needed.

The Prismatic Platform's multi-provider AI architecture ensures resilience -- if one provider is unavailable, the system automatically routes to alternatives. OpenAI's embedding models are particularly valuable for the platform's semantic search capabilities, generating vector representations of intelligence documents, agent descriptions, and security findings for similarity-based retrieval via [Meilisearch](@/technologies/meilisearch.md).

OpenAI integration follows the same provider abstraction used for Claude and Ollama, allowing seamless switching between providers based on task requirements, cost optimization, and availability. The `PrismaticClaude.Providers` module defines a common [behaviour](@/glossary/behaviour.md) that all providers implement, making the AI layer genuinely provider-agnostic at the application level.

## Key Features

- **GPT-4 Turbo**: Advanced reasoning and code generation for complex analysis tasks
- **Embeddings**: text-embedding-3-small and text-embedding-3-large for vector representations of platform data
- **Function Calling**: Structured output through tool definitions, enabling agents to invoke platform functions
- **JSON Mode**: Guaranteed valid JSON output for automated pipeline integrations
- **Streaming**: Token-by-token response streaming for real-time display in [LiveView](@/technologies/phoenix-liveview.md) interfaces
- **[Fine-Tuning](@/glossary/fine-tuning.md)**: Custom model training on platform-specific datasets for domain-specialized classification
- **Batch API**: Cost-efficient batch processing for large-scale document analysis

## Platform Integration

OpenAI provides embedding generation and fallback inference through the platform's unified provider abstraction.

```elixir
defmodule PrismaticClaude.Providers.OpenAI do
  @behaviour PrismaticClaude.Providers.Behaviour

  @base_url "https://api.openai.com/v1"

  @impl true
  def generate_embedding(text, opts \\ []) do
    model = Keyword.get(opts, :model, "text-embedding-3-small")
    headers = auth_headers()

    body = Jason.encode!(%{input: text, model: model})

    case HTTPoison.post("#{@base_url}/embeddings", body, headers) do
      {:ok, %{status_code: 200, body: body}} ->
        %{"data" => [%{"embedding" => embedding}]} = Jason.decode!(body)
        {:ok, embedding}

      {:ok, %{status_code: 429}} ->
        {:error, :rate_limited}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def complete(prompt, opts \\ []) do
    model = Keyword.get(opts, :model, "gpt-4-turbo")
    max_tokens = Keyword.get(opts, :max_tokens, 4096)

    body = Jason.encode!(%{
      model: model,
      messages: [%{role: "user", content: prompt}],
      max_tokens: max_tokens,
      response_format: %{type: "json_object"}
    })

    case HTTPoison.post("#{@base_url}/chat/completions", body, auth_headers()) do
      {:ok, %{status_code: 200, body: resp}} ->
        %{"choices" => [%{"message" => %{"content" => content}}]} = Jason.decode!(resp)
        {:ok, content}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp auth_headers do
    [
      {"Authorization", "Bearer #{api_key()}"},
      {"Content-Type", "application/json"}
    ]
  end

  defp api_key, do: Application.get_env(:prismatic_claude, :openai)[:api_key]
end
```

The provider abstraction enables automatic fallback routing. If OpenAI returns a rate limit or error, the coordinator routes to the next available provider transparently.

## Configuration

```elixir
# OpenAI provider configuration in config/runtime.exs
config :prismatic_claude, :openai,
  api_key: System.get_env("OPENAI_API_KEY"),
  model: "gpt-4-turbo",
  embedding_model: "text-embedding-3-small",
  max_tokens: 4096,
  timeout: 30_000,
  retry_count: 3
```

## Best Practices

- **Use embeddings for search** -- OpenAI's embedding models outperform keyword matching for semantic similarity across intelligence documents
- **Prefer JSON mode** for structured outputs that feed into automated pipelines, avoiding fragile parsing of free-text responses
- **Implement rate limit handling** with exponential backoff, as OpenAI's API enforces strict per-minute token limits
- **Cache embeddings aggressively** in [ETS](@/technologies/ets.md) or [Redis](@/technologies/redis.md) since the same text always produces the same embedding
- **Use the provider abstraction** -- never call OpenAI directly from application code; always go through `PrismaticClaude.Providers`

## Related Technologies

- [Claude](@/technologies/claude.md) - Primary AI provider for reasoning and code generation
- [Ollama](@/technologies/ollama.md) - Local AI inference for offline and low-latency operations
- [Meilisearch](@/technologies/meilisearch.md) - Search engine that consumes OpenAI-generated embeddings
- [ETS](@/technologies/ets.md) - In-memory cache for embedding vectors

## Related Apps

- [prismatic_claude](@/apps/prismatic-claude.md) - Multi-provider AI layer hosting the OpenAI adapter
- [prismatic_agents](@/apps/prismatic-agents.md) - Agent system that may route to OpenAI for specific tasks

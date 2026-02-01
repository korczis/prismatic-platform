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

OpenAI's GPT models serve as an alternative cloud AI provider in the Prismatic Platform, complementing the primary Claude integration and local Ollama inference. The platform uses OpenAI primarily for embedding generation (text-embedding-3), classification tasks, and as a fallback provider when specialized model capabilities are needed.

The Prismatic Platform's multi-provider AI architecture ensures resilience -- if one provider is unavailable, the system automatically routes to alternatives. OpenAI's embedding models are particularly valuable for the platform's semantic search capabilities, generating vector representations of intelligence documents, agent descriptions, and security findings for similarity-based retrieval.

OpenAI integration follows the same provider abstraction used for Claude and Ollama, allowing seamless switching between providers based on task requirements, cost optimization, and availability.

## Key Features

- **GPT-4 Turbo**: Advanced reasoning and code generation
- **Embeddings**: text-embedding-3-small/large for vector representations
- **Function Calling**: Structured output through tool definitions
- **JSON Mode**: Guaranteed valid JSON output for API integrations
- **Streaming**: Token-by-token response streaming for real-time display
- **Fine-Tuning**: Custom model training on platform-specific data

## Platform Integration

OpenAI provides embedding generation and fallback inference.

```elixir
defmodule PrismaticClaude.Providers.OpenAI do
  @base_url "https://api.openai.com/v1"

  def generate_embedding(text, model \\ "text-embedding-3-small") do
    headers = [
      {"Authorization", "Bearer #{api_key()}"},
      {"Content-Type", "application/json"}
    ]

    body = Jason.encode!(%{input: text, model: model})

    case HTTPoison.post("#{@base_url}/embeddings", body, headers) do
      {:ok, %{body: body}} ->
        %{"data" => [%{"embedding" => embedding}]} = Jason.decode!(body)
        {:ok, embedding}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

## Configuration

```elixir
config :prismatic_claude, :openai,
  api_key: System.get_env("OPENAI_API_KEY"),
  model: "gpt-4-turbo",
  embedding_model: "text-embedding-3-small",
  max_tokens: 4096
```

## Related Technologies

- [Claude](@/technologies/claude.md) - Primary AI provider
- [Ollama](@/technologies/ollama.md) - Local AI inference
- [Meilisearch](@/technologies/meilisearch.md) - Search with AI embeddings

## Related Apps

- [prismatic_claude](@/apps/prismatic-claude.md) - Multi-provider AI layer

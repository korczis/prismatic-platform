+++
title = "Ollama"
weight = 40
[extra]
category = "ai-ml"
description = "Local AI model runner for privacy-first inference with support for multiple open-source models"
url = "https://ollama.com"
version = "0.3+"
icon = "ollama"
color = "gray"
+++

## Overview

Ollama is the local AI [inference](@/glossary/inference.md) engine that enables the Prismatic Platform to run AI models entirely on-premises, ensuring complete data privacy and eliminating cloud API dependencies for routine AI operations. It provides a simple interface for downloading, running, and managing large language models on local hardware.

The Prismatic Platform integrates Ollama as a first-class AI provider, running models like qwen3-coder (7B), gpt-oss (20B), and deepseek-coder (6.7B) for code generation, analysis, and natural language processing tasks. Ollama's response times of under 3 seconds for 7B models and under 5 seconds for 20B models meet the platform's interactive usage requirements.

Ollama operates as the primary AI backend for development and testing, with automatic fallback to cloud providers (Claude, OpenAI) when higher capability is needed. This hybrid approach maximizes privacy while maintaining access to frontier model capabilities.

## Key Features

- **Local Execution**: Complete data privacy with no cloud dependencies
- **Model Library**: Access to Llama, Mistral, CodeLlama, Qwen, DeepSeek, and more
- **GPU Acceleration**: NVIDIA CUDA and Apple Metal support
- **[REST API](@/glossary/rest-api.md)**: Simple HTTP interface compatible with OpenAI API format
- **Model Management**: Pull, list, copy, and remove models
- **Concurrent Inference**: Multiple model serving and request queuing

## Platform Integration

Ollama serves as the default local AI provider for the platform.

```elixir
defmodule PrismaticClaude.OllamaProvider do
  @base_url "http://localhost:11434"

  def generate(model, prompt, opts \\ []) do
    body = %{
      model: model,
      prompt: prompt,
      stream: Keyword.get(opts, :stream, false),
      options: %{
        temperature: Keyword.get(opts, :temperature, 0.7),
        num_predict: Keyword.get(opts, :max_tokens, 2048)
      }
    }

    case HTTPoison.post("#{@base_url}/api/generate", Jason.encode!(body)) do
      {:ok, %{body: body}} -> {:ok, Jason.decode!(body)}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

## Configuration

```bash
# Ollama environment configuration
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_BASE_URL=http://localhost:11434

# Model management
ollama pull qwen3-coder
ollama pull deepseek-coder:6.7b
ollama list
```

## Related Technologies

- [Claude](@/technologies/claude.md) - Cloud AI provider (Anthropic)
- [OpenAI](@/technologies/openai.md) - Cloud AI provider (OpenAI)
- [Lean 4](@/technologies/lean4.md) - [Formal verification](@/glossary/formal-verification.md) integration

## Related Apps

- [prismatic_claude](@/apps/prismatic-claude.md) - AI integration layer
- [prismatic_agents](@/apps/prismatic-agents.md) - AI-powered agent operations

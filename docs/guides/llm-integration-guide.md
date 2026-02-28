# LLM Integration Guide

## Table of Contents

- [Overview](#overview)
- [Supported Backends](#supported-backends)
- [Getting Started](#getting-started)
- [Configuration](#configuration)
- [Usage Examples](#usage-examples)
- [Backend-Specific Features](#backend-specific-features)
- [Error Handling](#error-handling)
- [Performance Optimization](#performance-optimization)
- [Monitoring and Observability](#monitoring-and-observability)
- [Testing](#testing)
- [Mix Tasks](#mix-tasks)
- [Best Practices](#best-practices)
- [Troubleshooting](#troubleshooting)

## Overview

The Sig LLM integration provides a unified interface for interacting with multiple Large Language Model (LLM) backends. This system supports OpenAI, Anthropic Claude, Ollama (local models), LM Studio (local models), and a test backend for development purposes.

### Key Features

- **Multi-Backend Support**: Seamlessly switch between different LLM providers
- **Unified API**: Consistent interface across all backends
- **Circuit Breaker Pattern**: Fault tolerance and automatic recovery
- **Real-time Monitoring**: Health checks, performance metrics, and status monitoring  
- **Cost Tracking**: Token usage and cost estimation
- **Streaming Support**: Real-time response streaming where available
- **Local Model Support**: Run models locally with Ollama and LM Studio
- **Comprehensive Testing**: Built-in testing and benchmarking tools

### Architecture

```
┌─────────────────┐    ┌──────────────┐    ┌─────────────────┐
│   Frontend      │    │   LLM        │    │   Backends      │
│   Components    │────┤   Client     │────┤                 │
│                 │    │   (Unified)  │    │   - OpenAI      │
│ - DevLive       │    │              │    │   - Anthropic   │
│ - ChatLive      │    │              │    │   - Ollama      │
│ - LLMManagement │    │              │    │   - LM Studio   │
└─────────────────┘    └──────────────┘    │   - Test        │
                                           └─────────────────┘
```

## Supported Backends

### 1. OpenAI (`openai`)
- **Models**: GPT-4, GPT-4 Turbo, GPT-3.5 Turbo
- **Features**: Chat completions, function calling, streaming
- **Configuration**: API key required
- **Cost**: Pay-per-token pricing

### 2. Anthropic (`anthropic`)
- **Models**: Claude 3 (Opus, Sonnet, Haiku), Claude 2.1
- **Features**: Chat completions, tool use, vision (Claude 3), streaming
- **Configuration**: API key required
- **Cost**: Pay-per-token pricing

### 3. Ollama (`ollama`)
- **Models**: Local models (Llama 2, Mistral, CodeLlama, custom models)
- **Features**: Local inference, model management, streaming
- **Configuration**: Ollama server required (localhost:11434)
- **Cost**: Free (local compute)

### 4. LM Studio (`lm_studio`)
- **Models**: Local models compatible with LM Studio
- **Features**: Local inference, OpenAI-compatible API
- **Configuration**: LM Studio server required (localhost:1234)
- **Cost**: Free (local compute)

### 5. Test Backend (`test`)
- **Purpose**: Development and testing
- **Features**: Configurable responses, error simulation
- **Configuration**: No external dependencies
- **Cost**: Free

## Getting Started

### Prerequisites

1. **Elixir/Phoenix Application**: Ensure your application is set up
2. **API Keys**: Obtain keys for cloud providers (OpenAI, Anthropic)
3. **Local Servers**: Install Ollama or LM Studio for local models

### Basic Setup

1. **Configure Environment Variables**:

```bash
# .envrc or environment
export OPENAI_API_KEY="sk-your-openai-key"
export ANTHROPIC_API_KEY="sk-ant-your-anthropic-key"
export OLLAMA_BASE_URL="http://localhost:11434"
export LM_STUDIO_BASE_URL="http://localhost:1234"
```

2. **Start Local Servers** (optional):

```bash
# Start Ollama
ollama serve

# Start LM Studio
# Launch LM Studio GUI and start local server
```

3. **Test Connection**:

```bash
# Health check all backends
mix llm.health

# Test specific backend
mix llm.test --backend openai
```

## Configuration

### Application Configuration

Configure backends in your application:

```elixir
# config/config.exs
config :sig, Sig.LLM,
  default_backend: :test,
  backends: %{
    openai: %{
      api_key: System.get_env("OPENAI_API_KEY"),
      base_url: "https://api.openai.com/v1",
      timeout: 60_000,
      max_retries: 3
    },
    anthropic: %{
      api_key: System.get_env("ANTHROPIC_API_KEY"),
      base_url: "https://api.anthropic.com",
      timeout: 60_000,
      max_retries: 3
    },
    ollama: %{
      base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
      timeout: 120_000,
      max_retries: 2
    },
    lm_studio: %{
      base_url: System.get_env("LM_STUDIO_BASE_URL", "http://localhost:1234"),
      timeout: 60_000,
      max_retries: 3
    }
  }
```

### Runtime Configuration

Override configuration at runtime:

```elixir
# Use specific backend with custom settings
{:ok, response} = Sig.LLM.Client.generate(
  "Hello, world!",
  %{
    backend: :openai,
    model: "gpt-4",
    max_tokens: 100,
    temperature: 0.7,
    timeout: 30_000
  }
)
```

## Usage Examples

### Basic Text Generation

```elixir
# Simple generation with default backend
{:ok, response} = Sig.LLM.Client.generate("Explain quantum computing")

IO.puts(response.content)
# => "Quantum computing is a revolutionary approach to computation..."

# Check metadata
IO.inspect(response.metadata)
# => %{
#   backend: :test,
#   model: "test-model-v1",
#   tokens_used: 45,
#   cost_estimate: 0.0,
#   finish_reason: "stop"
# }
```

### Backend Selection

```elixir
# Use specific backend
{:ok, response} = Sig.LLM.Client.generate(
  "Write a haiku about coding",
  %{backend: :anthropic}
)

# Compare responses across backends
backends = [:openai, :anthropic, :test]
prompt = "What is the meaning of life?"

responses = 
  Enum.map(backends, fn backend ->
    case Sig.LLM.Client.generate(prompt, %{backend: backend}) do
      {:ok, response} -> {backend, response.content}
      {:error, reason} -> {backend, "Error: #{inspect(reason)}"}
    end
  end)
```

### Conversation Context

```elixir
# Multi-turn conversation
conversation = [
  %{role: "user", content: "Hello, I'm learning Elixir"},
  %{role: "assistant", content: "Great! Elixir is a wonderful language..."},
  %{role: "user", content: "Can you explain pattern matching?"}
]

{:ok, response} = Sig.LLM.Client.generate(
  "Continue the conversation about pattern matching",
  %{
    backend: :openai,
    conversation: conversation
  }
)
```

### Advanced Parameters

```elixir
# Fine-tuned generation
{:ok, response} = Sig.LLM.Client.generate(
  "Write a technical blog post",
  %{
    backend: :anthropic,
    model: "claude-3-sonnet-20240229",
    max_tokens: 1000,
    temperature: 0.7,
    top_p: 0.9,
    stop: ["---", "END"],
    timeout: 60_000
  }
)
```

### Function/Tool Calling

```elixir
# OpenAI Function Calling
tools = [
  %{
    "type" => "function",
    "function" => %{
      "name" => "get_weather",
      "description" => "Get weather information",
      "parameters" => %{
        "type" => "object",
        "properties" => %{
          "location" => %{"type" => "string"}
        }
      }
    }
  }
]

{:ok, response} = Sig.LLM.Client.generate(
  "What's the weather in Paris?",
  %{
    backend: :openai,
    tools: tools
  }
)

# Anthropic Tool Use
tools = [
  %{
    "name" => "get_weather",
    "description" => "Get weather information",
    "input_schema" => %{
      "type" => "object",
      "properties" => %{
        "location" => %{"type" => "string"}
      }
    }
  }
]

{:ok, response} = Sig.LLM.Client.generate(
  "Check the weather in Tokyo",
  %{
    backend: :anthropic,
    tools: tools
  }
)
```

## Backend-Specific Features

### OpenAI Features

```elixir
# Function calling with OpenAI
{:ok, response} = Sig.LLM.Client.generate(
  "Calculate 15% tip on $45.50",
  %{
    backend: :openai,
    model: "gpt-4",
    functions: [calculate_tip_function()],
    function_call: "auto"
  }
)

# Streaming responses
{:ok, stream} = Sig.LLM.Client.generate_stream(
  "Write a story",
  %{backend: :openai, model: "gpt-4"}
)

for chunk <- stream do
  IO.write(chunk.content)
end
```

### Anthropic Features

```elixir
# Claude 3 with vision
{:ok, response} = Sig.LLM.Client.generate(
  "Describe this image",
  %{
    backend: :anthropic,
    model: "claude-3-sonnet-20240229",
    messages: [
      %{
        role: "user",
        content: [
          %{type: "text", text: "What's in this image?"},
          %{type: "image", image_url: %{url: "data:image/jpeg;base64,..."}}
        ]
      }
    ]
  }
)

# Tool use with Claude
{:ok, response} = Sig.LLM.Client.generate(
  "Help me plan a trip",
  %{
    backend: :anthropic,
    tools: [travel_planning_tool()],
    model: "claude-3-opus-20240229"
  }
)
```

### Ollama Features

```elixir
# List local models
{:ok, models} = Sig.LLM.Client.list_models(:ollama)

# Use specific model
{:ok, response} = Sig.LLM.Client.generate(
  "Explain machine learning",
  %{
    backend: :ollama,
    model: "llama2:7b",
    num_predict: 200,
    temperature: 0.8
  }
)

# Streaming with Ollama
{:ok, stream} = Sig.LLM.Client.generate_stream(
  "Tell me a story",
  %{
    backend: :ollama,
    model: "mistral:7b",
    stream: true
  }
)
```

### LM Studio Features

```elixir
# OpenAI-compatible interface
{:ok, response} = Sig.LLM.Client.generate(
  "Code review this function",
  %{
    backend: :lm_studio,
    model: "local-model",
    temperature: 0.3,
    max_tokens: 500
  }
)

# Check loaded models
{:ok, models} = Sig.LLM.Client.list_models(:lm_studio)
```

## Error Handling

### Common Error Patterns

```elixir
case Sig.LLM.Client.generate("Hello", %{backend: :openai}) do
  {:ok, response} ->
    # Success case
    IO.puts(response.content)
    
  {:error, {:authentication_failed, reason}} ->
    # Invalid API key
    Logger.error("Authentication failed: #{reason}")
    
  {:error, {:rate_limited, reason}} ->
    # Rate limit exceeded
    Logger.warn("Rate limited: #{reason}")
    # Implement backoff strategy
    
  {:error, {:network_error, reason}} ->
    # Network/connectivity issues
    Logger.error("Network error: #{reason}")
    
  {:error, {:timeout, _}} ->
    # Request timeout
    Logger.warn("Request timed out")
    
  {:error, reason} ->
    # Other errors
    Logger.error("LLM error: #{inspect(reason)}")
end
```

### Circuit Breaker Status

```elixir
# Check circuit breaker status
case Sig.LLM.Client.circuit_breaker_state(:openai) do
  :closed -> 
    # Normal operation
    :ok
  :open -> 
    # Circuit breaker open, requests will fail fast
    Logger.warn("OpenAI circuit breaker is open")
  :half_open -> 
    # Testing if service is recovered
    Logger.info("OpenAI circuit breaker is half-open")
end

# Health check
case Sig.LLM.Client.health_check(:anthropic) do
  :ok -> 
    Logger.info("Anthropic backend is healthy")
  {:error, reason} -> 
    Logger.error("Anthropic health check failed: #{inspect(reason)}")
end
```

### Retry Logic

```elixir
defmodule MyApp.LLMClient do
  def generate_with_retry(prompt, context, max_retries \\ 3) do
    generate_with_retry(prompt, context, max_retries, 0)
  end
  
  defp generate_with_retry(prompt, context, max_retries, attempt) when attempt < max_retries do
    case Sig.LLM.Client.generate(prompt, context) do
      {:ok, response} -> 
        {:ok, response}
      
      {:error, {:rate_limited, _}} when attempt < max_retries - 1 ->
        # Exponential backoff
        delay = :math.pow(2, attempt) * 1000 |> round()
        :timer.sleep(delay)
        generate_with_retry(prompt, context, max_retries, attempt + 1)
      
      {:error, reason} -> 
        {:error, reason}
    end
  end
  
  defp generate_with_retry(_prompt, _context, _max_retries, _attempt) do
    {:error, :max_retries_exceeded}
  end
end
```

## Performance Optimization

### Backend Selection Strategy

```elixir
defmodule MyApp.BackendSelector do
  def select_optimal_backend(requirements) do
    cond do
      requirements.speed == :fastest -> :test
      requirements.cost == :lowest -> :ollama
      requirements.quality == :highest -> :anthropic
      requirements.functions_needed -> :openai
      true -> :openai
    end
  end
  
  def select_with_fallback(primary_backend) do
    case Sig.LLM.Client.health_check(primary_backend) do
      :ok -> primary_backend
      {:error, _} -> fallback_backend(primary_backend)
    end
  end
  
  defp fallback_backend(:openai), do: :anthropic
  defp fallback_backend(:anthropic), do: :openai
  defp fallback_backend(_), do: :test
end
```

### Caching Strategy

```elixir
defmodule MyApp.LLMCache do
  use GenServer
  
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def get_or_generate(prompt, context) do
    cache_key = generate_cache_key(prompt, context)
    
    case :ets.lookup(:llm_cache, cache_key) do
      [{^cache_key, response, timestamp}] ->
        if fresh?(timestamp) do
          {:ok, response}
        else
          generate_and_cache(prompt, context, cache_key)
        end
      [] ->
        generate_and_cache(prompt, context, cache_key)
    end
  end
  
  defp generate_and_cache(prompt, context, cache_key) do
    case Sig.LLM.Client.generate(prompt, context) do
      {:ok, response} ->
        :ets.insert(:llm_cache, {cache_key, response, System.monotonic_time()})
        {:ok, response}
      error ->
        error
    end
  end
  
  defp fresh?(timestamp) do
    System.monotonic_time() - timestamp < :timer.minutes(5)
  end
  
  defp generate_cache_key(prompt, context) do
    :crypto.hash(:sha256, :erlang.term_to_binary({prompt, context}))
    |> Base.encode16()
  end
end
```

### Async Processing

```elixir
defmodule MyApp.AsyncLLM do
  def generate_batch(prompts, context) do
    prompts
    |> Enum.map(fn prompt ->
      Task.async(fn ->
        Sig.LLM.Client.generate(prompt, context)
      end)
    end)
    |> Task.await_many(60_000)
  end
  
  def generate_with_timeout(prompt, context, timeout \\ 30_000) do
    task = Task.async(fn ->
      Sig.LLM.Client.generate(prompt, context)
    end)
    
    case Task.yield(task, timeout) do
      {:ok, result} -> result
      nil -> 
        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}
    end
  end
end
```

## Monitoring and Observability

### Health Monitoring

The system provides comprehensive health monitoring capabilities:

```elixir
# Real-time health dashboard
# Available at /llm route in your Phoenix application

# Programmatic health checks
backends = [:openai, :anthropic, :ollama, :lm_studio, :test]

health_status = Enum.map(backends, fn backend ->
  {backend, Sig.LLM.Client.health_check(backend)}
end)

# Circuit breaker monitoring
circuit_status = Enum.map(backends, fn backend ->
  {backend, Sig.LLM.Client.circuit_breaker_state(backend)}
end)
```

### Telemetry Integration

```elixir
# Attach telemetry handlers
:telemetry.attach_many(
  "llm-telemetry",
  [
    [:sig, :llm, :openai, :request, :start],
    [:sig, :llm, :openai, :request, :stop],
    [:sig, :llm, :openai, :request, :exception],
    [:sig, :llm, :anthropic, :request, :start],
    [:sig, :llm, :anthropic, :request, :stop],
    [:sig, :llm, :anthropic, :request, :exception]
  ],
  fn event, measurements, metadata, _config ->
    # Log or send to monitoring system
    Logger.info("LLM Event", 
      event: event, 
      duration: measurements[:duration],
      backend: metadata[:backend]
    )
  end,
  nil
)
```

### Metrics Collection

```elixir
defmodule MyApp.LLMMetrics do
  def collect_metrics do
    %{
      backends: collect_backend_metrics(),
      requests: collect_request_metrics(),
      costs: collect_cost_metrics(),
      errors: collect_error_metrics()
    }
  end
  
  defp collect_backend_metrics do
    [:openai, :anthropic, :ollama, :lm_studio, :test]
    |> Enum.map(fn backend ->
      {backend, %{
        health: Sig.LLM.Client.health_check(backend),
        circuit_breaker: Sig.LLM.Client.circuit_breaker_state(backend)
      }}
    end)
    |> Map.new()
  end
end
```

## Testing

### Unit Testing

```elixir
defmodule MyApp.LLMTest do
  use ExUnit.Case, async: true
  
  test "basic generation with test backend" do
    {:ok, response} = Sig.LLM.Client.generate(
      "Hello test",
      %{backend: :test}
    )
    
    assert response.content != ""
    assert response.backend == :test
    assert is_integer(response.metadata.tokens_used)
  end
  
  test "error handling" do
    {:error, reason} = Sig.LLM.Client.generate(
      "",
      %{backend: :test}
    )
    
    assert reason != nil
  end
end
```

### Integration Testing

```elixir
defmodule MyApp.LLMIntegrationTest do
  use ExUnit.Case
  
  @tag :integration
  test "OpenAI integration" do
    case Sig.LLM.Client.generate("Hello", %{backend: :openai}) do
      {:ok, response} ->
        assert String.length(response.content) > 0
        assert response.metadata.tokens_used > 0
        
      {:error, {:authentication_failed, _}} ->
        # Skip test if no API key configured
        :ok
        
      {:error, reason} ->
        flunk("Unexpected error: #{inspect(reason)}")
    end
  end
end
```

## Mix Tasks

The system provides comprehensive mix tasks for LLM management:

### Health Checks

```bash
# Check all backends
mix llm.health

# Check specific backend
mix llm.health --backend openai

# Verbose output with diagnostics
mix llm.health --verbose

# JSON output for automation
mix llm.health --json
```

### Testing

```bash
# Test all backends
mix llm.test

# Test specific backend
mix llm.test --backend anthropic

# Run integration tests
mix llm.test --suite integration

# Generate test report
mix llm.test --report json --output test_results.json
```

### Model Management

```bash
# List all models
mix llm.models

# List models for specific backend
mix llm.models --backend ollama

# Get model information
mix llm.models --info gpt-4

# Compare models
mix llm.models --compare

# Show capabilities matrix
mix llm.models --capabilities

# Cost analysis
mix llm.models --costs
```

### Benchmarking

```bash
# Basic performance benchmark
mix llm.benchmark

# Load testing
mix llm.benchmark --suite load --concurrent 20

# Cost analysis
mix llm.benchmark --suite cost

# Comprehensive benchmark
mix llm.benchmark --suite comprehensive --json --output benchmark.json
```

## Best Practices

### 1. Backend Selection

- **Development**: Use `test` backend for development
- **Production**: Choose based on requirements:
  - **Quality**: Anthropic Claude 3 Opus
  - **Speed**: OpenAI GPT-3.5 Turbo
  - **Cost**: Ollama (local)
  - **Privacy**: Ollama or LM Studio (local)

### 2. Error Handling

- Always handle errors gracefully
- Implement retry logic for transient failures
- Monitor circuit breaker status
- Have fallback backends configured

### 3. Performance

- Use appropriate timeouts
- Implement caching for repeated queries
- Consider async processing for batch operations
- Monitor and optimize token usage

### 4. Security

- Store API keys securely
- Use environment variables for configuration
- Implement rate limiting
- Log responsibly (avoid logging sensitive data)

### 5. Monitoring

- Set up health check monitoring
- Track usage and costs
- Monitor error rates
- Use telemetry for observability

## Troubleshooting

### Common Issues

1. **Authentication Failures**
   - Check API key configuration
   - Verify key permissions
   - Check key expiration

2. **Network Errors**
   - Verify internet connectivity
   - Check firewall settings
   - Confirm service URLs

3. **Local Server Issues**
   - Ensure Ollama/LM Studio is running
   - Check port availability
   - Verify model loading

4. **Performance Issues**
   - Monitor request times
   - Check circuit breaker status
   - Optimize prompt length
   - Consider backend alternatives

### Debug Mode

Enable debug logging:

```elixir
# config/dev.exs
config :logger, level: :debug

# Or set LOG_LEVEL environment variable
export LOG_LEVEL=debug
```

### Health Checks

Regular health monitoring:

```bash
# Quick health check
mix llm.health

# Detailed diagnostics
mix llm.health --verbose

# Test specific functionality
mix llm.test --backend problematic_backend
```

---

This guide provides comprehensive coverage of the LLM integration system. For additional information, see:

- [LLM Client Architecture ADR](../adrs/adr-0005-llm-client-architecture.md)
- [API Reference Documentation](../api/llm-client.md)
- [Mix Tasks Documentation](../mix-tasks/llm.md)
- [Backend Configuration Guide](../configuration/llm-backends.md)

For support or questions, please refer to the project's issue tracker or documentation repository.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

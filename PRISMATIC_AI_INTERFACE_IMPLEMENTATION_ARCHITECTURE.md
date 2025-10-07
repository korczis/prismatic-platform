
# Prismatic Platform AI Interface Implementation Architecture

**Document Version**: 1.0  
**Date**: October 7, 2025  
**Author**: Kilo Code (Architect Mode)  
**Status**: Technical Specification - Ready for Implementation

## Executive Summary

This document provides comprehensive technical specifications for implementing the missing AI interface components in the Prismatic Platform. Based on extensive analysis of existing architectural patterns, this specification enables completion of the platform's AI capabilities to production-ready status.

**Implementation Priority**: Critical Path Components
1. **LLM Hub Provider Integration** - Real provider adapters with streaming support
2. **Prompt IDE Execution Engine** - Complete execution orchestrator with SSE consumer
3. **Blackboard System Core Integration** - Frame management and Knowledge Source system
4. **Society Coordinator Complete Implementation** - Database schema and multi-agent coordination

**Estimated Timeline**: 3-4 months for complete production deployment

---

## 1. LLM Hub Provider Integration Architecture

### 1.1 Current State Analysis

**Existing Foundation**:
- ✅ [`LlmHubLive`](apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex) - Complete UI with streaming placeholders
- ✅ Database schema - [`llm_societies`](apps/prismatic_web/priv/repo/migrations/20250929000506_create_llm_tables_simple.exs:17), [`llm_agents`](apps/prismatic_web/priv/repo/migrations/20250929000506_create_llm_tables_simple.exs:31), [`llm_conversations`](apps/prismatic_web/priv/repo/migrations/20250929000506_create_llm_tables_simple.exs:52), [`llm_turns`](apps/prismatic_web/priv/repo/migrations/20250929000506_create_llm_tables_simple.exs:75), [`llm_costs`](apps/prismatic_web/priv/repo/migrations/20250929000506_create_llm_tables_simple.exs:90)
- ✅ [`LlmOptimizer`](apps/prismatic_kernel/lib/prismatic_kernel/ai_platform/llm_optimizer.ex) - Coordination service ready

**Missing Components**:
- ❌ Real LLM provider adapters (OpenAI, Anthropic, Ollama, LMStudio)
- ❌ Streaming response implementation
- ❌ Cost calculation with real provider pricing
- ❌ Memory management integration

### 1.2 Provider Adapter Architecture

#### 1.2.1 Core Provider Interface

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/providers/behaviour.ex
defmodule PrismaticWeb.LLM.Providers.Behaviour do
  @moduledoc """
  Unified behaviour for all LLM providers with streaming support.
  """

  @type provider_config :: %{
    api_key: String.t(),
    base_url: String.t() | nil,
    timeout: integer(),
    max_retries: integer()
  }

  @type message :: %{
    role: :system | :user | :assistant | :tool,
    content: String.t(),
    metadata: map()
  }

  @type chat_request :: %{
    messages: [message()],
    model: String.t(),
    temperature: float() | nil,
    max_tokens: integer() | nil,
    stream: boolean(),
    tools: [map()] | nil
  }

  @type usage :: %{
    input_tokens: integer(),
    output_tokens: integer(),
    total_tokens: integer()
  }

  @type chat_response :: %{
    content: String.t(),
    usage: usage(),
    model: String.t(),
    finish_reason: String.t(),
    metadata: map()
  }

  @type stream_chunk :: %{
    content: String.t(),
    delta: String.t(),
    finish_reason: String.t() | nil,
    usage: usage() | nil
  }

  @callback chat_completion(chat_request(), provider_config()) :: 
    {:ok, chat_response()} | {:error, term()}

  @callback stream_completion(chat_request(), provider_config(), pid()) :: 
    {:ok, reference()} | {:error, term()}

  @callback cancel_stream(reference()) :: :ok | {:error, term()}

  @callback get_models() :: {:ok, [String.t()]} | {:error, term()}

  @callback calculate_cost(usage(), String.t()) :: 
    {:ok, Decimal.t()} | {:error, term()}

  @callback validate_config(provider_config()) :: 
    :ok | {:error, String.t()}
end
```

#### 1.2.2 OpenAI Provider Implementation

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/providers/openai.ex
defmodule PrismaticWeb.LLM.Providers.OpenAI do
  @moduledoc """
  OpenAI provider implementation with streaming support.
  """
  
  @behaviour PrismaticWeb.LLM.Providers.Behaviour
  
  require Logger
  
  @base_url "https://api.openai.com/v1"
  @timeout 60_000
  @max_retries 3
  
  # Model pricing per 1K tokens (input/output)
  @model_pricing %{
    "gpt-4" => {0.03, 0.06},
    "gpt-4-turbo" => {0.01, 0.03},
    "gpt-3.5-turbo" => {0.0015, 0.002},
    "gpt-4o" => {0.005, 0.015},
    "gpt-4o-mini" => {0.00015, 0.0006}
  }

  @impl true
  def chat_completion(request, config) do
    with {:ok, body} <- build_request_body(request),
         {:ok, response} <- make_request("/chat/completions", body, config),
         {:ok, parsed} <- parse_response(response) do
      {:ok, parsed}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def stream_completion(request, config, consumer_pid) do
    with {:ok, body} <- build_request_body(Map.put(request, :stream, true)),
         {:ok, stream_ref} <- start_stream("/chat/completions", body, config, consumer_pid) do
      {:ok, stream_ref}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def cancel_stream(stream_ref) do
    case Process.alive?(stream_ref) do
      true -> 
        Process.exit(stream_ref, :cancelled)
        :ok
      false -> 
        {:error, :stream_not_found}
    end
  end

  @impl true
  def get_models do
    # Implementation to fetch available models
    models = Map.keys(@model_pricing)
    {:ok, models}
  end

  @impl true
  def calculate_cost(usage, model) do
    case Map.get(@model_pricing, model) do
      {input_price, output_price} ->
        input_cost = Decimal.mult(
          Decimal.div(Decimal.new(usage.input_tokens), 1000),
          Decimal.new(input_price)
        )
        output_cost = Decimal.mult(
          Decimal.div(Decimal.new(usage.output_tokens), 1000),
          Decimal.new(output_price)
        )
        total = Decimal.add(input_cost, output_cost)
        {:ok, total}
      nil ->
        {:error, "Unknown model: #{model}"}
    end
  end

  @impl true
  def validate_config(config) do
    cond do
      not Map.has_key?(config, :api_key) ->
        {:error, "API key is required"}
      String.length(config.api_key) < 10 ->
        {:error, "Invalid API key format"}
      true ->
        :ok
    end
  end

  # Private functions

  defp build_request_body(request) do
    body = %{
      model: request.model,
      messages: format_messages(request.messages),
      temperature: request.temperature || 0.7,
      max_tokens: request.max_tokens,
      stream: Map.get(request, :stream, false)
    }
    
    body = if request.tools, do: Map.put(body, :tools, request.tools), else: body
    
    {:ok, body}
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(msg.role),
        content: msg.content
      }
    end)
  end

  defp make_request(endpoint, body, config) do
    url = (config[:base_url] || @base_url) <> endpoint
    headers = [
      {"Authorization", "Bearer #{config.api_key}"},
      {"Content-Type", "application/json"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]
    
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}
      {:ok, %{status: status, body: error_body}} ->
        {:error, "HTTP #{status}: #{inspect(error_body)}"}
      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  defp start_stream(endpoint, body, config, consumer_pid) do
    url = (config[:base_url] || @base_url) <> endpoint
    headers = [
      {"Authorization", "Bearer #{config.api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "text/event-stream"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    stream_pid = spawn_link(fn ->
      stream_handler(url, body, headers, config, consumer_pid)
    end)

    {:ok, stream_pid}
  end

  defp stream_handler(url, body, headers, config, consumer_pid) do
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options, into: :self) do
      {:ok, %{status: 200}} ->
        handle_stream_chunks(consumer_pid)
      {:ok, %{status: status, body: error_body}} ->
        send(consumer_pid, {:stream_error, "HTTP #{status}: #{inspect(error_body)}"})
      {:error, reason} ->
        send(consumer_pid, {:stream_error, "Stream failed: #{inspect(reason)}"})
    end
  end

  defp handle_stream_chunks(consumer_pid) do
    receive do
      {:http, {_ref, :stream, chunk}} ->
        case parse_stream_chunk(chunk) do
          {:ok, parsed_chunk} ->
            send(consumer_pid, {:stream_chunk, parsed_chunk})
            handle_stream_chunks(consumer_pid)
          {:done, final_chunk} ->
            send(consumer_pid, {:stream_complete, final_chunk})
          {:error, reason} ->
            send(consumer_pid, {:stream_error, reason})
        end
      {:http, {_ref, :stream_end}} ->
        send(consumer_pid, {:stream_complete, nil})
      other ->
        Logger.warning("Unexpected stream message: #{inspect(other)}")
        handle_stream_chunks(consumer_pid)
    after
      @timeout ->
        send(consumer_pid, {:stream_error, "Stream timeout"})
    end
  end

  defp parse_stream_chunk("data: [DONE]\n\n"), do: {:done, nil}
  defp parse_stream_chunk("data: " <> json_data) do
    case Jason.decode(String.trim(json_data)) do
      {:ok, %{"choices" => [%{"delta" => delta} | _]} = data} ->
        chunk = %{
          content: delta["content"] || "",
          delta: delta["content"] || "",
          finish_reason: get_in(data, ["choices", Access.at(0), "finish_reason"]),
          usage: parse_usage(data["usage"])
        }
        {:ok, chunk}
      {:ok, _} ->
        {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}
      {:error, reason} ->
        {:error, "JSON parse error: #{inspect(reason)}"}
    end
  end
  defp parse_stream_chunk(_), do: {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}

  defp parse_response(%{"choices" => [choice | _], "usage" => usage_data} = response) do
    parsed = %{
      content: choice["message"]["content"],
      usage: parse_usage(usage_data),
      model: response["model"],
      finish_reason: choice["finish_reason"],
      metadata: %{
        id: response["id"],
        created: response["created"]
      }
    }
    {:ok, parsed}
  end
  defp parse_response(response), do: {:error, "Invalid response format: #{inspect(response)}"}

  defp parse_usage(nil), do: %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
  defp parse_usage(usage) do
    %{
      input_tokens: usage["prompt_tokens"] || 0,
      output_tokens: usage["completion_tokens"] || 0,
      total_tokens: usage["total_tokens"] || 0
    }
  end
end
```

#### 1.2.3 Anthropic Provider Implementation

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/providers/anthropic.ex
defmodule PrismaticWeb.LLM.Providers.Anthropic do
  @moduledoc """
  Anthropic Claude provider implementation with streaming support.
  """
  
  @behaviour PrismaticWeb.LLM.Providers.Behaviour
  
  require Logger
  
  @base_url "https://api.anthropic.com/v1"
  @timeout 60_000
  @anthropic_version "2023-06-01"
  
  # Model pricing per 1K tokens (input/output)
  @model_pricing %{
    "claude-3-5-sonnet-20241022" => {0.003, 0.015},
    "claude-3-opus-20240229" => {0.015, 0.075},
    "claude-3-sonnet-20240229" => {0.003, 0.015},
    "claude-3-haiku-20240307" => {0.00025, 0.00125}
  }

  @impl true
  def chat_completion(request, config) do
    with {:ok, body} <- build_request_body(request),
         {:ok, response} <- make_request("/messages", body, config),
         {:ok, parsed} <- parse_response(response) do
      {:ok, parsed}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def stream_completion(request, config, consumer_pid) do
    with {:ok, body} <- build_request_body(Map.put(request, :stream, true)),
         {:ok, stream_ref} <- start_stream("/messages", body, config, consumer_pid) do
      {:ok, stream_ref}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def cancel_stream(stream_ref) do
    case Process.alive?(stream_ref) do
      true -> 
        Process.exit(stream_ref, :cancelled)
        :ok
      false -> 
        {:error, :stream_not_found}
    end
  end

  @impl true
  def get_models do
    models = Map.keys(@model_pricing)
    {:ok, models}
  end

  @impl true
  def calculate_cost(usage, model) do
    case Map.get(@model_pricing, model) do
      {input_price, output_price} ->
        input_cost = Decimal.mult(
          Decimal.div(Decimal.new(usage.input_tokens), 1000),
          Decimal.new(input_price)
        )
        output_cost = Decimal.mult(
          Decimal.div(Decimal.new(usage.output_tokens), 1000),
          Decimal.new(output_price)
        )
        total = Decimal.add(input_cost, output_cost)
        {:ok, total}
      nil ->
        {:error, "Unknown model: #{model}"}
    end
  end

  @impl true
  def validate_config(config) do
    cond do
      not Map.has_key?(config, :api_key) ->
        {:error, "API key is required"}
      String.length(config.api_key) < 10 ->
        {:error, "Invalid API key format"}
      true ->
        :ok
    end
  end

  # Private functions

  defp build_request_body(request) do
    {system_message, user_messages} = extract_system_message(request.messages)
    
    body = %{
      model: request.model,
      messages: format_messages(user_messages),
      max_tokens: request.max_tokens || 4096,
      stream: Map.get(request, :stream, false)
    }
    
    body = if system_message, do: Map.put(body, :system, system_message), else: body
    body = if request.temperature, do: Map.put(body, :temperature, request.temperature), else: body
    
    {:ok, body}
  end

  defp extract_system_message(messages) do
    case Enum.find(messages, &(&1.role == :system)) do
      %{content: system_content} ->
        user_messages = Enum.reject(messages, &(&1.role == :system))
        {system_content, user_messages}
      nil ->
        {nil, messages}
    end
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: format_role(msg.role),
        content: msg.content
      }
    end)
  end

  defp format_role(:user), do: "user"
  defp format_role(:assistant), do: "assistant"
  defp format_role(_), do: "user"  # Default fallback

  defp make_request(endpoint, body, config) do
    url = (config[:base_url] || @base_url) <> endpoint
    headers = [
      {"x-api-key", config.api_key},
      {"Content-Type", "application/json"},
      {"anthropic-version", @anthropic_version},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]
    
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}
      {:ok, %{status: status, body: error_body}} ->
        {:error, "HTTP #{status}: #{inspect(error_body)}"}
      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  defp start_stream(endpoint, body, config, consumer_pid) do
    url = (config[:base_url] || @base_url) <> endpoint
    headers = [
      {"x-api-key", config.api_key},
      {"Content-Type", "application/json"},
      {"Accept", "text/event-stream"},
      {"anthropic-version", @anthropic_version},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    stream_pid = spawn_link(fn ->
      stream_handler(url, body, headers, config, consumer_pid)
    end)

    {:ok, stream_pid}
  end

  defp stream_handler(url, body, headers, config, consumer_pid) do
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options, into: :self) do
      {:ok, %{status: 200}} ->
        handle_stream_chunks(consumer_pid)
      {:ok, %{status: status, body: error_body}} ->
        send(consumer_pid, {:stream_error, "HTTP #{status}: #{inspect(error_body)}"})
      {:error, reason} ->
        send(consumer_pid, {:stream_error, "Stream failed: #{inspect(reason)}"})
    end
  end

  defp handle_stream_chunks(consumer_pid) do
    receive do
      {:http, {_ref, :stream, chunk}} ->
        case parse_stream_chunk(chunk) do
          {:ok, parsed_chunk} ->
            send(consumer_pid, {:stream_chunk, parsed_chunk})
            handle_stream_chunks(consumer_pid)
          {:done, final_chunk} ->
            send(consumer_pid, {:stream_complete, final_chunk})
          {:error, reason} ->
            send(consumer_pid, {:stream_error, reason})
        end
      {:http, {_ref, :stream_end}} ->
        send(consumer_pid, {:stream_complete, nil})
      other ->
        Logger.warning("Unexpected stream message: #{inspect(other)}")
        handle_stream_chunks(consumer_pid)
    after
      @timeout ->
        send(consumer_pid, {:stream_error, "Stream timeout"})
    end
  end

  defp parse_stream_chunk(chunk) do
    lines = String.split(chunk, "\n")
    
    Enum.reduce_while(lines, {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}, fn line, acc ->
      case String.trim(line) do
        "event: message_stop" ->
          {:halt, {:done, elem(acc, 1)}}
        "data: " <> json_data ->
          case Jason.decode(json_data) do
            {:ok, %{"type" => "content_block_delta", "delta" => %{"text" => text}}} ->
              current = elem(acc, 1)
              updated = %{current | content: current.content <> text, delta: text}
              {:cont, {:ok, updated}}
            {:ok, %{"type" => "message_delta", "usage" => usage_data}} ->
              current = elem(acc, 1)
              updated = %{current | usage: parse_usage(usage_data)}
              {:cont, {:ok, updated}}
            {:ok, _} ->
              {:cont, acc}
            {:error, _} ->
              {:cont, acc}
          end
        _ ->
          {:cont, acc}
      end
    end)
  end

  defp parse_response(%{"content" => [%{"text" => content}], "usage" => usage_data} = response) do
    parsed = %{
      content: content,
      usage: parse_usage(usage_data),
      model: response["model"],
      finish_reason: response["stop_reason"],
      metadata: %{
        id: response["id"],
        type: response["type"]
      }
    }
    {:ok, parsed}
  end
  defp parse_response(response), do: {:error, "Invalid response format: #{inspect(response)}"}

  defp parse_usage(usage) do
    %{
      input_tokens: usage["input_tokens"] || 0,
      output_tokens: usage["output_tokens"] || 0,
      total_tokens: (usage["input_tokens"] || 0) + (usage["output_tokens"] || 0)
    }
  end
end
```

#### 1.2.4 Ollama Provider Implementation

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/providers/ollama.ex
defmodule PrismaticWeb.LLM.Providers.Ollama do
  @moduledoc """
  Ollama local LLM provider implementation with streaming support.
  """
  
  @behaviour PrismaticWeb.LLM.Providers.Behaviour
  
  require Logger
  
  @default_base_url "http://localhost:11434"
  @timeout 120_000  # Longer timeout for local models
  
  @impl true
  def chat_completion(request, config) do
    with {:ok, body} <- build_request_body(request),
         {:ok, response} <- make_request("/api/chat", body, config),
         {:ok, parsed} <- parse_response(response) do
      {:ok, parsed}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def stream_completion(request, config, consumer_pid) do
    with {:ok, body} <- build_request_body(Map.put(request, :stream, true)),
         {:ok, stream_ref} <- start_stream("/api/chat", body, config, consumer_pid) do
      {:ok, stream_ref}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def cancel_stream(stream_ref) do
    case Process.alive?(stream_ref) do
      true -> 
        Process.exit(stream_ref, :cancelled)
        :ok
      false -> 
        {:error, :stream_not_found}
    end
  end

  @impl true
  def get_models do
    config = %{base_url: @default_base_url}
    case make_request("/api/tags", %{}, config) do
      {:ok, %{"models" => models}} ->
        model_names = Enum.map(models, & &1["name"])
        {:ok, model_names}
      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def calculate_cost(_usage, _model) do
    # Ollama is free/local, so cost is always 0
    {:ok, Decimal.new(0)}
  end

  @impl true
  def validate_config(config) do
    base_url = config[:base_url] || @default_base_url
    
    # Test connection to Ollama
    case make_request("/api/tags", %{}, %{base_url: base_url}) do
      {:ok, _} -> :ok
      {:error, _} -> {:error, "Cannot connect to Ollama at #{base_url}"}
    end
  end

  # Private functions

  defp build_request_body(request) do
    body = %{
      model: request.model,
      messages: format_messages(request.messages),
      stream: Map.get(request, :stream, false),
      options: build_options(request)
    }
    
    {:ok, body}
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(msg.role),
        content: msg.content
      }
    end)
  end

  defp build_options(request) do
    options = %{}
    
    options = if request.temperature, do: Map.put(options, :temperature, request.temperature), else: options
    options = if request.max_tokens, do: Map.put(options, :num_predict, request.max_tokens), else: options
    
    options
  end

  defp make_request(endpoint, body, config) do
    url = (config[:base_url] || @default_base_url) <> endpoint
    headers = [
      {"Content-Type", "application/json"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]
    
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}
      {:ok, %{status: status, body: error_body}} ->
        {:error, "HTTP #{status}: #{inspect(error_body)}"}
      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  defp start_stream(endpoint, body, config, consumer_pid) do
    url = (config[:base_url] || @default_base_url) <> endpoint
    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/x-ndjson"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    stream_pid = spawn_link(fn ->
      stream_handler(url, body, headers, config, consumer_pid)
    end)

    {:ok, stream_pid}
  end

  defp stream_handler(url, body, headers, config, consumer_pid) do
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options, into: :self) do
      {:ok, %{status: 200}} ->
        handle_stream_chunks(consumer_pid)
      {:ok, %{status: status, body: error_body}} ->
        send(consumer_pid, {:stream_error, "HTTP #{status}: #{inspect(error_body)}"})
      {:error, reason} ->
        send(consumer_pid, {:stream_error, "Stream failed: #{inspect(reason)}"})
    end
  end

  defp handle_stream_chunks(consumer_pid) do
    receive do
      {:http, {_ref, :stream, chunk}} ->
        case parse_stream_chunk(chunk) do
          {:ok, parsed_chunk} ->
            send(consumer_pid, {:stream_chunk, parsed_chunk})
            handle_stream_chunks(consumer_pid)
          {:done, final_chunk} ->
            send(consumer_pid, {:stream_complete, final_chunk})
          {:error, reason} ->
            send(consumer_pid, {:stream_error, reason})
        end
      {:http, {_ref, :stream_end}} ->
        send(consumer_pid, {:stream_complete, nil})
      other ->
        Logger.warning("Unexpected stream message: #{inspect(other)}")
        handle_stream_chunks(consumer_pid)
    after
      @timeout ->
        send(consumer_pid, {:stream_error, "Stream timeout"})
    end
  end

  defp parse_stream_chunk(chunk) do
    lines = String.split(chunk, "\n", trim: true)
    
    Enum.reduce_while(lines, {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}, fn line, acc ->
      case Jason.decode(line) do
        {:ok, %{"message" => %{"content" => content}, "done" => false}} ->
          current = elem(acc, 1)
          updated = %{current | content: current.content <> content, delta: content}
          {:cont, {:ok, updated}}
        {:ok, %{"done" => true} = final_data} ->
          current = elem(acc, 1)
          usage = parse_usage(final_data)
          updated = %{current | usage: usage, finish_reason: "stop"}
          {:halt, {:done, updated}}
        {:ok, _} ->
          {:cont, acc}
        {:error, _} ->
          {:cont, acc}
      end
    end)
  end

  defp parse_response(%{"message" => %{"content" => content}} = response) do
    parsed = %{
      content: content,
      usage: parse_usage(response),
      model: response["model"],
      finish_reason: if(response["done"], do: "stop", else: "length"),
      metadata: %{
        created_at: response["created_at"],
        total_duration: response["total_duration"]
      }
    }
    {:ok, parsed}
  end
  defp parse_response(response), do: {:error, "Invalid response format: #{inspect(response)}"}

  defp parse_usage(response) do
    %{
      input_tokens: response["prompt_eval_count"] || 0,
      output_tokens: response["eval_count"] || 0,
      total_tokens: (response["prompt_eval_count"] || 0) + (response["eval_count"] || 0)
    }
  end
end
```

#### 1.2.5 LMStudio Provider Implementation

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/providers/lmstudio.ex
defmodule PrismaticWeb.LLM.Providers.LMStudio do
  @moduledoc """
  LMStudio local LLM provider implementation with streaming support.
  LMStudio provides OpenAI-compatible API.
  """
  
  @behaviour PrismaticWeb.LLM.Providers.Behaviour
  
  require Logger
  
  @default_base_url "http://localhost:1234/v1"
  @timeout 120_000  # Longer timeout for local models
  
  @impl true
  def chat_completion(request, config) do
    with {:ok, body} <- build_request_body(request),
         {:ok, response} <- make_request("/chat/completions", body, config),
         {:ok, parsed} <- parse_response(response) do
      {:ok, parsed}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def stream_completion(request, config, consumer_pid) do
    with {:ok, body} <- build_request_body(Map.put(request, :stream, true)),
         {:ok, stream_ref} <- start_stream("/chat/completions", body, config, consumer_pid) do
      {:ok, stream_ref}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def cancel_stream(stream_ref) do
    case Process.alive?(stream_ref) do
      true -> 
        Process.exit(stream_ref, :cancelled)
        :ok
      false -> 
        {:error, :stream_not_found}
    end
  end

  @impl true
  def get_models do
    config = %{base_url: @default_base_url}
    case make_request("/models", %{}, config) do
      {:ok, %{"data" => models}} ->
        model_names = Enum.map(models, & &1["id"])
        {:ok, model_names}
      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def calculate_cost(_usage, _model) do
    # LMStudio is free/local, so cost is always 0
    {:ok, Decimal.new(0)}
  end

  @impl true
  def validate_config(config) do
    base_url = config[:base_url] || @default_base_url
    
    # Test connection to LMStudio
    case make_request("/models", %{}, %{base_url: base_url}) do
      {:ok, _} -> :ok
      {:error, _} -> {:error, "Cannot connect to LMStudio at #{base_url}"}
    end
  end

  # Private functions - Similar to OpenAI implementation since LMStudio uses OpenAI-compatible API

  defp build_request_body(request) do
    body = %{
      model: request.model,
      messages: format_messages(request.messages),
      temperature: request.temperature || 0.7,
      max_tokens: request.max_tokens,
      stream: Map.get(request, :stream, false)
    }
    
    {:ok, body}
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(msg.role),
        content: msg.content
      }
    end)
  end

  defp make_request(endpoint, body, config) do
    url = (config[:base_url] || @default_base_url) <> endpoint
    headers = [
      {"Content-Type", "application/json"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]
    
    # Add API key if provided (some LMStudio setups may require it)
    headers = if config[:api_key] do
      [{"Authorization", "Bearer #{config.api_key}"} | headers]
    else
      headers
    end
    
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}
      {:ok, %{status: status, body: error_body}} ->
        {:error, "HTTP #{status}: #{inspect(error_body)}"}
      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  # Stream handling is identical to OpenAI implementation
  defp start_stream(endpoint, body, config, consumer_pid) do
    url = (config[:base_url] || @default_base_url) <> endpoint
    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "text/event-stream"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    # Add API key if provided
    headers = if config[:api_key] do
      [{"Authorization", "Bearer #{config.api_key}"} | headers]
    else
      headers
    end

    stream_pid = spawn_link(fn ->
      stream_handler(url, body, headers, config, consumer_pid)
    end)

    {:ok, stream_pid}
  end

  defp stream_handler(url, body, headers, config, consumer_pid) do
    options = [
      timeout: config[:timeout] || @timeout,
      recv_timeout: config[:timeout] || @timeout
    ]

    case Req.post(url, json: body, headers: headers, options: options, into: :self) do
      {:ok, %{status: 200}} ->
        handle_stream_chunks(consumer_pid)
      {:ok, %{status: status, body: error_body}} ->
        send(consumer_pid, {:stream_error, "HTTP #{status}: #{inspect(error_body)}"})
      {:error, reason} ->
        send(consumer_pid, {:stream_error, "Stream failed: #{inspect(reason)}"})
    end
  end

  defp handle_stream_chunks(consumer_pid) do
    receive do
      {:http, {_ref, :stream, chunk}} ->
        case parse_stream_chunk(chunk) do
          {:ok, parsed_chunk} ->
            send(consumer_pid, {:stream_chunk, parsed_chunk})
            handle_stream_chunks(consumer_pid)
          {:done, final_chunk} ->
            send(consumer_pid, {:stream_complete, final_chunk})
          {:error, reason} ->
            send(consumer_pid, {:stream_error, reason})
        end
      {:http, {_ref, :stream_end}} ->
        send(consumer_pid, {:stream_complete, nil})
      other ->
        Logger.warning("Unexpected stream message: #{inspect(other)}")
        handle_stream_chunks(consumer_pid)
    after
      @timeout ->
        send(consumer_pid, {:stream_error, "Stream timeout"})
    end
  end

  # Stream parsing is identical to OpenAI
  defp parse_stream_chunk("data: [DONE]\n\n"), do: {:done, nil}
  defp parse_stream_chunk("data: " <> json_data) do
    case Jason.decode(String.trim(json_data)) do
      {:ok, %{"choices" => [%{"delta" => delta} | _]} = data} ->
        chunk = %{
          content: delta["content"] || "",
          delta: delta["content"] || "",
          finish_reason: get_in(data, ["choices", Access.at(0), "finish_reason"]),
          usage: parse_usage(data["usage"])
        }
        {:ok, chunk}
      {:ok, _} ->
        {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}
      {:error, reason} ->
        {:error, "JSON parse error: #{inspect(reason)}"}
    end
  end
  defp parse_stream_chunk(_), do: {:ok, %{content: "", delta: "", finish_reason: nil, usage: nil}}

  defp parse_response(%{"choices" => [choice | _], "usage" => usage_data} = response) do
    parsed = %{
      content: choice["message"]["content"],
      usage: parse_usage(usage_data),
      model: response["model"],
      finish_reason: choice["finish_reason"],
      metadata: %{
        id: response["id"],
        created: response["created"]
      }
    }
    {:ok, parsed}
  end
  defp parse_response(response), do: {:error, "Invalid response format: #{inspect(response)}"}

  defp parse_usage(nil), do: %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
  defp parse_usage(usage) do
    %{
      input_tokens: usage["prompt_tokens"] || 0,
      output_tokens: usage["completion_tokens"] || 0,
      total_tokens: usage["total_tokens"] || 0
    }
  end
end
```

### 1.3 Provider Manager and Router

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/provider_manager.ex
defmodule PrismaticWeb.LLM.ProviderManager do
  @moduledoc """
  Central manager for all LLM providers with load balancing and failover.
  """
  
  use GenServer
  
  require Logger
  
  alias PrismaticWeb.LLM.Providers.{OpenAI, Anthropic, Ollama, LMStudio}
  
  @providers %{
    openai: OpenAI,
    anthropic: Anthropic,
    ollama: Ollama,
    lmstudio: LMStudio
  }
  
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  @doc """
  Routes a chat request to the appropriate provider.
  """
  def chat_completion(agent, messages, opts \\ []) do
    GenServer.call(__MODULE__, {:chat_completion, agent, messages, opts})
  end
  
  @doc """
  Routes a streaming chat request to the appropriate provider.
  """
  def stream_completion(agent, messages, consumer_pid, opts \\ []) do
    GenServer.call(__MODULE__, {:stream_completion, agent, messages, consumer_pid, opts})
  end
  
  @doc """
  Gets available models for a provider.
  """
  def get_models(provider) do
    GenServer.call(__MODULE__, {:get_models, provider})
  end
  
  @doc """
  Validates provider configuration.
  """
  def validate_provider_config(provider, config) do
    GenServer.call(__MODULE__, {:validate_config, provider, config})
  end
  
  @doc """
  Calculates cost for a completed request.
  """
  def calculate_cost(provider, model, usage) do
    GenServer.call(__MODULE__, {:calculate_cost, provider, model, usage})
  end
  
  # GenServer Callbacks
  
  @impl true
  def init(_opts) do
    Logger.info("Starting LLM Provider Manager")
    
    state = %{
      provider_configs: load_provider_configs(),
      provider_health: %{},
      request_counts: %{},
      error_counts: %{}
    }
    
    # Start health checks
    :timer.send_interval(30_000, self(), :health_check)
    
    {:ok, state}
  end
  
  @impl true
  def handle_call({:chat_completion, agent, messages, opts}, _from, state) do
    provider_module = Map.get(@providers, String.to_atom(agent.provider))
    config = get_provider_config(state, agent.provider)
    
    request = build_chat_request(agent, messages, opts)
    
    case provider_module.chat_completion(request, config) do
      {:ok, response} ->
        # Update metrics
        new_state = increment_request_count(state, agent.provider)
        {:reply, {:ok, response}, new_state}
      
      {:error, reason} ->
        # Update error metrics and potentially failover
        new_state = increment_error_count(state, agent.provider)
        Logger.error("Chat completion failed for #{agent.provider}: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end
  
  def handle_call({:stream_completion, agent, messages, consumer_pid, opts}, _from, state) do
    provider_module = Map.get(@providers, String.to_atom(agent.provider))
    config = get_provider_config(state, agent.provider)
    
    request = build_chat_request(agent, messages, opts)
    
    case provider_module.stream_completion(request, config, consumer_pid) do
      {:ok, stream_ref} ->
        new_state = increment_request_count(state, agent.provider)
        {:reply, {:ok, stream_ref}, new_state}
      
      {:error, reason} ->
        new_state = increment_error_count(state, agent.provider)
        Logger.error("Stream completion failed for #{agent.provider}: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end
  
  def handle_call({:get_models, provider}, _from, state) do
    provider_module = Map.get(@providers, String.to_atom(provider))
    config = get_provider_config(state, provider)
    
    result = provider_module.get_models(config)
    {:reply, result, state}
  end
  
  def handle_call({:validate_config, provider, config}, _from, state) do
    provider_module = Map.get(@providers, String.to_atom(provider))
    result = provider_module.validate_config(config)
    {:reply, result, state}
  end
  
  def handle_call({:calculate_cost, provider, model, usage}, _from, state) do
    provider_module = Map.get(@providers, String.to_atom(provider))
    result = provider_module.calculate_cost(usage, model)
    {:reply, result, state}
  end
  
  @impl true
  def handle_info(:health_check, state) do
    new_health = perform_health_checks(state.provider_configs)
    new_state = %{state | provider_health: new_health}
    {:noreply, new_state}
  end
  
  # Private functions
  
  defp load_provider_configs do
    %{
      "openai" => %{
        api_key: System.get_env("OPENAI_API_KEY"),
        timeout: 60_000
      },
      "anthropic" => %{
        api_key: System.get_env("ANTHROPIC_API_KEY"),
        timeout: 60_000
      },
      "ollama" => %{
        base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
        timeout: 120_000
      },
      "lmstudio" => %{
        base_url: System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234/v1"),
        api_key: System.get_env("LMSTUDIO_API_KEY"),
        timeout: 120_000
      }
    }
  end
  
  defp get_provider_config(state, provider) do
    Map.get(state.provider_configs, provider, %{})
  end
  
  defp build_chat_request(agent, messages, opts) do
    %{
      model: agent.model,
      messages: messages,
      temperature: get_in(agent.params, ["temperature"]) || 0.7,
      max_tokens: get_in(agent.params, ["max_tokens"]) || 2000,
      stream: Keyword.get(opts, :stream, false)
    }
  end
  
  defp increment_request_count(state, provider) do
    update_in(state, [:request_counts, provider], &((&1 || 0) + 1))
  end
  
  defp increment_error_count(state, provider) do
    update_in(state, [:error_counts, provider], &((&1 || 0) + 1))
  end
  
  defp perform_health_checks(provider_configs) do
    Enum.reduce(provider_configs, %{}, fn {provider, config}, acc ->
      provider_module = Map.get(@providers, String.to_atom(provider))
      
      health_status = case provider_module.validate_config(config) do
        :ok -> :healthy
        {:error, _} -> :unhealthy
      end
      
      Map.put(acc, provider, health_status)
    end)
  end
end
```

### 1.4 Chat Session Manager with Streaming

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex
defmodule PrismaticWeb.LLM.ChatSession do
  @moduledoc """
  Enhanced chat session manager with real streaming support.
  Replaces the existing mock implementation.
  """
  
  use GenServer
  
  require Logger
  
  alias PrismaticWeb.LLM.ProviderManager
  alias PrismaticWeb.Schemas.{LlmTurns, LlmCosts}
  alias Prismatic.Repo
  
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end
  
  @doc """
  Sends a message and handles streaming response.
  """
  def send_message(session_pid, message, opts \\ []) do
    GenServer.call(session_pid, {:send_message, message, opts})
  end
  
  @doc """
  Cancels an active streaming session.
  """
  def cancel_stream(session_pid) do
    GenServer.call(session_pid, :cancel_stream)
  end
  
  # GenServer Callbacks
  
  @impl true
  def init(opts) do
    state = %{
      conversation_id: Keyword.fetch!(opts, :conversation_id),
      agent: Keyword.fetch!(opts, :agent),
      live_view_pid: Keyword.fetch!(opts, :live_view_pid),
      stream_ref: nil,
      current_turn: nil,
      accumulated_content: ""
    }
    
    {:ok, state}
  end
  
  @impl true
  def handle_call({:send_message, message, opts}, _from, state) do
    # Create user turn
    {:ok, user_turn} = create_user_turn(state.conversation_id, message)
    
    # Get conversation history
    messages = get_conversation_messages(state.conversation_id)
    
    # Start streaming completion
    case ProviderManager.stream_completion(state.agent, messages, self(), opts) do
      {:ok, stream_ref} ->
        # Create assistant turn placeholder
        {:ok, assistant_turn} = create_assistant_turn_placeholder(state.conversation_id, state.agent)
        
        new_state = %{state | 
          stream_ref: stream_ref,
          current_turn: assistant_turn,
          accumulated_content: ""
        }
        
        # Notify LiveView that streaming started
        send(state.live_view_pid, {:stream_started, assistant_turn.id})
        
        {:reply, {:ok, user_turn}, new_state}
      
      {:error, reason} ->
        Logger.error("Failed to start stream: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end
  
  def handle_call(:cancel_stream, _from, state) do
    case state.stream_ref do
      nil ->
        {:reply, :ok, state}
      
      stream_ref ->
        # Cancel the stream
        ProviderManager.cancel_stream(stream_ref)
        
        # Update turn as cancelled
        if state.current_turn do
          update_turn_content(state.current_turn, state.accumulated_content, :cancelled)
        end
        
        # Notify LiveView
        send(state.live_view_pid, {:stream_cancelled, state.current_turn.id})
        
        new_state = %{state | stream_ref: nil, current_turn: nil, accumulated_content: ""}
        {:reply, :ok, new_state}
    end
  end
  
  @impl true
  def handle_info({:stream_chunk, chunk}, state) do
    # Accumulate content
    new_content = state.accumulated_content <> chunk.delta
    
    # Update turn in database
    if state.current_turn do
      update_turn_content(state.current_turn, new_content, :streaming)
    end
    
    # Send chunk to LiveView
    send(state.live_view_pid, {:stream_chunk, state.current_turn.id, chunk})
    
    new_state = %{state | accumulated_content: new_content}
    {:noreply, new_state}
  end
  
  def handle_info({:stream_complete, final_chunk}, state) do
    # Finalize the turn
    final_content = if final_chunk && final_chunk.usage do
      state.accumulated_content
    else
      state.accumulated_content
    end
    
    if state.current_turn do
      # Update turn as completed
      {:ok, updated_turn} = update_turn_content(state.current_turn, final_content, :completed)
      
      # Calculate and store cost if usage data available
      if final_chunk && final_chunk.usage do
        store_cost_data(updated_turn, state.agent, final_chunk.usage)
      end
      
      # Notify LiveView
      send(state.live_view_pid, {:stream_complete, updated_turn.id, updated_turn})
    end
    
    new_state = %{state | stream_ref: nil, current_turn: nil, accumulated_content: ""}
    {:noreply, new_state}
  end
  
  def handle_info({:stream_error, reason}, state) do
    Logger.error("Stream error: #{inspect(reason)}")
    
    # Update turn as failed
    if state.current_turn do
      update_turn_content(state.current_turn, state.accumulated_content, :failed)
    end
    
    # Notify LiveView
    send(state.live_view_pid, {:stream_error, state.current_turn.id, reason})
    
    new_state = %{state | stream_ref: nil, current_turn: nil, accumulated_content: ""}
    {:noreply, new_state}
  end
  
  # Private functions
  
  defp create_user_turn(conversation_id, content) do
    attrs = %{
      conversation_id: conversation_id,
      role: :user,
      content: content
    }
    
    %LlmTurns{}
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end
  
  defp create_assistant_turn_placeholder(conversation_id, agent) do
    attrs = %{
      conversation_id: conversation_id,
      role: :assistant,
      content: "",
      metadata: %{
        provider: agent.provider,
        model: agent.model,
        status: :streaming
      }
    }
    
    %LlmTurns{}
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end
  
  defp update_turn_content(turn, content, status) do
    metadata = Map.put(turn.metadata || %{}, :status, status)
    
    turn
    |> LlmTurns.changeset(%{content: content, metadata: metadata})
    |> Repo.update()
  end
  
  defp get_conversation_messages(conversation_id) do
    # Get recent turns for context (limit to last 20 for performance)
    turns = Repo.all(
      from t in LlmTurns,
      where: t.conversation_id == ^conversation_id,
      order_by: [asc: t.inserted_at],
      limit: 20
    )
    
    Enum.map(turns, fn turn ->
      %{
        role: turn.role,
        content: turn.content,
        metadata: turn.metadata || %{}
      }
    end)
  end
  
  defp store_cost_data(turn, agent, usage) do
    case ProviderManager.calculate_cost(agent.provider, agent.model, usage) do
      {:ok, total_cost} ->
        # Get pricing info for the model
        {input_price, output_price} = get_model_pricing(agent.provider, agent.model)
        
        attrs = %{
          turn_id: turn.id,
          provider: agent.provider,
          model: agent.model,
          input_tokens: usage.input_tokens,
          output_tokens: usage.output_tokens,
          unit_price_input: Decimal.new(input_price),
          unit_price_output: Decimal.new(output_price),
          total_price: total_cost,
          currency: "USD"
        }
        
        %LlmCosts{}
        |> LlmCosts.changeset(attrs)
        |> Repo.insert()
        
      {:error, reason} ->
        Logger.warning("Failed to calculate cost: #{inspect(reason)}")
    end
  end
  
  defp get_model_pricing(provider, model) do
    # This would typically come from a configuration or database
    # For now, return default values
    case provider do
      "openai" -> {0.01, 0.03}  # Default GPT-4 pricing
      "anthropic" -> {0.003, 0.015}  # Default Claude pricing
      _ -> {0.0, 0.0}  # Free for local models
    end
  end
end
```

---

## 2. Prompt IDE Execution Engine Architecture

### 2.1 Current State Analysis

**Existing Foundation**:
- ✅ [`PromptIdeLive`](apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex) - Complete UI with execution placeholders
- ✅ [`PromptGenerator`](apps/prismatic_kernel/lib/prismatic_kernel/ai_platform/prompt_generator.ex) - Coordination service ready
- ✅ SSE architecture planned with [`SSEConsumer`](apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex:45) placeholder

**Missing Components**:
- ❌ Real LLM execution engine
- ❌ SSE consumer implementation
- ❌ Context attachment system
- ❌ Plan analysis with step-by-step execution

### 2.2 Execution Orchestrator

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/orchestrator.ex
defmodule PrismaticWeb.LLM.Orchestrator do
  @moduledoc """
  Central orchestrator for LLM requests with execution planning and monitoring.
  """
  
  use GenServer
  
  require Logger
  
  alias PrismaticWeb.LLM.ProviderManager
  alias PrismaticWeb.LLM.ExecutionPlan
  alias PrismaticWeb.LLM.ContextManager
  
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  @doc """
  Executes a chat request with full orchestration.
  """
  def chat_request(request, opts \\ []) do
    GenServer.call(__MODULE__, {:chat_request, request, opts}, 60_000)
  end
  
  @doc """
  Analyzes execution plan without running (dry-run).
  """
  def analyze_plan(request, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_plan, request, opts})
  end
  
  @doc """
  Gets execution status.
  """
  def get_execution_status(execution_id) do
    GenServer.call(__MODULE__, {:get_execution_status, execution_id})
  end
  
  @doc """
  Cancels an active execution.
  """
  def cancel_execution(execution_id) do
    GenServer.call(__MODULE__, {:cancel_execution, execution_id})
  end
  
  # GenServer Callbacks
  
  @impl true
  def init(_opts) do
    Logger.info("Starting LLM Orchestrator")
    
    state = %{
      active_executions: %{},
      execution_history: [],
      metrics: %{
        total_executions: 0,
        successful_executions: 0,
        failed_executions: 0
      }
    }
    
    {:ok, state}
  end
  
  @impl true
  def handle_call({:chat_request, request, opts}, _from, state) do
    execution_id = generate_execution_id()
    
    # Create execution plan
    case ExecutionPlan.create(request, opts) do
      {:ok, plan} ->
        # Start execution
        execution = %{
          id: execution_id,
          request: request,
          plan: plan,
          status: :running,
          started_at: DateTime.utc_now(),
          steps_completed: 0,
          total_steps: length(plan.steps),
          result: nil,
          error: nil
        }
        
        # Store execution
        new_state = put_in(state, [:active_executions, execution_id], execution)
        
        # Start execution process
        Task.start(fn -> execute_plan(execution_id, plan, opts) end)
        
        {:reply, {:ok, execution}, new_state}
      
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end
  
  def handle_call({:analyze_plan, request, opts}, _from, state) do
    case ExecutionPlan.create(request, Keyword.put(opts, :dry_run, true)) do
      {:ok, plan} ->
        {:reply, {:ok, plan}, state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end
  
  def handle_call({:get_execution_status, execution_id}, _from, state) do
    execution = Map.get(state.active_executions, execution_id)
    {:reply, execution, state}
  end
  
  def handle_call({:cancel_execution, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}
      
      execution ->
        # Update execution as cancelled
        updated_execution = %{execution | status: :cancelled, completed_at: DateTime.utc_now()}
        new_state = put_in(state, [:active_executions, execution_id], updated_execution)
        
        # Broadcast cancellation
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "execution:#{execution_id}",
          {:execution_cancelled, execution_id}
        )
        
        {:reply, :ok, new_state}
    end
  end
  
  @impl true
  def handle_info({:execution_step_complete, execution_id, step_index, result}, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:noreply, state}
      
      execution ->
        updated_execution = %{execution | steps_completed: step_index + 1}
        new_state = put_in(state, [:active_executions, execution_id], updated_execution)
        
        # Broadcast step completion
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "execution:#{execution_id}",
          {:step_complete, execution_id, step_index, result}
        )
        
        {:noreply, new_state}
    end
  end
  
  def handle_info({:execution_complete, execution_id, result}, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:noreply, state}
      
      execution ->
        # Update execution as completed
        updated_execution = %{execution | 
          status: :completed,
          result: result,
          completed_at: DateTime.utc_now()
        }
        
        # Move to history and remove from active
        new_state = state
        |> put_in([:execution_history], [updated_execution | state.execution_history])
        |> update_in([:active_executions], &Map.delete(&1, execution_id))
        |> update_in([:metrics, :total_executions], &(&1 + 1))
        |> update_in([:metrics, :successful_executions], &(&1 + 1))
        
        # Broadcast completion
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "execution:#{execution_id}",
          {:execution_complete, execution_id, result}
        )
        
        {:noreply, new_state}
    end
  end
  
  def handle_info({:execution_failed, execution_id, error}, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:noreply, state}
      
      execution ->
        # Update execution as failed
        updated_execution = %{execution | 
          status: :failed,
          error: error,
          completed_at: DateTime.utc_now()
        }
        
        # Move to history and remove from active
        new_state = state
        |> put_in([:execution_history], [updated_execution | state.execution_history])
        |> update_in([:active_executions], &Map.delete(&1, execution_id))
        |> update_in([:metrics, :total_executions], &(&1 + 1))
        |> update_in([:metrics, :failed_executions], &(&1 + 1))
        
        # Broadcast failure
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "execution:#{execution_id}",
          {:execution_failed, execution_id, error}
        )
        
        {:noreply, new_state}
    end
  end
  
  # Private functions
  
  defp execute_plan(execution_id, plan, opts) do
    orchestrator_pid = self()
    
    try do
      # Execute each step
      result = Enum.with_index(plan.steps)
      |> Enum.reduce_while({:ok, %{}}, fn {step, index}, {:ok, acc} ->
        case execute_step(step, acc, opts) do
          {:ok, step_result} ->
            # Notify step completion
            send(orchestrator_pid, {:execution_step_complete, execution_id, index, step_result})
            {:cont, {:ok, Map.put(acc, step.id, step_result)}}
          
          {:error, reason} ->
            {:halt, {:error, reason}}
        end
      end)
      
      case result do
        {:ok, final_result} ->
          send(orchestrator_pid, {:execution_complete, execution_id, final_result})
        
        {:error, error} ->
          send(orchestrator_pid, {:execution_failed, execution_id, error})
      end
      
    rescue
      error ->
        send(orchestrator_pid, {:execution_failed, execution_id, error})
    end
  end
  
  defp execute_step(step, context, opts) do
    case step.type do
      :llm_request ->
        execute_llm_step(step, context, opts)
      
      :context_fetch ->
        execute_context_step(step, context, opts)
      
      :validation ->
        execute_validation_step(step, context, opts)
      
      :transformation ->
        execute_transformation_step(step, context, opts)
      
      _ ->
        {:error, "Unknown step type: #{step.type}"}
    end
  end
  
  defp execute_llm_step(step, context, opts) do
    # Get agent configuration
    agent = step.config.agent
    
    # Build messages with context
    messages = build_messages_with_context(step.config.messages, context)
    
    # Execute via ProviderManager
    case ProviderManager.chat_completion(agent, messages, opts) do
      {:ok, response} ->
        {:ok, %{
          content: response.content,
          usage: response.usage,
          model: response.model,
          metadata: response.metadata
        }}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp execute_context_step(step, _context, _opts) do
    # Fetch context based on step configuration
    case ContextManager.fetch_context(step.config) do
      {:ok, context_data} ->
        {:ok, context_data}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp execute_validation_step(step, context, _opts) do
    # Validate context or results based on step configuration
    case validate_data(step.config.validation_rules, context) do
      :ok ->
        {:ok, %{validation: :passed}}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp execute_transformation_step(step, context, _opts) do
    # Transform data based on step configuration
    case transform_data(step.config.transformation, context) do
      {:ok, transformed} ->
        {:ok, transformed}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp build_messages_with_context(messages, context) do
    Enum.map(messages, fn message ->
      # Replace context placeholders in message content
      content = replace_context_placeholders(message.content, context)
      %{message | content: content}
    end)
  end
  
  defp replace_context_placeholders(content, context) do
    # Simple placeholder replacement - could be enhanced with templating engine
    Enum.reduce(context, content, fn {key, value}, acc ->
      placeholder = "{{#{key}}}"
      String.replace(acc, placeholder, to_string(value))
    end)
  end
  
  defp validate_data(rules, data) do
    # Implement validation logic based on rules
    # For now, just return success
    :ok
  end
  
  defp transform_data(transformation, data) do
    # Implement transformation logic
    # For now, just return the data
    {:ok, data}
  end
  
  defp generate_execution_id do
    "exec_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
```

### 2.3 Execution Plan Builder

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/execution_plan.ex
defmodule PrismaticWeb.LLM.ExecutionPlan do
  @moduledoc """
  Creates and manages execution plans for prompt requests.
  """
  
  defstruct [
    :id,
    :request,
    :steps,
    :estimated_duration,
    :estimated_cost,
    :dry_run,
    :created_at
  ]
  
  @doc """
  Creates an execution plan from a request.
  """
  def create(request, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    
    plan = %__MODULE__{
      id: generate_plan_id(),
      request: request,
      steps: build_steps(request, opts),
      estimated_duration: estimate_duration(request),
      estimated_cost: estimate_cost(request),
      dry_run: dry_run,
      created_at: DateTime.utc_now()
    }
    
    {:ok, plan}
  end
  
  # Private functions
  
  defp build_steps(request, opts) do
    steps = []
    
    # Add context fetching steps if needed
    steps = if has_context_attachments?(request) do
      [build_context_step(request) | steps]
    else
      steps
    end
    
    # Add validation step if needed
    steps = if has_validation_rules?(request) do
      [build_validation_step(request) | steps]
    else
      steps
    end
    
    # Add main LLM request step
    steps = [build_llm_step(request, opts) | steps]
    
    # Add transformation step if needed
    steps = if has_transformations?(request) do
      [build_transformation_step(request) | steps]
    else
      steps
    end
    
    Enum.reverse(steps)
  end
  
  defp build_context_step(request) do
    %{
      id: "context_fetch",
      type: :context_fetch,
      description: "Fetch context attachments",
      config: %{
        attachments: request.context_attachments || []
      },
      estimated_duration: 2000
    }
  end
  
  defp build_validation_step(request) do
    %{
      id: "validation",
      type: :validation,
      description: "Validate input data",
      config: %{
        validation_rules: request.validation_rules || []
      },
      estimated_duration: 500
    }
  end
  
  defp build_llm_step(request, opts) do
    %{
      id: "llm_request",
      type: :llm_request,
      description: "Execute LLM request",
      config: %{
        agent: request.agent,
        messages: request.messages,
        stream: Keyword.get(opts, :stream, false)
      },
      estimated_duration: estimate_llm_duration(request)
    }
  end
  
  defp build_transformation_step(request) do
    %{
      id: "transformation",
      type: :transformation,
      description: "Transform response data",
      config: %{
        transformation: request.transformation || %{}
      },
      estimated_duration: 1000
    }
  end
  
  defp has_context_attachments?(request) do
    request.context_attachments && length(request.context_attachments) > 0
  end
  
  defp has_validation_rules?(request) do
    request.validation_rules && length(request.validation_rules) > 0
  end
  
  defp has_transformations?(request) do
    request.transformation && map_size(request.transformation) > 0
  end
  
  defp estimate_duration(request) do
    base_duration = 3000  # Base 3 seconds
    
    # Add time for context attachments
    context_time = if has_context_attachments?(request) do
      length(request.context_attachments) * 500
    else
      0
    end
    
    # Add time for LLM request based on estimated tokens
    llm_time = estimate_llm_duration(request)
    
    base_duration + context_time + llm_time
  end
  
  defp estimate_llm_duration(request) do
    # Estimate based on message length and model
    total_chars = request.messages
    |> Enum.map(& &1.content)
    |> Enum.join("")
    |> String.length()
    
    # Rough estimation: 1000 chars = 1 second processing time
    max(2000, div(total_chars, 1000) * 1000)
  end
  
  defp estimate_cost(request) do
    # Rough cost estimation based on token count
    total_chars = request.messages
    |> Enum.map(& &1.content)
    |> Enum.join("")
    |> String.length()
    
    estimated_tokens = div(total_chars, 4)  # Rough char to token ratio
    
    # Estimate cost based on provider (rough estimates)
    case request.agent.provider do
      "openai" -> Decimal.mult(Decimal.new(estimated_tokens), Decimal.new("0.00003"))
      "anthropic" -> Decimal.mult(Decimal.new(estimated_tokens), Decimal.new("0.000015"))
      _ -> Decimal.new(0)  # Free for local models
    end
  end
  
  defp generate_plan_id do
    "plan_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end
end
```

### 2.4 SSE Consumer Implementation

```elixir
# apps/prismatic_web/lib/prismatic_web/sse_consumer.ex
defmodule PrismaticWeb.SSEConsumer do
  @moduledoc """
  Server-Sent Events consumer for real-time execution updates.
  """
  
  use GenServer
  
  require Logger
  
  def start_link(execution_id) do
    GenServer.start_link(__MODULE__, execution_id, name: via_tuple(execution_id))
  end
  
  @doc """
  Subscribes to SSE events for an execution.
  """
  def subscribe(execution_id, subscriber_pid) do
    case GenServer.whereis(via_tuple(execution_id)) do
      nil ->
        # Start consumer if not already running
        case start_link(execution_id) do
          {:ok, pid} -> GenServer.call(pid, {:subscribe, subscriber_pid})
          {:error, {:already_started, pid}} -> GenServer.call(pid, {:subscribe, subscriber_pid})
          error -> error
        end
      
      pid ->
        GenServer.call(pid, {:subscribe, subscriber_pid})
    end
  end
  
  @doc """
  Unsubscribes from SSE events.
  """
  def unsubscribe(execution_id, subscriber_pid) do
    case GenServer.whereis(via_tuple(execution_id)) do
      nil -> :ok
      pid -> GenServer.call(pid, {:unsubscribe, subscriber_pid})
    end
  end
  
  # GenServer Callbacks
  
  @impl true
  def init(execution_id) do
    Logger.info("Starting SSE Consumer for execution: #{execution_id}")
    
    # Subscribe to execution events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "execution:#{execution_id}")
    
    state = %{
      execution_id: execution_id,
      subscribers: MapSet.new(),
      events: [],
      status: :active
    }
    
    {:ok, state}
  end
  
  @impl true
  def handle_call({:subscribe, subscriber_pid}, _from, state) do
    # Monitor subscriber to clean up when it dies
    Process.monitor(subscriber_pid)
    
    new_subscribers = MapSet.put(state.subscribers, subscriber_pid)
    new_state = %{state | subscribers: new_subscribers}
    
    # Send recent events to new subscriber
    Enum.each(state.events, fn event ->
      send(subscriber_pid, {:sse_event, event})
    end)
    
    {:reply, :ok, new_state}
  end
  
  def handle_call({:unsubscribe, subscriber_pid}, _from, state) do
    new_subscribers = MapSet.delete(state.subscribers, subscriber_pid)
    new_state = %{state | subscribers: new_subscribers}
    
    {:reply, :ok, new_state}
  end
  
  @impl true
  def handle_info({:step_complete, execution_id, step_index, result}, state) do
    event = %{
      type: "execution.step_complete",
      data: %{
        execution_id: execution_id,
        step_index: step_index,
        result: result
      },
      timestamp: DateTime.utc_now()
    }
    
    broadcast_event(state, event)
    new_state = add_event(state, event)
    
    {:noreply, new_state}
  end
  
  def handle_info({:execution_complete, execution_id, result}, state) do
    event = %{
      type: "execution.complete",
      data: %{
        execution_id: execution_id,
        result: result
      },
      timestamp: DateTime.utc_now()
    }
    
    broadcast_event(state, event)
    new_state = %{add_event(state, event) | status: :completed}
    
    # Schedule cleanup after 5 minutes
    Process.send_after(self(), :cleanup, 300_000)
    
    {:noreply, new_state}
  end
  
  def handle_info({:execution_failed, execution_id, error}, state) do
    event = %{
      type: "execution.error",
      data: %{
        execution_id: execution_id,
        error: format_error(error)
      },
      timestamp: DateTime.utc_now()
    }
    
    broadcast_event(state, event)
    new_state = %{add_event(state, event) | status: :failed}
    
    # Schedule cleanup after 5 minutes
    Process.send_after(self(), :cleanup, 300_000)
    
    {:noreply, new_state}
  end
  
  def handle_info({:execution_cancelled, execution_id}, state) do
    event = %{
      type: "execution.cancelled",
      data: %{
        execution_id: execution_id
      },
      timestamp: DateTime.utc_now()
    }
    
    broadcast_event(state, event)
    new_state = %{add_event(state, event) | status: :cancelled}
    
    {:noreply, new_state}
  end
  
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Remove dead subscriber
    new_subscribers = MapSet.delete(state.subscribers, pid)
    new_state = %{state | subscribers: new_subscribers}
    
    # Stop if no more subscribers and execution is complete
    if MapSet.size(new_subscribers) == 0 and state.status != :active do
      {:stop, :normal, new_state}
    else
      {:noreply, new_state}
    end
  end
  
  def handle_info(:cleanup, state) do
    # Clean up if no subscribers
    if MapSet.size(state.subscribers) == 0 do
      {:stop, :normal, state}
    else
      # Reschedule cleanup
      Process.send_after(self(), :cleanup, 300_000)
      {:noreply, state}
    end
  end
  
  def handle_info(_msg, state) do
    {:noreply, state}
  end
  
  # Private functions
  
  defp via_tuple(execution_id) do
    {:via, Registry, {PrismaticWeb.SSERegistry, execution_id}}
  end
  
  defp broadcast_event(state, event) do
    Enum.each(state.subscribers, fn subscriber_pid ->
      send(subscriber_pid, {:sse_event, event})
    end)
  end
  
  defp add_event(state, event) do
    # Keep only last 50 events to prevent memory bloat
    new_events = [event | Enum.take(state.events, 49)]
    %{state | events: new_events}
  end
  
  defp format_error(error) when is_binary(error), do: error
  defp format_error(error) when is_atom(error), do: to_string(error)
  defp format_error(error), do: inspect(error)
end
```

### 2.5 Context Manager

```elixir
# apps/prismatic_web/lib/prismatic_web/llm/context_manager.ex
defmodule PrismaticWeb.LLM.ContextManager do
  @moduledoc """
  Manages context attachments for prompt execution.
  """
  
  require Logger
  
  @doc """
  Fetches context data based on configuration.
  """
  def fetch_context(config) do
    case config.type do
      "code" -> fetch_code_context(config)
      "state" -> fetch_state_context(config)
      "metrics" -> fetch_metrics_context(config)
      "file" -> fetch_file_context(config)
      _ -> {:error, "Unknown context type: #{config.type}"}
    end
  end
  
  # Private functions
  
  defp fetch_code_context(config) do
    case config.source do
      "git" -> fetch_git_code(config)
      "file" -> fetch_file_code(config)
      "url" -> fetch_url_code(config)
      _ -> {:error, "Unknown code source: #{config.source}"}
    end
  end
  
  defp fetch_state_context(config) do
    case config.source do
      "system" -> fetch_system_state(config)
      "database" -> fetch_database_state(config)
      "api" -> fetch_api_state(config)
      _ -> {:error, "Unknown state source: #{config.source}"}
    end
  end
  
  defp fetch_metrics_context(config) do
    case config.source do
      "prometheus" -> fetch_prometheus_metrics(config)
      "system" -> fetch_system_metrics(config)
      "application" -> fetch_application_metrics(config)
      _ -> {:error, "Unknown metrics source: #{config.source}"}
    end
  end
  
  defp fetch_file_context(config) do
    case File.read(config.path) do
      {:ok, content} ->
        {:ok, %{
          type: "file",
          path: config.path,
          content: content,
          size: byte_size(content),
          fetched_at: DateTime.utc_now()
        }}
      
      {:error, reason} ->
        {:error, "Failed to read file: #{reason}"}
    end
  end
  
  defp fetch_git_code(config) do
    # Implementation for fetching code from Git repository
    # This would integrate with Git APIs or local repositories
    {:ok, %{
      type: "code",
      source: "git",
      repository: config.repository,
      branch: config.branch || "main",
      path: config.path,
      content: "# Git code content would be fetched here",
      fetched_at: DateTime.utc_now()
    }}
  end
  
  defp fetch_file_code(config) do
    case File.read(config.path) do
      {:ok, content} ->
        {:ok, %{
          type: "code",
          source: "file",
          path: config.path,
          content: content,
          language: detect_language(config.path),
          fetched_at: DateTime.utc_now()
        }}
      
      {:error, reason} ->
        {:error, "Failed to read code file: #{reason}"}
    end
  end
  
  defp fetch_url_code(config) do
    case Req.get(config.url) do
      {:ok, %{status: 200, body: content}} ->
        {:ok, %{
          type: "code",
          source: "url",
          url: config.url,
          content: content,
          fetched_at: DateTime.utc_now()
        }}
      
      {:ok, %{status: status}} ->
        {:error, "HTTP #{status} when fetching code from URL"}
      
      {:error, reason} ->
        {:error, "Failed to fetch code from URL: #{inspect(reason)}"}
    end
  end
  
  defp fetch_system_state(_config) do
    # Fetch system state information
    {:ok, %{
      type: "state",
      source: "system",
      data: %{
        memory_usage: get_memory_usage(),
        cpu_usage: get_cpu_usage(),
        disk_usage: get_disk_usage(),
        uptime: get_system_uptime()
      },
      fetched_at: DateTime.utc_now()
    }}
  end
  
  defp fetch_database_state(config) do
    # Fetch database state - would integrate with actual database
    {:ok, %{
      type: "state",
      source: "database",
      data: %{
        connection_count: 10,
        query_performance: "good",
        table_sizes: %{}
      },
      fetched_at: DateTime.utc_now()
    }}
  end
  
  defp fetch_api_state(config) do
    case Req.get(config.url, headers: config.headers || []) do
      {:ok, %{status: 200, body: data}} ->
        {:ok, %{
          type: "state",
          source: "api",
          url: config.url,
          data: data,
          fetched_at: DateTime.utc_now()
        }}
      
      {:error, reason} ->
        {:error, "Failed to fetch API state: #{inspect(reason)}"}
    end
  end
  
  defp fetch_prometheus_metrics(config) do
    # Fetch metrics from Prometheus
    url = "#{config.prometheus_url}/api/v1/query"
    params = [query: config.query]
    
    case Req.get(url, params: params) do
      {:ok, %{status: 200, body: data}} ->
        {:ok, %{
          type: "metrics",
          source: "prometheus",
          query: config.query,
          data: data,
          fetched_at: DateTime.utc_now()
        }}
      
      {:error, reason} ->
        {:error, "Failed to fetch Prometheus metrics: #{inspect(reason)}"}
    end
  end
  
  defp fetch_system_metrics(_config) do
    {:ok, %{
      type: "metrics",
      source: "system",
      data: %{
        memory: get_memory_usage(),
        cpu: get_cpu_usage(),
        disk: get_disk_usage(),
        network: get_network_stats()
      },
      fetched_at: DateTime.utc_now()
    }}
  end
  
  defp fetch_application_metrics(_config) do
    # Fetch application-specific metrics
    {:ok, %{
      type: "metrics",
      source: "application",
      data: %{
        request_count: 1000,
        response_time: 150,
        error_rate: 0.01,
        active_connections: 50
      },
      fetched_at: DateTime.utc_now()
    }}
  end
  
  # Helper functions
  
  defp detect_language(path) do
    case Path.extname(path) do
      ".ex" -> "elixir"
      ".exs" -> "elixir"
      ".js" -> "javascript"
      ".ts" -> "typescript"
      ".py" -> "python"
      ".rb" -> "ruby"
      ".go" -> "go"
      ".rs" -> "rust"
      ".java" -> "java"
      ".cpp" -> "cpp"
      ".c" -> "c"
      ".h" -> "c"
      ".md" -> "markdown"
      ".json" -> "json"
      ".yaml" -> "yaml"
      ".yml" -> "yaml"
      ".xml" -> "xml"
      ".html" -> "html"
      ".css" -> "css"
      ".sql" -> "sql"
      _ -> "text"
    end
  end
  
  defp get_memory_usage do
    case :erlang.memory() do
      memory when is_list(memory) ->
        total = Keyword.get(memory, :total, 0)
        processes = Keyword.get(memory, :processes, 0)
        %{total: total, processes: processes, unit: "bytes"}
      _ ->
        %{total: 0, processes: 0, unit: "bytes"}
    end
  end
  
  defp get_cpu_usage do
    # This is a simplified CPU usage - in production you'd use proper system monitoring
    case :cpu_sup.avg1() do
      cpu when is_integer(cpu) -> cpu / 256 * 100
      _ -> 0.0
    end
  rescue
    _ -> 0.0
  end
  
  defp get_disk_usage do
    # Simplified disk usage
    %{used: 50.0, total: 100.0, unit: "GB"}
  end
  
  defp get_system_uptime do
    case :erlang.statistics(:wall_clock) do
      {uptime_ms, _} -> div(uptime_ms, 1000)
      _ -> 0
    end
  end
  
  defp get_network_stats do
    %{
      bytes_sent: 1_000_000,
      bytes_received: 2_000_000,
      packets_sent: 10_000,
      packets_received: 15_000
    }
  end
end
```

---

## 3. Blackboard System Core Integration Architecture

### 3.1 Current State Analysis

**Existing Foundation**:
- ✅ [`BlackboardLive`](apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex) - Complete UI with monitoring dashboard
- ✅ [`BlackboardSync`](apps/prismatic_kernel/lib/prismatic_kernel/ai_platform/blackboard_sync.ex) - Coordination service ready
- ✅ [`BlackboardBridge`](apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex:32) - Integration bridge placeholder

**Missing Components**:
- ❌ Core Blackboard system with frame management
- ❌ Knowledge Source registration and execution system
- ❌ Activation system with rule-based processing
- ❌ Real-time frame visualization

### 3.2 Core Blackboard System

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/core.ex
defmodule PrismaticWeb.Blackboard.Core do
  @moduledoc """
  Core Blackboard system implementation with frame management and Knowledge Sources.
  
  The Blackboard pattern provides a shared knowledge space where multiple
  Knowledge Sources can contribute information and trigger activations.
  """
  
  use GenServer
  
  require Logger
  
  alias PrismaticWeb.Blackboard.{Frame, KnowledgeSource, Activation}
  
  defstruct [
    :frames,
    :knowledge_sources,
    :activations,
    :rules,
    :metrics,
    :subscribers
  ]
  
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  @doc """
  Adds a frame to the blackboard.
  """
  def add_frame(frame_data) do
    GenServer.call(__MODULE__, {:add_frame, frame_data})
  end
  
  @doc """
  Gets frames matching criteria.
  """
  def get_frames(criteria \\ %{}) do
    GenServer.call(__MODULE__, {:get_frames, criteria})
  end
  
  @doc """
  Registers a Knowledge Source.
  """
  def register_knowledge_source(ks_module, config \\ %{}) do
    GenServer.call(__MODULE__, {:register_ks, ks_module, config})
  end
  
  @doc """
  Gets registered Knowledge Sources.
  """
  def get_knowledge_sources do
    GenServer.call(__MODULE__, :get_knowledge_sources)
  end
  
  @doc """
  Gets recent activations.
  """
  def get_recent_activations(limit \\ 50) do
    GenServer.call(__MODULE__, {:get_recent_activations, limit})
  end
  
  @doc """
  Subscribes to blackboard events.
  """
  def subscribe(subscriber_pid) do
    GenServer.call(__MODULE__, {:subscribe, subscriber_pid})
  end
  
  @doc """
  Creates a test frame for demonstration.
  """
  def create_test_frame(type, data) do
    GenServer.call(__MODULE__, {:create_test_frame, type, data})
  end
  
  # GenServer Callbacks
  
  @impl true
  def init(_opts) do
    Logger.info("Starting Blackboard Core System")
    
    state = %__MODULE__{
      frames: %{},
      knowledge_sources: %{},
      activations: [],
      rules: load_default_rules(),
      metrics: %{
        total_frames: 0,
        total_activations: 0,
        active_ks: 0
      },
      subscribers: MapSet.new()
    }
    
    # Start periodic cleanup
    :timer.send_interval(60_000, self(), :cleanup)
    
    {:ok, state}
  end
  
  @impl true
  def handle_call({:add_frame, frame_data}, _from, state) do
    frame = Frame.create(frame_data)
    
    # Store frame
    new_frames = Map.put(state.frames, frame.id, frame)
    
    # Update metrics
    new_metrics = %{state.metrics | total_frames: state.metrics.total_frames + 1}
    
    new_state = %{state | frames: new_frames, metrics: new_metrics}
    
    # Broadcast frame addition
    broadcast_event(state, {:frame_added, frame})
    
    # Trigger Knowledge Source activations
    spawn(fn -> trigger_activations(frame, state) end)
    
    {:reply, {:ok, frame}, new_state}
  end
  
  def handle_call({:get_frames, criteria}, _from, state) do
    frames = filter_frames(state.frames, criteria)
    {:reply, frames, state}
  end
  
  def handle_call({:register_ks, ks_module, config}, _from, state) do
    case KnowledgeSource.validate(ks_module) do
      :ok ->
        ks = %{
          module: ks_module,
          config: config,
          registered_at: DateTime.utc_now(),
          activation_count: 0,
          last_activation: nil
        }
        
        new_ks = Map.put(state.knowledge_sources, ks_module, ks)
        new_metrics = %{state.metrics | active_ks: map_size(new_ks)}
        new_state = %{state | knowledge_sources: new_ks, metrics: new_metrics}
        
        Logger.info("Registered Knowledge Source: #{ks_module}")
        broadcast_event(state, {:ks_registered, ks_module})
        
        {:reply, :ok, new_state}
      
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end
  
  def handle_call(:get_knowledge_sources, _from, state) do
    ks_list = Enum.map(state.knowledge_sources, fn {module, ks} ->
      Map.put(ks, :name, module)
    end)
    {:reply, ks_list, state}
  end
  
  def handle_call({:get_recent_activations, limit}, _from, state) do
    recent = Enum.take(state.activations, limit)
    {:reply, recent, state}
  end
  
  def handle_call({:subscribe, subscriber_pid}, _from, state) do
    Process.monitor(subscriber_pid)
    new_subscribers = MapSet.put(state.subscribers, subscriber_pid)
    new_state = %{state | subscribers: new_subscribers}
    {:reply, :ok, new_state}
  end
  
  def handle_call({:create_test_frame, type, data}, _from, state) do
    frame_data = %{
      type: type,
      content: data,
      source: "test",
      metadata: %{
        created_by: "system",
        test_frame: true
      }
    }
    
    frame = Frame.create(frame_data)
    new_frames = Map.put(state.frames, frame.id, frame)
    new_metrics = %{state.metrics | total_frames: state.metrics.total_frames + 1}
    new_state = %{state | frames: new_frames, metrics: new_metrics}
    
    broadcast_event(state, {:frame_added, frame})
    
    {:reply, {:ok, frame}, new_state}
  end
  
  @impl true
  def handle_info({:activation_complete, activation}, state) do
    # Add activation to history
    new_activations = [activation | Enum.take(state.activations, 99)]
    new_metrics = %{state.metrics | total_activations: state.metrics.total_activations + 1}
    
    # Update Knowledge Source stats
    new_ks = update_in(state.knowledge_sources, [activation.ks_module], fn ks ->
      %{ks | 
        activation_count: ks.activation_count + 1,
        last_activation: DateTime.utc_now()
      }
    end)
    
    new_state = %{state | 
      activations: new_activations,
      metrics: new_metrics,
      knowledge_sources: new_ks
    }
    
    broadcast_event(state, {:activation_complete, activation})
    
    {:noreply, new_state}
  end
  
  def handle_info(:cleanup, state) do
    # Clean up old frames (keep last 1000)
    frame_list = Map.values(state.frames)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> Enum.take(1000)
    
    new_frames = Map.new(frame_list, &{&1.id, &1})
    
    new_state = %{state | frames: new_frames}
    {:noreply, new_state}
  end
  
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    new_subscribers = MapSet.delete(state.subscribers, pid)
    new_state = %{state | subscribers: new_subscribers}
    {:noreply, new_state}
  end
  
  # Private functions
  
  defp load_default_rules do
    [
      %{
        id: "llm_response_analysis",
        description: "Analyze LLM responses for insights",
        conditions: [
          %{field: :type, operator: :equals, value: "llm_response"},
          %{field: :content, operator: :contains, value: "error"}
        ],
        actions: [:extract_insights, :notify_operators]
      },
      %{
        id: "system_health_monitoring",
        description: "Monitor system health metrics",
        conditions: [
          %{field: :type, operator: :equals, value: "system_metric"},
          %{field: :value, operator: :greater_than, value: 80}
        ],
        actions: [:alert_high_usage, :suggest_optimization]
      }
    ]
  end
  
  defp filter_frames(frames, criteria) do
    frames
    |> Map.values()
    |> Enum.filter(&matches_criteria?(&1, criteria))
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
  end
  
  defp matches_criteria?(frame, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :type -> frame.type == value
        :source -> frame.source == value
        :after -> DateTime.compare(frame.created_at, value) != :lt
        :before -> DateTime.compare(frame.created_at, value) != :gt
        _ -> true
      end
    end)
  end
  
  defp trigger_activations(frame, state) do
    # Check each Knowledge Source for activation conditions
    Enum.each(state.knowledge_sources, fn {ks_module, ks_config} ->
      if should_activate?(ks_module, frame, state.rules) do
        activate_knowledge_source(ks_module, frame, ks_config)
      end
    end)
  end
  
  defp should_activate?(ks_module, frame, rules) do
    # Check if any rules match for this Knowledge Source and frame
    Enum.any?(rules, fn rule ->
      matches_rule?(frame, rule) and applies_to_ks?(rule, ks_module)
    end)
  end
  
  defp matches_rule?(frame, rule) do
    Enum.all?(rule.conditions, fn condition ->
      evaluate_condition(frame, condition)
    end)
  end
  
  defp evaluate_condition(frame, condition) do
    value = get_frame_value(frame, condition.field)
    
    case condition.operator do
      :equals -> value == condition.value
      :contains -> String.contains?(to_string(value), to_string(condition.value))
      :greater_than -> is_number(value) and value > condition.value
      :less_than -> is_number(value) and value < condition.value
      _ -> false
    end
  end
  
  defp get_frame_value(frame, field) do
    case field do
      :type -> frame.type
      :source -> frame.source
      :content -> frame.content
      :created_at -> frame.created_at
      _ -> Map.get(frame.metadata, field)
    end
  end
  
  defp applies_to_ks?(rule, ks_module) do
    # For now, all rules apply to all Knowledge Sources
    # In a more sophisticated system, rules could be tagged for specific KS
    true
  end
  
  defp activate_knowledge_source(ks_module, frame, ks_config) do
    activation = Activation.create(ks_module, frame, ks_config)
    
    try do
      # Execute Knowledge Source
      result = apply(ks_module, :process, [frame, ks_config])
      
      completed_activation = %{activation | 
        status: :completed,
        result: result,
        completed_at: DateTime.utc_now()
      }
      
      send(__MODULE__, {:activation_complete, completed_activation})
      
    rescue
      error ->
        failed_activation = %{activation | 
          status: :failed,
          error: inspect(error),
          completed_at: DateTime.utc_now()
        }
        
        send(__MODULE__, {:activation_complete, failed_activation})
        Logger.error("Knowledge Source activation failed: #{ks_module} - #{inspect(error)}")
    end
  end
  
  defp broadcast_event(state, event) do
    Enum.each(state.subscribers, fn subscriber_pid ->
      send(subscriber_pid, {:blackboard_event, event})
    end)
  end
end
```

### 3.3 Frame Management

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/frame.ex
defmodule PrismaticWeb.Blackboard.Frame do
  @moduledoc """
  Represents a frame of knowledge on the blackboard.
  """
  
  defstruct [
    :id,
    :type,
    :content,
    :source,
    :metadata,
    :created_at,
    :updated_at,
    :version,
    :parent_id,
    :children,
    :tags
  ]
  
  @doc """
  Creates a new frame.
  """
  def create(data) do
    %__MODULE__{
      id: generate_id(),
      type: data.type,
      content: data.content,
      source: data.source,
      metadata: data.metadata || %{},
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      version: 1,
      parent_id: data.parent_id,
      children: [],
      tags: data.tags || []
    }
  end
  
  @doc """
  Updates a frame with new content.
  """
  def update(frame, updates) do
    %{frame |
      content: updates.content || frame.content,
      metadata: Map.merge(frame.metadata, updates.metadata || %{}),
      updated_at: DateTime.utc_now(),
      version: frame.version + 1,
      tags: updates.tags || frame.tags
    }
  end
  
  @doc """
  Adds a child frame reference.
  """
  def add_child(frame, child_id) do
    %{frame | children: [child_id | frame.children]}
  end
  
  @doc """
  Checks if frame matches search criteria.
  """
  def matches?(frame, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :type -> frame.type == value
        :source -> frame.source == value
        :tag -> value in frame.tags
        :content_contains -> String.contains?(to_string(frame.content), to_string(value))
        :after -> DateTime.compare(frame.created_at, value) != :lt
        :before -> DateTime.compare(frame.created_at, value) != :gt
        _ -> true
      end
    end)
  end
  
  @doc """
  Converts frame to a map for JSON serialization.
  """
  def to_map(frame) do
    %{
      id: frame.id,
      type: frame.type,
      content: frame.content,
      source: frame.source,
      metadata: frame.metadata,
      created_at: frame.created_at,
      updated_at: frame.updated_at,
      version: frame.version,
      parent_id: frame.parent_id,
      children: frame.children,
      tags: frame.tags
    }
  end
  
  # Private functions
  
  defp generate_id do
    "frame_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
```

### 3.4 Knowledge Source System

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/knowledge_source.ex
defmodule PrismaticWeb.Blackboard.KnowledgeSource do
  @moduledoc """
  Behaviour and utilities for Knowledge Sources.
  
  Knowledge Sources are modules that can process frames and contribute
  new knowledge to the blackboard.
  """
  
  @doc """
  Processes a frame and potentially creates new frames or insights.
  """
  @callback process(frame :: PrismaticWeb.Blackboard.Frame.t(), config :: map()) :: 
    {:ok, result :: term()} | {:error, reason :: term()}
  
  @doc """
  Returns metadata about this Knowledge Source.
  """
  @callback metadata() :: %{
    name: String.t(),
    description: String.t(),
    version: String.t(),
    capabilities: [atom()],
    required_config: [atom()]
  }
  
  @doc """
  Validates that a module implements the Knowledge Source behaviour.
  """
  def validate(module) do
    behaviours = module.module_info(:attributes)
    |> Keyword.get(:behaviour, [])
    
    if __MODULE__ in behaviours do
      :ok
    else
      {:error, "Module does not implement KnowledgeSource behaviour"}
    end
  end
  
  @doc """
  Gets metadata from a Knowledge Source module.
  """
  def get_metadata(module) do
    try do
      module.metadata()
    rescue
      _ -> %{
        name: to_string(module),
        description: "No description available",
        version: "unknown",
        capabilities: [],
        required_config: []
      }
    end
  end
end
```

### 3.5 Built-in Knowledge Sources

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/knowledge_sources/llm_analyzer.ex
defmodule PrismaticWeb.Blackboard.KnowledgeSources.LlmAnalyzer do
  @moduledoc """
  Knowledge Source that analyzes LLM responses for insights.
  """
  
  @behaviour PrismaticWeb.Blackboard.KnowledgeSource
  
  alias PrismaticWeb.Blackboard.{Core, Frame}
  
  @impl true
  def process(frame, config) do
    case frame.type do
      "llm_response" -> analyze_llm_response(frame, config)
      "llm_conversation" -> analyze_conversation(frame, config)
      _ -> {:ok, :no_action}
    end
  end
  
  @impl true
  def metadata do
    %{
      name: "LLM Response Analyzer",
      description: "Analyzes LLM responses to extract insights and patterns",
      version: "1.0.0",
      capabilities: [:sentiment_analysis, :topic_extraction, :quality_assessment],
      required_config: []
    }
  end
  
  # Private functions
  
  defp analyze_llm_response(frame, _config) do
    content = frame.content
    
    insights = %{
      sentiment: analyze_sentiment(content),
      topics: extract_topics(content),
      quality_score: assess_quality(content),
      word_count: count_words(content),
      complexity: assess_complexity(content)
    }
    
    # Create insight frame
    insight_frame = %{
      type: "llm_insight",
      content: insights,
      source: "llm_analyzer",
      parent_id: frame.id,
      metadata: %{
        analyzer_version: "1.0.0",
        analyzed_at: DateTime.utc_now()
      }
    }
    
    Core.add_frame(insight_frame)
    
    {:ok, insights}
  end
  
  defp analyze_conversation(frame, _config) do
    # Analyze entire conversation for patterns
    conversation_data = frame.content
    
    analysis = %{
      turn_count: length(conversation_data.turns || []),
      avg_response_length: calculate_avg_response_length(conversation_data),
      topic_progression: analyze_topic_progression(conversation_data),
      engagement_score: calculate_engagement_score(conversation_data)
    }
    
    # Create conversation analysis frame
    analysis_frame = %{
      type: "conversation_analysis",
      content: analysis,
      source: "llm_analyzer",
      parent_id: frame.id,
      metadata: %{
        conversation_id: conversation_data.id,
        analyzed_at: DateTime.utc_now()
      }
    }
    
    Core.add_frame(analysis_frame)
    
    {:ok, analysis}
  end
  
  defp analyze_sentiment(content) do
    # Simple sentiment analysis - in production, use proper NLP library
    positive_words = ["good", "great", "excellent", "amazing", "wonderful", "helpful"]
    negative_words = ["bad", "terrible", "awful", "horrible", "useless", "wrong"]
    
    content_lower = String.downcase(content)
    
    positive_count = Enum.count(positive_words, &String.contains?(content_lower, &1))
    negative_count = Enum.count(negative_words, &String.contains?(content_lower, &1))
    
    cond do
      positive_count > negative_count -> "positive"
      negative_count > positive_count -> "negative"
      true -> "neutral"
    end
  end
  
  defp extract_topics(content) do
    # Simple topic extraction - in production, use proper NLP
    words = content
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(5)
    |> Enum.map(&elem(&1, 0))
    
    words
  end
  
  defp assess_quality(content) do
    # Simple quality assessment
    word_count = count_words(content)
    sentence_count = length(String.split(content, ~r/[.!?]+/))
    
    cond do
      word_count < 10 -> 0.3
      word_count > 100 and sentence_count > 5 -> 0.9
      word_count > 50 -> 0.7
      true -> 0.5
    end
  end
  
  defp count_words(content) do
    content
    |> String.split()
    |> length()
  end
  
  defp assess_complexity(content) do
    # Simple complexity assessment based on sentence length and vocabulary
    words = String.split(content)
    avg_word_length = words
    |> Enum.map(&String.length/1)
    |> Enum.sum()
    |> div(max(length(words), 1))
    
    cond do
      avg_word_length > 6 -> "high"
      avg_word_length > 4 -> "medium"
      true -> "low"
    end
  end
  
  defp calculate_avg_response_length(conversation_data) do
    turns = conversation_data.turns || []
    assistant_turns = Enum.filter(turns, &(&1.role == "assistant"))
    
    if length(assistant_turns) > 0 do
      total_length = assistant_turns
      |> Enum.map(&String.length(&1.content))
      |> Enum.sum()
      
      div(total_length, length(assistant_turns))
    else
      0
    end
  end
  
  defp analyze_topic_progression(conversation_data) do
    # Analyze how topics change throughout conversation
    turns = conversation_data.turns || []
    
    topics_by_turn = Enum.map(turns, fn turn ->
      extract_topics(turn.content)
    end)
    
    %{
      topic_changes: count_topic_changes(topics_by_turn),
      dominant_topics: find_dominant_topics(topics_by_turn)
    }
  end
  
  defp calculate_engagement_score(conversation_data) do
    turns = conversation_data.turns || []
    
    if length(turns) > 0 do
      user_turns = Enum.filter(turns, &(&1.role == "user"))
      avg_user_length = user_turns
      |> Enum.map(&String.length(&1.content))
      |> Enum.sum()
      |> div(max(length(user_turns), 1))
      
      # Simple engagement score based on turn count and user message length
      turn_score = min(length(turns) / 10, 1.0)
      length_score = min(avg_user_length / 100, 1.0)
      
      (turn_score + length_score) / 2
    else
      0.0
    end
  end
  
  defp count_topic_changes(topics_by_turn) do
    topics_by_turn
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [prev, curr] ->
      MapSet.disjoint?(MapSet.new(prev), MapSet.new(curr))
    end)
  end
  
  defp find_dominant_topics(topics_by_turn) do
    topics_by_turn
    |> List.flatten()
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(3)
    |> Enum.map(&elem(&1, 0))
  end
end
```

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/knowledge_sources/system_monitor.ex
defmodule PrismaticWeb.Blackboard.KnowledgeSources.SystemMonitor do
  @moduledoc """
  Knowledge Source that monitors system health and performance.
  """
  
  @behaviour PrismaticWeb.Blackboard.KnowledgeSource
  
  alias PrismaticWeb.Blackboard.{Core, Frame}
  
  @impl true
  def process(frame, config) do
    case frame.type do
      "system_metric" -> analyze_system_metric(frame, config)
      "performance_data" -> analyze_performance(frame, config)
      _ -> {:ok, :no_action}
    end
  end
  
  @impl true
  def metadata do
    %{
      name: "System Monitor",
      description: "Monitors system health and performance metrics",
      version: "1.0.0",
      capabilities: [:health_monitoring, :performance_analysis, :alerting],
      required_config: [:alert_thresholds]
    }
  end
  
  # Private functions
  
  defp analyze_system_metric(frame, config) do
    metric_data = frame.content
    thresholds = config[:alert_thresholds] || %{}
    
    alerts = check_thresholds(metric_data, thresholds)
    
    if length(alerts) > 0 do
      # Create alert frame
      alert_frame = %{
        type: "system_alert",
        content: %{
          alerts: alerts,
          metric_data: metric_data,
          severity: determine_severity(alerts)
        },
        source: "system_monitor",
        parent_id: frame.id,
        metadata: %{
          alert_count: length(alerts),
          generated_at: DateTime.utc_now()
        }
      }
      
      Core.add_frame(alert_frame)
    end
    
    {:ok, %{alerts_generated: length(alerts)}}
  end
  
  defp analyze_performance(frame, config) do
    performance_data = frame.content
    
    analysis = %{
      trend: analyze_trend(performance_data),
      bottlenecks: identify_bottlenecks(performance_data),
      recommendations: generate_recommendations(performance_data)
    }
    
    # Create performance analysis frame
    analysis_frame = %{
      type: "performance_analysis",
      content: analysis,
      source: "system_monitor",
      parent_id: frame.id,
      metadata: %{
        analyzed_at: DateTime.utc_now(),
        data_points: map_size(performance_data)
      }
    }
    
    Core.add_frame(analysis_frame)
    
    {:ok, analysis}
  end
  
  defp check_thresholds(metric_data, thresholds) do
    Enum.reduce(thresholds, [], fn {metric, threshold}, alerts ->
      case Map.get(metric_data, metric) do
        nil -> alerts
        value when is_number(value) ->
          if value > threshold do
            alert = %{
              metric: metric,
              value: value,
              threshold: threshold,
              severity: calculate_severity(value, threshold)
            }
            [alert | alerts]
          else
            alerts
          end
        _ -> alerts
      end
    end)
  end
  
  defp determine_severity(alerts) do
    max_severity = alerts
    |> Enum.map(& &1.severity)
    |> Enum.max(fn -> :low end)
    
    max_severity
  end
  
  defp calculate_severity(value, threshold) do
    ratio = value / threshold
    
    cond do
      ratio > 2.0 -> :critical
      ratio > 1.5 -> :high
      ratio > 1.2 -> :medium
      true -> :low
    end
  end
  
  defp analyze_trend(performance_data) do
    # Simple trend analysis - in production, use proper time series analysis
    values = Map.values(performance_data)
    |> Enum.filter(&is_number/1)
    
    if length(values) > 1 do
      avg = Enum.sum(values) / length(values)
      recent_avg = values |> Enum.take(-3) |> Enum.sum() |> div(3)
      
      cond do
        recent_avg > avg * 1.1 -> :increasing
        recent_avg < avg * 0.9 -> :decreasing
        true -> :stable
      end
    else
      :unknown
    end
  end
  
  defp identify_bottlenecks(performance_data) do
    # Identify potential bottlenecks based on metric values
    bottlenecks = []
    
    bottlenecks = if Map.get(performance_data, :cpu_usage, 0) > 80 do
      ["High CPU usage" | bottlenecks]
    else
      bottlenecks
    end
    
    bottlenecks = if Map.get(performance_data, :memory_usage, 0) > 85 do
      ["High memory usage" | bottlenecks]
    else
      bottlenecks
    end
    
    bottlenecks = if Map.get(performance_data, :disk_io, 0) > 90 do
      ["High disk I/O" | bottlenecks]
    else
      bottlenecks
    end
    
    bottlenecks
  end
  
  defp generate_recommendations(performance_data) do
    recommendations = []
    
    recommendations = if Map.get(performance_data, :cpu_usage, 0) > 80 do
      ["Consider scaling horizontally or optimizing CPU-intensive processes" | recommendations]
    else
      recommendations
    end
    
    recommendations = if Map.get(performance_data, :memory_usage, 0) > 85 do
      ["Review memory usage patterns and consider increasing available memory" | recommendations]
    else
      recommendations
    end
    
    recommendations = if Map.get(performance_data, :response_time, 0) > 1000 do
      ["Investigate slow response times and optimize critical paths" | recommendations]
    else
      recommendations
    end
    
    recommendations
  end
end
```

### 3.6 Activation System

```elixir
# apps/prismatic_web/lib/prismatic_web/blackboard/activation.ex
defmodule PrismaticWeb.Blackboard.Activation do
  @moduledoc """
  Represents an activation of a Knowledge Source.
  """
  
  defstruct [
    :id,
    :ks_module,
    :frame_id,
    :config,
    :status,
    :started_at,
    :completed_at,
    :result,
    :error,
    :duration_ms
  ]
  
  @doc """
  Creates a new activation.
  """
  def create(ks_module, frame, config) do
    %__MODULE__{
      id: generate_id(),
      ks_module: ks_module,
      frame_id: frame.id,
      config: config,
      status: :running,
      started_at: DateTime.utc_now(),
      completed_at: nil,
      result: nil,
      error: nil,
      duration_ms: nil
    }
  end
  
  @doc """
  Marks activation as completed.
  """
  def complete(activation, result) do
    completed_at = DateTime.utc_now()
    duration_ms = DateTime.diff(completed_at, activation.started_at, :millisecond)
    
    %{activation |
      status: :completed,
      completed_at: completed_at,
      result: result,

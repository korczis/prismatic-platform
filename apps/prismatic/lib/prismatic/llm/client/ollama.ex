defmodule Prismatic.LLM.Client.Ollama do
  @moduledoc """
  Production-grade Ollama client for local LLM deployment.

  Ollama allows running large language models locally on your machine.
  This client provides full integration with Ollama's API, supporting
  all models available in the Ollama ecosystem.

  ## Features

  - **Local LLM execution** - Run models on your own hardware
  - **No API costs** - Free inference on local models
  - **Privacy** - Data never leaves your machine
  - **Streaming support** - Real-time response streaming
  - **Model management** - List, pull, and manage local models
  - **Embeddings** - Generate embeddings with local models
  - **Multiple model support** - Llama 2, Mistral, CodeLlama, etc.

  ## Prerequisites

  1. **Install Ollama**: https://ollama.ai/download
  2. **Pull models**: `ollama pull llama2` (or any model you want)
  3. **Start Ollama**: `ollama serve` (usually starts automatically)

  ## Configuration

  Configure in `config/config.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.Client.Ollama,
    base_url: "http://localhost:11434",  # Default Ollama port
    timeout: 120_000  # 2 minutes for large model inference
  ```

  ## Environment Variables

  - `OLLAMA_BASE_URL` - Custom Ollama endpoint (default: http://localhost:11434)

  ## Usage Examples

  ### Chat Completion

  ```elixir
  messages = [
    %{role: :system, content: "You are a helpful assistant."},
    %{role: :user, content: "What is Elixir?"}
  ]

  {:ok, response} = Prismatic.LLM.Client.Ollama.chat(messages, model: "llama2")
  IO.puts(response.content)
  ```

  ### Streaming Chat

  ```elixir
  {:ok, stream} = Prismatic.LLM.Client.Ollama.stream_chat(messages, model: "mistral")

  stream
  |> Enum.each(fn chunk ->
    IO.write(chunk.content)
  end)
  ```

  ### Generate Embeddings

  ```elixir
  {:ok, embedding} = Prismatic.LLM.Client.Ollama.embed(
    "semantic search query",
    model: "llama2"
  )
  ```

  ### List Available Models

  ```elixir
  {:ok, models} = Prismatic.LLM.Client.Ollama.list_models()
  Enum.each(models, fn model ->
    IO.puts("Model: \#{model.name} (Size: \#{model.size})")
  end)
  ```

  ## Popular Models

  - **llama2** - Meta's Llama 2 (7B, 13B, 70B)
  - **mistral** - Mistral 7B (excellent performance/size ratio)
  - **codellama** - Meta's Code Llama for programming
  - **neural-chat** - Intel's neural chat model
  - **starling-lm** - High-quality conversational model
  - **phi** - Microsoft's Phi-2 (small but capable)

  Pull models with: `ollama pull <model-name>`

  ## Error Handling

  - `{:error, :unreachable}` - Ollama service not running
  - `{:error, :model_not_found}` - Model not pulled locally
  - `{:error, :timeout}` - Inference timeout (increase timeout config)
  - `{:error, {:api_error, status, message}}` - Ollama API error

  ## Performance Tips

  1. **GPU acceleration** - Ollama automatically uses GPU if available
  2. **Model size** - Smaller models (7B) run faster than larger ones
  3. **Quantization** - Q4/Q5 quantized models save memory
  4. **Keep-alive** - Models stay in memory between requests

  ## References

  - [Ollama Website](https://ollama.ai)
  - [Ollama GitHub](https://github.com/ollama/ollama)
  - [Available Models](https://ollama.ai/library)
  """

  @behaviour Prismatic.LLM.Client.Behaviour

  require Logger

  alias Prismatic.LLM.Client.Behaviour

  # Default Ollama configuration
  @default_base_url "http://localhost:11434"
  @default_model "llama2"
  # 2 minutes for local inference
  @default_timeout 120_000

  ## Public API - Client.Behaviour Implementation

  @impl Behaviour
  def chat(messages, opts \\ []) do
    with {:ok, normalized_messages} <- normalize_messages(messages),
         {:ok, request_body} <- build_chat_request(normalized_messages, opts) do
      case post("/api/chat", request_body, opts) do
        {:ok, response} -> parse_chat_response(response)
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @impl Behaviour
  def stream_chat(messages, opts \\ []) do
    with {:ok, normalized_messages} <- normalize_messages(messages),
         {:ok, request_body} <-
           build_chat_request(normalized_messages, Keyword.put(opts, :stream, true)) do
      case post_stream("/api/chat", request_body, opts) do
        {:ok, stream} -> {:ok, parse_stream_response(stream)}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @impl Behaviour
  def embed(text_or_texts, opts \\ []) do
    input = if is_list(text_or_texts), do: text_or_texts, else: [text_or_texts]
    single_input = not is_list(text_or_texts)
    model = Keyword.get(opts, :model, @default_model)

    # Ollama embeddings endpoint expects single text at a time
    embeddings =
      Enum.reduce_while(input, {:ok, []}, fn text, {:ok, acc} ->
        request_body = %{
          model: model,
          prompt: text
        }

        case post("/api/embeddings", request_body, opts) do
          {:ok, %{"embedding" => embedding}} ->
            {:cont, {:ok, [embedding | acc]}}

          {:error, reason} ->
            {:halt, {:error, reason}}
        end
      end)

    case embeddings do
      {:ok, vectors} ->
        result =
          if single_input, do: List.first(Enum.reverse(vectors)), else: Enum.reverse(vectors)

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Behaviour
  def count_tokens(text, _opts \\ []) do
    # Ollama doesn't provide a token counting endpoint
    # Use approximation: ~4 characters per token
    approximate_tokens = (String.length(text) / 4) |> ceil()

    Logger.debug("[Ollama] Token count approximation: #{approximate_tokens} tokens")
    {:ok, approximate_tokens}
  end

  @impl Behaviour
  def list_models(_opts \\ []) do
    case get("/api/tags") do
      {:ok, %{"models" => models}} ->
        parse_models_response(models)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Behaviour
  def health_check(opts \\ []) do
    # Check if Ollama service is running
    case get("/api/tags", Keyword.put(opts, :timeout, 5_000)) do
      {:ok, _} -> :ok
      {:error, _} -> {:error, :unreachable}
    end
  end

  @impl Behaviour
  def get_config(_opts \\ []) do
    config = %{
      default_model: @default_model,
      default_embedding_model: @default_model,
      capabilities: [:chat, :streaming, :embeddings],
      provider: :ollama,
      base_url: get_base_url([]),
      notes: [
        "Local execution - no API costs",
        "Requires Ollama service running",
        "Models must be pulled first: ollama pull <model>",
        "GPU acceleration automatic if available"
      ]
    }

    {:ok, config}
  end

  ## Private Helper Functions

  # Message normalization: convert our format to Ollama format
  defp normalize_messages(messages) do
    normalized =
      Enum.map(messages, fn msg ->
        %{
          role: normalize_role(msg.role),
          content: msg.content
        }
      end)

    {:ok, normalized}
  rescue
    e ->
      Logger.error("[Ollama] Message normalization error: #{inspect(e)}")
      {:error, {:invalid_messages, e}}
  end

  defp normalize_role(:system), do: "system"
  defp normalize_role(:user), do: "user"
  defp normalize_role(:assistant), do: "assistant"
  defp normalize_role(role) when is_binary(role), do: role

  # Build Ollama chat request
  defp build_chat_request(messages, opts) do
    body = %{
      model: Keyword.get(opts, :model, @default_model),
      messages: messages,
      stream: Keyword.get(opts, :stream, false)
    }

    body =
      body
      |> maybe_add_option(:temperature, opts)
      |> maybe_add_option(:top_p, opts)
      |> maybe_add_option(:max_tokens, :num_predict, opts)
      |> maybe_add_option(:stop, opts)

    {:ok, body}
  end

  defp maybe_add_option(body, body_key, source_key, opts) do
    case Keyword.get(opts, source_key) do
      nil -> body
      value -> Map.put(body, body_key, value)
    end
  end

  defp maybe_add_option(body, key, opts) do
    maybe_add_option(body, key, key, opts)
  end

  # HTTP request functions

  defp get(path, opts \\ []) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[Ollama] GET #{url}")

    case Req.get(url: url, receive_timeout: timeout) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        Logger.error("[Ollama] Endpoint not found - check Ollama version")
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Ollama] Request failed #{status}: #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: :timeout}} ->
        Logger.error("[Ollama] Request timeout")
        {:error, :timeout}

      {:error, %{reason: :econnrefused}} ->
        Logger.error("[Ollama] Connection refused - is Ollama running? (ollama serve)")
        {:error, :unreachable}

      {:error, reason} ->
        Logger.error("[Ollama] Request failed: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  defp post(path, body, opts) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[Ollama] POST #{url}: #{inspect(body, limit: :infinity)}")

    case Req.post(url: url, json: body, receive_timeout: timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: 404}} ->
        # Model not found
        model = body["model"] || body[:model]
        Logger.error("[Ollama] Model '#{model}' not found - run: ollama pull #{model}")
        {:error, :model_not_found}

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("[Ollama] Request failed #{status}: #{inspect(response_body)}")
        {:error, {:api_error, status, response_body}}

      {:error, %{reason: :timeout}} ->
        Logger.error("[Ollama] Request timeout - model inference taking too long")
        {:error, :timeout}

      {:error, %{reason: :econnrefused}} ->
        Logger.error("[Ollama] Connection refused - is Ollama running? (ollama serve)")
        {:error, :unreachable}

      {:error, reason} ->
        Logger.error("[Ollama] Request failed: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  defp post_stream(path, body, opts) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[Ollama] POST (stream) #{url}")

    # Ollama streams JSON objects separated by newlines
    ref = make_ref()

    req_opts = [
      url: url,
      method: :post,
      json: body,
      receive_timeout: timeout,
      into: fn {:data, data}, {req, resp} ->
        send(self(), {ref, data})
        {:cont, {req, resp}}
      end
    ]

    case Req.post(req_opts) do
      {:ok, %{status: 200}} ->
        stream =
          Stream.resource(
            fn -> ref end,
            fn ref ->
              receive do
                {^ref, data} -> {[data], ref}
              after
                timeout -> {:halt, ref}
              end
            end,
            fn _ref -> :ok end
          )

        {:ok, stream}

      {:ok, %{status: 404}} ->
        {:error, :model_not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, %{reason: :econnrefused}} ->
        {:error, :unreachable}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  # Response parsing

  defp parse_chat_response(%{"message" => %{"content" => content}} = response) do
    result = %{
      content: content,
      model: response["model"],
      finish_reason: if(response["done"], do: :stop, else: nil),
      usage: %{
        prompt_tokens: response["prompt_eval_count"] || 0,
        completion_tokens: response["eval_count"] || 0,
        total_tokens: (response["prompt_eval_count"] || 0) + (response["eval_count"] || 0)
      },
      metadata: %{
        total_duration: response["total_duration"],
        load_duration: response["load_duration"],
        prompt_eval_duration: response["prompt_eval_duration"],
        eval_duration: response["eval_duration"]
      }
    }

    {:ok, result}
  end

  defp parse_chat_response(response) do
    Logger.error("[Ollama] Invalid chat response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  # Parse streaming response
  defp parse_stream_response(stream) do
    stream
    |> Stream.flat_map(&parse_stream_lines/1)
    |> Stream.map(&parse_stream_chunk/1)
  end

  defp parse_stream_lines(data) do
    data
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&Jason.decode/1)
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, parsed} -> parsed end)
  end

  defp parse_stream_chunk(%{"message" => %{"content" => content}} = chunk) do
    %{
      content: content,
      finish_reason: if(chunk["done"], do: :stop, else: nil),
      metadata: %{
        model: chunk["model"]
      }
    }
  end

  defp parse_stream_chunk(_chunk) do
    %{content: "", finish_reason: nil, metadata: %{}}
  end

  # Parse models response
  defp parse_models_response(models) do
    parsed_models =
      Enum.map(models, fn model ->
        %{
          id: model["name"],
          name: model["name"],
          context_window: get_context_window(model["name"]),
          capabilities: [:chat, :embeddings],
          # Local models have no API cost
          pricing: nil,
          size: format_size(model["size"]),
          modified_at: model["modified_at"]
        }
      end)

    {:ok, parsed_models}
  end

  defp get_context_window(name) do
    cond do
      String.contains?(name, "32k") -> 32_768
      String.contains?(name, "16k") -> 16_384
      String.contains?(name, "llama2") -> 4_096
      String.contains?(name, "mistral") -> 8_192
      String.contains?(name, "codellama") -> 16_384
      true -> 4_096
    end
  end

  defp format_size(bytes) when is_integer(bytes) do
    cond do
      bytes > 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 1)}GB"
      bytes > 1_000_000 -> "#{Float.round(bytes / 1_000_000, 1)}MB"
      true -> "#{bytes}B"
    end
  end

  defp format_size(_), do: "Unknown"

  # Configuration

  defp build_url(path, opts) do
    base_url = get_base_url(opts)
    base_url <> path
  end

  defp get_base_url(opts) do
    Keyword.get(opts, :base_url) ||
      Application.get_env(:prismatic, __MODULE__)[:base_url] ||
      System.get_env("OLLAMA_BASE_URL") ||
      @default_base_url
  end
end

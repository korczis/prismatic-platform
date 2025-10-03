defmodule Prismatic.LLM.Client.LMStudio do
  @moduledoc """
  Production-grade LM Studio client for local LLM deployment.

  LM Studio provides an OpenAI-compatible API for running LLMs locally
  with a user-friendly UI. This client provides full integration with
  LM Studio's local server.

  ## Features

  - **Local LLM execution** - Run models on your own hardware
  - **OpenAI-compatible API** - Drop-in replacement for OpenAI
  - **No API costs** - Free inference on local models
  - **Privacy** - Data never leaves your machine
  - **GPU acceleration** - Automatic CUDA/Metal support
  - **Model marketplace** - Browse and download models from UI
  - **Streaming support** - Real-time response streaming
  - **Quantized models** - Efficient GGUF format support

  ## Prerequisites

  1. **Install LM Studio**: https://lmstudio.ai
  2. **Download models**: Use LM Studio UI to browse and download models
  3. **Start local server**: In LM Studio, go to "Local Server" tab and start

  ## Configuration

  Configure in `config/config.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.Client.LMStudio,
    base_url: "http://localhost:1234",  # Default LM Studio port
    timeout: 120_000  # 2 minutes for large model inference
  ```

  ## Environment Variables

  - `LMSTUDIO_BASE_URL` - Custom LM Studio endpoint (default: http://localhost:1234)

  ## Usage Examples

  ### Chat Completion

  ```elixir
  messages = [
    %{role: :system, content: "You are a helpful assistant."},
    %{role: :user, content: "What is Elixir?"}
  ]

  {:ok, response} = Prismatic.LLM.Client.LMStudio.chat(
    messages,
    model: "local-model"  # Use the model loaded in LM Studio
  )
  ```

  ### Streaming Chat

  ```elixir
  {:ok, stream} = Prismatic.LLM.Client.LMStudio.stream_chat(
    messages,
    model: "local-model"
  )

  stream
  |> Enum.each(fn chunk ->
    IO.write(chunk.content)
  end)
  ```

  ### Generate Embeddings

  ```elixir
  {:ok, embedding} = Prismatic.LLM.Client.LMStudio.embed(
    "semantic search query",
    model: "local-model"
  )
  ```

  ## Model Selection

  LM Studio allows loading one model at a time. The model name in requests
  should match what's shown in the LM Studio UI, or use "local-model" as
  a generic identifier.

  Popular models available in LM Studio:
  - Llama 2 (7B, 13B, 70B)
  - Mistral 7B
  - Code Llama
  - Phi-2
  - Neural Chat
  - Zephyr

  ## OpenAI Compatibility

  LM Studio implements the OpenAI API specification, making it a drop-in
  replacement for OpenAI. All OpenAI client tools work with LM Studio.

  ## Error Handling

  - `{:error, :unreachable}` - LM Studio server not running
  - `{:error, :no_model_loaded}` - No model loaded in LM Studio
  - `{:error, :timeout}` - Inference timeout (increase timeout config)
  - `{:error, {:api_error, status, message}}` - LM Studio API error

  ## Performance Tips

  1. **GPU acceleration** - LM Studio automatically uses GPU if available
  2. **Model quantization** - Use Q4/Q5 GGUF models for faster inference
  3. **Context length** - Adjust context window in LM Studio settings
  4. **Batch size** - Configure in LM Studio for optimal performance

  ## References

  - [LM Studio Website](https://lmstudio.ai)
  - [LM Studio Documentation](https://lmstudio.ai/docs)
  """

  @behaviour Prismatic.LLM.Client.Behaviour

  require Logger

  alias Prismatic.LLM.Client.Behaviour

  # Default LM Studio configuration
  @default_base_url "http://localhost:1234"
  @default_model "local-model"
  # 2 minutes for local inference
  @default_timeout 120_000

  ## Public API - Client.Behaviour Implementation

  @impl Behaviour
  def chat(messages, opts \\ []) do
    with {:ok, normalized_messages} <- normalize_messages(messages),
         {:ok, request_body} <- build_chat_request(normalized_messages, opts) do
      case post("/v1/chat/completions", request_body, opts) do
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
      case post_stream("/v1/chat/completions", request_body, opts) do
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

    request_body = %{
      model: model,
      input: input
    }

    case post("/v1/embeddings", request_body, opts) do
      {:ok, response} -> parse_embedding_response(response, single_input)
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Behaviour
  def count_tokens(text, _opts \\ []) do
    # LM Studio doesn't provide token counting endpoint
    # Use approximation: ~4 characters per token
    approximate_tokens = (String.length(text) / 4) |> ceil()

    Logger.debug("[LM Studio] Token count approximation: #{approximate_tokens} tokens")
    {:ok, approximate_tokens}
  end

  @impl Behaviour
  def list_models(_opts \\ []) do
    case get("/v1/models") do
      {:ok, %{"data" => models}} ->
        parse_models_response(models)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Behaviour
  def health_check(opts \\ []) do
    # Check if LM Studio server is running
    case get("/v1/models", Keyword.put(opts, :timeout, 5_000)) do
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
      provider: :lm_studio,
      base_url: get_base_url([]),
      notes: [
        "Local execution - no API costs",
        "Requires LM Studio server running",
        "OpenAI-compatible API",
        "Load models via LM Studio UI",
        "GPU acceleration automatic if available"
      ]
    }

    {:ok, config}
  end

  ## Private Helper Functions

  # Message normalization: OpenAI format (LM Studio uses same format)
  defp normalize_messages(messages) do
    normalized =
      Enum.map(messages, fn msg ->
        %{
          role: normalize_role(msg.role),
          content: msg.content
        }
        |> maybe_add_field(:name, Map.get(msg, :name))
      end)

    {:ok, normalized}
  rescue
    e ->
      Logger.error("[LM Studio] Message normalization error: #{inspect(e)}")
      {:error, {:invalid_messages, e}}
  end

  defp normalize_role(:system), do: "system"
  defp normalize_role(:user), do: "user"
  defp normalize_role(:assistant), do: "assistant"
  defp normalize_role(role) when is_binary(role), do: role

  defp maybe_add_field(map, _key, nil), do: map
  defp maybe_add_field(map, key, value), do: Map.put(map, key, value)

  # Build OpenAI-compatible chat request
  defp build_chat_request(messages, opts) do
    body = %{
      model: Keyword.get(opts, :model, @default_model),
      messages: messages
    }

    body =
      body
      |> maybe_add_option(:temperature, opts)
      |> maybe_add_option(:max_tokens, opts)
      |> maybe_add_option(:top_p, opts)
      |> maybe_add_option(:frequency_penalty, opts)
      |> maybe_add_option(:presence_penalty, opts)
      |> maybe_add_option(:stop, opts)
      |> maybe_add_option(:stream, opts)

    {:ok, body}
  end

  defp maybe_add_option(body, key, opts) do
    case Keyword.get(opts, key) do
      nil -> body
      value -> Map.put(body, key, value)
    end
  end

  # HTTP request functions

  defp get(path, opts \\ []) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[LM Studio] GET #{url}")

    case Req.get(url: url, receive_timeout: timeout) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        Logger.error("[LM Studio] Endpoint not found")
        {:error, :not_found}

      {:ok, %{status: 503}} ->
        Logger.error("[LM Studio] No model loaded - load a model in LM Studio UI")
        {:error, :no_model_loaded}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[LM Studio] Request failed #{status}: #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: :timeout}} ->
        Logger.error("[LM Studio] Request timeout")
        {:error, :timeout}

      {:error, %{reason: :econnrefused}} ->
        Logger.error("[LM Studio] Connection refused - is LM Studio server running?")
        {:error, :unreachable}

      {:error, reason} ->
        Logger.error("[LM Studio] Request failed: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  defp post(path, body, opts) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[LM Studio] POST #{url}: #{inspect(body, limit: :infinity)}")

    case Req.post(url: url, json: body, receive_timeout: timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: 404}} ->
        Logger.error("[LM Studio] Endpoint not found")
        {:error, :not_found}

      {:ok, %{status: 503}} ->
        Logger.error("[LM Studio] No model loaded - load a model in LM Studio UI")
        {:error, :no_model_loaded}

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("[LM Studio] Request failed #{status}: #{inspect(response_body)}")
        {:error, {:api_error, status, response_body}}

      {:error, %{reason: :timeout}} ->
        Logger.error("[LM Studio] Request timeout")
        {:error, :timeout}

      {:error, %{reason: :econnrefused}} ->
        Logger.error("[LM Studio] Connection refused - is LM Studio server running?")
        {:error, :unreachable}

      {:error, reason} ->
        Logger.error("[LM Studio] Request failed: #{inspect(reason)}")
        {:error, {:network_error, reason}}
    end
  end

  defp post_stream(path, body, opts) do
    url = build_url(path, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[LM Studio] POST (stream) #{url}")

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

      {:ok, %{status: 503}} ->
        {:error, :no_model_loaded}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, %{reason: :econnrefused}} ->
        {:error, :unreachable}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  # Response parsing (OpenAI format)

  defp parse_chat_response(%{"choices" => [choice | _]} = response) do
    message = choice["message"]
    finish_reason = parse_finish_reason(choice["finish_reason"])
    usage = response["usage"] || %{}

    result = %{
      content: message["content"] || "",
      model: response["model"],
      finish_reason: finish_reason,
      usage: %{
        prompt_tokens: usage["prompt_tokens"] || 0,
        completion_tokens: usage["completion_tokens"] || 0,
        total_tokens: usage["total_tokens"] || 0
      },
      metadata: %{
        id: response["id"],
        created: response["created"]
      }
    }

    {:ok, result}
  end

  defp parse_chat_response(response) do
    Logger.error("[LM Studio] Invalid chat response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  # Parse streaming response (OpenAI SSE format)
  defp parse_stream_response(stream) do
    stream
    |> Stream.flat_map(&parse_sse_data/1)
    |> Stream.map(&parse_stream_chunk/1)
  end

  defp parse_sse_data(data) do
    # Parse Server-Sent Events format
    data
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "data: "))
    |> Enum.map(&String.trim_leading(&1, "data: "))
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == "[DONE]"))
    |> Enum.map(&Jason.decode/1)
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, data} -> data end)
  end

  defp parse_stream_chunk(%{"choices" => [choice | _]} = chunk) do
    delta = choice["delta"] || %{}
    finish_reason = parse_finish_reason(choice["finish_reason"])

    %{
      content: delta["content"] || "",
      finish_reason: finish_reason,
      metadata: %{
        id: chunk["id"],
        model: chunk["model"]
      }
    }
  end

  defp parse_stream_chunk(_chunk) do
    %{content: "", finish_reason: nil, metadata: %{}}
  end

  defp parse_finish_reason("stop"), do: :stop
  defp parse_finish_reason("length"), do: :length
  defp parse_finish_reason(nil), do: nil
  defp parse_finish_reason(other), do: {:unknown, other}

  # Parse embedding response (OpenAI format)
  defp parse_embedding_response(%{"data" => embeddings}, single_input) do
    vectors =
      embeddings
      |> Enum.sort_by(& &1["index"])
      |> Enum.map(& &1["embedding"])

    result = if single_input, do: List.first(vectors), else: vectors
    {:ok, result}
  end

  defp parse_embedding_response(response, _) do
    Logger.error("[LM Studio] Invalid embedding response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  # Parse models response (OpenAI format)
  defp parse_models_response(models) do
    parsed_models =
      Enum.map(models, fn model ->
        %{
          id: model["id"],
          name: model["id"],
          # LM Studio doesn't expose this, use default
          context_window: 4096,
          capabilities: [:chat, :embeddings],
          pricing: nil
        }
      end)

    {:ok, parsed_models}
  end

  # Configuration

  defp build_url(path, opts) do
    base_url = get_base_url(opts)
    base_url <> path
  end

  defp get_base_url(opts) do
    Keyword.get(opts, :base_url) ||
      Application.get_env(:prismatic, __MODULE__)[:base_url] ||
      System.get_env("LMSTUDIO_BASE_URL") ||
      @default_base_url
  end
end

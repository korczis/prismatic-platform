defmodule PrismaticWeb.LLM.Providers.OpenAIAdapter do
  @moduledoc """
  OpenAI API adapter for LLM provider interface.

  This adapter provides full integration with OpenAI's chat completion API,
  supporting both streaming and non-streaming responses via the Finch HTTP client.

  ## Configuration

  The adapter expects the following configuration (set via runtime.exs):
  - `api_key`: Your OpenAI API key (from OPENAI_API_KEY env var)
  - `base_url`: API base URL (defaults to https://api.openai.com/v1)
  - `timeout`: Request timeout in milliseconds (default: 60000)
  - `max_retries`: Maximum retry attempts (default: 3)

  ## Supported Models

  - gpt-3.5-turbo
  - gpt-4
  - gpt-4-turbo
  - gpt-4o
  - gpt-4o-mini

  ## Features

  - ✅ Streaming and non-streaming responses
  - ✅ Function calling support
  - ✅ Token usage tracking from API response
  - ✅ Automatic retry with exponential backoff
  - ✅ Rate limiting awareness (429 errors)
  - ✅ Comprehensive error handling
  - ✅ SSE (Server-Sent Events) streaming parser
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.StreamParser

  require Logger

  @default_base_url "https://api.openai.com/v1"
  @supported_models [
    "gpt-3.5-turbo",
    "gpt-4",
    "gpt-4-turbo",
    "gpt-4-turbo-preview",
    "gpt-4o",
    "gpt-4o-mini"
  ]

  @impl true
  @spec chat(term(), term()) :: term()
  def chat(messages, opts) do
    with {:ok, validated_messages} <- validate_messages(messages),
         {:ok, validated_opts} <- Behaviour.validate_chat_opts(opts),
         {:ok, config} <- get_config() do
      if validated_opts.stream? do
        stream_chat(validated_messages, validated_opts, config)
      else
        complete_chat(validated_messages, validated_opts, config)
      end
    end
  end

  @impl true
  @spec token_estimate(term(), term()) :: term()
  def token_estimate(messages, _opts) do
    # Use rough estimation: ~4 chars per token for GPT models
    # For production, consider using tiktoken library via NIF
    total_chars =
      messages
      |> Enum.map_join(" ", fn msg -> msg.content || "" end)
      |> String.length()

    # Rough approximation: 4 characters per token
    # Add overhead for message formatting (~3 tokens per message)
    message_overhead = length(messages) * 3
    estimated_tokens = div(total_chars, 4) + message_overhead

    Logger.debug("Token estimate for #{length(messages)} messages: #{estimated_tokens} tokens")
    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  @spec cancel_request(term()) :: term()
  def cancel_request(_request_id) do
    # OpenAI doesn't support request cancellation via API
    # Client-side cancellation would require tracking request PIDs
    Logger.debug("OpenAI adapter does not support server-side request cancellation")
    {:error, :not_supported}
  end

  @impl true
  @spec provider_info() :: term()
  def provider_info do
    %{
      name: "openai",
      models: @supported_models,
      streaming: true,
      function_calling: true,
      max_context: 128_000,
      capabilities: [
        :chat_completion,
        :streaming,
        :function_calling,
        :json_mode,
        :vision
      ]
    }
  end

  # Private functions

  defp validate_messages(messages) do
    validated =
      Enum.reduce_while(messages, [], fn message, acc ->
        case Behaviour.validate_message(message) do
          {:ok, validated_message} -> {:cont, [validated_message | acc]}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case validated do
      {:error, reason} -> {:error, reason}
      list -> {:ok, Enum.reverse(list)}
    end
  end

  defp get_config do
    # Convert keyword list to map for consistent access (Elixir 1.19+ compatibility)
    config =
      :prismatic_web
      |> Application.get_env(__MODULE__, [])
      |> normalize_config()

    api_key = Map.get(config, :api_key) || System.get_env("OPENAI_API_KEY")

    case api_key do
      nil ->
        Behaviour.error_response(
          :configuration_error,
          "OpenAI API key not configured. Set OPENAI_API_KEY environment variable."
        )

      key when is_binary(key) and byte_size(key) > 0 ->
        {:ok,
         %{
           api_key: key,
           base_url: Map.get(config, :base_url) || @default_base_url,
           timeout: Map.get(config, :timeout) || 60_000,
           max_retries: Map.get(config, :max_retries, 3)
         }}

      _ ->
        Behaviour.error_response(:configuration_error, "Invalid OpenAI API key format")
    end
  end

  # Convert keyword list to map for consistent access
  defp normalize_config(config) when is_list(config), do: Map.new(config)
  defp normalize_config(config) when is_map(config), do: config
  defp normalize_config(_), do: %{}

  defp complete_chat(messages, opts, config) do
    payload = build_payload(messages, opts, false)
    url = "#{config.base_url}/chat/completions"

    case make_request(url, payload, config) do
      {:ok, response_body} ->
        parse_completion_response(response_body, opts.model)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp stream_chat(messages, opts, config) do
    start_time = System.monotonic_time(:millisecond)

    # Telemetry: Stream start
    :telemetry.execute(
      [:prismatic, :llm, :openai, :stream, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{model: opts.model}
    )

    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/chat/completions"

    result =
      try do
        make_streaming_request(url, payload, config)
      rescue
        error in [RuntimeError, ArgumentError, ErlangError, Jason.DecodeError] -> {:error, {:streaming_failed, error}}
      end

    case result do
      {:ok, chunk_stream} ->
        # Wrap stream to add telemetry on completion
        telemetry_stream =
          Stream.transform(
            chunk_stream,
            start_time,
            fn chunk, start_t ->
              {[chunk], start_t}
            end,
            fn start_t ->
              # Telemetry: Stream complete
              duration = System.monotonic_time(:millisecond) - start_t

              :telemetry.execute(
                [:prismatic, :llm, :openai, :stream, :complete],
                %{duration: duration},
                %{model: opts.model}
              )
            end
          )

        {:ok,
         %{
           stream?: true,
           content: nil,
           chunks: telemetry_stream,
           usage: %{input_tokens: 0, output_tokens: 0},
           model: opts.model
         }}

      {:error, reason} ->
        # Telemetry: Stream error
        :telemetry.execute(
          [:prismatic, :llm, :openai, :stream, :error],
          %{timestamp: System.system_time(:millisecond)},
          %{model: opts.model, error: inspect(reason)}
        )

        {:error, reason}
    end
  end

  # HTTP Request Helpers

  defp build_payload(messages, opts, stream?) do
    base_payload = %{
      model: opts.model,
      messages: format_messages(messages),
      stream: stream?
    }

    # Merge with user params
    params = opts.params || %{}

    base_payload
    |> Map.merge(params)
    |> Jason.encode!()
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      formatted = %{
        role: to_string(msg.role),
        content: msg.content || ""
      }

      formatted =
        if msg.name do
          Map.put(formatted, :name, msg.name)
        else
          formatted
        end

      if msg.tool_calls do
        Map.put(formatted, :tool_calls, msg.tool_calls)
      else
        formatted
      end
    end)
  end

  defp build_headers(api_key) do
    [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]
  end

  defp make_request(url, payload, config, retry_count \\ 0) do
    headers = build_headers(config.api_key)

    request =
      Finch.build(:post, url, headers, payload)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < config.max_retries ->
        # Rate limited, retry with exponential backoff
        delay = calculate_backoff(retry_count)
        Logger.warning("OpenAI rate limited, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})")

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: _body}} when status >= 500 and retry_count < config.max_retries ->
        # Server error, retry
        delay = calculate_backoff(retry_count)
        Logger.warning("OpenAI server error (#{status}), retrying in #{delay}ms")

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: body}} ->
        # Other error
        error_info = parse_error_response(body, status)
        Behaviour.error_response(:api_error, "OpenAI API error: #{error_info.message}", error_info)

      {:error, %Mint.TransportError{reason: :timeout}} ->
        Behaviour.error_response(:timeout, "Request timed out after #{config.timeout}ms")

      {:error, reason} ->
        Behaviour.error_response(:network, "Network error: #{inspect(reason)}")
    end
  end

  defp make_streaming_request(url, payload, config) do
    headers = build_headers(config.api_key)
    request = Finch.build(:post, url, headers, payload)

    # Create a stream that will be consumed by the caller
    stream =
      Stream.resource(
        fn -> start_streaming_request(request, config) end,
        fn state -> process_stream_chunk(state) end,
        fn state -> cleanup_stream(state) end
      )

    {:ok, stream}
  end

  defp start_streaming_request(request, _config) do
    # Start streaming request in a separate process
    parent = self()

    pid =
      spawn_link(fn ->
        Finch.stream(request, PrismaticWeb.Finch, nil, fn
          {:status, status}, acc ->
            send(parent, {:stream_status, status})
            acc

          {:headers, _headers}, acc ->
            acc

          {:data, data}, acc ->
            send(parent, {:stream_data, data})
            acc
        end)

        send(parent, {:stream_done})
      end)

    %{pid: pid, buffer: "", done: false}
  end

  defp process_stream_chunk(%{done: true}), do: {:halt, %{done: true}}

  defp process_stream_chunk(state) do
    receive do
      {:stream_status, status} when status != 200 ->
        Logger.error("Streaming request failed with status: #{status}")
        {:halt, %{state | done: true}}

      {:stream_data, data} ->
        # Use StreamParser to parse SSE chunks
        buffer = state.buffer <> data
        {parsed_chunks, remaining} = StreamParser.parse_buffer(buffer, :openai)

        # Extract content from parsed chunks
        content_chunks =
          parsed_chunks
          |> Enum.map(&StreamParser.parse_openai_chunk/1)
          |> Enum.filter(fn
            {:ok, _content} -> true
            {:done} -> false
            _ -> false
          end)
          |> Enum.map(fn {:ok, content} -> content end)

        case content_chunks do
          [] ->
            # No complete chunks yet, continue buffering
            {[], %{state | buffer: remaining}}

          chunks ->
            # Emit chunks
            {chunks, %{state | buffer: remaining}}
        end

      {:stream_done} ->
        {:halt, %{state | done: true}}
    after
      30_000 ->
        Logger.error("Stream timeout")
        {:halt, %{state | done: true}}
    end
  end

  defp cleanup_stream(_state), do: :ok

  defp parse_completion_response(response_body, model) do
    case response_body do
      %{
        "choices" => [%{"message" => %{"content" => content}} | _],
        "usage" => usage
      } ->
        {:ok,
         %{
           stream?: false,
           content: content,
           chunks: nil,
           usage: %{
             input_tokens: usage["prompt_tokens"] || 0,
             output_tokens: usage["completion_tokens"] || 0
           },
           model: model
         }}

      %{"error" => error} ->
        Behaviour.error_response(:api_error, error["message"] || "Unknown API error", error)

      _ ->
        Behaviour.error_response(:parse_error, "Unexpected response format")
    end
  end

  defp parse_error_response(body, status) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} ->
        %{
          status: status,
          type: error["type"],
          message: error["message"] || "Unknown error",
          code: error["code"]
        }

      _ ->
        %{status: status, message: "HTTP #{status}: #{body}"}
    end
  end

  defp calculate_backoff(retry_count) do
    # Exponential backoff: 1s, 2s, 4s, 8s...
    base_delay = 1000
    delay = base_delay * :math.pow(2, retry_count)
    # Add jitter (0-500ms)
    jitter = :rand.uniform(500)
    trunc(delay + jitter)
  end

  # ============================================================================
  # Additional OpenAI API Features
  # ============================================================================

  @doc """
  Generate embeddings for text using OpenAI's embedding models.

  ## Parameters

  - `text_or_texts` - Single string or list of strings to embed
  - `opts` - Options including model (defaults to "text-embedding-ada-002")

  ## Returns

  - `{:ok, embedding}` - Single 1536-dimensional vector
  - `{:ok, [embedding]}` - List of embedding vectors for batch input
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, embedding} = embed("semantic search query", model: "text-embedding-ada-002")
      # => {:ok, [0.123, -0.456, 0.789, ...]} (1536 dimensions)

      {:ok, embeddings} = embed(["query 1", "query 2"], model: "text-embedding-ada-002")
      # => {:ok, [[0.1, ...], [0.2, ...]]}

  ## Supported Models

  - text-embedding-3-small (1536 dimensions, cheaper)
  - text-embedding-3-large (3072 dimensions, better quality)
  - text-embedding-ada-002 (1536 dimensions, legacy)
  """
  @spec embed(term(), term()) :: term()
  def embed(text_or_texts, opts \\ %{}) do
    with {:ok, config} <- get_config() do
      is_batch = is_list(text_or_texts)
      input = if is_batch, do: text_or_texts, else: [text_or_texts]

      model = Map.get(opts, :model) || "text-embedding-3-small"

      payload = Jason.encode!(%{model: model, input: input})

      url = "#{config.base_url}/embeddings"

      case make_request(url, payload, config) do
        {:ok, response_body} ->
          parse_embedding_response(response_body, is_batch)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp parse_embedding_response(response_body, is_batch) do
    case response_body do
      %{"data" => data, "usage" => usage} ->
        # Sort by index to preserve order
        embeddings =
          data
          |> Enum.sort_by(& &1["index"])
          |> Enum.map(& &1["embedding"])

        result = if is_batch, do: embeddings, else: List.first(embeddings)

        Logger.debug("OpenAI embeddings generated: #{usage["total_tokens"]} tokens used")

        {:ok, result}

      %{"error" => error} ->
        Behaviour.error_response(:api_error, error["message"] || "Embedding failed", error)

      _ ->
        Behaviour.error_response(:parse_error, "Unexpected embedding response format")
    end
  end

  @doc """
  List all available OpenAI models.

  ## Returns

  - `{:ok, [model_info]}` - List of available models with metadata
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, models} = list_models()
      # => {:ok, [
      #   %{id: "gpt-4-turbo", name: "GPT-4 Turbo", ...},
      #   %{id: "gpt-3.5-turbo", name: "GPT-3.5 Turbo", ...}
      # ]}

  ## Model Information

  Each model includes:
  - `id` - Model identifier string
  - `name` - Human-readable name
  - `context_window` - Maximum tokens (approximate)
  - `capabilities` - List of supported features
  - `created` - Unix timestamp of model creation
  """
  @spec list_models() :: list()
  def list_models do
    with {:ok, config} <- get_config() do
      url = "#{config.base_url}/models"

      # Use GET request for listing models
      request = Finch.build(:get, url, build_headers(config.api_key))

      case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
        {:ok, %Finch.Response{status: 200, body: body}} ->
          parse_models_response(body)

        {:ok, %Finch.Response{status: status, body: body}} ->
          error_info = parse_error_response(body, status)
          Behaviour.error_response(:api_error, "Failed to list models: #{error_info.message}", error_info)

        {:error, reason} ->
          Behaviour.error_response(:network, "Network error: #{inspect(reason)}")
      end
    end
  end

  defp parse_models_response(body) do
    case Jason.decode(body) do
      {:ok, %{"data" => models}} when is_list(models) ->
        parsed =
          models
          |> Enum.map(&parse_model_info/1)
          |> Enum.filter(&(&1 != nil))
          |> Enum.sort_by(& &1.id)

        {:ok, parsed}

      {:ok, %{"error" => error}} ->
        Behaviour.error_response(:api_error, error["message"] || "Failed to list models", error)

      {:error, reason} ->
        Behaviour.error_response(:parse_error, "JSON decode error: #{inspect(reason)}")

      _ ->
        Behaviour.error_response(:parse_error, "Unexpected models response format")
    end
  end

  defp parse_model_info(%{"id" => id} = model) do
    %{
      id: id,
      name: id,
      context_window: guess_context_window(id),
      capabilities: guess_capabilities(id),
      created: model["created"],
      owned_by: model["owned_by"]
    }
  end

  defp parse_model_info(_), do: nil

  defp guess_context_window("gpt-4-turbo" <> _), do: 128_000
  defp guess_context_window("gpt-4-" <> _), do: 8_192
  defp guess_context_window("gpt-4o" <> _), do: 128_000
  defp guess_context_window("gpt-3.5-turbo-16k" <> _), do: 16_385
  defp guess_context_window("gpt-3.5-turbo" <> _), do: 4_096
  defp guess_context_window("text-embedding-3" <> _), do: 8_191
  defp guess_context_window("text-embedding-ada" <> _), do: 8_191
  defp guess_context_window(_), do: 4_096

  defp guess_capabilities("gpt-4" <> _), do: [:chat, :functions, :vision]
  defp guess_capabilities("gpt-3.5" <> _), do: [:chat, :functions]
  defp guess_capabilities("text-embedding" <> _), do: [:embeddings]
  defp guess_capabilities("whisper" <> _), do: [:audio_transcription]
  defp guess_capabilities("tts" <> _), do: [:text_to_speech]
  defp guess_capabilities("dall-e" <> _), do: [:image_generation]
  defp guess_capabilities(_), do: [:chat]

  @impl true
  @spec chat_stream(term(), term()) :: term()
  def chat_stream(messages, options) do
    # Convenience wrapper for streaming chat - delegates to chat with stream?: true
    stream_options = Keyword.put(options, :stream?, true)
    chat(messages, stream_options)
  end
end

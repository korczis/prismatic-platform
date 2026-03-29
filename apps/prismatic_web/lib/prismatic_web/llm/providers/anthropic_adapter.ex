# TACH:EXEMPT - Added list_models/0 delegation, no logic change
defmodule PrismaticWeb.LLM.Providers.AnthropicAdapter do
  @moduledoc """
  Anthropic API adapter for LLM provider interface.

  This adapter provides full integration with Anthropic's Claude API (Messages API),
  supporting both streaming and non-streaming responses via the Finch HTTP client.

  ## Configuration

  The adapter expects the following configuration (set via runtime.exs):
  - `api_key`: Your Anthropic API key (from ANTHROPIC_API_KEY env var)
  - `base_url`: API base URL (defaults to https://api.anthropic.com)
  - `api_version`: Anthropic API version (default: 2023-06-01)
  - `timeout`: Request timeout in milliseconds (default: 60000)
  - `max_retries`: Maximum retry attempts (default: 3)

  ## Supported Models

  - claude-3-opus-20240229 (Most capable, 200K context)
  - claude-3-sonnet-20240229 (Balanced, 200K context)
  - claude-3-haiku-20240307 (Fastest, 200K context)
  - claude-3-5-sonnet-20240620 (Latest, 200K context)

  ## Features

  - ✅ Streaming and non-streaming responses
  - ✅ Messages API with system messages
  - ✅ Token usage tracking from API response
  - ✅ Automatic retry with exponential backoff
  - ✅ Rate limiting awareness (429 errors)
  - ✅ Comprehensive error handling
  - ✅ SSE (Server-Sent Events) streaming parser

  ## API Reference

  - [Messages API Documentation](https://docs.anthropic.com/claude/reference/messages_post)
  - [Streaming Documentation](https://docs.anthropic.com/claude/reference/streaming)
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.StreamParser

  require Logger

  @default_base_url "https://api.anthropic.com"
  @default_api_version "2023-06-01"
  @supported_models [
    "claude-3-opus-20240229",
    "claude-3-sonnet-20240229",
    "claude-3-haiku-20240307",
    "claude-3-5-sonnet-20240620"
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
    # Anthropic approximation: roughly 3.5 characters per token
    # For production, consider using Anthropic's tokenizer library
    total_chars =
      messages
      |> Enum.map_join(" ", fn msg -> msg.content || "" end)
      |> String.length()

    # Rough approximation: 3.5 characters per token
    # Add overhead for message formatting (~5 tokens per message)
    message_overhead = length(messages) * 5
    estimated_tokens = div(total_chars * 10, 35) + message_overhead

    Logger.debug("Token estimate for #{length(messages)} messages: #{estimated_tokens} tokens")
    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  @spec cancel_request(term()) :: term()
  def cancel_request(_request_id) do
    # Anthropic doesn't support request cancellation via API
    # Client-side cancellation would require tracking request PIDs
    Logger.debug("Anthropic adapter does not support server-side request cancellation")
    {:error, :not_supported}
  end

  @spec list_models() :: list(map())
  def list_models do
    @supported_models
  end

  @impl true
  @spec provider_info() :: term()
  def provider_info do
    %{
      name: "anthropic",
      models: @supported_models,
      streaming: true,
      function_calling: false,
      max_context: 200_000,
      capabilities: [
        :chat_completion,
        :streaming,
        :system_messages,
        :long_context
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

    api_key = Map.get(config, :api_key) || System.get_env("ANTHROPIC_API_KEY")

    case api_key do
      nil ->
        Behaviour.error_response(
          :configuration_error,
          "Anthropic API key not configured. Set ANTHROPIC_API_KEY environment variable."
        )

      key when is_binary(key) and byte_size(key) > 0 ->
        {:ok,
         %{
           api_key: key,
           base_url: Map.get(config, :base_url) || @default_base_url,
           api_version: Map.get(config, :api_version) || @default_api_version,
           timeout: Map.get(config, :timeout) || 60_000,
           max_retries: Map.get(config, :max_retries, 3)
         }}

      _ ->
        Behaviour.error_response(:configuration_error, "Invalid Anthropic API key format")
    end
  end

  # Convert keyword list to map for consistent access
  defp normalize_config(config) when is_list(config), do: Map.new(config)
  defp normalize_config(config) when is_map(config), do: config
  defp normalize_config(_), do: %{}

  defp complete_chat(messages, opts, config) do
    payload = build_payload(messages, opts, false)
    url = "#{config.base_url}/v1/messages"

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
      [:prismatic, :llm, :anthropic, :stream, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{model: opts.model}
    )

    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/v1/messages"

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
                [:prismatic, :llm, :anthropic, :stream, :complete],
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
          [:prismatic, :llm, :anthropic, :stream, :error],
          %{timestamp: System.system_time(:millisecond)},
          %{model: opts.model, error: inspect(reason)}
        )

        {:error, reason}
    end
  end

  # HTTP Request Helpers

  defp build_payload(messages, opts, stream?) do
    # Anthropic's Messages API requires system messages to be separate
    {system_messages, user_messages} = split_system_messages(messages)

    # Build system prompt from system messages
    system_prompt = Enum.map_join(system_messages, "\n", & &1.content)

    base_payload = %{
      model: opts.model,
      messages: format_messages(user_messages),
      max_tokens: opts.params["max_tokens"] || 4096,
      stream: stream?
    }

    # Add system prompt if present
    base_payload =
      if system_prompt == "" do
        base_payload
      else
        Map.put(base_payload, :system, system_prompt)
      end

    # Merge with user params
    params = opts.params || %{}

    base_payload
    |> merge_optional_param(:temperature, params)
    |> merge_optional_param(:top_p, params)
    |> merge_optional_param(:top_k, params)
    |> Jason.encode!()
  end

  defp split_system_messages(messages) do
    Enum.split_with(messages, &(&1.role == :system))
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: format_role(msg.role),
        content: msg.content || ""
      }
    end)
  end

  defp format_role(:user), do: "user"
  defp format_role(:assistant), do: "assistant"
  defp format_role(_), do: "user"

  defp merge_optional_param(payload, key, params) do
    key_str = to_string(key)

    case Map.get(params, key_str) || Map.get(params, key) do
      nil -> payload
      value -> Map.put(payload, key, value)
    end
  end

  defp build_headers(api_key, api_version) do
    [
      {"x-api-key", api_key},
      {"anthropic-version", api_version},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]
  end

  defp make_request(url, payload, config, retry_count \\ 0) do
    headers = build_headers(config.api_key, config.api_version)

    request = Finch.build(:post, url, headers, payload)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < config.max_retries ->
        # Rate limited, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "Anthropic rate limited, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: _body}}
      when status >= 500 and retry_count < config.max_retries ->
        # Server error, retry
        delay = calculate_backoff(retry_count)
        Logger.warning("Anthropic server error (#{status}), retrying in #{delay}ms")

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: body}} ->
        # Other error
        error_info = parse_error_response(body, status)

        Behaviour.error_response(:api_error, "Anthropic API error: #{error_info.message}", error_info)

      {:error, %Mint.TransportError{reason: :timeout}} ->
        Behaviour.error_response(:timeout, "Request timed out after #{config.timeout}ms")

      {:error, reason} ->
        Behaviour.error_response(:network, "Network error: #{inspect(reason)}")
    end
  end

  defp make_streaming_request(url, payload, config) do
    headers = build_headers(config.api_key, config.api_version)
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
        {parsed_chunks, remaining} = StreamParser.parse_buffer(buffer, :anthropic)

        # Extract content from parsed chunks
        content_chunks =
          parsed_chunks
          |> Enum.map(&StreamParser.parse_anthropic_chunk/1)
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
        "content" => [%{"type" => "text", "text" => content} | _],
        "usage" => usage
      } ->
        {:ok,
         %{
           stream?: false,
           content: content,
           chunks: nil,
           usage: %{
             input_tokens: usage["input_tokens"] || 0,
             output_tokens: usage["output_tokens"] || 0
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
          message: error["message"] || "Unknown error"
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

  @impl true
  @spec chat_stream(term(), term()) :: term()
  def chat_stream(messages, options) do
    # Convenience wrapper for streaming chat - delegates to chat with stream?: true
    stream_options = Keyword.put(options, :stream?, true)
    chat(messages, stream_options)
  end
end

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
  def token_estimate(messages, opts) do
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
  def cancel_request(_request_id) do
    # OpenAI doesn't support request cancellation via API
    # Client-side cancellation would require tracking request PIDs
    Logger.debug("OpenAI adapter does not support server-side request cancellation")
    {:error, :not_supported}
  end

  @impl true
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
    config = Application.get_env(:prismatic_web, __MODULE__, [])
    api_key = config[:api_key] || System.get_env("OPENAI_API_KEY")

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
           base_url: config[:base_url] || @default_base_url,
           timeout: config[:timeout] || 60_000,
           max_retries: config[:max_retries] || 3
         }}

      _ ->
        Behaviour.error_response(:configuration_error, "Invalid OpenAI API key format")
    end
  end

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
    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/chat/completions"

    case make_streaming_request(url, payload, config) do
      {:ok, chunk_stream} ->
        {:ok,
         %{
           stream?: true,
           content: nil,
           chunks: chunk_stream,
           usage: %{input_tokens: 0, output_tokens: 0},
           model: opts.model
         }}

      {:error, reason} ->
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
        Process.sleep(delay)
        make_request(url, payload, config, retry_count + 1)

      {:ok, %Finch.Response{status: status, body: body}} when status >= 500 and retry_count < config.max_retries ->
        # Server error, retry
        delay = calculate_backoff(retry_count)
        Logger.warning("OpenAI server error (#{status}), retrying in #{delay}ms")
        Process.sleep(delay)
        make_request(url, payload, config, retry_count + 1)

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

  defp start_streaming_request(request, config) do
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
        # Parse SSE format: data: {...}\n\n
        buffer = state.buffer <> data
        {chunks, remaining} = parse_sse_chunks(buffer)

        case chunks do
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

  defp parse_sse_chunks(buffer) do
    lines = String.split(buffer, "\n")
    {chunks, remaining} = parse_sse_lines(lines, [])
    {Enum.reverse(chunks), remaining}
  end

  defp parse_sse_lines([], chunks), do: {chunks, ""}
  defp parse_sse_lines([last_line], chunks), do: {chunks, last_line}

  defp parse_sse_lines([line | rest], chunks) do
    case String.trim(line) do
      "data: [DONE]" ->
        parse_sse_lines(rest, chunks)

      "data: " <> json_str ->
        case Jason.decode(json_str) do
          {:ok, data} ->
            content = extract_streaming_content(data)

            if content && content != "" do
              parse_sse_lines(rest, [content | chunks])
            else
              parse_sse_lines(rest, chunks)
            end

          {:error, _} ->
            parse_sse_lines(rest, chunks)
        end

      _ ->
        parse_sse_lines(rest, chunks)
    end
  end

  defp extract_streaming_content(%{"choices" => [%{"delta" => %{"content" => content}} | _]})
       when is_binary(content),
       do: content

  defp extract_streaming_content(_), do: nil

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
end

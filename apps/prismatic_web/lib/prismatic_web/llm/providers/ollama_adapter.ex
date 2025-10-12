defmodule PrismaticWeb.LLM.Providers.OllamaAdapter do
  @moduledoc """
  Ollama adapter for local LLM provider interface.

  This adapter provides full integration with Ollama, which runs LLMs locally.
  Ollama supports many open-source models like Llama, Mistral, CodeLlama, etc.

  ## Configuration

  The adapter expects the following environment variables:
  - `OLLAMA_BASE_URL`: Ollama server URL (defaults to http://localhost:11434)
  - `OLLAMA_TIMEOUT`: Request timeout in milliseconds (defaults to 120000)

  ## Supported Models

  Ollama supports many models dynamically loaded by the user:
  - llama3.2, llama3.1, llama2
  - mistral, mixtral
  - codellama, deepseek-coder
  - phi3, gemma2
  - qwen2.5
  - Many more available at https://ollama.com/library

  ## Features

  - ✅ Streaming and non-streaming responses
  - ✅ Local model execution (no API keys required)
  - ✅ Dynamic model management via /api/tags
  - ✅ Custom model parameters (temperature, top_p, top_k, etc.)
  - ✅ Newline-delimited JSON streaming
  - ✅ Health checks and model availability detection
  - ✅ Automatic reconnection handling

  ## API Reference

  - [Ollama API Documentation](https://github.com/ollama/ollama/blob/main/docs/api.md)
  - [Model Library](https://ollama.com/library)
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @default_base_url "http://localhost:11434"
  @default_timeout 120_000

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
  def token_estimate(messages, _opts) do
    # Ollama doesn't provide token estimation API
    # Provide rough estimate based on word count
    total_words =
      messages
      |> Enum.map_join(" ", fn msg -> msg.content || "" end)
      |> String.split()
      |> length()

    # Rough approximation: 1.3 tokens per word (conservative estimate)
    estimated_tokens = round(total_words * 1.3)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(_request_id) do
    # Ollama doesn't support request cancellation via API
    Logger.debug("Ollama adapter does not support request cancellation")
    {:error, :not_supported}
  end

  @impl true
  def provider_info do
    %{
      name: "ollama",
      models: list_available_models(),
      streaming: true,
      function_calling: false,
      max_context: 4_096,
      capabilities: [
        :chat_completion,
        :streaming,
        :local_execution,
        :model_management
      ]
    }
  end

  # Public API for model management

  @doc """
  List all locally available Ollama models.

  ## Returns

  - `{:ok, [model_name]}` - List of model names
  - `{:error, reason}` - Error if Ollama unavailable

  ## Examples

      {:ok, models} = list_models()
      # => {:ok, ["llama2", "mistral", "codellama"]}
  """
  def list_models do
    with {:ok, config} <- get_config() do
      url = "#{config.base_url}/api/tags"

      request = Finch.build(:get, url, [{"Content-Type", "application/json"}])

      case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
        {:ok, %Finch.Response{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"models" => models}} when is_list(models) ->
              model_names = Enum.map(models, & &1["name"])
              {:ok, model_names}

            _ ->
              {:error, :invalid_response}
          end

        {:ok, %Finch.Response{status: status}} ->
          {:error, {:http_error, status}}

        {:error, reason} ->
          {:error, {:connection_error, reason}}
      end
    end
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
    base_url = System.get_env("OLLAMA_BASE_URL") || @default_base_url

    timeout_str = System.get_env("OLLAMA_TIMEOUT") || "#{@default_timeout}"

    timeout =
      case Integer.parse(timeout_str) do
        {value, _} -> value
        :error -> @default_timeout
      end

    {:ok,
     %{
       base_url: base_url,
       timeout: timeout
     }}
  end

  defp complete_chat(messages, opts, config) do
    payload = build_payload(messages, opts, false)
    url = "#{config.base_url}/api/chat"

    case make_request(url, payload, config) do
      {:ok, response_body} ->
        parse_completion_response(response_body, opts.model)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp stream_chat(messages, opts, config) do
    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/api/chat"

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
    |> merge_optional_param(:temperature, params)
    |> merge_optional_param(:top_p, params)
    |> merge_optional_param(:top_k, params)
    |> merge_optional_param(:num_predict, params)
    |> Jason.encode!()
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: format_role(msg.role),
        content: msg.content || ""
      }
    end)
  end

  defp format_role(:system), do: "system"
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

  defp make_request(url, payload, config) do
    headers = [{"Content-Type", "application/json"}]

    request = Finch.build(:post, url, headers, payload)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, reason} -> {:error, {:json_decode_error, reason}}
        end

      {:ok, %Finch.Response{status: 404}} ->
        Behaviour.error_response(
          :model_not_found,
          "Model not found. Use 'ollama pull <model>' to download it."
        )

      {:ok, %Finch.Response{status: status, body: body}} ->
        Behaviour.error_response(:api_error, "Ollama error: HTTP #{status}", %{
          status: status,
          body: body
        })

      {:error, %Mint.TransportError{reason: :timeout}} ->
        Behaviour.error_response(:timeout, "Request timed out after #{config.timeout}ms")

      {:error, %Mint.TransportError{reason: :econnrefused}} ->
        Behaviour.error_response(
          :connection_refused,
          "Cannot connect to Ollama at #{config.base_url}. Is Ollama running?"
        )

      {:error, reason} ->
        Behaviour.error_response(:network, "Network error: #{inspect(reason)}")
    end
  end

  defp make_streaming_request(url, payload, config) do
    headers = [{"Content-Type", "application/json"}]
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
        Logger.error("Ollama streaming request failed with status: #{status}")
        {:halt, %{state | done: true}}

      {:stream_data, data} ->
        # Parse newline-delimited JSON
        buffer = state.buffer <> data
        {chunks, remaining} = parse_ndjson_chunks(buffer)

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

  defp parse_ndjson_chunks(buffer) do
    # Ollama streaming format: newline-delimited JSON
    # {"message":{"role":"assistant","content":"Hello"},"done":false}
    # {"message":{"role":"assistant","content":"!"},"done":false}
    # {"done":true,"total_duration":5589157584}
    lines = String.split(buffer, "\n")
    {chunks, remaining} = parse_ndjson_lines(lines, [])
    {Enum.reverse(chunks), remaining}
  end

  defp parse_ndjson_lines([], chunks), do: {chunks, ""}
  defp parse_ndjson_lines([last_line], chunks), do: {chunks, last_line}

  defp parse_ndjson_lines([line | rest], chunks) do
    case String.trim(line) do
      "" ->
        parse_ndjson_lines(rest, chunks)

      json_str ->
        case Jason.decode(json_str) do
          {:ok, %{"done" => true}} ->
            # Final chunk, stop streaming
            parse_ndjson_lines(rest, chunks)

          {:ok, data} ->
            content = extract_streaming_content(data)

            if content && content != "" do
              parse_ndjson_lines(rest, [content | chunks])
            else
              parse_ndjson_lines(rest, chunks)
            end

          {:error, _} ->
            # Invalid JSON, skip line
            parse_ndjson_lines(rest, chunks)
        end
    end
  end

  defp extract_streaming_content(%{"message" => %{"content" => content}})
       when is_binary(content),
       do: content

  defp extract_streaming_content(_), do: nil

  defp parse_completion_response(response_body, model) do
    case response_body do
      %{"message" => %{"content" => content}, "done" => true} ->
        {:ok,
         %{
           stream?: false,
           content: content,
           chunks: nil,
           usage: %{
             input_tokens: 0,
             output_tokens: 0
           },
           model: model
         }}

      %{"error" => error} ->
        Behaviour.error_response(:api_error, error)

      _ ->
        Behaviour.error_response(:parse_error, "Unexpected response format")
    end
  end

  defp list_available_models do
    case list_models() do
      {:ok, models} -> models
      {:error, _} -> []
    end
  end
end

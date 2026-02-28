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
  alias PrismaticWeb.LLM.StreamParser

  require Logger

  @default_base_url "http://localhost:11434"
  @default_timeout 120_000
  @default_max_retries 3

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
  @spec chat_stream(term(), term()) :: term()
  def chat_stream(messages, opts) do
    # Convert keyword list to map and ensure stream? is true
    opts_map =
      opts
      |> Map.new()
      |> Map.put(:stream?, true)

    case chat(messages, opts_map) do
      {:ok, %{stream?: true, chunks: chunks}} ->
        {:ok, chunks}

      {:ok, %{stream?: false, content: content}} ->
        # Should not happen, but handle gracefully
        {:ok, content |> Stream.iterate(fn _ -> :halt end) |> Stream.take(1)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec token_estimate(term(), term()) :: term()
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
  @spec cancel_request(term()) :: term()
  def cancel_request(_request_id) do
    # Ollama doesn't support request cancellation via API
    Logger.debug("Ollama adapter does not support request cancellation")
    {:error, :not_supported}
  end

  @impl true
  @spec provider_info() :: term()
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

  # Public API

  @doc """
  Calculate cost for Ollama usage. Always returns 0.0 for local models.

  ## Examples

      {:ok, cost} = calculate_cost(%{input_tokens: 100, output_tokens: 50}, "llama3.1:8b")
      # => {:ok, #Decimal<0.0>}
  """
  @spec calculate_cost(map(), String.t()) :: {:ok, Decimal.t()}
  def calculate_cost(_usage, _model) do
    # Local models have no API cost
    {:ok, Decimal.new("0.0")}
  end

  @doc """
  Validate Ollama configuration.

  Checks if Ollama server is accessible and returns configuration status.

  ## Examples

      :ok = validate_config(%{base_url: "http://localhost:11434"})
      {:error, reason} = validate_config(%{base_url: "http://invalid:99999"})
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(config) do
    base_url = Map.get(config, :base_url) || @default_base_url
    url = "#{base_url}/api/tags"

    request = Finch.build(:get, url, [{"Content-Type", "application/json"}])

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: 5_000) do
      {:ok, %Finch.Response{status: 200}} ->
        Logger.info("Ollama configuration validated successfully at #{base_url}")
        :ok

      {:ok, %Finch.Response{status: status}} ->
        {:error, "Ollama server returned status #{status}"}

      {:error, %Mint.TransportError{reason: :econnrefused}} ->
        {:error, "Cannot connect to Ollama at #{base_url}. Is Ollama running?"}

      {:error, reason} ->
        {:error, "Connection error: #{inspect(reason)}"}
    end
  end

  @doc """
  List all locally available Ollama models.

  ## Returns

  - `{:ok, [model_name]}` - List of model names
  - `{:error, reason}` - Error if Ollama unavailable

  ## Examples

      {:ok, models} = list_models()
      # => {:ok, ["llama2", "mistral", "codellama"]}
  """
  @spec list_models() :: list()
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
    # Read from application config first, then fall back to env vars
    # Convert keyword lists to maps for consistent access (Elixir 1.19+ compatibility)
    config =
      :prismatic_web
      |> Application.get_env(__MODULE__, [])
      |> normalize_config()

    llm_config =
      :prismatic_web
      |> Application.get_env(:llm, [])
      |> normalize_config()

    ollama_config = get_in(llm_config, [:providers, "ollama"]) || %{}
    ollama_config = normalize_config(ollama_config)

    base_url =
      Map.get(config, :base_url) ||
        Map.get(ollama_config, :base_url) ||
        System.get_env("OLLAMA_BASE_URL") ||
        @default_base_url

    timeout =
      Map.get(config, :timeout) ||
        Map.get(ollama_config, :timeout) ||
        parse_timeout_env("OLLAMA_TIMEOUT", @default_timeout)

    max_retries =
      Map.get(config, :max_retries) ||
        Map.get(ollama_config, :max_retries) ||
        @default_max_retries

    {:ok,
     %{
       base_url: base_url,
       timeout: timeout,
       max_retries: max_retries
     }}
  end

  # Convert keyword list to map for consistent access
  defp normalize_config(config) when is_list(config), do: Map.new(config)
  defp normalize_config(config) when is_map(config), do: config
  defp normalize_config(_), do: %{}

  defp parse_timeout_env(env_var, default) do
    case System.get_env(env_var) do
      nil ->
        default

      timeout_str ->
        case Integer.parse(timeout_str) do
          {value, _} -> value
          :error -> default
        end
    end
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
    start_time = System.monotonic_time(:millisecond)

    # Telemetry: Stream start
    :telemetry.execute(
      [:prismatic, :llm, :ollama, :stream, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{model: opts.model}
    )

    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/api/chat"

    {:ok, chunk_stream} = make_streaming_request(url, payload, config)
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
            [:prismatic, :llm, :ollama, :stream, :complete],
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

  defp make_request(url, payload, config, retry_count \\ 0) do
    headers = [{"Content-Type", "application/json"}]
    request = Finch.build(:post, url, headers, payload)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, decoded} ->
            {:ok, decoded}

          {:error, reason} ->
            Logger.error("Failed to decode Ollama response: #{inspect(reason)}")
            {:error, {:json_decode_error, reason}}
        end

      {:ok, %Finch.Response{status: 404}} ->
        # Model not found - don't retry
        Behaviour.error_response(
          :model_not_found,
          "Model not found. Use 'ollama pull <model>' to download it."
        )

      {:ok, %Finch.Response{status: status, body: _body}}
      when status >= 500 and retry_count < config.max_retries ->
        # Server error, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "Ollama server error (#{status}), retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: body}} ->
        # Other client error - don't retry
        Logger.error("Ollama API error: HTTP #{status}, body: #{inspect(body)}")

        Behaviour.error_response(:api_error, "Ollama error: HTTP #{status}", %{
          status: status,
          body: body
        })

      {:error, %Mint.TransportError{reason: :timeout}} when retry_count < config.max_retries ->
        # Timeout, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "Ollama request timeout, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:error, %Mint.TransportError{reason: :timeout}} ->
        Behaviour.error_response(:timeout, "Request timed out after #{config.timeout}ms")

      {:error, %Mint.TransportError{reason: :econnrefused}}
      when retry_count < config.max_retries ->
        # Connection refused, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "Cannot connect to Ollama, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:error, %Mint.TransportError{reason: :econnrefused}} ->
        Behaviour.error_response(
          :connection_refused,
          "Cannot connect to Ollama at #{config.base_url}. Is Ollama running?"
        )

      {:error, reason} when retry_count < config.max_retries ->
        # Generic network error, retry
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "Network error: #{inspect(reason)}, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:error, reason} ->
        Logger.error("Network error: #{inspect(reason)}")
        Behaviour.error_response(:network, "Network error: #{inspect(reason)}")
    end
  end

  defp calculate_backoff(retry_count) do
    # Exponential backoff: 1s, 2s, 4s...
    base_delay = 1000
    delay = base_delay * :math.pow(2, retry_count)
    # Add jitter (0-500ms) to prevent thundering herd
    jitter = :rand.uniform(500)
    trunc(delay + jitter)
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
        # Use StreamParser to parse NDJSON chunks
        buffer = state.buffer <> data
        {parsed_chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

        # Extract content from parsed chunks
        content_chunks =
          parsed_chunks
          |> Enum.map(&StreamParser.parse_ollama_chunk/1)
          |> Enum.filter(fn
            {:ok, _content} -> true
            {:done} -> false
            _ -> false
          end)
          |> Enum.map(fn {:ok, content} -> content end)

        # Emit telemetry for each chunk received
        Enum.each(content_chunks, fn content ->
          :telemetry.execute(
            [:prismatic, :llm, :ollama, :stream, :chunk],
            %{chunk_size: byte_size(content)},
            %{model: Map.get(state, :model) || "unknown"}
          )
        end)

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
      %{"message" => %{"content" => content}, "done" => true} ->
        # Return OpenAI-compatible format for consistency across all adapters
        {:ok,
         %{
           "choices" => [
             %{
               "message" => %{
                 "role" => "assistant",
                 "content" => content
               },
               "finish_reason" => "stop",
               "index" => 0
             }
           ],
           "usage" => %{
             "input_tokens" => 0,
             "output_tokens" => 0,
             "total_tokens" => 0
           },
           "model" => model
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

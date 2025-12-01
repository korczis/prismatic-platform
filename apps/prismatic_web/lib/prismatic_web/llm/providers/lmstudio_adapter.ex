defmodule PrismaticWeb.LLM.Providers.LMStudioAdapter do
  @moduledoc """
  LM Studio adapter for local LLM provider interface.

  This adapter provides full integration with LM Studio, which provides
  an OpenAI-compatible API for running local models.

  ## Configuration

  The adapter expects the following configuration (set via runtime.exs or env vars):
  - `api_key`: Optional API key (from LMSTUDIO_API_KEY env var)
  - `base_url`: LM Studio server URL (defaults to http://localhost:1234)
  - `timeout`: Request timeout in milliseconds (defaults to 120000)
  - `max_retries`: Maximum retry attempts (defaults to 3)

  ## Supported Models

  LM Studio supports many models dynamically loaded by the user.
  The actual available models depend on what's loaded in LM Studio.

  ## Features

  - ✅ OpenAI-compatible API (/v1/chat/completions)
  - ✅ Streaming and non-streaming responses
  - ✅ Local model execution (optional API keys)
  - ✅ Dynamic model management via /v1/models
  - ✅ SSE (Server-Sent Events) streaming
  - ✅ Automatic retry with exponential backoff
  - ✅ Connection error handling
  - ✅ Health checks

  ## API Reference

  - [LM Studio Documentation](https://lmstudio.ai/docs)
  - OpenAI-compatible endpoints at http://localhost:1234/v1/
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.StreamParser

  require Logger

  @default_base_url "http://localhost:1234"
  @default_timeout 120_000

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
  def chat_stream(messages, options) do
    # Convert keyword options to map format for chat/2
    opts = %{
      model: Keyword.get(options, :model, "default"),
      params: Keyword.get(options, :params, %{}),
      stream?: true,
      metadata: Keyword.get(options, :metadata, %{})
    }

    case chat(messages, opts) do
      {:ok, %{stream?: true, chunks: chunks}} -> {:ok, chunks}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  @spec token_estimate(term(), term()) :: term()
  def token_estimate(messages, _opts) do
    # LM Studio uses OpenAI-compatible API but may not have token estimation
    # Provide rough estimate based on character count
    total_chars =
      messages
      |> Enum.map_join(" ", fn msg -> msg.content || "" end)
      |> String.length()

    # Use OpenAI's rough approximation: 4 characters per token
    estimated_tokens = div(total_chars, 4)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  @spec cancel_request(term()) :: term()
  def cancel_request(_request_id) do
    # LM Studio doesn't support request cancellation via API
    Logger.debug("LM Studio adapter does not support request cancellation")
    {:error, :not_supported}
  end

  @impl true
  @spec provider_info() :: term()
  def provider_info do
    %{
      name: "lmstudio",
      models: list_available_models(),
      streaming: true,
      function_calling: true,
      max_context: 4_096,
      capabilities: [
        :chat_completion,
        :streaming,
        :local_execution,
        :openai_compatible
      ]
    }
  end

  # Public API

  @doc """
  Calculate cost for LM Studio usage. Always returns 0.0 for local models.

  ## Examples

      {:ok, cost} = calculate_cost(%{input_tokens: 100, output_tokens: 50}, "llama-2")
      # => {:ok, #Decimal<0.0>}
  """
  @spec calculate_cost(map(), String.t()) :: {:ok, Decimal.t()}
  def calculate_cost(_usage, _model) do
    # Local models have no API cost
    {:ok, Decimal.new("0.0")}
  end

  @doc """
  Validate LM Studio configuration.

  Checks if LM Studio server is accessible and returns configuration status.

  ## Examples

      :ok = validate_config(%{base_url: "http://localhost:1234"})
      {:error, reason} = validate_config(%{base_url: "http://invalid:99999"})
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(config) do
    base_url = Map.get(config, :base_url) || @default_base_url
    url = "#{base_url}/v1/models"

    headers =
      if Map.get(config, :api_key) do
        [{"Authorization", "Bearer #{Map.get(config, :api_key)}"}, {"Content-Type", "application/json"}]
      else
        [{"Content-Type", "application/json"}]
      end

    request = Finch.build(:get, url, headers)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: 5_000) do
      {:ok, %Finch.Response{status: 200}} ->
        Logger.info("LM Studio configuration validated successfully at #{base_url}")
        :ok

      {:ok, %Finch.Response{status: status}} ->
        {:error, "LM Studio server returned status #{status}"}

      {:error, %Mint.TransportError{reason: :econnrefused}} ->
        {:error, "Cannot connect to LM Studio at #{base_url}. Is LM Studio running?"}

      {:error, reason} ->
        {:error, "Connection error: #{inspect(reason)}"}
    end
  end

  @doc """
  List all available models from LM Studio.

  ## Returns

  - `{:ok, [model_info]}` - List of model information maps
  - `{:error, reason}` - Error if LM Studio unavailable

  ## Examples

      {:ok, models} = list_models()
      # => {:ok, [%{"id" => "local-model", "object" => "model", ...}]}
  """
  @spec list_models() :: list()
  def list_models do
    with {:ok, config} <- get_config() do
      url = "#{config.base_url}/v1/models"
      headers = build_headers(config)

      request = Finch.build(:get, url, headers)

      case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
        {:ok, %Finch.Response{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"data" => models}} when is_list(models) ->
              {:ok, models}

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
    # Check application config first, then fall back to env vars
    app_config =
      :prismatic_web
      |> Application.get_env(__MODULE__, [])
      |> Map.new()

    base_url =
      Map.get(app_config, :base_url) ||
        System.get_env("LMSTUDIO_BASE_URL") ||
        @default_base_url

    # Optional API key support (LM Studio doesn't require it by default)
    api_key = Map.get(app_config, :api_key) || System.get_env("LMSTUDIO_API_KEY")

    timeout_str =
      if Map.get(app_config, :timeout) do
        "#{Map.get(app_config, :timeout)}"
      else
        System.get_env("LMSTUDIO_TIMEOUT") || "#{@default_timeout}"
      end

    timeout =
      case Integer.parse(timeout_str) do
        {value, _} -> value
        :error -> @default_timeout
      end

    max_retries = Map.get(app_config, :max_retries, 3)

    {:ok,
     %{
       base_url: base_url,
       api_key: api_key,
       timeout: timeout,
       max_retries: max_retries
     }}
  end

  defp complete_chat(messages, opts, config) do
    payload = build_payload(messages, opts, false)
    url = "#{config.base_url}/v1/chat/completions"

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
      [:prismatic, :llm, :lmstudio, :stream, :start],
      %{system_time: System.system_time()},
      %{model: opts.model, provider: "lmstudio"}
    )

    payload = build_payload(messages, opts, true)
    url = "#{config.base_url}/v1/chat/completions"

    {:ok, chunk_stream} = make_streaming_request(url, payload, config, opts.model)
    # Wrap stream to add telemetry on completion
    telemetry_stream =
      Stream.transform(
        chunk_stream,
        {start_time, 0},
        fn chunk, {start_t, tokens} ->
          # Count tokens (rough estimate)
          chunk_tokens = div(byte_size(chunk), 4)
          {[chunk], {start_t, tokens + chunk_tokens}}
        end,
        fn {start_t, total_tokens} ->
          # Telemetry: Stream complete
          duration_ms = System.monotonic_time(:millisecond) - start_t

          :telemetry.execute(
            [:prismatic, :llm, :lmstudio, :stream, :complete],
            %{duration_ms: duration_ms, tokens: total_tokens},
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
    |> merge_optional_param(:max_tokens, params)
    |> merge_optional_param(:presence_penalty, params)
    |> merge_optional_param(:frequency_penalty, params)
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
    headers = build_headers(config)
    request = Finch.build(:post, url, headers, payload)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: config.timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, reason} -> {:error, {:json_decode_error, reason}}
        end

      {:ok, %Finch.Response{status: 404}} ->
        # Model not found - don't retry
        Behaviour.error_response(
          :model_not_found,
          "Model not found. Make sure model is loaded in LM Studio."
        )

      {:ok, %Finch.Response{status: status, body: _body}}
      when status >= 500 and retry_count < config.max_retries ->
        # Server error, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "LM Studio server error (#{status}), retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
        )

        # Async retry with cancellation support (ARCHER SUPREME optimization)
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> make_request(url, payload, config, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: body}} ->
        # Other client error - don't retry
        Logger.error("LM Studio API error: HTTP #{status}, body: #{inspect(body)}")

        Behaviour.error_response(:api_error, "LM Studio error: HTTP #{status}", %{
          status: status,
          body: body
        })

      {:error, %Mint.TransportError{reason: :timeout}} when retry_count < config.max_retries ->
        # Timeout, retry with exponential backoff
        delay = calculate_backoff(retry_count)

        Logger.warning(
          "LM Studio request timeout, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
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
          "Cannot connect to LM Studio, retrying in #{delay}ms (attempt #{retry_count + 1}/#{config.max_retries})"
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
          "Cannot connect to LM Studio at #{config.base_url}. Is LM Studio running?"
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

  defp build_headers(config) do
    base_headers = [{"Content-Type", "application/json"}]

    # Add optional Authorization header if API key is configured
    if config.api_key do
      [{"Authorization", "Bearer #{config.api_key}"} | base_headers]
    else
      base_headers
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

  defp make_streaming_request(url, payload, config, model) do
    headers = build_headers(config)
    request = Finch.build(:post, url, headers, payload)

    # Create a stream that will be consumed by the caller
    stream =
      Stream.resource(
        fn -> start_streaming_request(request, config, model) end,
        fn state -> process_stream_chunk(state) end,
        fn state -> cleanup_stream(state) end
      )

    {:ok, stream}
  end

  defp start_streaming_request(request, _config, model) do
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

    %{pid: pid, buffer: "", done: false, model: model}
  end

  defp process_stream_chunk(%{done: true}), do: {:halt, %{done: true}}

  defp process_stream_chunk(state) do
    receive do
      {:stream_status, status} when status != 200 ->
        Logger.error("LM Studio streaming request failed with status: #{status}")
        {:halt, %{state | done: true}}

      {:stream_data, data} ->
        # Use StreamParser to parse SSE chunks (OpenAI-compatible format)
        buffer = state.buffer <> data
        {parsed_chunks, remaining} = StreamParser.parse_buffer(buffer, :lmstudio)

        # Extract content from parsed chunks using OpenAI parser (since it's compatible)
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
            # Telemetry: Emit chunk events
            Enum.each(chunks, fn chunk ->
              :telemetry.execute(
                [:prismatic, :llm, :lmstudio, :stream, :chunk],
                %{chunk_size: byte_size(chunk)},
                %{model: state.model}
              )
            end)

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
      %{"choices" => [%{"message" => %{"content" => content}} | _], "usage" => usage} ->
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
        Behaviour.error_response(:api_error, error["message"] || "Unknown error")

      _ ->
        Behaviour.error_response(:parse_error, "Unexpected response format")
    end
  end

  defp list_available_models do
    case list_models() do
      {:ok, models} -> Enum.map(models, & &1["id"])
      {:error, _} -> []
    end
  end
end

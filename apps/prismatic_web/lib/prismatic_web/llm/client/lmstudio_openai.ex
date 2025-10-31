defmodule PrismaticWeb.LLM.Client.LMStudioOpenAI do
  @moduledoc """
  LM Studio adapter using OpenAI-compatible API.

  LM Studio provides an OpenAI-compatible API at `/v1/chat/completions`,
  making it straightforward to integrate with unified backend abstraction.

  ## Configuration

  Environment variables:
  - `LMSTUDIO_HOST` - LM Studio server URL (default: http://127.0.0.1:1234)
  - `LMSTUDIO_MODEL` - Model name (REQUIRED, must match loaded model)
  - `LMSTUDIO_API_KEY` - Optional API key (if LM Studio configured with auth)
  - `LLM_TIMEOUT_MS` - Request timeout (default: 120000)

  ## API Endpoints

  All endpoints are OpenAI-compatible:
  - Health: `GET /v1/models`
  - Chat: `POST /v1/chat/completions`

  ## Example

      # Set configuration
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")
      System.put_env("LMSTUDIO_MODEL", "qwen2.5:7b")

      # Make request
      {:ok, response} = LMStudioOpenAI.ask("What is 2+2?")
      # => {:ok, "2+2 equals 4."}
  """

  require Logger

  @default_host "http://127.0.0.1:1234"
  @default_timeout 120_000

  @doc """
  Send a chat completion request to LM Studio.

  ## Options

  - `:model` - Override configured model
  - `:timeout` - Override configured timeout
  - `:temperature` - Sampling temperature (0.0-2.0)
  - `:max_tokens` - Maximum tokens to generate

  ## Returns

  - `{:ok, String.t()}` - Response text
  - `{:error, reason}` - Error atom or tuple
  """
  @spec ask(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def ask(prompt, opts \\ []) do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_chat_url(config),
         {:ok, payload} <- build_payload(prompt, config, opts) do
      headers = build_headers(config)
      timeout = Keyword.get(opts, :timeout, config.timeout)

      case Req.post(url, json: payload, headers: headers, receive_timeout: timeout) do
        {:ok, %{status: 200, body: body}} ->
          extract_content(body)

        {:ok, %{status: 404}} ->
          {:error, :model_not_found}

        {:ok, %{status: 401}} ->
          {:error, :authentication_failed}

        {:ok, %{status: status, body: body}} when status >= 500 ->
          Logger.error("LM Studio server error: #{status}")
          {:error, {:server_error, status, body}}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, %{reason: :econnrefused}} ->
          {:error, :connection_refused}

        {:error, %{reason: :timeout}} ->
          {:error, :timeout}

        {:error, reason} ->
          Logger.error("LM Studio request failed: #{inspect(reason)}")
          {:error, {:network_error, reason}}
      end
    end
  end

  @doc """
  Stream a chat completion from LM Studio.

  ## Options

  Same as `ask/2`.

  ## Returns

  - `{:ok, Stream.t()}` - Stream of text chunks
  - `{:error, reason}` - Error
  """
  @spec stream(String.t(), keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream(prompt, opts \\ []) do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_chat_url(config),
         {:ok, payload} <- build_payload(prompt, config, opts, stream: true) do
      headers = build_headers(config)
      timeout = Keyword.get(opts, :timeout, config.timeout)

      stream =
        Stream.resource(
          fn -> start_stream_request(url, payload, headers, timeout) end,
          fn state -> process_stream_chunk(state) end,
          fn _state -> :ok end
        )

      {:ok, stream}
    end
  end

  @doc """
  Check if LM Studio is healthy and accessible.

  ## Returns

  - `:ok` - LM Studio is healthy
  - `{:error, reason}` - LM Studio is unhealthy
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_health_url(config) do
      headers = build_headers(config)

      case Req.get(url, headers: headers, receive_timeout: 5_000) do
        {:ok, %{status: 200}} ->
          :ok

        {:ok, %{status: 401}} ->
          {:error, :authentication_failed}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, %{reason: :econnrefused}} ->
          {:error, :connection_refused}

        {:error, reason} ->
          {:error, {:network_error, reason}}
      end
    end
  end

  @doc """
  List available models from LM Studio.

  ## Returns

  - `{:ok, [String.t()]}` - List of model names
  - `{:error, reason}` - Error
  """
  @spec list_models() :: {:ok, [String.t()]} | {:error, term()}
  def list_models do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_models_url(config) do
      headers = build_headers(config)

      case Req.get(url, headers: headers, receive_timeout: config.timeout) do
        {:ok, %{status: 200, body: body}} ->
          parse_models(body)

        {:ok, %{status: 401}} ->
          {:error, :authentication_failed}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, %{reason: :econnrefused}} ->
          {:error, :connection_refused}

        {:error, reason} ->
          {:error, {:network_error, reason}}
      end
    end
  end

  # Private functions

  defp get_config do
    host = System.get_env("LMSTUDIO_HOST", @default_host)
    model = System.get_env("LMSTUDIO_MODEL")
    api_key = System.get_env("LMSTUDIO_API_KEY")

    timeout_str = System.get_env("LLM_TIMEOUT_MS", "#{@default_timeout}")

    timeout =
      case Integer.parse(timeout_str) do
        {value, _} -> value
        :error -> @default_timeout
      end

    if !model do
      Logger.error("""
      LMSTUDIO_MODEL not configured!
      Set: export LMSTUDIO_MODEL=<your-model>
      Run: mix llm.health to list available models
      """)

      {:error, :model_not_configured}
    end

    {:ok,
     %{
       host: host,
       model: model,
       api_key: api_key,
       timeout: timeout
     }}
  end

  defp build_chat_url(config) do
    {:ok, "#{config.host}/v1/chat/completions"}
  end

  defp build_health_url(config) do
    {:ok, "#{config.host}/v1/models"}
  end

  defp build_models_url(config) do
    build_health_url(config)
  end

  defp build_headers(config) do
    base_headers = [{"Content-Type", "application/json"}]

    if config.api_key do
      [{"Authorization", "Bearer #{config.api_key}"} | base_headers]
    else
      base_headers
    end
  end

  defp build_payload(prompt, config, opts, extra \\ []) do
    stream = Keyword.get(extra, :stream, false)

    base_payload = %{
      model: Keyword.get(opts, :model, config.model),
      messages: [%{role: "user", content: prompt}],
      stream: stream
    }

    payload =
      base_payload
      |> maybe_add_param(:temperature, opts)
      |> maybe_add_param(:max_tokens, opts)
      |> maybe_add_param(:top_p, opts)
      |> maybe_add_param(:presence_penalty, opts)
      |> maybe_add_param(:frequency_penalty, opts)

    {:ok, payload}
  end

  defp maybe_add_param(payload, key, opts) do
    case Keyword.get(opts, key) do
      nil -> payload
      value -> Map.put(payload, key, value)
    end
  end

  defp extract_content(body) do
    # OpenAI-compatible format
    case body do
      %{"choices" => [%{"message" => %{"content" => content}} | _]} ->
        {:ok, content}

      %{"error" => %{"message" => message}} ->
        {:error, {:api_error, message}}

      %{"error" => error} when is_binary(error) ->
        {:error, {:api_error, error}}

      _ ->
        {:error, :unexpected_format}
    end
  end

  defp parse_models(body) do
    # OpenAI-compatible format: {"data": [{"id": "model-name"}, ...]}
    case body do
      %{"data" => models} when is_list(models) ->
        model_names = Enum.map(models, & &1["id"])
        {:ok, model_names}

      _ ->
        {:error, :unexpected_format}
    end
  end

  # Streaming implementation

  defp start_stream_request(url, payload, headers, timeout) do
    parent = self()

    pid =
      spawn_link(fn ->
        Req.post(url,
          json: payload,
          headers: headers,
          receive_timeout: timeout,
          into: fn {:data, data}, {req, resp} ->
            send(parent, {:stream_data, data})
            {:cont, {req, resp}}
          end
        )

        send(parent, {:stream_done})
      end)

    %{pid: pid, buffer: "", done: false}
  end

  defp process_stream_chunk(%{done: true}), do: {:halt, %{done: true}}

  defp process_stream_chunk(state) do
    receive do
      {:stream_data, data} ->
        # Parse SSE format (OpenAI-compatible)
        buffer = state.buffer <> data
        {chunks, remaining} = parse_stream_buffer(buffer)

        if chunks == [] do
          {[], %{state | buffer: remaining}}
        else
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

  defp parse_stream_buffer(buffer) do
    # OpenAI-compatible SSE format
    lines = String.split(buffer, "\n")
    {complete_lines, remaining} = split_complete_lines(lines)

    chunks =
      for line <- complete_lines,
          String.starts_with?(line, "data: "),
          trimmed = String.trim_leading(line, "data: "),
          trimmed != "[DONE]",
          {:ok, json} <- [Jason.decode(trimmed)],
          content = get_in(json, ["choices", Access.at(0), "delta", "content"]) || "",
          content != "" do
        content
      end

    {chunks, remaining}
  end

  defp split_complete_lines([]), do: {[], ""}
  defp split_complete_lines([last]), do: {[], last}

  defp split_complete_lines(lines) do
    {complete, [incomplete]} = Enum.split(lines, -1)
    {complete, incomplete}
  end
end

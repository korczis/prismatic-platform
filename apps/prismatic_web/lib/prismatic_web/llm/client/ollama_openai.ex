defmodule PrismaticWeb.LLM.Client.OllamaOpenAI do
  @moduledoc """
  Ollama adapter using OpenAI-compatible API.

  Uses Ollama's OpenAI-compatible layer at `/v1/chat/completions` for
  unified API across all backends.

  ## Configuration

  Environment variables:
  - `OLLAMA_HOST` - Ollama server URL (default: http://127.0.0.1:11434)
  - `OLLAMA_MODEL` - Model name (REQUIRED, e.g., "llama3.1:8b")
  - `OLLAMA_OPENAI_COMPAT` - Use OpenAI-compatible API (default: "true")
  - `LLM_TIMEOUT_MS` - Request timeout (default: 120000)

  ## API Endpoints

  When `OLLAMA_OPENAI_COMPAT=true` (default):
  - Health: `GET /v1/models`
  - Chat: `POST /v1/chat/completions`

  When `OLLAMA_OPENAI_COMPAT=false` (fallback):
  - Health: `GET /api/tags`
  - Chat: `POST /api/chat`

  ## Example

      # Set configuration
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("OLLAMA_OPENAI_COMPAT", "true")

      # Make request
      {:ok, response} = OllamaOpenAI.ask("What is 2+2?")
      # => {:ok, "2+2 equals 4."}
  """

  require Logger

  @default_host "http://127.0.0.1:11434"
  @default_timeout 120_000

  @doc """
  Send a chat completion request to Ollama.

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
      headers = [{"Content-Type", "application/json"}]
      timeout = Keyword.get(opts, :timeout, config.timeout)

      case Req.post(url, json: payload, headers: headers, receive_timeout: timeout) do
        {:ok, %{status: 200, body: body}} ->
          extract_content(body, config.openai_compat)

        {:ok, %{status: 404}} ->
          {:error, :model_not_found}

        {:ok, %{status: status, body: body}} when status >= 500 ->
          Logger.error("Ollama server error: #{status}")
          {:error, {:server_error, status, body}}

        {:ok, %{status: status}} ->
          {:error, {:http_error, status}}

        {:error, %{reason: :econnrefused}} ->
          {:error, :connection_refused}

        {:error, %{reason: :timeout}} ->
          {:error, :timeout}

        {:error, reason} ->
          Logger.error("Ollama request failed: #{inspect(reason)}")
          {:error, {:network_error, reason}}
      end
    end
  end

  @doc """
  Stream a chat completion from Ollama.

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
      headers = [{"Content-Type", "application/json"}]
      timeout = Keyword.get(opts, :timeout, config.timeout)

      stream =
        Stream.resource(
          fn -> start_stream_request(url, payload, headers, timeout, config.openai_compat) end,
          fn state -> process_stream_chunk(state) end,
          fn _state -> :ok end
        )

      {:ok, stream}
    end
  end

  @doc """
  Check if Ollama is healthy and accessible.

  ## Returns

  - `:ok` - Ollama is healthy
  - `{:error, reason}` - Ollama is unhealthy
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_health_url(config) do
      case Req.get(url, receive_timeout: 5_000) do
        {:ok, %{status: 200}} ->
          :ok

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
  List available models from Ollama.

  ## Returns

  - `{:ok, [String.t()]}` - List of model names
  - `{:error, reason}` - Error
  """
  @spec list_models() :: {:ok, [String.t()]} | {:error, term()}
  def list_models do
    with {:ok, config} <- get_config(),
         {:ok, url} <- build_models_url(config) do
      case Req.get(url, receive_timeout: config.timeout) do
        {:ok, %{status: 200, body: body}} ->
          parse_models(body, config.openai_compat)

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
    host = System.get_env("OLLAMA_HOST", @default_host)
    model = System.get_env("OLLAMA_MODEL")
    openai_compat = System.get_env("OLLAMA_OPENAI_COMPAT", "true") == "true"

    timeout_str = System.get_env("LLM_TIMEOUT_MS", "#{@default_timeout}")

    timeout =
      case Integer.parse(timeout_str) do
        {value, _} -> value
        :error -> @default_timeout
      end

    if !model do
      Logger.error("""
      OLLAMA_MODEL not configured!
      Set: export OLLAMA_MODEL=llama3.1:8b
      Run: mix llm.health to list available models
      """)

      {:error, :model_not_configured}
    end

    {:ok,
     %{
       host: host,
       model: model,
       openai_compat: openai_compat,
       timeout: timeout
     }}
  end

  defp build_chat_url(config) do
    endpoint = if config.openai_compat, do: "/v1/chat/completions", else: "/api/chat"
    {:ok, "#{config.host}#{endpoint}"}
  end

  defp build_health_url(config) do
    endpoint = if config.openai_compat, do: "/v1/models", else: "/api/tags"
    {:ok, "#{config.host}#{endpoint}"}
  end

  defp build_models_url(config) do
    build_health_url(config)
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

    {:ok, payload}
  end

  defp maybe_add_param(payload, key, opts) do
    case Keyword.get(opts, key) do
      nil -> payload
      value -> Map.put(payload, key, value)
    end
  end

  defp extract_content(body, true = _openai_compat) do
    # OpenAI-compatible format
    case body do
      %{"choices" => [%{"message" => %{"content" => content}} | _]} ->
        {:ok, content}

      %{"error" => error} ->
        {:error, {:api_error, error}}

      _ ->
        {:error, :unexpected_format}
    end
  end

  defp extract_content(body, false = _openai_compat) do
    # Native Ollama format
    case body do
      %{"message" => %{"content" => content}, "done" => true} ->
        {:ok, content}

      %{"error" => error} ->
        {:error, {:api_error, error}}

      _ ->
        {:error, :unexpected_format}
    end
  end

  defp parse_models(body, true = _openai_compat) do
    # OpenAI-compatible format: {"data": [{"id": "model-name"}, ...]}
    case body do
      %{"data" => models} when is_list(models) ->
        model_names = Enum.map(models, & &1["id"])
        {:ok, model_names}

      _ ->
        {:error, :unexpected_format}
    end
  end

  defp parse_models(body, false = _openai_compat) do
    # Native Ollama format: {"models": [{"name": "model-name"}, ...]}
    case body do
      %{"models" => models} when is_list(models) ->
        model_names = Enum.map(models, & &1["name"])
        {:ok, model_names}

      _ ->
        {:error, :unexpected_format}
    end
  end

  # Streaming implementation

  defp start_stream_request(url, payload, headers, timeout, openai_compat) do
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

    %{pid: pid, buffer: "", done: false, openai_compat: openai_compat}
  end

  defp process_stream_chunk(%{done: true}), do: {:halt, %{done: true}}

  defp process_stream_chunk(state) do
    receive do
      {:stream_data, data} ->
        # Parse NDJSON or SSE format depending on openai_compat
        buffer = state.buffer <> data
        {chunks, remaining} = parse_stream_buffer(buffer, state.openai_compat)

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

  defp parse_stream_buffer(buffer, true = _openai_compat) do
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

  defp parse_stream_buffer(buffer, false = _openai_compat) do
    # Native Ollama NDJSON format
    lines = String.split(buffer, "\n")
    {complete_lines, remaining} = split_complete_lines(lines)

    chunks =
      for line <- complete_lines,
          {:ok, json} <- [Jason.decode(line)],
          content = get_in(json, ["message", "content"]) || "",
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

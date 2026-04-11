defmodule Prismatic.LLM.Adapters.OpenAIAdapter do
  @moduledoc """
  OpenAI LLM Provider Adapter.

  Implements the unified LLM provider interface for OpenAI models including
  GPT-4, GPT-4 Turbo, GPT-3.5 Turbo, and future GPT models.

  ## Capabilities

  - Advanced language understanding and generation
  - Function calling and tool use
  - Vision capabilities (GPT-4 Vision)
  - JSON mode for structured outputs
  - Large context windows (up to 128K tokens)

  ## Models

  - `gpt-4-turbo-preview` - GPT-4 Turbo (128K context)
  - `gpt-4` - GPT-4 (8K context)
  - `gpt-4-32k` - GPT-4 32K (32K context)
  - `gpt-3.5-turbo` - GPT-3.5 Turbo (16K context)
  - `gpt-4-vision-preview` - GPT-4 with vision

  ## Configuration

      config :prismatic, Prismatic.LLM.Adapters.OpenAIAdapter,
        api_key: System.get_env("OPENAI_API_KEY"),
        default_model: "gpt-4-turbo-preview",
        max_tokens: 4096,
        temperature: 0.7

  ## Usage

      alias Prismatic.LLM.Adapters.OpenAIAdapter

      # Simple chat
      {:ok, response} = OpenAIAdapter.chat(
        [%{role: "user", content: "Explain machine learning"}],
        %{},
        model: "gpt-4-turbo-preview"
      )

      # With function calling
      {:ok, response} = OpenAIAdapter.chat(
        [%{role: "user", content: "What's the weather in Paris?"}],
        %{},
        functions: [
          %{
            name: "get_weather",
            description: "Get current weather",
            parameters: %{type: "object", properties: %{location: %{type: "string"}}}
          }
        ]
      )
  """

  require Logger

  # OpenAI API configuration
  @behaviour Prismatic.LLM.ProviderBehaviour

  alias Prismatic.LLM.{Capabilities, Request, Response}

  @api_base "https://api.openai.com/v1"
  @default_model "gpt-4-turbo-preview"
  @default_max_tokens 4096
  @default_temperature 0.7

  # --- ProviderBehaviour callbacks ---

  @impl true
  def name, do: :openai

  @impl true
  def capabilities, do: Capabilities.for_provider(:openai)

  @impl true
  @spec chat(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}
  def chat(%Request{} = request) do
    messages = Request.to_messages(request)
    model = request.model || @default_model
    opts = [model: model]
    opts = if request.temperature, do: [{:temperature, request.temperature} | opts], else: opts
    opts = if request.max_tokens, do: [{:max_tokens, request.max_tokens} | opts], else: opts

    case chat_legacy(messages, %{}, opts) do
      {:ok, content} ->
        {:ok, Response.success(content, model: model, provider: :openai)}

      {:error, reason} ->
        {:error, Response.error(:provider_error, "OpenAI error: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec stream(Request.t()) :: {:ok, Enumerable.t()} | {:error, Response.t()}
  def stream(%Request{} = request) do
    messages = Request.to_messages(request)
    model = request.model || @default_model
    opts = [model: model]

    case stream_legacy(messages, %{}, opts) do
      {:ok, s} -> {:ok, s}
      {:error, reason} -> {:error, Response.error(:provider_error, inspect(reason))}
    end
  end

  @impl true
  def health_check do
    case get_api_key() do
      {:ok, _} -> {:ok, %{status: :healthy, details: %{}}}
      {:error, _} -> {:ok, %{status: :unhealthy, error: :missing_api_key, details: %{}}}
    end
  end

  # --- Legacy interface ---

  def chat(messages, context, opts) when is_list(messages),
    do: chat_legacy(messages, context, opts)

  def stream(messages, context, opts) when is_list(messages),
    do: stream_legacy(messages, context, opts)

  def health_check(opts) when is_list(opts), do: health_check_legacy(opts)

  @spec chat_legacy(term(), term()) :: term()
  def chat_legacy(messages, context \\ %{}, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, api_key} <- get_api_key(),
         {:ok, request_body} <- build_request(messages, opts),
         {:ok, response} <- make_api_request(api_key, request_body) do
      duration = System.monotonic_time(:millisecond) - start_time

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :llm, :openai, :request, :complete],
        %{duration_ms: duration, tokens: get_token_count(response)},
        %{context: context, model: Keyword.get(opts, :model, @default_model)}
      )

      extract_response(response)
    else
      {:error, reason} = error ->
        Logger.error("OpenAI API error: #{inspect(reason)}")
        error
    end
  end

  @spec stream_legacy(term(), term()) :: term()
  def stream_legacy(messages, context \\ %{}, opts \\ []) do
    with {:ok, api_key} <- get_api_key(),
         {:ok, request_body} <- build_request(messages, opts, stream: true) do
      stream_api_request(api_key, request_body, context)
    end
  end

  @spec health_check_legacy(term()) :: term()
  def health_check_legacy(opts \\ []) do
    case get_api_key() do
      {:ok, _api_key} ->
        # Simple ping to verify API connectivity
        case chat_legacy(
               [%{role: "user", content: "Hello"}],
               %{},
               Keyword.merge(opts, max_tokens: 10)
             ) do
          {:ok, _response} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private functions

  defp get_api_key do
    case Application.get_env(:prismatic, __MODULE__, [])[:api_key] ||
           System.get_env("OPENAI_API_KEY") do
      nil -> {:error, :missing_api_key}
      "" -> {:error, :missing_api_key}
      key -> {:ok, key}
    end
  end

  defp build_request(messages, opts, extra_opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    max_tokens = Keyword.get(opts, :max_tokens, @default_max_tokens)
    temperature = Keyword.get(opts, :temperature, @default_temperature)
    stream = Keyword.get(extra_opts, :stream, false)

    body = %{
      model: model,
      messages: format_messages(messages),
      max_tokens: max_tokens,
      temperature: temperature,
      stream: stream
    }

    # Add optional parameters
    body =
      if functions = Keyword.get(opts, :functions),
        do: Map.put(body, :functions, functions),
        else: body

    body =
      if response_format = Keyword.get(opts, :response_format),
        do: Map.put(body, :response_format, response_format),
        else: body

    {:ok, body}
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(Map.get(msg, :role) || "user"),
        content: Map.get(msg, :content) || ""
      }
    end)
  end

  defp make_api_request(api_key, request_body) do
    url = "#{@api_base}/chat/completions"
    headers = build_headers(api_key)

    case Finch.build(:post, url, headers, Jason.encode!(request_body))
         |> Finch.request(Prismatic.Finch) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        Jason.decode(body)

      {:ok, %Finch.Response{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  defp stream_api_request(api_key, request_body, _context) do
    url = "#{@api_base}/chat/completions"
    headers = build_headers(api_key)

    stream =
      Stream.resource(
        fn ->
          # Initialize SSE connection
          {:ok, conn} =
            Finch.build(:post, url, headers, Jason.encode!(request_body))
            |> Finch.stream(Prismatic.Finch, nil, fn
              {:status, _status}, acc -> {:cont, acc}
              {:headers, _headers}, acc -> {:cont, acc}
              {:data, data}, acc -> {:cont, [data | acc]}
            end)

          {conn, []}
        end,
        fn {_conn, chunks} ->
          case chunks do
            [] ->
              {:halt, {nil, []}}

            [chunk | rest] ->
              {parse_sse_chunk(chunk), {nil, rest}}
          end
        end,
        fn {_conn, _chunks} -> :ok end
      )

    {:ok, stream}
  end

  defp parse_sse_chunk(chunk) do
    # Parse Server-Sent Events format
    chunk
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "data: "))
    |> Enum.map(&String.trim_leading(&1, "data: "))
    |> Enum.reject(&(&1 == "[DONE]"))
    |> Enum.map(fn data ->
      case Jason.decode(data) do
        {:ok, %{"choices" => [%{"delta" => %{"content" => content}}]}} -> content
        _ -> ""
      end
    end)
    |> Enum.join()
  end

  defp build_headers(api_key) do
    [
      {"authorization", "Bearer #{api_key}"},
      {"content-type", "application/json"}
    ]
  end

  defp extract_response(%{"choices" => [%{"message" => %{"content" => content}} | _]}) do
    {:ok, content}
  end

  defp extract_response(response) do
    {:error, {:unexpected_response, response}}
  end

  defp get_token_count(%{"usage" => %{"total_tokens" => tokens}}), do: tokens
  defp get_token_count(_), do: 0
end

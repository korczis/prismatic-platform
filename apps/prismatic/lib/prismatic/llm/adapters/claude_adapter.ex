defmodule Prismatic.LLM.Adapters.ClaudeAdapter do
  @moduledoc """
  Claude (Anthropic) LLM Provider Adapter.

  Implements the unified LLM provider interface for Claude models including
  Claude 3.5 Sonnet, Claude 3 Opus, Claude 3 Haiku, and future Claude versions.

  ## Capabilities

  - Advanced reasoning and analysis
  - Multi-modal support (text, vision, document processing)
  - Large context windows (200K+ tokens)
  - Constitutional AI safety features
  - Extended thinking for complex problems

  ## Models

  - `claude-3-5-sonnet-20241022` - Latest Claude 3.5 Sonnet (balanced performance)
  - `claude-3-opus-20240229` - Claude 3 Opus (maximum capability)
  - `claude-3-sonnet-20240229` - Claude 3 Sonnet (balanced)
  - `claude-3-haiku-20240307` - Claude 3 Haiku (fast, efficient)

  ## Configuration

      config :prismatic, Prismatic.LLM.Adapters.ClaudeAdapter,
        api_key: System.get_env("ANTHROPIC_API_KEY"),
        default_model: "claude-3-5-sonnet-20241022",
        max_tokens: 4096,
        temperature: 1.0

  ## Usage

      alias Prismatic.LLM.Adapters.ClaudeAdapter

      # Simple chat
      {:ok, response} = ClaudeAdapter.chat(
        [%{role: "user", content: "Explain quantum computing"}],
        %{},
        model: "claude-3-5-sonnet-20241022"
      )

      # With system prompt and context
      {:ok, response} = ClaudeAdapter.chat(
        [
          %{role: "system", content: "You are a physics expert"},
          %{role: "user", content: "Explain quantum entanglement"}
        ],
        %{agent_id: "physicist-001", society_id: "quantum-lab"},
        temperature: 0.7,
        max_tokens: 2048
      )

      # Streaming responses
      {:ok, stream} = ClaudeAdapter.stream(
        [%{role: "user", content: "Write a story"}],
        %{},
        []
      )

      stream |> Enum.each(fn chunk -> IO.write(chunk) end)
  """

  @behaviour Prismatic.LLM.ProviderBehaviour

  alias Prismatic.LLM.{Capabilities, Request, Response}

  require Logger

  # Anthropic API configuration
  @api_base "https://api.anthropic.com/v1"
  @api_version "2023-06-01"
  @default_model "claude-3-5-sonnet-20241022"
  @default_max_tokens 4096
  @default_temperature 1.0

  # --- ProviderBehaviour callbacks ---

  @impl true
  def name, do: :anthropic

  @impl true
  def capabilities, do: Capabilities.for_provider(:anthropic)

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
        {:ok, Response.success(content, model: model, provider: :anthropic)}

      {:error, reason} ->
        {:error, Response.error(:provider_error, "Claude error: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec stream(Request.t()) :: {:ok, Enumerable.t()} | {:error, Response.t()}
  def stream(%Request{} = request) do
    messages = Request.to_messages(request)
    model = request.model || @default_model
    opts = [model: model]
    opts = if request.temperature, do: [{:temperature, request.temperature} | opts], else: opts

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
        [:prismatic, :llm, :claude, :request, :complete],
        %{duration_ms: duration, tokens: get_token_count(response)},
        %{context: context, model: Keyword.get(opts, :model, @default_model)}
      )

      extract_response(response)
    else
      {:error, reason} = error ->
        Logger.error("Claude API error: #{inspect(reason)}")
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
           System.get_env("ANTHROPIC_API_KEY") do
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

    # Separate system messages from conversation
    {system_messages, conversation_messages} =
      Enum.split_with(messages, fn msg ->
        Map.get(msg, :role) == "system" || Map.get(msg, :role) == :system
      end)

    system_prompt =
      case system_messages do
        [] -> nil
        msgs -> msgs |> Enum.map(&Map.get(&1, :content)) |> Enum.join("\n\n")
      end

    body = %{
      model: model,
      max_tokens: max_tokens,
      temperature: temperature,
      messages: format_messages(conversation_messages),
      stream: stream
    }

    body = if system_prompt, do: Map.put(body, :system, system_prompt), else: body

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
    url = "#{@api_base}/messages"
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
    url = "#{@api_base}/messages"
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
        {:ok, %{"delta" => %{"text" => text}}} -> text
        {:ok, %{"content" => content}} -> content
        _ -> ""
      end
    end)
    |> Enum.join()
  end

  defp build_headers(api_key) do
    [
      {"x-api-key", api_key},
      {"anthropic-version", @api_version},
      {"content-type", "application/json"}
    ]
  end

  defp extract_response(%{"content" => content}) when is_list(content) do
    text =
      content
      |> Enum.filter(&(&1["type"] == "text"))
      |> Enum.map(& &1["text"])
      |> Enum.join("\n")

    {:ok, text}
  end

  defp extract_response(%{"content" => content}) when is_binary(content) do
    {:ok, content}
  end

  defp extract_response(response) do
    {:error, {:unexpected_response, response}}
  end

  defp get_token_count(%{"usage" => %{"total_tokens" => tokens}}), do: tokens
  defp get_token_count(_), do: 0
end

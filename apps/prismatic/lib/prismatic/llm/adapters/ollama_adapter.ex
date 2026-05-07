defmodule Prismatic.LLM.Adapters.OllamaAdapter do
  @moduledoc """
  Ollama LLM Provider Adapter.

  Implements the unified LLM provider interface for Ollama local models including
  Llama 3, Mistral, Phi, DeepSeek, and other locally-hosted models.

  ## Capabilities

  - Local model execution (privacy-first)
  - Multiple model support (70+ models)
  - Custom model loading
  - GPU acceleration support
  - Multi-modal models (vision, code)

  ## Supported Models

  - `llama3:latest` - Meta Llama 3 (8B, 70B variants)
  - `mistral:latest` - Mistral AI models
  - `phi3:latest` - Microsoft Phi-3
  - `deepseek-coder:latest` - DeepSeek Coder
  - `codellama:latest` - Code Llama
  - Custom models via `ollama pull`

  ## Configuration

      config :prismatic, Prismatic.LLM.Adapters.OllamaAdapter,
        base_url: "http://localhost:11434",
        default_model: "llama3:latest",
        timeout: 120_000

  ## Usage

      alias Prismatic.LLM.Adapters.OllamaAdapter

      # Simple chat
      {:ok, response} = OllamaAdapter.chat(
        [%{role: "user", content: "Explain recursion"}],
        %{},
        model: "llama3:latest"
      )

      # With custom parameters
      {:ok, response} = OllamaAdapter.chat(
        [%{role: "user", content: "Write code"}],
        %{},
        model: "deepseek-coder:latest",
        temperature: 0.3,
        num_ctx: 4096
      )

      # Streaming responses
      {:ok, stream} = OllamaAdapter.stream(
        [%{role: "user", content: "Tell a story"}],
        %{},
        model: "mistral:latest"
      )
  """

  @behaviour Prismatic.LLM.ProviderBehaviour

  alias Prismatic.LLM.{Capabilities, Request, Response}

  require Logger

  # Ollama API configuration
  @default_model "llama3:latest"
  @default_timeout 120_000

  # --- ProviderBehaviour callbacks ---

  @impl true
  def name, do: :ollama

  @impl true
  def capabilities, do: Capabilities.for_provider(:ollama)

  @impl true
  @spec chat(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}
  def chat(%Request{} = request) do
    messages = Request.to_messages(request)
    model = request.model || @default_model
    opts = [model: model]
    opts = if request.temperature, do: [{:temperature, request.temperature} | opts], else: opts
    opts = if request.max_tokens, do: [{:num_predict, request.max_tokens} | opts], else: opts
    opts = if request.timeout, do: [{:timeout, request.timeout} | opts], else: opts

    case chat_legacy(messages, %{}, opts) do
      {:ok, content} ->
        {:ok, Response.success(content, model: model, provider: :ollama)}

      {:error, reason} ->
        {:error, Response.error(:provider_error, "Ollama error: #{inspect(reason)}")}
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
  def list_models do
    {:ok, base_url} = get_base_url()

    case Finch.build(:get, "#{base_url}/api/tags")
         |> Finch.request(Prismatic.Finch, receive_timeout: 5_000) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"models" => models}} ->
            {:ok, Enum.map(models, fn m -> %{id: m["name"], name: m["name"]} end)}

          _ ->
            {:ok, []}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def health_check do
    {:ok, base_url} = get_base_url()

    start = System.monotonic_time(:millisecond)

    case Finch.build(:get, "#{base_url}/api/tags")
         |> Finch.request(Prismatic.Finch, receive_timeout: 5_000) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        latency = System.monotonic_time(:millisecond) - start

        models_count =
          case Jason.decode(body) do
            {:ok, %{"models" => m}} when is_list(m) -> length(m)
            _ -> 0
          end

        {:ok, %{status: :healthy, latency_ms: latency, models_count: models_count, details: %{}}}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  # --- Legacy interface (preserved for backward compatibility) ---
  # These delegates maintain the old chat/3, stream/3, health_check/1 signatures
  # for existing callers like osint/llm_router.ex

  def chat(messages, context, opts) when is_list(messages),
    do: chat_legacy(messages, context, opts)

  def stream(messages, context, opts) when is_list(messages),
    do: stream_legacy(messages, context, opts)

  def health_check(opts) when is_list(opts), do: health_check_legacy(opts)

  @spec chat_legacy(term(), term()) :: term()
  def chat_legacy(messages, context \\ %{}, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, base_url} <- get_base_url(),
         {:ok, request_body} <- build_request(messages, opts),
         {:ok, response} <- make_api_request(base_url, request_body, opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :llm, :ollama, :request, :complete],
        %{duration_ms: duration},
        %{context: context, model: Keyword.get(opts, :model, @default_model)}
      )

      extract_response(response)
    else
      {:error, reason} = error ->
        Logger.error("Ollama API error: #{inspect(reason)}")
        error
    end
  end

  @spec stream_legacy(term(), term()) :: term()
  def stream_legacy(messages, context \\ %{}, opts \\ []) do
    with {:ok, base_url} <- get_base_url(),
         {:ok, request_body} <- build_request(messages, opts, stream: true) do
      stream_api_request(base_url, request_body, context, opts)
    end
  end

  @spec health_check_legacy(term()) :: term()
  def health_check_legacy(_opts \\ []) do
    # get_base_url/0 always returns {:ok, url}
    {:ok, base_url} = get_base_url()

    # Check if Ollama is running
    case Finch.build(:get, "#{base_url}/api/tags")
         |> Finch.request(Prismatic.Finch, receive_timeout: 5_000) do
      {:ok, %Finch.Response{status: 200}} -> :ok
      {:ok, %Finch.Response{status: status}} -> {:error, {:api_error, status}}
      {:error, reason} -> {:error, {:network_error, reason}}
    end
  end

  # Private functions

  defp get_base_url do
    url =
      Application.get_env(:prismatic, __MODULE__, [])[:base_url] ||
        System.get_env("OLLAMA_BASE_URL") ||
        "http://localhost:11434"

    {:ok, url}
  end

  defp build_request(messages, opts, extra_opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    stream = Keyword.get(extra_opts, :stream, false)

    # Format messages for Ollama
    formatted_messages = format_messages(messages)

    body = %{
      model: model,
      messages: formatted_messages,
      stream: stream
    }

    # Add optional Ollama-specific parameters
    body =
      if temperature = Keyword.get(opts, :temperature),
        do: Map.put(body, :temperature, temperature),
        else: body

    body =
      if num_ctx = Keyword.get(opts, :num_ctx), do: Map.put(body, :num_ctx, num_ctx), else: body

    body =
      if num_predict = Keyword.get(opts, :num_predict),
        do: Map.put(body, :num_predict, num_predict),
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

  defp make_api_request(base_url, request_body, opts) do
    url = "#{base_url}/api/chat"
    headers = [{"content-type", "application/json"}]
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case Finch.build(:post, url, headers, Jason.encode!(request_body))
         |> Finch.request(Prismatic.Finch, receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        Jason.decode(body)

      {:ok, %Finch.Response{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  defp stream_api_request(base_url, request_body, _context, opts) do
    url = "#{base_url}/api/chat"
    headers = [{"content-type", "application/json"}]
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    stream =
      Stream.resource(
        fn ->
          # Initialize streaming connection
          {:ok, conn} =
            Finch.build(:post, url, headers, Jason.encode!(request_body))
            |> Finch.stream(
              Prismatic.Finch,
              nil,
              fn
                {:status, _status}, acc -> {:cont, acc}
                {:headers, _headers}, acc -> {:cont, acc}
                {:data, data}, acc -> {:cont, [data | acc]}
              end,
              receive_timeout: timeout
            )

          {conn, []}
        end,
        fn {_conn, chunks} ->
          case chunks do
            [] ->
              {:halt, {nil, []}}

            [chunk | rest] ->
              {parse_stream_chunk(chunk), {nil, rest}}
          end
        end,
        fn {_conn, _chunks} -> :ok end
      )

    {:ok, stream}
  end

  defp parse_stream_chunk(chunk) do
    # Ollama streams newline-delimited JSON
    chunk
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      case Jason.decode(line) do
        {:ok, %{"message" => %{"content" => content}}} -> content
        {:ok, %{"done" => true}} -> ""
        _ -> ""
      end
    end)
    |> Enum.join()
  end

  defp extract_response(%{"message" => %{"content" => content}}) do
    {:ok, content}
  end

  defp extract_response(response) do
    {:error, {:unexpected_response, response}}
  end
end

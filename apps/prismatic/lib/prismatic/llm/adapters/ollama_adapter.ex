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

  require Logger

  # Ollama API configuration
  @default_model "llama3:latest"
  @default_timeout 120_000

  @spec chat(term(), term()) :: term()
  def chat(messages, context \\ %{}, opts \\ []) do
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

  @spec stream(term(), term()) :: term()
  def stream(messages, context \\ %{}, opts \\ []) do
    with {:ok, base_url} <- get_base_url(),
         {:ok, request_body} <- build_request(messages, opts, stream: true) do
      stream_api_request(base_url, request_body, context, opts)
    end
  end

  @spec health_check(term()) :: term()
  def health_check(_opts \\ []) do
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

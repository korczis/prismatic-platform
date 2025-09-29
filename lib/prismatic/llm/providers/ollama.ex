defmodule Prismatic.LLM.Providers.Ollama do
  @moduledoc """
  Ollama local LLM provider implementation with streaming support.

  Supports local Ollama models with:
  - HTTP streaming with JSON streaming
  - Connection health checking
  - Request timeout and cancellation
  - Local model management
  - No token usage tracking (local models)

  ## Configuration

      config = %{
        base_url: "http://localhost:11434",  # Ollama default
        timeout: 60_000,  # Longer timeout for local models
        retry_attempts: 2  # Fewer retries for local
      }

  ## Example Usage

      messages = [
        %{role: :user, content: "Hello, how are you?"}
      ]

      # Synchronous chat
      {:ok, response} = Ollama.chat(messages, config, model: "llama2")

      # Streaming chat
      {:ok, stream_ref} = Ollama.stream_chat(messages, config, model: "llama2")
  """

  @behaviour Prismatic.LLM.Provider

  alias Prismatic.LLM.Contracts.{Message, ProviderResponse, StreamChunk}
  alias Prismatic.LLM.Provider

  require Logger

  @default_base_url "http://localhost:11434"
  @default_model "llama2"
  @default_temperature 0.7

  @impl Prismatic.LLM.Provider
  def chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, opts),
         {:ok, response} <- make_request("/api/chat", request_body, config) do
      parse_chat_response(response, opts)
    end
  end

  @impl Prismatic.LLM.Provider
  def stream_chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, Keyword.put(opts, :stream, true)) do
      stream_ref = Provider.create_stream_ref()

      Task.start(fn ->
        stream_request(stream_ref, "/api/chat", request_body, config, opts)
      end)

      {:ok, stream_ref}
    end
  end

  @impl Prismatic.LLM.Provider
  def cancel_stream(stream_ref) do
    case Process.whereis(stream_process_name(stream_ref)) do
      nil -> {:error, :not_found}
      pid ->
        Process.exit(pid, :cancelled)
        :ok
    end
  end

  @impl Prismatic.LLM.Provider
  def model_info(config) do
    with :ok <- validate_config(config),
         {:ok, response} <- make_request("/api/tags", %{}, config) do
      parse_model_info(response)
    end
  end

  @impl Prismatic.LLM.Provider
  def health_check(config) do
    start_time = System.monotonic_time(:millisecond)

    case make_request("/api/tags", %{}, config) do
      {:ok, _response} ->
        latency = System.monotonic_time(:millisecond) - start_time

        {:ok, %{
          status: :healthy,
          latency_ms: latency,
          provider: "ollama",
          capabilities: [:chat, :streaming, :local]
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Prismatic.LLM.Provider
  def calculate_cost(_model, _input_tokens, _output_tokens, _config) do
    # Local models have no API cost
    {:ok, %{
      input_cost: 0.0,
      output_cost: 0.0,
      total_cost: 0.0,
      currency: "USD",
      model: "local",
      input_tokens: 0,
      output_tokens: 0,
      note: "Local model - no API costs"
    }}
  end

  # Private functions

  defp validate_config(config) do
    # Ollama doesn't require API key, just base_url
    case Map.get(config, :base_url) do
      nil -> {:error, {:missing_keys, [:base_url]}}
      _ -> :ok
    end
  end

  defp build_request_body(messages, opts) do
    body = %{
      model: Keyword.get(opts, :model, @default_model),
      messages: Enum.map(messages, &convert_message/1)
    }

    body = case Keyword.get(opts, :temperature) do
      nil -> body
      temp -> put_in(body, [:options, :temperature], temp)
    end

    body = case Keyword.get(opts, :max_tokens) do
      nil -> body
      max_tokens -> put_in(body, [:options, :num_predict], max_tokens)
    end

    body = if Keyword.get(opts, :stream, false) do
      Map.put(body, :stream, true)
    else
      body
    end

    # Add system prompt handling for Ollama
    body = case extract_system_message(messages) do
      nil -> body
      system -> Map.put(body, :system, system)
    end

    {:ok, body}
  end

  defp extract_system_message(messages) do
    case Enum.find(messages, &(&1.role == :system)) do
      nil -> nil
      system_msg -> system_msg.content
    end
  end

  defp convert_message(%Message{} = message) do
    %{
      role: convert_role(message.role),
      content: message.content
    }
  end

  defp convert_message(message) when is_map(message) do
    %{
      role: convert_role(message.role),
      content: message.content
    }
  end

  defp convert_role(:user), do: "user"
  defp convert_role(:assistant), do: "assistant"
  defp convert_role(:system), do: "system"
  defp convert_role(role) when is_binary(role), do: role

  defp make_request(endpoint, body, config, attempt \\ 1) do
    url = build_url(config, endpoint)
    headers = build_headers()
    options = build_options(config)

    case HTTPoison.post(url, Jason.encode!(body), headers, options) do
      {:ok, %HTTPoison.Response{status_code: 200, body: response_body}} ->
        Jason.decode(response_body)

      {:ok, %HTTPoison.Response{status_code: status, body: error_body}} ->
        handle_error_response(status, error_body, config, attempt, endpoint, body)

      {:error, %HTTPoison.Error{} = error} ->
        handle_http_error(error, config, attempt, endpoint, body)
    end
  end

  defp handle_error_response(status, error_body, config, attempt, endpoint, body) do
    max_attempts = Map.get(config, :retry_attempts, 2)

    if should_retry?(status) and attempt < max_attempts do
      delay = Provider.backoff_delay(attempt, config)
      :timer.sleep(delay)
      make_request(endpoint, body, config, attempt + 1)
    else
      case Jason.decode(error_body) do
        {:ok, %{"error" => error_info}} ->
          {:error, Provider.normalize_error(%{status: status, error: error_info})}
        _ ->
          {:error, Provider.normalize_error(%{status: status})}
      end
    end
  end

  defp handle_http_error(error, config, attempt, endpoint, body) do
    max_attempts = Map.get(config, :retry_attempts, 2)

    if should_retry_http_error?(error) and attempt < max_attempts do
      delay = Provider.backoff_delay(attempt, config)
      :timer.sleep(delay)
      make_request(endpoint, body, config, attempt + 1)
    else
      {:error, Provider.normalize_error(error)}
    end
  end

  defp should_retry?(status) when status in [429, 500, 502, 503, 504], do: true
  defp should_retry?(_), do: false

  defp should_retry_http_error?(%HTTPoison.Error{reason: :timeout}), do: true
  defp should_retry_http_error?(%HTTPoison.Error{reason: :econnrefused}), do: true
  defp should_retry_http_error?(_), do: false

  defp stream_request(stream_ref, endpoint, body, config, opts) do
    Process.register(self(), stream_process_name(stream_ref))

    url = build_url(config, endpoint)
    headers = build_headers()
    options = build_stream_options(config)

    case HTTPoison.post(url, Jason.encode!(body), headers, options) do
      {:ok, %HTTPoison.AsyncResponse{id: async_ref}} ->
        stream_loop(stream_ref, async_ref, "", %{})

      {:error, error} ->
        send_stream_error(stream_ref, Provider.normalize_error(error))
    end
  end

  defp stream_loop(stream_ref, async_ref, buffer, accumulated) do
    receive
      %HTTPoison.AsyncStatus{id: ^async_ref, code: 200} ->
        stream_loop(stream_ref, async_ref, buffer, accumulated)

      %HTTPoison.AsyncHeaders{id: ^async_ref} ->
        stream_loop(stream_ref, async_ref, buffer, accumulated)

      %HTTPoison.AsyncChunk{id: ^async_ref, chunk: chunk} ->
        {new_buffer, json_objects} = parse_json_lines(buffer <> chunk)

        Enum.each(json_objects, fn json_data ->
          case parse_stream_response(json_data) do
            {:ok, %{done: true, message: message}} ->
              final_response = build_final_response(accumulated, message)
              send_stream_done(stream_ref, final_response)

            {:ok, %{done: false, message: %{"content" => content}}} ->
              send_stream_chunk(stream_ref, content)
              updated_accumulated = append_content(accumulated, content)
              stream_loop(stream_ref, async_ref, new_buffer, updated_accumulated)

            {:error, _} ->
              stream_loop(stream_ref, async_ref, new_buffer, accumulated)
          end
        end)

      %HTTPoison.AsyncEnd{id: ^async_ref} ->
        send_stream_done(stream_ref, build_final_response(accumulated))

      {:EXIT, _, :cancelled} ->
        HTTPoison.stream_next(%HTTPoison.AsyncResponse{id: async_ref})
        :ok

    after
      Map.get(config, :timeout, 60_000) ->
        send_stream_error(stream_ref, :timeout)
    end
  end

  defp parse_json_lines(data) do
    lines = String.split(data, "\n")
    {buffer, complete_lines} = List.pop_at(lines, -1)

    json_objects =
      complete_lines
      |> Enum.reject(&(&1 == ""))
      |> Enum.map(&Jason.decode/1)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(&elem(&1, 1))

    {buffer || "", json_objects}
  end

  defp parse_stream_response(json_data) do
    case json_data do
      %{"done" => true, "message" => message} ->
        {:ok, %{done: true, message: message}}

      %{"done" => false, "message" => message} ->
        {:ok, %{done: false, message: message}}

      _ ->
        {:error, :invalid_response}
    end
  end

  defp append_content(accumulated, content) do
    current_content = Map.get(accumulated, :content, "")
    Map.put(accumulated, :content, current_content <> content)
  end

  defp build_final_response(accumulated, message \\ nil) do
    content = case message do
      %{"content" => msg_content} -> msg_content
      _ -> Map.get(accumulated, :content, "")
    end

    %ProviderResponse{
      content: content,
      usage: %{},  # Ollama doesn't provide token usage
      model: nil
    }
  end

  defp send_stream_chunk(stream_ref, content) do
    chunk = %StreamChunk{
      turn_id: nil,
      content: content,
      done?: false
    }

    send(self(), {:stream_chunk, stream_ref, chunk})
  end

  defp send_stream_done(stream_ref, final_response) do
    send(self(), {:stream_done, stream_ref, final_response})
  end

  defp send_stream_error(stream_ref, error) do
    send(self(), {:stream_error, stream_ref, error})
  end

  defp build_url(config, endpoint) do
    base_url = Map.get(config, :base_url, @default_base_url)
    Path.join(base_url, endpoint)
  end

  defp build_headers do
    [
      {"Content-Type", "application/json"},
      {"User-Agent", "Prismatic-LLM/1.0"}
    ]
  end

  defp build_options(config) do
    [
      timeout: Map.get(config, :timeout, 60_000),
      recv_timeout: Map.get(config, :timeout, 60_000)
    ]
  end

  defp build_stream_options(config) do
    [
      stream_to: self(),
      async: :once,
      timeout: Map.get(config, :timeout, 60_000),
      recv_timeout: Map.get(config, :timeout, 60_000)
    ]
  end

  defp parse_chat_response({:ok, response_data}, _opts) do
    case response_data do
      %{"message" => %{"content" => content, "role" => "assistant"}} ->
        {:ok, %ProviderResponse{
          content: content,
          usage: %{},  # Ollama doesn't provide token usage
          model: Map.get(response_data, "model"),
          tool_calls: []
        }}

      _ ->
        {:error, :invalid_response}
    end
  end

  defp parse_chat_response({:error, error}, _opts) do
    {:error, error}
  end

  defp parse_model_info({:ok, %{"models" => models}}) do
    model_list = Enum.map(models, fn model ->
      %{
        id: model["name"],
        name: model["name"],
        context_length: get_context_length(model["name"]),
        pricing: %{input: 0.0, output: 0.0},  # Local models are free
        capabilities: [:chat, :streaming, :local],
        size: model["size"],
        modified_at: model["modified_at"]
      }
    end)

    {:ok, %{models: model_list}}
  end

  defp parse_model_info({:error, error}) do
    {:error, error}
  end

  # Estimate context lengths for common models
  defp get_context_length(model_name) do
    cond do
      String.contains?(model_name, "llama2:70b") -> 4_096
      String.contains?(model_name, "llama2") -> 4_096
      String.contains?(model_name, "codellama") -> 16_384
      String.contains?(model_name, "mistral") -> 8_192
      String.contains?(model_name, "neural-chat") -> 4_096
      true -> 4_096  # Default assumption
    end
  end

  defp stream_process_name(stream_ref) do
    :"ollama_stream_#{:erlang.ref_to_list(stream_ref)}"
  end
end
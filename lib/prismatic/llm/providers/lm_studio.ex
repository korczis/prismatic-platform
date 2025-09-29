defmodule Prismatic.LLM.Providers.LMStudio do
  @moduledoc """
  LM Studio local LLM provider implementation with streaming support.

  Supports LM Studio local server with OpenAI-compatible API:
  - HTTP streaming with Server-Sent Events (OpenAI format)
  - Connection health checking
  - Request timeout and cancellation
  - Local model management
  - No token usage tracking (local models)

  ## Configuration

      config = %{
        base_url: "http://localhost:1234/v1",  # LM Studio default
        timeout: 60_000,  # Longer timeout for local models
        retry_attempts: 2  # Fewer retries for local
      }

  ## Example Usage

      messages = [
        %{role: :user, content: "Hello, how are you?"}
      ]

      # Synchronous chat
      {:ok, response} = LMStudio.chat(messages, config, model: "local-model")

      # Streaming chat
      {:ok, stream_ref} = LMStudio.stream_chat(messages, config, model: "local-model")
  """

  @behaviour Prismatic.LLM.Provider

  alias Prismatic.LLM.Contracts.{Message, ProviderResponse, StreamChunk}
  alias Prismatic.LLM.Provider

  require Logger

  @default_base_url "http://localhost:1234/v1"
  @default_model "local-model"
  @default_temperature 0.7
  @default_max_tokens 1000

  @impl Prismatic.LLM.Provider
  def chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, opts),
         {:ok, response} <- make_request("/chat/completions", request_body, config) do
      parse_chat_response(response, opts)
    end
  end

  @impl Prismatic.LLM.Provider
  def stream_chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, Keyword.put(opts, :stream, true)) do
      stream_ref = Provider.create_stream_ref()

      Task.start(fn ->
        stream_request(stream_ref, "/chat/completions", request_body, config, opts)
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
         {:ok, response} <- make_request("/models", %{}, config) do
      parse_model_info(response)
    end
  end

  @impl Prismatic.LLM.Provider
  def health_check(config) do
    start_time = System.monotonic_time(:millisecond)

    case model_info(config) do
      {:ok, _models} ->
        latency = System.monotonic_time(:millisecond) - start_time

        {:ok, %{
          status: :healthy,
          latency_ms: latency,
          provider: "lm_studio",
          capabilities: [:chat, :streaming, :local, :openai_compatible]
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
    # LM Studio doesn't require API key, just base_url
    case Map.get(config, :base_url) do
      nil -> {:error, {:missing_keys, [:base_url]}}
      _ -> :ok
    end
  end

  defp build_request_body(messages, opts) do
    body = %{
      model: Keyword.get(opts, :model, @default_model),
      messages: Enum.map(messages, &convert_message/1),
      temperature: Keyword.get(opts, :temperature, @default_temperature),
      max_tokens: Keyword.get(opts, :max_tokens, @default_max_tokens)
    }

    body = if Keyword.get(opts, :stream, false) do
      Map.put(body, :stream, true)
    else
      body
    end

    # LM Studio supports tools but it's model-dependent
    body = case Keyword.get(opts, :tools) do
      nil -> body
      tools -> Map.put(body, :tools, tools)
    end

    {:ok, body}
  end

  defp convert_message(%Message{} = message) do
    %{
      role: convert_role(message.role),
      content: message.content
    }
    |> maybe_add_name(message.name)
    |> maybe_add_tool_calls(message.tool_calls)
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
  defp convert_role(:tool), do: "tool"
  defp convert_role(role) when is_binary(role), do: role

  defp maybe_add_name(message, nil), do: message
  defp maybe_add_name(message, name), do: Map.put(message, :name, name)

  defp maybe_add_tool_calls(message, []), do: message
  defp maybe_add_tool_calls(message, tool_calls), do: Map.put(message, :tool_calls, tool_calls)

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
        {new_buffer, chunks} = parse_stream_chunks(buffer <> chunk)

        Enum.each(chunks, fn chunk_data ->
          case parse_stream_chunk(chunk_data) do
            {:ok, %{type: :done}} ->
              send_stream_done(stream_ref, build_final_response(accumulated))

            {:ok, %{type: :chunk, content: content, usage: usage}} ->
              send_stream_chunk(stream_ref, content)
              updated_accumulated = merge_accumulated(accumulated, %{content: content, usage: usage})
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

  defp parse_stream_chunks(data) do
    lines = String.split(data, "\n")
    {buffer, complete_lines} = List.pop_at(lines, -1)

    chunks =
      complete_lines
      |> Enum.filter(&String.starts_with?(&1, "data: "))
      |> Enum.map(&String.trim_leading(&1, "data: "))
      |> Enum.reject(&(&1 == "" or &1 == "[DONE]"))

    {buffer || "", chunks}
  end

  defp parse_stream_chunk(chunk_data) do
    case Jason.decode(chunk_data) do
      {:ok, %{"choices" => [%{"delta" => delta, "finish_reason" => finish_reason} | _]} = data} ->
        content = Map.get(delta, "content", "")
        usage = Map.get(data, "usage")

        if finish_reason do
          {:ok, %{type: :done, usage: usage}}
        else
          {:ok, %{type: :chunk, content: content, usage: usage}}
        end

      {:ok, %{"choices" => []}} ->
        {:ok, %{type: :done}}

      _ ->
        {:error, :invalid_chunk}
    end
  end

  defp merge_accumulated(acc, %{content: content, usage: usage}) do
    current_content = Map.get(acc, :content, "")

    acc
    |> Map.put(:content, current_content <> content)
    |> Map.put(:usage, usage || Map.get(acc, :usage))
  end

  defp build_final_response(accumulated) do
    %ProviderResponse{
      content: Map.get(accumulated, :content, ""),
      usage: Map.get(accumulated, :usage, %{}),  # LM Studio may or may not provide usage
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
      %{"choices" => [%{"message" => message} | _], "usage" => usage, "model" => model} ->
        {:ok, %ProviderResponse{
          content: Map.get(message, "content", ""),
          usage: usage || %{},  # LM Studio may not provide usage
          model: model,
          tool_calls: Map.get(message, "tool_calls", [])
        }}

      %{"choices" => [%{"message" => message} | _], "model" => model} ->
        # Fallback when usage is not provided
        {:ok, %ProviderResponse{
          content: Map.get(message, "content", ""),
          usage: %{},
          model: model,
          tool_calls: Map.get(message, "tool_calls", [])
        }}

      _ ->
        {:error, :invalid_response}
    end
  end

  defp parse_chat_response({:error, error}, _opts) do
    {:error, error}
  end

  defp parse_model_info({:ok, %{"data" => models}}) do
    model_list = Enum.map(models, fn model ->
      model_id = model["id"]

      %{
        id: model_id,
        name: model["id"],
        context_length: get_context_length(model_id),
        pricing: %{input: 0.0, output: 0.0},  # Local models are free
        capabilities: get_model_capabilities(model_id)
      }
    end)

    {:ok, %{models: model_list}}
  end

  defp parse_model_info({:error, error}) do
    {:error, error}
  end

  # Estimate context lengths for common models in LM Studio
  defp get_context_length(model_id) do
    cond do
      String.contains?(model_id, "llama") and String.contains?(model_id, "32k") -> 32_768
      String.contains?(model_id, "llama") and String.contains?(model_id, "16k") -> 16_384
      String.contains?(model_id, "llama") -> 4_096
      String.contains?(model_id, "mistral") -> 8_192
      String.contains?(model_id, "codellama") -> 16_384
      String.contains?(model_id, "vicuna") -> 4_096
      String.contains?(model_id, "wizard") -> 4_096
      true -> 4_096  # Default assumption
    end
  end

  defp get_model_capabilities(model_id) do
    base_capabilities = [:chat, :streaming, :local, :openai_compatible]

    cond do
      String.contains?(model_id, "instruct") ->
        [:instruction_following | base_capabilities]

      String.contains?(model_id, "code") ->
        [:code_generation | base_capabilities]

      String.contains?(model_id, "function") or String.contains?(model_id, "tool") ->
        [:tools | base_capabilities]

      true ->
        base_capabilities
    end
  end

  defp stream_process_name(stream_ref) do
    :"lm_studio_stream_#{:erlang.ref_to_list(stream_ref)}"
  end
end
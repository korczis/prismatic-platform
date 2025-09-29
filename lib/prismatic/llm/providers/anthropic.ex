defmodule Prismatic.LLM.Providers.Anthropic do
  @moduledoc """
  Anthropic Claude API provider implementation with streaming support.

  Supports Claude 3 models with:
  - HTTP streaming with Server-Sent Events
  - Exponential backoff retry logic
  - Request timeout and cancellation
  - Token usage and cost tracking
  - Tool use (function calling) support

  ## Configuration

      config = %{
        api_key: "sk-ant-...",
        base_url: "https://api.anthropic.com",  # optional
        timeout: 30_000,
        retry_attempts: 3,
        anthropic_version: "2023-06-01"  # API version
      }

  ## Example Usage

      messages = [
        %{role: :user, content: "Hello, how are you?"}
      ]

      # Synchronous chat
      {:ok, response} = Anthropic.chat(messages, config, model: "claude-3-sonnet-20240229")

      # Streaming chat
      {:ok, stream_ref} = Anthropic.stream_chat(messages, config, model: "claude-3-sonnet-20240229")
  """

  @behaviour Prismatic.LLM.Provider

  alias Prismatic.LLM.Contracts.{Message, ProviderResponse, StreamChunk}
  alias Prismatic.LLM.Provider

  require Logger

  @default_base_url "https://api.anthropic.com"
  @default_model "claude-3-sonnet-20240229"
  @default_max_tokens 1000
  @default_api_version "2023-06-01"

  # Model pricing per 1M tokens (USD)
  @model_pricing %{
    "claude-3-opus-20240229" => %{input: 15.0, output: 75.0},
    "claude-3-sonnet-20240229" => %{input: 3.0, output: 15.0},
    "claude-3-haiku-20240307" => %{input: 0.25, output: 1.25}
  }

  @impl Prismatic.LLM.Provider
  def chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, opts),
         {:ok, response} <- make_request("/v1/messages", request_body, config) do
      parse_chat_response(response, opts)
    end
  end

  @impl Prismatic.LLM.Provider
  def stream_chat(messages, config, opts \\ []) do
    with :ok <- validate_config(config),
         {:ok, request_body} <- build_request_body(messages, Keyword.put(opts, :stream, true)) do
      stream_ref = Provider.create_stream_ref()

      Task.start(fn ->
        stream_request(stream_ref, "/v1/messages", request_body, config, opts)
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
  def model_info(_config) do
    # Anthropic doesn't have a models endpoint, return static info
    models = [
      %{
        id: "claude-3-opus-20240229",
        name: "Claude 3 Opus",
        context_length: 200_000,
        pricing: Map.get(@model_pricing, "claude-3-opus-20240229"),
        capabilities: [:chat, :streaming, :tools, :vision, :artifacts]
      },
      %{
        id: "claude-3-sonnet-20240229",
        name: "Claude 3 Sonnet",
        context_length: 200_000,
        pricing: Map.get(@model_pricing, "claude-3-sonnet-20240229"),
        capabilities: [:chat, :streaming, :tools, :vision]
      },
      %{
        id: "claude-3-haiku-20240307",
        name: "Claude 3 Haiku",
        context_length: 200_000,
        pricing: Map.get(@model_pricing, "claude-3-haiku-20240307"),
        capabilities: [:chat, :streaming, :tools, :vision]
      }
    ]

    {:ok, %{models: models}}
  end

  @impl Prismatic.LLM.Provider
  def health_check(config) do
    start_time = System.monotonic_time(:millisecond)

    # Test with minimal request
    test_messages = [%{role: :user, content: "Hi"}]

    case chat(test_messages, config, model: "claude-3-haiku-20240307", max_tokens: 1) do
      {:ok, _response} ->
        latency = System.monotonic_time(:millisecond) - start_time

        {:ok, %{
          status: :healthy,
          latency_ms: latency,
          provider: "anthropic",
          capabilities: [:chat, :streaming, :tools, :vision]
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Prismatic.LLM.Provider
  def calculate_cost(model, input_tokens, output_tokens, _config) do
    case Map.get(@model_pricing, model) do
      nil ->
        {:error, :model_not_found}

      pricing ->
        # Anthropic pricing is per 1M tokens
        input_cost = (input_tokens / 1_000_000) * pricing.input
        output_cost = (output_tokens / 1_000_000) * pricing.output
        total_cost = input_cost + output_cost

        {:ok, %{
          input_cost: input_cost,
          output_cost: output_cost,
          total_cost: total_cost,
          currency: "USD",
          model: model,
          input_tokens: input_tokens,
          output_tokens: output_tokens
        }}
    end
  end

  # Private functions

  defp validate_config(config) do
    Provider.validate_config(config, [:api_key])
  end

  defp build_request_body(messages, opts) do
    # Convert to Anthropic format - separate system message
    {system_message, conversation_messages} = extract_system_message(messages)

    body = %{
      model: Keyword.get(opts, :model, @default_model),
      max_tokens: Keyword.get(opts, :max_tokens, @default_max_tokens),
      messages: Enum.map(conversation_messages, &convert_message/1)
    }

    body = case system_message do
      nil -> body
      system -> Map.put(body, :system, system)
    end

    body = case Keyword.get(opts, :temperature) do
      nil -> body
      temp -> Map.put(body, :temperature, temp)
    end

    body = if Keyword.get(opts, :stream, false) do
      Map.put(body, :stream, true)
    else
      body
    end

    body = case Keyword.get(opts, :tools) do
      nil -> body
      tools -> Map.put(body, :tools, convert_tools(tools))
    end

    {:ok, body}
  end

  defp extract_system_message(messages) do
    case Enum.find(messages, &(&1.role == :system)) do
      nil ->
        {nil, messages}

      system_msg ->
        {system_msg.content, Enum.reject(messages, &(&1.role == :system))}
    end
  end

  defp convert_message(%Message{} = message) do
    %{
      role: convert_role(message.role),
      content: message.content
    }
    |> maybe_add_tool_results(message.tool_calls)
  end

  defp convert_message(message) when is_map(message) do
    %{
      role: convert_role(message.role),
      content: message.content
    }
  end

  defp convert_role(:user), do: "user"
  defp convert_role(:assistant), do: "assistant"
  defp convert_role(:tool), do: "tool"
  defp convert_role(role) when is_binary(role), do: role

  defp maybe_add_tool_results(message, []), do: message
  defp maybe_add_tool_results(message, tool_calls) do
    # Convert tool calls to Anthropic format
    Map.put(message, :tool_use, tool_calls)
  end

  defp convert_tools(tools) do
    Enum.map(tools, fn tool ->
      %{
        name: tool["function"]["name"],
        description: tool["function"]["description"],
        input_schema: tool["function"]["parameters"]
      }
    end)
  end

  defp make_request(endpoint, body, config, attempt \\ 1) do
    url = build_url(config, endpoint)
    headers = build_headers(config)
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
    max_attempts = Map.get(config, :retry_attempts, 3)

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
    max_attempts = Map.get(config, :retry_attempts, 3)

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
    headers = build_headers(config)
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
        {new_buffer, events} = parse_stream_events(buffer <> chunk)

        Enum.each(events, fn event_data ->
          case parse_stream_event(event_data) do
            {:ok, %{type: :content_block_delta, text: text}} ->
              send_stream_chunk(stream_ref, text)
              updated_accumulated = append_content(accumulated, text)
              stream_loop(stream_ref, async_ref, new_buffer, updated_accumulated)

            {:ok, %{type: :message_stop, usage: usage}} ->
              final_response = build_final_response(accumulated, usage)
              send_stream_done(stream_ref, final_response)

            {:ok, %{type: :message_delta, usage: usage}} ->
              updated_accumulated = Map.put(accumulated, :usage, usage)
              stream_loop(stream_ref, async_ref, new_buffer, updated_accumulated)

            {:ok, _event} ->
              # Handle other event types (content_block_start, etc.)
              stream_loop(stream_ref, async_ref, new_buffer, accumulated)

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
      Map.get(config, :timeout, 30_000) ->
        send_stream_error(stream_ref, :timeout)
    end
  end

  defp parse_stream_events(data) do
    lines = String.split(data, "\n")
    {buffer, complete_lines} = List.pop_at(lines, -1)

    events =
      complete_lines
      |> Enum.filter(&String.starts_with?(&1, "data: "))
      |> Enum.map(&String.trim_leading(&1, "data: "))
      |> Enum.reject(&(&1 == "" or &1 == "[DONE]"))

    {buffer || "", events}
  end

  defp parse_stream_event(event_data) do
    case Jason.decode(event_data) do
      {:ok, %{"type" => "content_block_delta", "delta" => %{"text" => text}}} ->
        {:ok, %{type: :content_block_delta, text: text}}

      {:ok, %{"type" => "message_stop"}} ->
        {:ok, %{type: :message_stop}}

      {:ok, %{"type" => "message_delta", "usage" => usage}} ->
        {:ok, %{type: :message_delta, usage: usage}}

      {:ok, %{"type" => type}} ->
        {:ok, %{type: String.to_atom(type)}}

      _ ->
        {:error, :invalid_event}
    end
  end

  defp append_content(accumulated, text) do
    current_content = Map.get(accumulated, :content, "")
    Map.put(accumulated, :content, current_content <> text)
  end

  defp build_final_response(accumulated, usage \\ nil) do
    %ProviderResponse{
      content: Map.get(accumulated, :content, ""),
      usage: usage || Map.get(accumulated, :usage, %{}),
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

  defp build_headers(config) do
    [
      {"x-api-key", config.api_key},
      {"Content-Type", "application/json"},
      {"anthropic-version", Map.get(config, :anthropic_version, @default_api_version)},
      {"User-Agent", "Prismatic-LLM/1.0"}
    ]
  end

  defp build_options(config) do
    [
      timeout: Map.get(config, :timeout, 30_000),
      recv_timeout: Map.get(config, :timeout, 30_000)
    ]
  end

  defp build_stream_options(config) do
    [
      stream_to: self(),
      async: :once,
      timeout: Map.get(config, :timeout, 30_000),
      recv_timeout: Map.get(config, :timeout, 30_000)
    ]
  end

  defp parse_chat_response({:ok, response_data}, _opts) do
    case response_data do
      %{"content" => [%{"text" => text} | _], "usage" => usage, "model" => model} ->
        {:ok, %ProviderResponse{
          content: text,
          usage: usage,
          model: model,
          tool_calls: []
        }}

      %{"content" => content, "usage" => usage, "model" => model} when is_list(content) ->
        # Handle mixed content (text + tool use)
        text_content = extract_text_content(content)
        tool_calls = extract_tool_calls(content)

        {:ok, %ProviderResponse{
          content: text_content,
          usage: usage,
          model: model,
          tool_calls: tool_calls
        }}

      _ ->
        {:error, :invalid_response}
    end
  end

  defp parse_chat_response({:error, error}, _opts) do
    {:error, error}
  end

  defp extract_text_content(content) do
    content
    |> Enum.filter(&(Map.get(&1, "type") == "text"))
    |> Enum.map(&Map.get(&1, "text", ""))
    |> Enum.join("")
  end

  defp extract_tool_calls(content) do
    content
    |> Enum.filter(&(Map.get(&1, "type") == "tool_use"))
    |> Enum.map(fn tool_use ->
      %{
        id: Map.get(tool_use, "id"),
        type: "function",
        function: %{
          name: Map.get(tool_use, "name"),
          arguments: Jason.encode!(Map.get(tool_use, "input", %{}))
        }
      }
    end)
  end

  defp stream_process_name(stream_ref) do
    :"anthropic_stream_#{:erlang.ref_to_list(stream_ref)}"
  end
end
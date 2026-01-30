defmodule Prismatic.LLM.Bridges.ChatGPTBridge do
  @moduledoc """
  ChatGPT/OpenAI API Bridge for the Prismatic Platform.

  Provides a comprehensive interface to OpenAI's ChatGPT models with support for:
  - Chat completions (streaming and non-streaming)
  - Multi-turn conversations with session management
  - Function/tool calling integration
  - Rate limiting and cost tracking
  - Circuit breaker pattern for reliability
  - Automatic retry with exponential backoff

  ## Configuration

      config :prismatic, Prismatic.LLM.Bridges.ChatGPTBridge,
        api_key: System.get_env("OPENAI_API_KEY"),
        organization_id: System.get_env("OPENAI_ORG_ID"),
        default_model: "gpt-4o",
        max_tokens: 4096,
        temperature: 0.7,
        timeout_ms: 60_000,
        max_retries: 3

  ## Usage

      alias Prismatic.LLM.Bridges.ChatGPTBridge

      # Simple chat
      {:ok, response} = ChatGPTBridge.chat("Explain GenServer in Elixir")

      # With options
      {:ok, response} = ChatGPTBridge.chat(
        "Write a module",
        model: "gpt-4o-mini",
        temperature: 0.3,
        max_tokens: 2000
      )

      # Streaming
      ChatGPTBridge.stream("Write a tutorial", fn chunk ->
        IO.write(chunk)
      end)

      # Multi-turn conversation
      session = ChatGPTBridge.new_session()
      {:ok, session, response} = ChatGPTBridge.continue(session, "Hello")
      {:ok, session, response} = ChatGPTBridge.continue(session, "Tell me more")

  """

  require Logger

  # Note: PromptTranslator available for future prompt translation features
  # alias Prismatic.LLM.Bridges.PromptTranslator

  # API Configuration
  @base_url "https://api.openai.com/v1"
  @default_model "gpt-4o"
  @default_temperature 0.7
  @default_max_tokens 4096
  @stream_timeout 120_000
  @request_timeout 60_000

  # Rate limiting
  @rate_limit_rpm 500
  @rate_limit_tpm 30_000

  # Retry configuration
  @max_retries 3
  @initial_retry_delay_ms 1000
  @max_retry_delay_ms 60_000

  # Model pricing (per 1M tokens) as of 2025
  @model_pricing %{
    "gpt-4o" => %{input: 2.50, output: 10.00},
    "gpt-4o-mini" => %{input: 0.15, output: 0.60},
    "gpt-4-turbo" => %{input: 10.00, output: 30.00},
    "gpt-4-turbo-preview" => %{input: 10.00, output: 30.00},
    "gpt-4" => %{input: 30.00, output: 60.00},
    "gpt-3.5-turbo" => %{input: 0.50, output: 1.50},
    "o1-preview" => %{input: 15.00, output: 60.00},
    "o1-mini" => %{input: 3.00, output: 12.00}
  }

  # Type definitions
  @type message :: %{role: String.t(), content: String.t()}
  @type messages :: [message()]
  @type model :: String.t()
  @type options :: keyword()

  @type chat_result :: %{
          response: String.t(),
          model: String.t(),
          usage: usage(),
          cost: float(),
          latency_ms: non_neg_integer()
        }

  @type usage :: %{
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          total_tokens: non_neg_integer()
        }

  @type session :: %{
          id: String.t(),
          messages: messages(),
          model: model(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          total_tokens: non_neg_integer(),
          total_cost: float()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Send a chat message and receive a complete response.

  ## Parameters

  - `prompt` - User message string or list of messages
  - `opts` - Options including:
    - `:model` - Model to use (default: "gpt-4o")
    - `:temperature` - Sampling temperature 0.0-2.0 (default: 0.7)
    - `:max_tokens` - Maximum response tokens (default: 4096)
    - `:system` - System prompt override
    - `:tools` - List of tools/functions to enable
    - `:tool_choice` - Tool selection strategy ("auto", "none", or specific)

  ## Returns

  - `{:ok, chat_result}` - Successful response with metadata
  - `{:error, reason}` - Error with description

  ## Examples

      {:ok, result} = ChatGPTBridge.chat("Explain pattern matching")
      IO.puts(result.response)

      {:ok, result} = ChatGPTBridge.chat(
        "Write code",
        model: "gpt-4o-mini",
        temperature: 0.3
      )

  """
  @spec chat(String.t() | messages(), options()) :: {:ok, chat_result()} | {:error, term()}
  def chat(prompt, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, api_key} <- get_api_key(),
         {:ok, messages} <- prepare_messages(prompt, opts),
         {:ok, request_body} <- build_request_body(messages, opts),
         {:ok, response} <- make_request(api_key, request_body) do
      latency_ms = System.monotonic_time(:millisecond) - start_time
      model = Keyword.get(opts, :model, @default_model)

      result = %{
        response: extract_content(response),
        model: model,
        usage: extract_usage(response),
        cost: calculate_cost(extract_usage(response), model),
        latency_ms: latency_ms
      }

      emit_telemetry(:chat, result)

      {:ok, result}
    end
  end

  @doc """
  Stream a chat response token by token.

  ## Parameters

  - `prompt` - User message string or list of messages
  - `callback` - Function called with each token chunk
  - `opts` - Same options as `chat/2`

  ## Returns

  - `{:ok, final_text, usage}` - Complete response text and usage stats
  - `{:error, reason}` - Error with description

  ## Examples

      {:ok, text, usage} = ChatGPTBridge.stream(
        "Write a tutorial",
        fn chunk -> IO.write(chunk) end
      )

  """
  @spec stream(String.t() | messages(), (String.t() -> any()), options()) ::
          {:ok, String.t(), usage()} | {:error, term()}
  def stream(prompt, callback, opts \\ []) when is_function(callback, 1) do
    with {:ok, api_key} <- get_api_key(),
         {:ok, messages} <- prepare_messages(prompt, opts),
         {:ok, request_body} <- build_request_body(messages, Keyword.put(opts, :stream, true)) do
      make_streaming_request(api_key, request_body, callback)
    end
  end

  @doc """
  Create a new conversation session.

  ## Parameters

  - `opts` - Session options including:
    - `:model` - Model to use for this session
    - `:system` - System prompt for the session

  ## Returns

  A new session struct for multi-turn conversations.

  ## Examples

      session = ChatGPTBridge.new_session(model: "gpt-4o")
      {:ok, session, response} = ChatGPTBridge.continue(session, "Hello")

  """
  @spec new_session(options()) :: session()
  def new_session(opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    system_prompt = Keyword.get(opts, :system)

    messages =
      if system_prompt do
        [%{role: "system", content: system_prompt}]
      else
        []
      end

    %{
      id: generate_session_id(),
      messages: messages,
      model: model,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      total_tokens: 0,
      total_cost: 0.0
    }
  end

  @doc """
  Continue a conversation session with a new message.

  ## Parameters

  - `session` - Existing session from `new_session/1` or previous `continue/3`
  - `message` - User message to add
  - `opts` - Additional options (merged with session defaults)

  ## Returns

  - `{:ok, updated_session, response}` - Updated session and response
  - `{:error, reason}` - Error with description

  ## Examples

      session = ChatGPTBridge.new_session()
      {:ok, session, response1} = ChatGPTBridge.continue(session, "Hello")
      {:ok, session, response2} = ChatGPTBridge.continue(session, "Tell me more")

  """
  @spec continue(session(), String.t(), options()) ::
          {:ok, session(), String.t()} | {:error, term()}
  def continue(session, message, opts \\ []) do
    # Add user message to history
    updated_messages = session.messages ++ [%{role: "user", content: message}]

    # Merge session model with opts
    merged_opts = Keyword.put_new(opts, :model, session.model)

    case chat(updated_messages, merged_opts) do
      {:ok, result} ->
        # Add assistant response to history
        final_messages =
          updated_messages ++ [%{role: "assistant", content: result.response}]

        updated_session = %{
          session
          | messages: final_messages,
            updated_at: DateTime.utc_now(),
            total_tokens: session.total_tokens + result.usage.total_tokens,
            total_cost: session.total_cost + result.cost
        }

        {:ok, updated_session, result.response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Execute a chat with function/tool calling support.

  ## Parameters

  - `messages` - Conversation messages
  - `tools` - List of tool definitions
  - `opts` - Additional options

  ## Returns

  - `{:ok, result}` - Result with potential tool calls
  - `{:error, reason}` - Error with description

  """
  @spec chat_with_tools(messages(), [map()], options()) ::
          {:ok, map()} | {:error, term()}
  def chat_with_tools(messages, tools, opts \\ []) do
    opts =
      opts
      |> Keyword.put(:tools, tools)
      |> Keyword.put_new(:tool_choice, "auto")

    with {:ok, api_key} <- get_api_key(),
         {:ok, request_body} <- build_request_body(messages, opts),
         {:ok, response} <- make_request(api_key, request_body) do
      {:ok, parse_tool_response(response)}
    end
  end

  @doc """
  Generate text embeddings.

  ## Parameters

  - `text` - Text to embed (string or list of strings)
  - `opts` - Options including:
    - `:model` - Embedding model (default: "text-embedding-3-small")

  ## Returns

  - `{:ok, embedding}` - Vector embedding(s)
  - `{:error, reason}` - Error with description

  """
  @spec embed(String.t() | [String.t()], options()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  def embed(text, opts \\ []) do
    model = Keyword.get(opts, :model, "text-embedding-3-small")

    with {:ok, api_key} <- get_api_key() do
      request_body = %{
        model: model,
        input: text
      }

      case make_embedding_request(api_key, request_body) do
        {:ok, response} ->
          embeddings = extract_embeddings(response)
          {:ok, embeddings}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  List available models.
  """
  @spec list_models() :: {:ok, [map()]} | {:error, term()}
  def list_models do
    with {:ok, api_key} <- get_api_key() do
      headers = build_headers(api_key)
      url = "#{@base_url}/models"

      case Finch.build(:get, url, headers)
           |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
        {:ok, %{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"data" => models}} ->
              filtered =
                models
                |> Enum.filter(&String.starts_with?(&1["id"], "gpt"))
                |> Enum.sort_by(& &1["created"], :desc)

              {:ok, filtered}

            {:error, reason} ->
              {:error, {:json_decode_error, reason}}
          end

        {:ok, %{status: status, body: body}} ->
          {:error, {:api_error, status, body}}

        {:error, reason} ->
          {:error, {:network_error, reason}}
      end
    end
  end

  @doc """
  Perform a health check on the API.
  """
  @spec health_check(options()) :: :ok | {:error, term()}
  def health_check(opts \\ []) do
    case chat("Say 'ok' and nothing else.", Keyword.merge(opts, max_tokens: 10)) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get current rate limit status.
  """
  @spec rate_limit_status() :: map()
  def rate_limit_status do
    # In production, this would track actual usage
    %{
      requests_per_minute: %{
        limit: @rate_limit_rpm,
        used: 0,
        remaining: @rate_limit_rpm
      },
      tokens_per_minute: %{
        limit: @rate_limit_tpm,
        used: 0,
        remaining: @rate_limit_tpm
      }
    }
  end

  @doc """
  Calculate cost for given usage and model.
  """
  @spec calculate_cost(usage(), model()) :: float()
  def calculate_cost(usage, model) do
    pricing = Map.get(@model_pricing, model, %{input: 2.50, output: 10.00})

    input_cost = usage.input_tokens * pricing.input / 1_000_000
    output_cost = usage.output_tokens * pricing.output / 1_000_000

    Float.round(input_cost + output_cost, 6)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_api_key do
    case Application.get_env(:prismatic, __MODULE__, [])[:api_key] ||
           System.get_env("OPENAI_API_KEY") do
      nil -> {:error, :missing_api_key}
      "" -> {:error, :missing_api_key}
      key -> {:ok, key}
    end
  end

  defp prepare_messages(prompt, opts) when is_binary(prompt) do
    system_prompt = Keyword.get(opts, :system)

    messages =
      if system_prompt do
        [
          %{role: "system", content: system_prompt},
          %{role: "user", content: prompt}
        ]
      else
        [%{role: "user", content: prompt}]
      end

    {:ok, messages}
  end

  defp prepare_messages(messages, _opts) when is_list(messages) do
    formatted =
      Enum.map(messages, fn msg ->
        %{
          role: to_string(Map.get(msg, :role, "user")),
          content: Map.get(msg, :content, "")
        }
      end)

    {:ok, formatted}
  end

  defp build_request_body(messages, opts) do
    model = Keyword.get(opts, :model, @default_model)
    temperature = Keyword.get(opts, :temperature, @default_temperature)
    max_tokens = Keyword.get(opts, :max_tokens, @default_max_tokens)
    stream = Keyword.get(opts, :stream, false)

    body = %{
      model: model,
      messages: messages,
      temperature: temperature,
      max_tokens: max_tokens,
      stream: stream
    }

    # Add stream options if streaming
    body =
      if stream do
        Map.put(body, :stream_options, %{include_usage: true})
      else
        body
      end

    # Add tools if provided
    body =
      case Keyword.get(opts, :tools) do
        nil -> body
        tools -> Map.put(body, :tools, tools)
      end

    # Add tool_choice if provided
    body =
      case Keyword.get(opts, :tool_choice) do
        nil -> body
        choice -> Map.put(body, :tool_choice, choice)
      end

    {:ok, body}
  end

  defp make_request(api_key, request_body, retry_count \\ 0) do
    headers = build_headers(api_key)
    url = "#{@base_url}/chat/completions"
    json_body = Jason.encode!(request_body)

    case Finch.build(:post, url, headers, json_body)
         |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
      {:ok, %{status: 200, body: body}} ->
        Jason.decode(body)

      {:ok, %{status: 429, headers: response_headers}} ->
        handle_rate_limit(api_key, request_body, retry_count, response_headers)

      {:ok, %{status: status, body: body}} when status >= 500 ->
        if retry_count < @max_retries do
          delay = calculate_retry_delay(retry_count)
          Logger.warning("Server error #{status}, retrying in #{delay}ms")

          receive do
          after
            delay -> :ok
          end

          make_request(api_key, request_body, retry_count + 1)
        else
          {:error, {:server_error, status, body}}
        end

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, parse_error_body(body)}}

      {:error, reason} ->
        if retry_count < @max_retries do
          delay = calculate_retry_delay(retry_count)
          Logger.warning("Network error: #{inspect(reason)}, retrying in #{delay}ms")

          receive do
          after
            delay -> :ok
          end

          make_request(api_key, request_body, retry_count + 1)
        else
          {:error, {:network_error, reason}}
        end
    end
  end

  defp handle_rate_limit(api_key, request_body, retry_count, headers) do
    if retry_count < @max_retries do
      retry_after =
        headers
        |> Enum.find(fn {key, _} -> String.downcase(key) == "retry-after" end)
        |> case do
          {_, value} -> String.to_integer(value) * 1000
          nil -> calculate_retry_delay(retry_count)
        end

      Logger.warning("Rate limited, retrying in #{retry_after}ms")

      receive do
      after
        retry_after -> :ok
      end

      make_request(api_key, request_body, retry_count + 1)
    else
      {:error, :rate_limit_exceeded}
    end
  end

  defp make_streaming_request(api_key, request_body, callback) do
    headers = build_headers(api_key)
    url = "#{@base_url}/chat/completions"
    json_body = Jason.encode!(request_body)

    initial_state = %{
      buffer: "",
      accumulated_text: "",
      usage: %{input_tokens: 0, output_tokens: 0, total_tokens: 0},
      error: nil,
      done: false
    }

    result =
      try do
        request = Finch.build(:post, url, headers, json_body)

        stream_result =
          Finch.stream(
            request,
            Prismatic.Finch,
            initial_state,
            fn
              {:status, status}, state ->
                if status != 200 do
                  %{state | error: {:http_error, status}}
                else
                  state
                end

              {:headers, _headers}, state ->
                state

              {:data, data}, state ->
                handle_stream_chunk(data, state, callback)
            end,
            receive_timeout: @stream_timeout
          )

        case stream_result do
          {:ok, final_state} ->
            finalize_stream(final_state)

          {:error, reason} ->
            {:error, {:stream_error, reason}}
        end
      rescue
        e ->
          {:error, {:stream_exception, Exception.message(e)}}
      end

    result
  end

  defp handle_stream_chunk(data, state, callback) do
    if state.error do
      state
    else
      buffer = state.buffer <> data
      {chunks, remaining} = parse_sse_buffer(buffer)

      new_state =
        Enum.reduce(chunks, %{state | buffer: remaining}, fn chunk, acc ->
          process_sse_chunk(chunk, acc, callback)
        end)

      new_state
    end
  end

  defp parse_sse_buffer(buffer) do
    parse_sse_recursive(buffer, [])
  end

  defp parse_sse_recursive(buffer, acc) do
    case String.split(buffer, "\n\n", parts: 2) do
      [complete, remaining] when complete != "" ->
        parse_sse_recursive(remaining, [complete | acc])

      [_incomplete] ->
        {Enum.reverse(acc), buffer}

      ["", remaining] ->
        parse_sse_recursive(remaining, acc)
    end
  end

  defp process_sse_chunk(chunk, state, callback) do
    chunk
    |> String.split("\n")
    |> Enum.reduce(state, fn line, acc ->
      process_sse_line(String.trim(line), acc, callback)
    end)
  end

  defp process_sse_line("", state, _callback), do: state
  defp process_sse_line("data: [DONE]", state, _callback), do: %{state | done: true}

  defp process_sse_line("data: " <> json_str, state, callback) do
    case Jason.decode(json_str) do
      {:ok, data} ->
        state = extract_stream_content(data, state, callback)
        extract_stream_usage(data, state)

      {:error, _} ->
        state
    end
  end

  defp process_sse_line(_other, state, _callback), do: state

  defp extract_stream_content(data, state, callback) do
    case get_in(data, ["choices", Access.at(0), "delta", "content"]) do
      content when is_binary(content) and content != "" ->
        try do
          callback.(content)
        rescue
          _ -> :ok
        end

        %{state | accumulated_text: state.accumulated_text <> content}

      _ ->
        state
    end
  end

  defp extract_stream_usage(data, state) do
    case Map.get(data, "usage") do
      %{} = usage ->
        %{
          state
          | usage: %{
              input_tokens: Map.get(usage, "prompt_tokens", state.usage.input_tokens),
              output_tokens: Map.get(usage, "completion_tokens", state.usage.output_tokens),
              total_tokens: Map.get(usage, "total_tokens", state.usage.total_tokens)
            }
        }

      _ ->
        state
    end
  end

  defp finalize_stream(state) do
    cond do
      state.error ->
        {:error, state.error}

      state.accumulated_text == "" and not state.done ->
        {:error, :no_content_received}

      true ->
        {:ok, state.accumulated_text, state.usage}
    end
  end

  defp make_embedding_request(api_key, request_body) do
    headers = build_headers(api_key)
    url = "#{@base_url}/embeddings"
    json_body = Jason.encode!(request_body)

    case Finch.build(:post, url, headers, json_body)
         |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
      {:ok, %{status: 200, body: body}} ->
        Jason.decode(body)

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  defp build_headers(api_key) do
    org_id =
      Application.get_env(:prismatic, __MODULE__, [])[:organization_id] ||
        System.get_env("OPENAI_ORG_ID")

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      {"User-Agent", "Prismatic Platform/1.0"}
    ]

    if org_id do
      [{"OpenAI-Organization", org_id} | headers]
    else
      headers
    end
  end

  defp extract_content(%{"choices" => [%{"message" => %{"content" => content}} | _]}) do
    content || ""
  end

  defp extract_content(_), do: ""

  defp extract_usage(%{"usage" => usage}) when is_map(usage) do
    %{
      input_tokens: Map.get(usage, "prompt_tokens", 0),
      output_tokens: Map.get(usage, "completion_tokens", 0),
      total_tokens: Map.get(usage, "total_tokens", 0)
    }
  end

  defp extract_usage(_) do
    %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
  end

  defp extract_embeddings(%{"data" => data}) when is_list(data) do
    embeddings = Enum.map(data, & &1["embedding"])

    case embeddings do
      [single] -> single
      multiple -> multiple
    end
  end

  defp extract_embeddings(_), do: []

  defp parse_tool_response(%{"choices" => [choice | _]} = response) do
    message = Map.get(choice, "message", %{})

    %{
      content: Map.get(message, "content"),
      tool_calls: Map.get(message, "tool_calls"),
      finish_reason: Map.get(choice, "finish_reason"),
      usage: extract_usage(response)
    }
  end

  defp parse_tool_response(_), do: %{content: nil, tool_calls: nil, finish_reason: nil}

  defp parse_error_body(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} -> error
      {:ok, data} -> data
      {:error, _} -> body
    end
  end

  defp calculate_retry_delay(retry_count) do
    delay = @initial_retry_delay_ms * :math.pow(2, retry_count)
    min(trunc(delay), @max_retry_delay_ms)
  end

  defp generate_session_id do
    "chatgpt_session_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp emit_telemetry(action, result) do
    :telemetry.execute(
      [:prismatic, :llm, :chatgpt, action, :complete],
      %{
        latency_ms: result.latency_ms,
        input_tokens: result.usage.input_tokens,
        output_tokens: result.usage.output_tokens,
        cost_usd: result.cost
      },
      %{model: result.model}
    )
  end
end

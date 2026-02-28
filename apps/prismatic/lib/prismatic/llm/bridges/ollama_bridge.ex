defmodule Prismatic.LLM.Bridges.OllamaBridge do
  @moduledoc """
  Ollama Local LLM Bridge for the Prismatic Platform.

  Provides a comprehensive interface to local Ollama models with support for:
  - Chat completions (streaming and non-streaming)
  - Multi-turn conversations with session management
  - Generate endpoint for non-chat models
  - Zero cost (local inference)
  - No rate limiting required

  ## Configuration

      config :prismatic, Prismatic.LLM.Bridges.OllamaBridge,
        base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
        default_model: "qwen2.5:7b-instruct",
        timeout_ms: 120_000

  ## Usage

      alias Prismatic.LLM.Bridges.OllamaBridge

      # Simple chat
      {:ok, response} = OllamaBridge.chat("Explain GenServer in Elixir")

      # With model selection
      {:ok, response} = OllamaBridge.chat(
        "Write a module",
        model: "llama3.1:8b"
      )

      # Streaming
      OllamaBridge.stream("Write a tutorial", fn chunk ->
        IO.write(chunk)
      end)

      # Multi-turn conversation
      session = OllamaBridge.new_session()
      {:ok, session, response} = OllamaBridge.continue(session, "Hello")

      # List available models
      {:ok, models} = OllamaBridge.list_models()

  """

  require Logger

  @base_url "http://localhost:11434"
  @default_model "qwen2.5:7b-instruct"
  @default_temperature 0.7
  @request_timeout 120_000
  @stream_timeout 300_000

  # Chat-capable models (use /api/chat endpoint)
  @chat_models ~w(qwen2.5 qwen2.5-coder mistral llama3 llama3.1 gemma gemma2 phi phi3 codellama deepseek-v3)

  # Type definitions
  @type message :: %{role: String.t(), content: String.t()}
  @type messages :: [message()]
  @type model :: String.t()
  @type options :: keyword()

  @type chat_result :: %{
          response: String.t(),
          model: String.t(),
          eval_count: non_neg_integer(),
          eval_duration: non_neg_integer(),
          latency_ms: non_neg_integer()
        }

  @type session :: %{
          id: String.t(),
          messages: messages(),
          model: model(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Send a chat message and receive a complete response.

  ## Parameters

  - `prompt` - User message string or list of messages
  - `opts` - Options including:
    - `:model` - Model to use (default: "qwen2.5:7b-instruct")
    - `:temperature` - Sampling temperature (default: 0.7)
    - `:system` - System prompt override

  ## Returns

  - `{:ok, chat_result}` - Successful response with metadata
  - `{:error, reason}` - Error with description

  ## Examples

      {:ok, result} = OllamaBridge.chat("Explain pattern matching")
      IO.puts(result.response)

  """
  @spec chat(String.t() | messages(), options()) :: {:ok, chat_result()} | {:error, term()}
  def chat(prompt, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    model = Keyword.get(opts, :model, @default_model)

    result =
      if supports_chat?(model) do
        chat_endpoint(prompt, opts)
      else
        generate_endpoint(prompt, opts)
      end

    case result do
      {:ok, response_data} ->
        latency_ms = System.monotonic_time(:millisecond) - start_time

        chat_result = %{
          response: extract_content(response_data),
          model: model,
          eval_count: Map.get(response_data, "eval_count", 0),
          eval_duration: Map.get(response_data, "eval_duration", 0),
          latency_ms: latency_ms
        }

        {:ok, chat_result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Stream a chat response token by token.

  ## Parameters

  - `prompt` - User message string or list of messages
  - `callback` - Function called with each token chunk
  - `opts` - Same options as `chat/2`

  ## Returns

  - `{:ok, final_text}` - Complete response text
  - `{:error, reason}` - Error with description

  """
  @spec stream(String.t() | messages(), (String.t() -> any()), options()) ::
          {:ok, String.t()} | {:error, term()}
  def stream(prompt, callback, opts \\ []) when is_function(callback, 1) do
    model = Keyword.get(opts, :model, @default_model)

    if supports_chat?(model) do
      stream_chat_endpoint(prompt, callback, opts)
    else
      stream_generate_endpoint(prompt, callback, opts)
    end
  end

  @doc """
  Create a new conversation session.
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
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Continue a conversation session with a new message.
  """
  @spec continue(session(), String.t(), options()) ::
          {:ok, session(), String.t()} | {:error, term()}
  def continue(session, message, opts \\ []) do
    updated_messages = session.messages ++ [%{role: "user", content: message}]
    merged_opts = Keyword.put_new(opts, :model, session.model)

    case chat(updated_messages, merged_opts) do
      {:ok, result} ->
        final_messages =
          updated_messages ++ [%{role: "assistant", content: result.response}]

        updated_session = %{
          session
          | messages: final_messages,
            updated_at: DateTime.utc_now()
        }

        {:ok, updated_session, result.response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List available models from Ollama.
  """
  @spec list_models() :: {:ok, [map()]} | {:error, term()}
  def list_models do
    url = "#{get_base_url()}/api/tags"

    case Finch.build(:get, url)
         |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"models" => models}} ->
            {:ok, models}

          {:error, reason} ->
            {:error, {:json_decode_error, reason}}
        end

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  @doc """
  Health check - verify Ollama is running.
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    url = "#{get_base_url()}/api/tags"

    case Finch.build(:get, url)
         |> Finch.request(Prismatic.Finch, receive_timeout: 5_000) do
      {:ok, %{status: 200}} -> :ok
      {:ok, %{status: status}} -> {:error, {:unexpected_status, status}}
      {:error, reason} -> {:error, {:connection_error, reason}}
    end
  end

  @doc """
  Pull a model from Ollama registry.
  """
  @spec pull_model(String.t()) :: {:ok, String.t()} | {:error, term()}
  def pull_model(model_name) do
    url = "#{get_base_url()}/api/pull"
    body = Jason.encode!(%{name: model_name, stream: false})

    case Finch.build(:post, url, [{"Content-Type", "application/json"}], body)
         |> Finch.request(Prismatic.Finch, receive_timeout: 600_000) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: status, body: body}} ->
        {:error, {:pull_failed, status, body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  # ============================================================================
  # Private - Chat Endpoint (for chat-capable models)
  # ============================================================================

  defp chat_endpoint(prompt, opts) do
    url = "#{get_base_url()}/api/chat"
    model = Keyword.get(opts, :model, @default_model)
    temperature = Keyword.get(opts, :temperature, @default_temperature)

    messages = prepare_messages(prompt, opts)

    body =
      Jason.encode!(%{
        model: model,
        messages: messages,
        stream: false,
        options: %{temperature: temperature}
      })

    case Finch.build(:post, url, [{"Content-Type", "application/json"}], body)
         |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        Jason.decode(response_body)

      {:ok, %{status: status, body: error_body}} ->
        {:error, {:api_error, status, error_body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  defp stream_chat_endpoint(prompt, callback, opts) do
    url = "#{get_base_url()}/api/chat"
    model = Keyword.get(opts, :model, @default_model)
    temperature = Keyword.get(opts, :temperature, @default_temperature)

    messages = prepare_messages(prompt, opts)

    body =
      Jason.encode!(%{
        model: model,
        messages: messages,
        stream: true,
        options: %{temperature: temperature}
      })

    stream_request(url, body, callback, fn data ->
      get_in(data, ["message", "content"])
    end)
  end

  # ============================================================================
  # Private - Generate Endpoint (for non-chat models)
  # ============================================================================

  defp generate_endpoint(prompt, opts) do
    url = "#{get_base_url()}/api/generate"
    model = Keyword.get(opts, :model, @default_model)
    temperature = Keyword.get(opts, :temperature, @default_temperature)

    prompt_text = extract_prompt_text(prompt, opts)

    body =
      Jason.encode!(%{
        model: model,
        prompt: prompt_text,
        stream: false,
        options: %{temperature: temperature}
      })

    case Finch.build(:post, url, [{"Content-Type", "application/json"}], body)
         |> Finch.request(Prismatic.Finch, receive_timeout: @request_timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        Jason.decode(response_body)

      {:ok, %{status: status, body: error_body}} ->
        {:error, {:api_error, status, error_body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  defp stream_generate_endpoint(prompt, callback, opts) do
    url = "#{get_base_url()}/api/generate"
    model = Keyword.get(opts, :model, @default_model)
    temperature = Keyword.get(opts, :temperature, @default_temperature)

    prompt_text = extract_prompt_text(prompt, opts)

    body =
      Jason.encode!(%{
        model: model,
        prompt: prompt_text,
        stream: true,
        options: %{temperature: temperature}
      })

    stream_request(url, body, callback, fn data ->
      Map.get(data, "response")
    end)
  end

  # ============================================================================
  # Private - Streaming
  # ============================================================================

  defp stream_request(url, body, callback, content_extractor) do
    initial_state = %{
      buffer: "",
      accumulated_text: "",
      error: nil
    }

    result =
      try do
        request = Finch.build(:post, url, [{"Content-Type", "application/json"}], body)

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
                handle_stream_data(data, state, callback, content_extractor)
            end,
            receive_timeout: @stream_timeout
          )

        case stream_result do
          {:ok, final_state} ->
            if final_state.error do
              {:error, final_state.error}
            else
              {:ok, final_state.accumulated_text}
            end

          {:error, reason} ->
            {:error, {:stream_error, reason}}
        end
      rescue
        e ->
          {:error, {:stream_exception, Exception.message(e)}}
      end

    result
  end

  defp handle_stream_data(data, state, callback, content_extractor) do
    if state.error do
      state
    else
      # Ollama sends newline-delimited JSON
      lines = String.split(state.buffer <> data, "\n", trim: true)

      {complete_lines, incomplete} =
        if String.ends_with?(data, "\n") do
          {lines, ""}
        else
          case List.pop_at(lines, -1) do
            {nil, []} -> {[], ""}
            {last, rest} -> {rest, last}
          end
        end

      new_state =
        Enum.reduce(complete_lines, %{state | buffer: incomplete}, fn line, acc ->
          case Jason.decode(line) do
            {:ok, json_data} ->
              content = content_extractor.(json_data)

              if content && content != "" do
                try do
                  callback.(content)
                rescue
                  _ -> :ok
                end

                %{acc | accumulated_text: acc.accumulated_text <> content}
              else
                acc
              end

            {:error, _} ->
              acc
          end
        end)

      new_state
    end
  end

  # ============================================================================
  # Private - Helpers
  # ============================================================================

  defp get_base_url do
    Application.get_env(:prismatic, __MODULE__, [])[:base_url] ||
      System.get_env("OLLAMA_BASE_URL") ||
      @base_url
  end

  defp supports_chat?(model) do
    model_base = model |> String.split(":") |> List.first() |> String.downcase()
    Enum.any?(@chat_models, &String.contains?(model_base, &1))
  end

  defp prepare_messages(prompt, opts) when is_binary(prompt) do
    system_prompt = Keyword.get(opts, :system)

    if system_prompt do
      [
        %{role: "system", content: system_prompt},
        %{role: "user", content: prompt}
      ]
    else
      [%{role: "user", content: prompt}]
    end
  end

  defp prepare_messages(messages, _opts) when is_list(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(Map.get(msg, :role, "user")),
        content: Map.get(msg, :content, "")
      }
    end)
  end

  defp extract_prompt_text(prompt, opts) when is_binary(prompt) do
    system_prompt = Keyword.get(opts, :system)

    if system_prompt do
      "#{system_prompt}\n\nUser: #{prompt}\n\nAssistant:"
    else
      prompt
    end
  end

  defp extract_prompt_text(messages, _opts) when is_list(messages) do
    messages
    |> Enum.map(fn %{role: role, content: content} ->
      "#{String.capitalize(to_string(role))}: #{content}"
    end)
    |> Enum.join("\n\n")
    |> Kernel.<>("\n\nAssistant:")
  end

  defp extract_content(%{"message" => %{"content" => content}}), do: content
  defp extract_content(%{"response" => response}), do: response
  defp extract_content(_), do: ""

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end

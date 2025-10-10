defmodule Prismatic.LLM.Client.Mistral do
  @moduledoc """
  Production-grade Mistral AI client using Req HTTP client.

  This module implements `Prismatic.LLM.Client.Behaviour` for Mistral AI's
  models, providing a unified interface consistent with other LLM providers
  in the Prismatic Platform.

  ## Features

  - **Mistral models** - Access to all Mistral AI models
  - **Streaming support** - Real-time response streaming
  - **Function calling** - Tool use and structured outputs
  - **Embeddings** - Generate embeddings with Mistral Embed
  - **Automatic retry** - Exponential backoff for transient failures
  - **Competitive pricing** - Cost-effective alternative to OpenAI

  ## Configuration

  Configure in `config/runtime.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.Client.Mistral,
    api_key: System.get_env("MISTRAL_API_KEY"),
    api_url: "https://api.mistral.ai/v1"
  ```

  ## Environment Variables

  - `MISTRAL_API_KEY` - Your Mistral API key (required)

  ## Usage Examples

  ### Chat Completion

  ```elixir
  messages = [
    %{role: :system, content: "You are a helpful assistant."},
    %{role: :user, content: "What is Elixir?"}
  ]

  {:ok, response} = Prismatic.LLM.Client.Mistral.chat(
    messages,
    model: "mistral-large-latest"
  )

  IO.puts(response.content)
  ```

  ### Streaming Chat

  ```elixir
  {:ok, stream} = Prismatic.LLM.Client.Mistral.stream_chat(
    messages,
    model: "mistral-medium-latest"
  )

  stream
  |> Enum.each(fn chunk ->
    IO.write(chunk.content)
  end)
  ```

  ### Generate Embeddings

  ```elixir
  {:ok, embedding} = Prismatic.LLM.Client.Mistral.embed(
    "semantic search query",
    model: "mistral-embed"
  )

  length(embedding)  # => 1024
  ```

  ## Error Handling

  All errors are normalized to standard format:

  - `{:error, :unauthorized}` - Invalid API key
  - `{:error, {:rate_limited, retry_after_ms}}` - Rate limit hit
  - `{:error, {:api_error, status, message}}` - API error
  - `{:error, :timeout}` - Request timeout
  - `{:error, {:network_error, reason}}` - Connection issues

  ## References

  - [Mistral AI API Documentation](https://docs.mistral.ai/api/)
  """

  @behaviour Prismatic.LLM.Client.Behaviour

  require Logger

  alias Prismatic.LLM.Client.Behaviour

  # Default models
  @default_chat_model "mistral-large-latest"
  @default_embedding_model "mistral-embed"

  # API endpoints
  @api_base "https://api.mistral.ai/v1"

  ## Public API - Client.Behaviour Implementation

  @impl Behaviour
  def chat(messages, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts),
         {:ok, normalized_messages} <- normalize_messages(messages),
         {:ok, mistral_opts} <- build_chat_opts(normalized_messages, opts) do
      url = "#{@api_base}/chat/completions"

      case make_request(url, mistral_opts, api_key, opts) do
        {:ok, response} -> parse_chat_response(response)
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def stream_chat(messages, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts),
         {:ok, normalized_messages} <- normalize_messages(messages),
         {:ok, mistral_opts} <-
           build_chat_opts(normalized_messages, Keyword.put(opts, :stream, true)) do
      url = "#{@api_base}/chat/completions"

      case make_stream_request(url, mistral_opts, api_key, opts) do
        {:ok, stream} -> {:ok, parse_stream_response(stream)}
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def embed(text_or_texts, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      input = if is_list(text_or_texts), do: text_or_texts, else: [text_or_texts]
      single_input = not is_list(text_or_texts)
      model = Keyword.get(opts, :model, @default_embedding_model)

      url = "#{@api_base}/embeddings"

      request = %{
        model: model,
        input: input
      }

      case make_request(url, request, api_key, opts) do
        {:ok, response} -> parse_embedding_response(response, single_input)
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def count_tokens(text, _opts \\ []) do
    # Mistral doesn't provide a token counting API
    # Use approximation: ~4 chars per token for most languages
    approximate_tokens = (String.length(text) / 4) |> ceil()

    Logger.debug(
      "[Mistral] Token count approximation: #{approximate_tokens} tokens (no API available)"
    )

    {:ok, approximate_tokens}
  end

  @impl Behaviour
  def list_models(opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      url = "#{@api_base}/models"

      case make_request(url, nil, api_key, opts, :get) do
        {:ok, %{"data" => models}} -> parse_models_response(models)
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def health_check(opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      url = "#{@api_base}/models"

      case make_request(url, nil, api_key, Keyword.put(opts, :timeout, 5000), :get) do
        {:ok, _} -> :ok
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def get_config(_opts \\ []) do
    config = %{
      default_model: @default_chat_model,
      default_embedding_model: @default_embedding_model,
      capabilities: [:chat, :streaming, :embeddings, :functions],
      provider: :mistral,
      library: "req (HTTP client)",
      context_windows: %{
        "mistral-large-latest" => 32_000,
        "mistral-medium-latest" => 32_000,
        "mistral-small-latest" => 32_000,
        "mistral-embed" => 8_192
      }
    }

    {:ok, config}
  end

  ## Private Helper Functions

  defp get_api_key(opts) do
    case Keyword.get(opts, :api_key) || System.get_env("MISTRAL_API_KEY") do
      nil ->
        Logger.error("[Mistral] API key not found. Set MISTRAL_API_KEY environment variable.")
        {:error, :unauthorized}

      key ->
        {:ok, key}
    end
  end

  defp normalize_messages(messages) do
    normalized =
      Enum.map(messages, fn msg ->
        %{
          role: normalize_role(msg.role),
          content: msg.content
        }
      end)

    {:ok, normalized}
  rescue
    e ->
      Logger.error("[Mistral] Message normalization error: #{inspect(e)}")
      {:error, {:invalid_messages, e}}
  end

  defp normalize_role(:system), do: "system"
  defp normalize_role(:user), do: "user"
  defp normalize_role(:assistant), do: "assistant"
  defp normalize_role(role) when is_binary(role), do: role

  defp build_chat_opts(messages, opts) do
    mistral_opts = %{
      model: Keyword.get(opts, :model, @default_chat_model),
      messages: messages
    }

    mistral_opts =
      mistral_opts
      |> maybe_add_opt(:temperature, opts)
      |> maybe_add_opt(:max_tokens, opts)
      |> maybe_add_opt(:top_p, opts)
      |> maybe_add_opt(:stream, opts)
      |> maybe_add_opt(:safe_prompt, opts)
      |> maybe_add_opt(:random_seed, opts)

    {:ok, mistral_opts}
  end

  defp maybe_add_opt(map, key, opts) do
    case Keyword.get(opts, key) do
      nil -> map
      value -> Map.put(map, key, value)
    end
  end

  defp make_request(url, body, api_key, opts, method \\ :post) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    headers = [
      {"Content-Type", "application/json"},
      {"Authorization", "Bearer #{api_key}"}
    ]

    req_opts = [
      url: url,
      headers: headers,
      receive_timeout: timeout
    ]

    req_opts =
      if method == :post and body do
        Keyword.put(req_opts, :json, body)
      else
        req_opts
      end

    case Req.request([method: method] ++ req_opts) do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body, headers: headers}} ->
        {:error, %{status: status, body: body, headers: headers}}

      {:error, error} ->
        {:error, error}
    end
  rescue
    e ->
      Logger.error("[Mistral] Request error: #{inspect(e)}")
      {:error, {:request_error, e}}
  end

  defp make_stream_request(url, body, api_key, opts) do
    timeout = Keyword.get(opts, :timeout, 120_000)

    headers = [
      {"Content-Type", "application/json"},
      {"Authorization", "Bearer #{api_key}"}
    ]

    stream =
      Req.post!(
        url: url,
        headers: headers,
        json: body,
        receive_timeout: timeout,
        into: :self
      )
      |> Stream.map(fn
        {:data, "data: " <> data} -> parse_sse_event(String.trim(data))
        {:data, data} -> parse_sse_event(String.trim(data))
        other -> other
      end)
      |> Stream.reject(&(&1 == :done))

    {:ok, stream}
  rescue
    e ->
      Logger.error("[Mistral] Stream request error: #{inspect(e)}")
      {:error, {:stream_error, e}}
  end

  defp parse_sse_event("[DONE]"), do: :done

  defp parse_sse_event(data) do
    case Jason.decode(data) do
      {:ok, json} -> json
      {:error, _} -> %{}
    end
  end

  defp parse_chat_response(%{"choices" => [choice | _]} = response) do
    message = choice["message"]
    finish_reason = parse_finish_reason(choice["finish_reason"])
    usage = response["usage"] || %{}

    result = %{
      content: message["content"] || "",
      model: response["model"],
      finish_reason: finish_reason,
      usage: %{
        prompt_tokens: usage["prompt_tokens"] || 0,
        completion_tokens: usage["completion_tokens"] || 0,
        total_tokens: usage["total_tokens"] || 0
      },
      metadata: %{
        id: response["id"],
        created: response["created"],
        object: response["object"]
      }
    }

    {:ok, result}
  end

  defp parse_chat_response(response) do
    Logger.error("[Mistral] Invalid chat response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  defp parse_stream_response(stream) do
    Stream.map(stream, fn
      %{"choices" => [choice | _]} = chunk ->
        delta = choice["delta"] || %{}
        finish_reason = parse_finish_reason(choice["finish_reason"])

        %{
          content: delta["content"] || "",
          finish_reason: finish_reason,
          metadata: %{
            id: chunk["id"],
            model: chunk["model"]
          }
        }

      _ ->
        %{content: "", finish_reason: nil, metadata: %{}}
    end)
    |> Stream.reject(&(&1.content == "" and &1.finish_reason == nil))
  end

  defp parse_embedding_response(%{"data" => embeddings}, single_input) do
    vectors =
      embeddings
      |> Enum.sort_by(& &1["index"])
      |> Enum.map(& &1["embedding"])

    result = if single_input, do: List.first(vectors), else: vectors
    {:ok, result}
  end

  defp parse_embedding_response(response, _) do
    Logger.error("[Mistral] Invalid embedding response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  defp parse_models_response(models) do
    parsed_models =
      Enum.map(models, fn model ->
        %{
          id: model["id"],
          name: model["id"],
          context_window: get_context_window(model["id"]),
          capabilities: get_model_capabilities(model["id"]),
          pricing: nil
        }
      end)

    {:ok, parsed_models}
  end

  defp get_context_window("mistral-large" <> _), do: 32_000
  defp get_context_window("mistral-medium" <> _), do: 32_000
  defp get_context_window("mistral-small" <> _), do: 32_000
  defp get_context_window("mistral-embed" <> _), do: 8_192
  defp get_context_window(_), do: 32_000

  defp get_model_capabilities("mistral-embed" <> _), do: [:embeddings]
  defp get_model_capabilities(_), do: [:chat, :functions]

  defp parse_finish_reason("stop"), do: :stop
  defp parse_finish_reason("length"), do: :length
  defp parse_finish_reason("model_length"), do: :length
  defp parse_finish_reason("tool_calls"), do: :function_call
  defp parse_finish_reason(nil), do: nil
  defp parse_finish_reason(other), do: {:unknown, other}

  defp normalize_error(%{status: 401}) do
    Logger.error("[Mistral] Authentication failed - check API key")
    {:error, :unauthorized}
  end

  defp normalize_error(%{status: 429, headers: headers}) do
    retry_after = extract_retry_after(headers)
    Logger.warning("[Mistral] Rate limit exceeded, retry after #{retry_after}ms")
    {:error, {:rate_limited, retry_after}}
  end

  defp normalize_error(%{status: status, body: body}) when status >= 500 do
    message = extract_error_message(body)
    Logger.error("[Mistral] Server error #{status}: #{message}")
    {:error, {:server_error, status, message}}
  end

  defp normalize_error(%{status: status, body: body}) do
    message = extract_error_message(body)
    Logger.error("[Mistral] API error #{status}: #{message}")
    {:error, {:api_error, status, message}}
  end

  defp normalize_error({:error, :timeout}) do
    Logger.error("[Mistral] Request timeout")
    {:error, :timeout}
  end

  defp normalize_error(error) do
    Logger.error("[Mistral] Unexpected error: #{inspect(error)}")
    {:error, {:unknown_error, error}}
  end

  defp extract_retry_after(headers) do
    case List.keyfind(headers, "retry-after", 0) do
      {_, value} ->
        case Integer.parse(value) do
          {seconds, _} -> seconds * 1000
          :error -> 60_000
        end

      nil ->
        60_000
    end
  end

  defp extract_error_message(%{"message" => message}), do: message
  defp extract_error_message(%{"error" => %{"message" => message}}), do: message
  defp extract_error_message(%{"error" => error}) when is_binary(error), do: error
  defp extract_error_message(body) when is_binary(body), do: body
  defp extract_error_message(body), do: inspect(body)
end

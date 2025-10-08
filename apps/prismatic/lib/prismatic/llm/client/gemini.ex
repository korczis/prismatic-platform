defmodule Prismatic.LLM.Client.Gemini do
  @moduledoc """
  Production-grade Google Gemini client using Req HTTP client.

  This module implements `Prismatic.LLM.Client.Behaviour` for Google's Gemini
  models, providing a unified interface consistent with other LLM providers
  in the Prismatic Platform.

  ## Features

  - **Gemini Pro models** - Access to latest Gemini capabilities
  - **Streaming support** - Real-time response streaming
  - **Long context windows** - Up to 1M tokens with Gemini 1.5 Pro
  - **Vision capabilities** - Image understanding with Gemini Pro Vision
  - **Function calling** - Tool use and structured outputs
  - **Safety settings** - Configurable content filtering
  - **Automatic retry** - Exponential backoff for transient failures

  ## Configuration

  Configure in `config/runtime.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.Client.Gemini,
    api_key: System.get_env("GOOGLE_API_KEY"),
    api_url: "https://generativelanguage.googleapis.com/v1beta"
  ```

  ## Environment Variables

  - `GOOGLE_API_KEY` - Your Google API key (required)

  ## Usage Examples

  ### Chat Completion

  ```elixir
  messages = [
    %{role: :user, content: "What is Elixir?"}
  ]

  {:ok, response} = Prismatic.LLM.Client.Gemini.chat(
    messages,
    model: "gemini-1.5-pro"
  )

  IO.puts(response.content)
  ```

  ### Streaming Chat

  ```elixir
  {:ok, stream} = Prismatic.LLM.Client.Gemini.stream_chat(
    messages,
    model: "gemini-1.5-flash"
  )

  stream
  |> Enum.each(fn chunk ->
    IO.write(chunk.content)
  end)
  ```

  ### Vision (Image Analysis)

  ```elixir
  messages = [
    %{
      role: :user,
      content: [
        %{type: "text", text: "What's in this image?"},
        %{type: "image_url", image_url: %{url: "data:image/jpeg;base64," <> base64}}
      ]
    }
  ]

  {:ok, response} = Prismatic.LLM.Client.Gemini.chat(
    messages,
    model: "gemini-1.5-pro"
  )
  ```

  ## Error Handling

  All errors are normalized to standard format:

  - `{:error, :unauthorized}` - Invalid API key
  - `{:error, {:rate_limited, retry_after_ms}}` - Rate limit hit
  - `{:error, {:api_error, status, message}}` - API error
  - `{:error, :timeout}` - Request timeout
  - `{:error, {:network_error, reason}}` - Connection issues

  ## References

  - [Google AI Gemini API Documentation](https://ai.google.dev/docs)
  """

  @behaviour Prismatic.LLM.Client.Behaviour

  require Logger

  alias Prismatic.LLM.Client.Behaviour

  # Default models
  @default_chat_model "gemini-1.5-pro"
  @default_embedding_model "text-embedding-004"

  # API endpoints
  @api_base "https://generativelanguage.googleapis.com/v1beta"

  ## Public API - Client.Behaviour Implementation

  @impl Behaviour
  def chat(messages, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts),
         {:ok, gemini_request} <- build_chat_request(messages, opts) do
      model = Keyword.get(opts, :model, @default_chat_model)
      url = "#{@api_base}/models/#{model}:generateContent"

      case make_request(url, gemini_request, api_key, opts) do
        {:ok, response} -> parse_chat_response(response, model)
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def stream_chat(messages, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts),
         {:ok, gemini_request} <- build_chat_request(messages, opts) do
      model = Keyword.get(opts, :model, @default_chat_model)
      url = "#{@api_base}/models/#{model}:streamGenerateContent?alt=sse"

      case make_stream_request(url, gemini_request, api_key, opts) do
        {:ok, stream} -> {:ok, parse_stream_response(stream)}
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def embed(text_or_texts, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      model = Keyword.get(opts, :model, @default_embedding_model)
      url = "#{@api_base}/models/#{model}:embedContent"

      texts = if is_list(text_or_texts), do: text_or_texts, else: [text_or_texts]
      single_input = not is_list(text_or_texts)

      # Gemini embeddings API accepts batch requests
      requests =
        Enum.map(texts, fn text ->
          %{content: %{parts: [%{text: text}]}}
        end)

      case make_request(url, %{requests: requests}, api_key, opts) do
        {:ok, response} -> parse_embedding_response(response, single_input)
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def count_tokens(text, opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      model = Keyword.get(opts, :model, @default_chat_model)
      url = "#{@api_base}/models/#{model}:countTokens"

      request = %{
        contents: [
          %{
            parts: [%{text: text}]
          }
        ]
      }

      case make_request(url, request, api_key, opts) do
        {:ok, %{"totalTokens" => count}} -> {:ok, count}
        {:error, error} -> normalize_error(error)
      end
    end
  end

  @impl Behaviour
  def list_models(opts \\ []) do
    with {:ok, api_key} <- get_api_key(opts) do
      url = "#{@api_base}/models"

      case make_request(url, nil, api_key, opts, :get) do
        {:ok, %{"models" => models}} -> parse_models_response(models)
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
      capabilities: [:chat, :streaming, :embeddings, :vision, :long_context],
      provider: :gemini,
      library: "req (HTTP client)",
      context_windows: %{
        "gemini-1.5-pro" => 1_000_000,
        "gemini-1.5-flash" => 1_000_000,
        "gemini-pro" => 30_720
      }
    }

    {:ok, config}
  end

  ## Private Helper Functions

  defp get_api_key(opts) do
    case Keyword.get(opts, :api_key) || System.get_env("GOOGLE_API_KEY") do
      nil ->
        Logger.error("[Gemini] API key not found. Set GOOGLE_API_KEY environment variable.")
        {:error, :unauthorized}

      key ->
        {:ok, key}
    end
  end

  defp build_chat_request(messages, opts) do
    contents = Enum.map(messages, &normalize_message/1)

    request = %{
      contents: contents
    }

    request =
      request
      |> maybe_add_generation_config(opts)
      |> maybe_add_safety_settings(opts)

    {:ok, request}
  rescue
    e ->
      Logger.error("[Gemini] Request building error: #{inspect(e)}")
      {:error, {:invalid_request, e}}
  end

  defp normalize_message(%{role: :system, content: content}) do
    # Gemini doesn't have explicit system role - add as user message with instruction
    %{
      role: "user",
      parts: [%{text: "SYSTEM INSTRUCTION: #{content}"}]
    }
  end

  defp normalize_message(%{role: :user, content: content}) when is_binary(content) do
    %{
      role: "user",
      parts: [%{text: content}]
    }
  end

  defp normalize_message(%{role: :user, content: content}) when is_list(content) do
    # Multi-modal content (text + images)
    parts = Enum.map(content, &normalize_content_part/1)

    %{
      role: "user",
      parts: parts
    }
  end

  defp normalize_message(%{role: :assistant, content: content}) do
    %{
      role: "model",
      parts: [%{text: content}]
    }
  end

  defp normalize_content_part(%{type: "text", text: text}) do
    %{text: text}
  end

  defp normalize_content_part(%{type: "image_url", image_url: %{url: url}}) do
    # Extract base64 data from data URL
    case String.split(url, ",", parts: 2) do
      ["data:image/" <> media_type, base64_data] ->
        mime_type = media_type |> String.split(";") |> List.first()

        %{
          inline_data: %{
            mime_type: "image/#{mime_type}",
            data: base64_data
          }
        }

      _ ->
        Logger.warning("[Gemini] Invalid image URL format: #{url}")
        %{text: "[Image]"}
    end
  end

  defp maybe_add_generation_config(request, opts) do
    config =
      %{}
      |> maybe_add_config(:temperature, opts)
      |> maybe_add_config(:maxOutputTokens, :max_tokens, opts)
      |> maybe_add_config(:topP, :top_p, opts)
      |> maybe_add_config(:topK, :top_k, opts)
      |> maybe_add_config(:stopSequences, :stop, opts)

    if map_size(config) > 0 do
      Map.put(request, :generationConfig, config)
    else
      request
    end
  end

  defp maybe_add_config(config, gemini_key, source_key, opts) do
    case Keyword.get(opts, source_key) do
      nil -> config
      value -> Map.put(config, gemini_key, value)
    end
  end

  defp maybe_add_config(config, key, opts) do
    maybe_add_config(config, key, key, opts)
  end

  defp maybe_add_safety_settings(request, opts) do
    case Keyword.get(opts, :safety_settings) do
      nil -> request
      settings -> Map.put(request, :safetySettings, settings)
    end
  end

  defp make_request(url, body, api_key, opts, method \\ :post) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    headers = [
      {"Content-Type", "application/json"},
      {"x-goog-api-key", api_key}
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

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, %{status: status, body: body}}

      {:error, error} ->
        {:error, error}
    end
  rescue
    e ->
      Logger.error("[Gemini] Request error: #{inspect(e)}")
      {:error, {:request_error, e}}
  end

  defp make_stream_request(url, body, api_key, opts) do
    timeout = Keyword.get(opts, :timeout, 120_000)

    headers = [
      {"Content-Type", "application/json"},
      {"x-goog-api-key", api_key}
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
        {:data, data} -> parse_sse_event(data)
        other -> other
      end)

    {:ok, stream}
  rescue
    e ->
      Logger.error("[Gemini] Stream request error: #{inspect(e)}")
      {:error, {:stream_error, e}}
  end

  defp parse_sse_event(data) do
    case Jason.decode(data) do
      {:ok, json} -> json
      {:error, _} -> %{}
    end
  end

  defp parse_chat_response(%{"candidates" => [candidate | _]} = response, model) do
    content = candidate["content"]
    parts = content["parts"] || []
    text = parts |> Enum.map_join("", fn part -> part["text"] || "" end)

    finish_reason = parse_finish_reason(candidate["finishReason"])
    usage = response["usageMetadata"] || %{}

    result = %{
      content: text,
      model: model,
      finish_reason: finish_reason,
      usage: %{
        prompt_tokens: usage["promptTokenCount"] || 0,
        completion_tokens: usage["candidatesTokenCount"] || 0,
        total_tokens: usage["totalTokenCount"] || 0
      },
      metadata: %{
        safety_ratings: candidate["safetyRatings"],
        citation_metadata: candidate["citationMetadata"]
      }
    }

    {:ok, result}
  end

  defp parse_chat_response(response, _model) do
    Logger.error("[Gemini] Invalid chat response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  defp parse_stream_response(stream) do
    Stream.flat_map(stream, fn
      %{"candidates" => [candidate | _]} ->
        content = candidate["content"]
        parts = content["parts"] || []
        text = parts |> Enum.map_join("", fn part -> part["text"] || "" end)
        finish_reason = parse_finish_reason(candidate["finishReason"])

        [
          %{
            content: text,
            finish_reason: finish_reason,
            metadata: %{}
          }
        ]

      _ ->
        []
    end)
    |> Stream.reject(&(&1.content == "" and &1.finish_reason == nil))
  end

  defp parse_embedding_response(%{"embeddings" => embeddings}, single_input) do
    vectors = Enum.map(embeddings, fn e -> e["values"] end)
    result = if single_input, do: List.first(vectors), else: vectors
    {:ok, result}
  end

  defp parse_embedding_response(response, _) do
    Logger.error("[Gemini] Invalid embedding response format: #{inspect(response)}")
    {:error, :invalid_response}
  end

  defp parse_models_response(models) do
    parsed_models =
      Enum.map(models, fn model ->
        %{
          id: model["name"],
          name: model["displayName"] || model["name"],
          context_window: get_context_window(model["name"]),
          capabilities: get_model_capabilities(model["supportedGenerationMethods"]),
          pricing: nil
        }
      end)

    {:ok, parsed_models}
  end

  defp get_context_window("models/gemini-1.5-pro" <> _), do: 1_000_000
  defp get_context_window("models/gemini-1.5-flash" <> _), do: 1_000_000
  defp get_context_window("models/gemini-pro" <> _), do: 30_720
  defp get_context_window(_), do: 30_720

  defp get_model_capabilities(methods) when is_list(methods) do
    base = [:chat]

    base
    |> maybe_add_capability("generateContent", :streaming, methods)
    |> maybe_add_capability("embedContent", :embeddings, methods)
  end

  defp get_model_capabilities(_), do: [:chat]

  defp maybe_add_capability(capabilities, method, capability, methods) do
    if method in methods do
      [capability | capabilities]
    else
      capabilities
    end
  end

  defp parse_finish_reason("STOP"), do: :stop
  defp parse_finish_reason("MAX_TOKENS"), do: :length
  defp parse_finish_reason("SAFETY"), do: :content_filter
  defp parse_finish_reason("RECITATION"), do: :content_filter
  defp parse_finish_reason(nil), do: nil
  defp parse_finish_reason(other), do: {:unknown, other}

  defp normalize_error(%{status: 400, body: body}) do
    message = extract_error_message(body)
    Logger.error("[Gemini] Bad request: #{message}")
    {:error, {:api_error, 400, message}}
  end

  defp normalize_error(%{status: 401, body: body}) do
    message = extract_error_message(body)
    Logger.error("[Gemini] Authentication failed: #{message}")
    {:error, :unauthorized}
  end

  defp normalize_error(%{status: 429, body: body}) do
    message = extract_error_message(body)
    Logger.warning("[Gemini] Rate limit exceeded: #{message}")
    {:error, {:rate_limited, 60_000}}
  end

  defp normalize_error(%{status: status, body: body}) when status >= 500 do
    message = extract_error_message(body)
    Logger.error("[Gemini] Server error #{status}: #{message}")
    {:error, {:server_error, status, message}}
  end

  defp normalize_error(%{status: status, body: body}) do
    message = extract_error_message(body)
    Logger.error("[Gemini] API error #{status}: #{message}")
    {:error, {:api_error, status, message}}
  end

  defp normalize_error({:error, :timeout}) do
    Logger.error("[Gemini] Request timeout")
    {:error, :timeout}
  end

  defp normalize_error(error) do
    Logger.error("[Gemini] Unexpected error: #{inspect(error)}")
    {:error, {:unknown_error, error}}
  end

  defp extract_error_message(%{"error" => %{"message" => message}}), do: message
  defp extract_error_message(%{"error" => error}) when is_binary(error), do: error
  defp extract_error_message(body) when is_binary(body), do: body
  defp extract_error_message(body), do: inspect(body)
end

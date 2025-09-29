defmodule PrismaticWeb.LLM.Providers.OpenAIStreamingAdapter do
  @moduledoc """
  Real OpenAI API adapter with full streaming support using Req HTTP client.

  This adapter provides production-ready integration with OpenAI's chat completion API,
  including real HTTP streaming, proper error handling, and telemetry.
  """
  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @base_url "https://api.openai.com/v1"
  @supported_models ["gpt-4o", "gpt-4-turbo", "gpt-4", "gpt-3.5-turbo"]
  # @timeout 30_000  # Unused module attribute
  # @max_retries 3  # Unused module attribute

  @impl true
  def chat(messages, opts) do
    with {:ok, validated_messages} <- validate_messages(messages),
         {:ok, validated_opts} <- Behaviour.validate_chat_opts(opts),
         {:ok, config} <- get_config() do
      :telemetry.execute([:llm, :request, :start], %{}, %{
        provider: "openai",
        model: validated_opts.model,
        stream: validated_opts.stream?
      })

      result =
        if validated_opts.stream? do
          stream_chat(validated_messages, validated_opts, config)
        else
          complete_chat(validated_messages, validated_opts, config)
        end

      case result do
        {:ok, response} ->
          :telemetry.execute([:llm, :request, :stop], %{}, %{
            provider: "openai",
            model: validated_opts.model,
            success: true
          })

          {:ok, response}

        {:error, reason} ->
          :telemetry.execute([:llm, :request, :stop], %{}, %{
            provider: "openai",
            model: validated_opts.model,
            success: false,
            error: reason
          })

          {:error, reason}
      end
    end
  end

  @impl true
  def token_estimate(messages, _opts) do
    # Rough approximation: 4 characters per token for OpenAI models
    total_chars =
      messages
      |> Enum.map_join(" ", & &1.content)
      |> String.length()

    estimated_tokens = div(total_chars, 4)
    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(request_id) do
    Logger.info("Cancelling OpenAI request: #{request_id}")
    # Note: OpenAI doesn't support request cancellation, but we can track this locally
    :ok
  end

  @impl true
  def provider_info do
    %{
      name: "openai",
      models: @supported_models,
      streaming: true,
      function_calling: true,
      max_context: 128_000
    }
  end

  # Private functions

  defp validate_messages(messages) do
    validated =
      Enum.reduce_while(messages, [], fn message, acc ->
        case Behaviour.validate_message(message) do
          {:ok, validated_message} -> {:cont, [validated_message | acc]}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case validated do
      {:error, reason} -> {:error, reason}
      list -> {:ok, Enum.reverse(list)}
    end
  end

  defp get_config do
    case System.get_env("OPENAI_API_KEY") do
      nil ->
        {:error, "OPENAI_API_KEY environment variable not set"}

      api_key ->
        {:ok,
         %{
           api_key: api_key,
           base_url: System.get_env("OPENAI_BASE_URL", @base_url)
         }}
    end
  end

  defp complete_chat(messages, opts, config) do
    payload = build_request_payload(messages, opts, false)

    case make_request(payload, config) do
      {:ok, %{status: 200, body: body}} ->
        parse_complete_response(body, opts.model)

      {:ok, %{status: status, body: body}} ->
        handle_api_error(status, body)

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  defp stream_chat(messages, opts, config) do
    payload = build_request_payload(messages, opts, true)

    case make_streaming_request(payload, config) do
      {:ok, stream} ->
        {:ok,
         %{
           stream?: true,
           content: nil,
           chunks: stream,
           model: opts.model,
           # Usage comes in final chunk for streaming
           usage: nil
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_request_payload(messages, opts, stream?) do
    openai_messages =
      Enum.map(messages, fn msg ->
        %{
          role: msg.role,
          content: msg.content
        }
      end)

    payload = %{
      model: opts.model,
      messages: openai_messages,
      stream: stream?
    }

    # Add optional parameters
    payload
    |> maybe_add(:temperature, opts[:temperature])
    |> maybe_add(:max_tokens, opts[:max_tokens])
    |> maybe_add(:top_p, opts[:top_p])
    |> maybe_add(:frequency_penalty, opts[:frequency_penalty])
    |> maybe_add(:presence_penalty, opts[:presence_penalty])
  end

  defp maybe_add(payload, _key, nil), do: payload
  defp maybe_add(payload, key, value), do: Map.put(payload, key, value)

  defp make_request(payload, config) do
    req =
      Req.new(
        base_url: config.base_url,
        headers: [
          {"authorization", "Bearer #{config.api_key}"},
          {"content-type", "application/json"}
        ]
      )

    Req.post(req, url: "/chat/completions", json: payload)
  rescue
    error ->
      Logger.error("OpenAI API request failed: #{inspect(error)}")
      {:error, error}
  end

  defp make_streaming_request(payload, config) do
    req =
      Req.new(
        base_url: config.base_url,
        headers: [
          {"authorization", "Bearer #{config.api_key}"},
          {"content-type", "application/json"},
          {"accept", "text/event-stream"}
        ]
      )

    try do
      stream =
        req
        |> Req.post!(url: "/chat/completions", json: payload, into: :self)
        |> parse_sse_stream()

      {:ok, stream}
    rescue
      error ->
        Logger.error("OpenAI streaming request failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp parse_sse_stream(response) do
    response.body
    |> Stream.map(&parse_sse_chunk/1)
    |> Stream.reject(&is_nil/1)
    |> Stream.take_while(fn chunk ->
      case chunk do
        %{type: :done} -> false
        _ -> true
      end
    end)
  end

  defp parse_sse_chunk(chunk) when is_binary(chunk) do
    chunk
    |> String.trim()
    |> case do
      "data: [DONE]" ->
        %{type: :done}

      "data: " <> json_data ->
        case Jason.decode(json_data) do
          {:ok, data} -> parse_chunk_data(data)
          {:error, _} -> nil
        end

      _ ->
        nil
    end
  end

  defp parse_chunk_data(%{"choices" => [choice | _]}) do
    delta = choice["delta"]
    content = delta["content"]

    cond do
      is_binary(content) ->
        :telemetry.execute(
          [:llm, :stream, :chunk],
          %{content_length: String.length(content)},
          %{}
        )

        %{type: :content, content: content}

      choice["finish_reason"] ->
        %{type: :finish, reason: choice["finish_reason"]}

      true ->
        nil
    end
  end

  defp parse_chunk_data(_), do: nil

  defp parse_complete_response(body, model) do
    case Jason.decode(body) do
      {:ok, %{"choices" => [choice | _], "usage" => usage}} ->
        content = choice["message"]["content"]

        {:ok,
         %{
           stream?: false,
           content: content,
           chunks: nil,
           usage: %{
             input_tokens: usage["prompt_tokens"],
             output_tokens: usage["completion_tokens"],
             total_tokens: usage["total_tokens"]
           },
           model: model
         }}

      {:ok, error_body} ->
        {:error, {:api_error, error_body}}

      {:error, reason} ->
        {:error, {:json_decode_error, reason}}
    end
  end

  defp handle_api_error(status, body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} ->
        {:error, {:api_error, status, error["message"]}}

      _ ->
        {:error, {:api_error, status, "Unknown API error"}}
    end
  end
end

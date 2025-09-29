defmodule PrismaticWeb.LLM.Providers.OpenAIAdapter do
  @moduledoc """
  OpenAI API adapter for LLM provider interface.

  This adapter provides integration with OpenAI's chat completion API,
  supporting both streaming and non-streaming responses.

  ## Configuration

  The adapter expects the following environment variables:
  - `OPENAI_API_KEY`: Your OpenAI API key
  - `OPENAI_BASE_URL`: Optional base URL (defaults to OpenAI's API)

  ## Supported Models

  - gpt-3.5-turbo
  - gpt-4
  - gpt-4-turbo
  - gpt-4o

  ## Features

  - Streaming and non-streaming responses
  - Function calling support
  - Token usage tracking
  - Error handling with retry logic
  - Rate limiting awareness

  ## TODO: Real Integration

  This is a stub implementation that returns deterministic responses.
  To integrate with the real OpenAI API:

  1. Add `req` or `finch` HTTP client dependency
  2. Implement actual HTTP requests to OpenAI API
  3. Add proper authentication headers
  4. Implement streaming response parsing
  5. Add retry logic with exponential backoff
  6. Handle rate limiting (429 errors)
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @base_url "https://api.openai.com/v1"
  @supported_models ["gpt-3.5-turbo", "gpt-4", "gpt-4-turbo", "gpt-4o"]

  @impl true
  def chat(messages, opts) do
    with {:ok, validated_messages} <- validate_messages(messages),
         {:ok, validated_opts} <- Behaviour.validate_chat_opts(opts),
         {:ok, config} <- get_config() do
      case validated_opts.stream? do
        true -> stream_chat(validated_messages, validated_opts, config)
        false -> complete_chat(validated_messages, validated_opts, config)
      end
    end
  end

  @impl true
  def token_estimate(messages, opts) do
    # TODO: Implement real token estimation
    # For now, provide a rough estimate based on character count
    total_chars =
      messages
      |> Enum.map(& &1.content)
      |> Enum.join(" ")
      |> String.length()

    # Rough approximation: 4 characters per token
    estimated_tokens = div(total_chars, 4)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(request_id) do
    # TODO: Implement request cancellation
    Logger.info("Cancelling OpenAI request: #{request_id}")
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
        Logger.warning("OpenAI API key not configured, using demo responses")

        {:ok,
         %{
           api_key: nil,
           base_url: @base_url,
           demo_mode: true
         }}

      api_key ->
        {:ok,
         %{
           api_key: api_key,
           base_url: System.get_env("OPENAI_BASE_URL", @base_url),
           demo_mode: false
         }}
    end
  end

  defp complete_chat(messages, opts, config) do
    if config.demo_mode do
      demo_complete_response(messages, opts)
    else
      # TODO: Implement real API call
      real_complete_chat(messages, opts, config)
    end
  end

  defp stream_chat(messages, opts, config) do
    if config.demo_mode do
      demo_stream_response(messages, opts)
    else
      # TODO: Implement real streaming API call
      real_stream_chat(messages, opts, config)
    end
  end

  # Demo implementations (remove when real API is integrated)

  defp demo_complete_response(messages, opts) do
    last_message = List.last(messages)
    content = generate_demo_response(last_message.content, opts.model)

    {:ok,
     %{
       stream?: false,
       content: content,
       chunks: nil,
       usage: %{
         input_tokens: estimate_tokens(messages),
         output_tokens: estimate_tokens([%{content: content}])
       },
       model: opts.model
     }}
  end

  defp demo_stream_response(messages, opts) do
    last_message = List.last(messages)
    content = generate_demo_response(last_message.content, opts.model)
    chunks = String.split(content, " ") |> Enum.map(&(&1 <> " "))

    {:ok,
     %{
       stream?: true,
       content: nil,
       chunks: chunks,
       usage: %{
         input_tokens: estimate_tokens(messages),
         output_tokens: estimate_tokens([%{content: content}])
       },
       model: opts.model
     }}
  end

  defp generate_demo_response(user_input, model) do
    responses = [
      "I'm a demo OpenAI #{model} response. You said: '#{String.slice(user_input, 0..50)}...'",
      "This is a simulated OpenAI response using #{model}. Your message was processed successfully.",
      "Demo mode active. In production, this would be a real #{model} response to: #{String.slice(user_input, 0..30)}..."
    ]

    Enum.random(responses)
  end

  defp estimate_tokens(messages) do
    messages
    |> Enum.map(& &1.content)
    |> Enum.join(" ")
    |> String.length()
    |> div(4)
  end

  # TODO: Implement real API integration

  defp real_complete_chat(_messages, _opts, _config) do
    # TODO: Implement actual HTTP request to OpenAI API
    # 1. Build request payload
    # 2. Add authentication headers
    # 3. Make HTTP request with proper error handling
    # 4. Parse response and extract content, usage, etc.
    # 5. Handle API errors (rate limits, invalid requests, etc.)

    Behaviour.error_response(
      :not_implemented,
      "Real OpenAI API integration not yet implemented"
    )
  end

  defp real_stream_chat(_messages, _opts, _config) do
    # TODO: Implement actual streaming HTTP request to OpenAI API
    # 1. Build streaming request payload
    # 2. Handle Server-Sent Events (SSE) response
    # 3. Parse streaming chunks
    # 4. Provide enumerable interface for chunks
    # 5. Handle connection errors and timeouts

    Behaviour.error_response(
      :not_implemented,
      "Real OpenAI streaming API integration not yet implemented"
    )
  end
end
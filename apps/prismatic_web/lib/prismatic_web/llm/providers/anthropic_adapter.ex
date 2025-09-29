defmodule PrismaticWeb.LLM.Providers.AnthropicAdapter do
  @moduledoc """
  Anthropic API adapter for LLM provider interface.

  This adapter provides integration with Anthropic's Claude API,
  supporting both streaming and non-streaming responses.

  ## Configuration

  The adapter expects the following environment variables:
  - `ANTHROPIC_API_KEY`: Your Anthropic API key
  - `ANTHROPIC_BASE_URL`: Optional base URL (defaults to Anthropic's API)

  ## Supported Models

  - claude-3-opus
  - claude-3-sonnet
  - claude-3-haiku
  - claude-3.5-sonnet

  ## Features

  - Streaming and non-streaming responses
  - Function calling support (where available)
  - Token usage tracking
  - Error handling with retry logic
  - Rate limiting awareness

  ## TODO: Real Integration

  This is a stub implementation that returns deterministic responses.
  To integrate with the real Anthropic API:

  1. Add `req` or `finch` HTTP client dependency
  2. Implement actual HTTP requests to Anthropic API
  3. Add proper authentication headers (x-api-key)
  4. Implement streaming response parsing
  5. Add retry logic with exponential backoff
  6. Handle rate limiting and API errors
  7. Handle Anthropic's specific message format requirements
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @base_url "https://api.anthropic.com/v1"
  @supported_models ["claude-3-opus", "claude-3-sonnet", "claude-3-haiku", "claude-3.5-sonnet"]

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
    # TODO: Implement real token estimation using Anthropic's tokenizer
    # For now, provide a rough estimate based on character count
    total_chars =
      messages
      |> Enum.map(& &1.content)
      |> Enum.join(" ")
      |> String.length()

    # Anthropic's approximation: roughly 3.5 characters per token
    estimated_tokens = div(total_chars * 10, 35)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(request_id) do
    # TODO: Implement request cancellation if supported by Anthropic API
    Logger.info("Cancelling Anthropic request: #{request_id}")
    :ok
  end

  @impl true
  def provider_info do
    %{
      name: "anthropic",
      models: @supported_models,
      streaming: true,
      function_calling: false, # Function calling support varies by model
      max_context: 200_000     # Claude 3 models support up to 200k tokens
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
    case System.get_env("ANTHROPIC_API_KEY") do
      nil ->
        Logger.warning("Anthropic API key not configured, using demo responses")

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
           base_url: System.get_env("ANTHROPIC_BASE_URL", @base_url),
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
    claude_responses = [
      "I'm Claude #{model} in demo mode. I understand you said: '#{String.slice(user_input, 0..50)}...'. How can I assist you further?",
      "This is a simulated Claude #{model} response. I'm designed to be helpful, harmless, and honest. Your message: #{String.slice(user_input, 0..30)}...",
      "Demo Claude #{model} here! I'd be happy to help with your request about: #{String.slice(user_input, 0..40)}..."
    ]

    Enum.random(claude_responses)
  end

  defp estimate_tokens(messages) do
    messages
    |> Enum.map(& &1.content)
    |> Enum.join(" ")
    |> String.length()
    |> then(&div(&1 * 10, 35))
  end

  # TODO: Implement real API integration

  defp real_complete_chat(_messages, _opts, _config) do
    # TODO: Implement actual HTTP request to Anthropic API
    # 1. Convert messages to Anthropic's format (system + messages)
    # 2. Build request payload with anthropic-version header
    # 3. Add authentication headers (x-api-key)
    # 4. Make HTTP request with proper error handling
    # 5. Parse response and extract content, usage, etc.
    # 6. Handle API errors (rate limits, invalid requests, etc.)

    Behaviour.error_response(
      :not_implemented,
      "Real Anthropic API integration not yet implemented"
    )
  end

  defp real_stream_chat(_messages, _opts, _config) do
    # TODO: Implement actual streaming HTTP request to Anthropic API
    # 1. Build streaming request payload
    # 2. Handle Server-Sent Events (SSE) response
    # 3. Parse streaming chunks (Anthropic uses different format than OpenAI)
    # 4. Provide enumerable interface for chunks
    # 5. Handle connection errors and timeouts

    Behaviour.error_response(
      :not_implemented,
      "Real Anthropic streaming API integration not yet implemented"
    )
  end
end
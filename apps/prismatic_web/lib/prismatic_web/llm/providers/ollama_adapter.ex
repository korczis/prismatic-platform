defmodule PrismaticWeb.LLM.Providers.OllamaAdapter do
  @moduledoc """
  Ollama adapter for local LLM provider interface.

  This adapter provides integration with Ollama, which runs LLMs locally.
  Ollama supports many open-source models like Llama, Mistral, CodeLlama, etc.

  ## Configuration

  The adapter expects the following environment variables:
  - `OLLAMA_BASE_URL`: Ollama server URL (defaults to http://localhost:11434)
  - `OLLAMA_TIMEOUT`: Request timeout in milliseconds (defaults to 120000)

  ## Supported Models

  Ollama supports many models dynamically. Common models include:
  - llama2
  - mistral
  - codellama
  - neural-chat
  - starcode
  - orca-mini

  ## Features

  - Streaming and non-streaming responses
  - Local model execution (no API keys required)
  - Dynamic model management (pull/run models as needed)
  - Custom model parameters (temperature, top_p, etc.)

  ## TODO: Real Integration

  This is a stub implementation that returns deterministic responses.
  To integrate with the real Ollama API:

  1. Add `req` or `finch` HTTP client dependency
  2. Implement actual HTTP requests to Ollama API
  3. Handle Ollama's specific API format
  4. Implement streaming response parsing
  5. Add model availability checking
  6. Handle connection errors to local Ollama instance
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @default_base_url "http://localhost:11434"
  @default_timeout 120_000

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
  def token_estimate(messages, _opts) do
    # Ollama doesn't provide token estimation API
    # Provide rough estimate based on word count
    total_words =
      messages
      |> Enum.map(& &1.content)
      |> Enum.join(" ")
      |> String.split()
      |> length()

    # Rough approximation: 0.75 tokens per word
    estimated_tokens = round(total_words * 0.75)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(request_id) do
    # TODO: Implement request cancellation for Ollama
    Logger.info("Cancelling Ollama request: #{request_id}")
    :ok
  end

  @impl true
  def provider_info do
    %{
      name: "ollama",
      models: get_available_models(),
      streaming: true,
      function_calling: false, # Most Ollama models don't support function calling
      max_context: 4_096       # Varies by model, this is a conservative default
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
    base_url = System.get_env("OLLAMA_BASE_URL", @default_base_url)
    timeout = System.get_env("OLLAMA_TIMEOUT", "#{@default_timeout}") |> String.to_integer()

    # Check if Ollama is available
    case check_ollama_availability(base_url) do
      :ok ->
        {:ok,
         %{
           base_url: base_url,
           timeout: timeout,
           demo_mode: false
         }}

      :error ->
        Logger.warning("Ollama not available at #{base_url}, using demo responses")

        {:ok,
         %{
           base_url: base_url,
           timeout: timeout,
           demo_mode: true
         }}
    end
  end

  defp check_ollama_availability(base_url) do
    # TODO: Implement actual health check to Ollama
    # For now, assume demo mode
    :error
  end

  defp get_available_models do
    # TODO: Implement real model listing from Ollama API
    # This would call /api/tags endpoint
    [
      "llama2",
      "mistral",
      "codellama",
      "neural-chat",
      "starcode",
      "orca-mini"
    ]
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
      "I'm running #{model} locally via Ollama in demo mode. You asked: '#{String.slice(user_input, 0..50)}...'",
      "Local #{model} response (demo): I've processed your message about #{String.slice(user_input, 0..30)}...",
      "Ollama #{model} simulation active. Your input was: #{String.slice(user_input, 0..40)}..."
    ]

    Enum.random(responses)
  end

  defp estimate_tokens(messages) do
    messages
    |> Enum.map(& &1.content)
    |> Enum.join(" ")
    |> String.split()
    |> length()
    |> then(&round(&1 * 0.75))
  end

  # TODO: Implement real API integration

  defp real_complete_chat(_messages, _opts, _config) do
    # TODO: Implement actual HTTP request to Ollama API
    # 1. Build request payload for /api/generate or /api/chat
    # 2. Convert messages to Ollama's format
    # 3. Make HTTP request with proper timeout
    # 4. Parse response and extract content
    # 5. Handle Ollama-specific errors (model not found, etc.)

    Behaviour.error_response(
      :not_implemented,
      "Real Ollama API integration not yet implemented"
    )
  end

  defp real_stream_chat(_messages, _opts, _config) do
    # TODO: Implement actual streaming HTTP request to Ollama API
    # 1. Build streaming request payload
    # 2. Handle streaming JSON response (one JSON object per line)
    # 3. Parse streaming chunks
    # 4. Provide enumerable interface for chunks
    # 5. Handle connection errors and timeouts

    Behaviour.error_response(
      :not_implemented,
      "Real Ollama streaming API integration not yet implemented"
    )
  end
end
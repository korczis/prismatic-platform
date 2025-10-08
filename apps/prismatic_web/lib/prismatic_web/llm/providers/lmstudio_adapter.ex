defmodule PrismaticWeb.LLM.Providers.LMStudioAdapter do
  @moduledoc """
  LM Studio adapter for local LLM provider interface.

  This adapter provides integration with LM Studio, which provides
  an OpenAI-compatible API for running local models.

  ## Configuration

  The adapter expects the following environment variables:
  - `LMSTUDIO_BASE_URL`: LM Studio server URL (defaults to http://localhost:1234)
  - `LMSTUDIO_TIMEOUT`: Request timeout in milliseconds (defaults to 120000)

  ## Supported Models

  LM Studio supports many models dynamically loaded by the user.
  The actual available models depend on what's loaded in LM Studio.

  ## Features

  - OpenAI-compatible API
  - Streaming and non-streaming responses
  - Local model execution (no API keys required)
  - Dynamic model management
  - Custom model parameters

  ## TODO: Real Integration

  This is a stub implementation that returns deterministic responses.
  To integrate with the real LM Studio API:

  1. Add `req` or `finch` HTTP client dependency
  2. Implement actual HTTP requests to LM Studio API
  3. Use OpenAI-compatible endpoints (/v1/chat/completions)
  4. Implement streaming response parsing
  5. Add model availability checking
  6. Handle connection errors to local LM Studio instance
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour

  require Logger

  @default_base_url "http://localhost:1234"
  @default_timeout 120_000

  @impl true
  def chat(messages, opts) do
    with {:ok, validated_messages} <- validate_messages(messages),
         {:ok, validated_opts} <- Behaviour.validate_chat_opts(opts),
         {:ok, config} <- get_config() do
      if validated_opts.stream? do
        stream_chat(validated_messages, validated_opts, config)
      else
        complete_chat(validated_messages, validated_opts, config)
      end
    end
  end

  @impl true
  def token_estimate(messages, _opts) do
    # LM Studio uses OpenAI-compatible API but may not have token estimation
    # Provide rough estimate based on character count
    total_chars =
      messages
      |> Enum.map_join(" ", & &1.content)
      |> String.length()

    # Use OpenAI's rough approximation: 4 characters per token
    estimated_tokens = div(total_chars, 4)

    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  def cancel_request(request_id) do
    # TODO: Implement request cancellation for LM Studio
    Logger.info("Cancelling LM Studio request: #{request_id}")
    :ok
  end

  @impl true
  def provider_info do
    %{
      name: "lmstudio",
      models: get_available_models(),
      streaming: true,
      # LM Studio supports function calling in OpenAI-compatible mode
      function_calling: true,
      # Varies by model, this is a conservative default
      max_context: 4_096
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
    base_url = System.get_env("LMSTUDIO_BASE_URL", @default_base_url)
    timeout = "LMSTUDIO_TIMEOUT" |> System.get_env("#{@default_timeout}") |> String.to_integer()

    # Check if LM Studio is available
    case check_lmstudio_availability(base_url) do
      :ok ->
        {:ok,
         %{
           base_url: base_url,
           timeout: timeout,
           demo_mode: false
         }}

      :error ->
        Logger.warning("LM Studio not available at #{base_url}, using demo responses")

        {:ok,
         %{
           base_url: base_url,
           timeout: timeout,
           demo_mode: true
         }}
    end
  end

  defp check_lmstudio_availability(_base_url) do
    # TODO: Implement actual health check to LM Studio
    # For now, assume demo mode
    :error
  end

  defp get_available_models do
    # TODO: Implement real model listing from LM Studio API
    # This would call /v1/models endpoint
    [
      # LM Studio often shows loaded model with a generic name
      "local-model",
      "llama-2-7b-chat",
      "mistral-7b-instruct",
      "codellama-7b"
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
    chunks = content |> String.split(" ") |> Enum.map(&(&1 <> " "))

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
      "I'm running #{model} locally via LM Studio in demo mode. You said: '#{String.slice(user_input, 0..50)}...'",
      "Local LM Studio #{model} response (demo): Processing your message about #{String.slice(user_input, 0..30)}...",
      "LM Studio #{model} simulation active. Your input: #{String.slice(user_input, 0..40)}..."
    ]

    Enum.random(responses)
  end

  defp estimate_tokens(messages) do
    messages
    |> Enum.map_join(" ", & &1.content)
    |> String.length()
    |> div(4)
  end

  # TODO: Implement real API integration

  defp real_complete_chat(messages, opts, config) do
    url = config.base_url || "http://localhost:1234/v1/chat/completions"
    timeout = config.timeout || 120_000
    headers = [{"content-type", "application/json"}]

    payload = %{
      model: opts.model,
      max_tokens: opts.max_tokens || 1024,
      messages: Enum.map(messages, fn m -> %{role: m.role, content: m.content} end)
    }

    resp = Req.post!(url, json: payload, headers: headers, receive_timeout: timeout)

    case resp.status do
      200 ->
        body = resp.body

        {:ok,
         %{
           stream?: false,
           content: body["choices"] |> List.first() |> Map.get("message") |> Map.get("content"),
           chunks: nil,
           usage: body["usage"],
           model: body["model"]
         }}

      _ ->
        Behaviour.error_response(:error, resp.body)
    end
  end

  defp real_stream_chat(messages, opts, config) do
    url = config.base_url || "http://localhost:1234/v1/chat/completions"
    timeout = config.timeout || 120_000
    headers = [{"content-type", "application/json"}]

    payload = %{
      model: opts.model,
      max_tokens: opts.max_tokens || 1024,
      stream: true,
      messages: Enum.map(messages, fn m -> %{role: m.role, content: m.content} end)
    }

    # NOTE: Real streaming would require chunked response parsing.
    # Here we simulate as a single response for simplicity.
    resp = Req.post!(url, json: payload, headers: headers, receive_timeout: timeout)

    case resp.status do
      200 ->
        body = resp.body
        content = body["choices"] |> List.first() |> Map.get("message") |> Map.get("content")
        chunks = (content || "") |> String.split(" ") |> Enum.map(&(&1 <> " "))

        {:ok,
         %{
           stream?: true,
           content: nil,
           chunks: chunks,
           usage: body["usage"],
           model: body["model"]
         }}

      _ ->
        Behaviour.error_response(:error, resp.body)
    end
  end
end

defmodule PrismaticWeb.LLM.Client.Gateway do
  @moduledoc """
  Gateway-based LLMClient implementation for production use.

  This adapter bridges the LLMClient behaviour (used by RoomLive) to the
  LLM Gateway's provider architecture (Ollama, LMStudio).

  ## Architecture

  ```
  RoomLive → LLMClient.Gateway → LLM.Gateway → Ollama/LMStudio Adapters
  ```

  ## Features

  - Real-time streaming responses from local LLM providers
  - Provider selection (Ollama, LMStudio)
  - Health monitoring and automatic fallback
  - Retry logic with exponential backoff
  - Telemetry integration
  - PubSub broadcasting for LiveView updates

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        llm_client: PrismaticWeb.LLM.Client.Gateway

  ## Provider Selection

  The adapter automatically selects the best available provider:
  1. Check configured provider (if specified)
  2. Fall back to first healthy provider (:auto mode)
  3. Return error if no healthy providers available

  ## Streaming

  Streaming responses are handled via:
  1. Provider adapter streams chunks via Gateway
  2. Gateway Client receives chunks
  3. Chunks broadcast to PubSub for LiveView
  4. RoomLive displays tokens in real-time
  """

  @behaviour PrismaticWeb.LLM.Behaviours.LLMClient

  alias Phoenix.PubSub
  alias PrismaticWeb.LLM.Gateway

  require Logger

  # Default provider to use (or :auto for automatic selection)
  @default_provider :auto

  # Default model per provider
  @default_models %{
    ollama: "llama3.2",
    lmstudio: "local-model"
  }

  @impl true
  @spec send(term(), term(), term(), term()) :: term()
  def send(provider, society_id, channel_id, message) do
    Logger.debug("""
    [LLMClient.Gateway] Sending message to LLM provider:
      Provider: #{provider}
      Society: #{society_id}
      Channel: #{channel_id}
      Content: #{String.slice(message.content, 0..100)}
    """)

    # Broadcast user message immediately
    broadcast_message(provider, society_id, channel_id, message)

    # Get configured LLM provider runtime
    runtime = get_runtime_for_provider(provider)

    # Select model for provider
    model = get_model_for_runtime(runtime)

    # Build chat request (single turn - current message only)
    chat_messages = [
      %{
        role: :user,
        content: message.content || ""
      }
    ]

    # Execute streaming chat request
    case execute_streaming_chat(runtime, model, chat_messages, provider, society_id, channel_id) do
      {:ok, _stream} ->
        {:ok, message}

      {:error, reason} ->
        Logger.error("[LLMClient.Gateway] Failed to send message: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  # Query Gateway for available runtimes and their health status
  @spec list_agents(term(), term(), term()) :: list()
  def list_agents(_provider, _society_id, _channel_id) do
    all_health = Gateway.get_all_health_status()

    agents =
      all_health
      |> Enum.filter(fn {_runtime, health} -> Map.get(health, :status) != :unknown end)
      |> Enum.map(fn {runtime, health} ->
        %{
          id: "agent_#{runtime}",
          name: format_agent_name(runtime),
          status: format_agent_status(Map.get(health, :status)),
          model: get_model_for_runtime(runtime)
        }
      end)

    {:ok, agents}
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("[LLMClient.Gateway] Failed to list agents: #{inspect(error)}")
      {:error, :gateway_unavailable}
  catch
    :exit, reason ->
      Logger.error("[LLMClient.Gateway] Gateway timeout: #{inspect(reason)}")
      {:error, :timeout}
  end

  @impl true
  @spec cancel(term(), term()) :: term()
  def cancel(_provider, _message_id) do
    # Gateway doesn't currently support cancellation
    # This is graceful degradation - return :ok for idempotency
    Logger.debug("[LLMClient.Gateway] Cancellation not supported, returning :ok")
    :ok
  end

  # Private Helpers

  defp get_runtime_for_provider(provider) do
    # Map provider atom to Gateway runtime
    case provider do
      :ollama -> :ollama
      :lmstudio -> :lmstudio
      :llamacpp -> :llamacpp
      _ -> @default_provider
    end
  end

  defp get_model_for_runtime(runtime) do
    # Get model from config or use default
    configured_model = Application.get_env(:prismatic_web, :llm_default_model)

    configured_model || Map.get(@default_models, runtime, "llama3.2")
  end

  defp execute_streaming_chat(runtime, model, messages, provider, society_id, channel_id) do
    # Build streaming request
    request = %{
      model: model,
      messages: messages,
      stream: true,
      temperature: 0.7,
      max_tokens: 1000
    }

    # Callback function to handle streaming chunks
    callback = fn chunk ->
      handle_stream_chunk(chunk, provider, society_id, channel_id)
    end

    # Execute streaming request via Gateway
    Gateway.stream_request(request, runtime, callback)
  end

  defp handle_stream_chunk(chunk, provider, society_id, channel_id) do
    # Broadcast chunk to LiveView via PubSub
    # Each chunk is appended to the AI message in real-time
    Logger.debug("[LLMClient.Gateway] Received chunk: #{String.slice(chunk, 0..50)}")

    # Broadcast streaming chunk event (RoomLive will handle accumulation)
    topic = "llm:#{provider}:#{society_id}:#{channel_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:stream_chunk, chunk}
    )
  end

  defp broadcast_message(provider, society_id, channel_id, message) do
    topic = "llm:#{provider}:#{society_id}:#{channel_id}"

    PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:new_message, message}
    )
  end

  defp format_agent_name(runtime) do
    case runtime do
      :ollama -> "Ollama LLM"
      :lmstudio -> "LM Studio"
      :llamacpp -> "LlamaCPP"
      _ -> "Unknown LLM"
    end
  end

  defp format_agent_status(status) do
    case status do
      :healthy -> :active
      :degraded -> :idle
      _ -> :offline
    end
  end
end

defmodule PrismaticWeb.ChatLive do
  @moduledoc """
  Real-time Chat Interface with LLM Runtime Integration.

  Provides a modern chat interface that integrates with the Prismatic.LLM.RuntimeAdapter
  for seamless communication with multiple LLM providers. Features real-time streaming,
  session management, and comprehensive conversation history.

  ## Features

  - **Real-time Streaming**: Live response updates as LLM generates content
  - **Multi-Provider Support**: Switch between Ollama, OpenAI, Anthropic, LM Studio
  - **Session Management**: Persistent conversation sessions with context
  - **Message History**: Complete conversation history with metadata
  - **Provider Health**: Real-time provider status and circuit breaker integration
  - **Response Metrics**: Token counts, response times, quality scores
  - **Export Options**: Save conversations to various formats
  - **Mobile Responsive**: Optimized for mobile and desktop

  ## Usage

      # Navigate to /chat
      # Select LLM provider
      # Start typing in the message input
      # View real-time responses with streaming
      # Access conversation history and metrics

  ## Architecture

  - Integrates with `Prismatic.LLM.RuntimeAdapter` for backend processing
  - Uses Phoenix PubSub for real-time updates
  - Maintains session state in ETS for fast access
  - Stores conversation history in Blackboard for persistence
  - Provides comprehensive telemetry for monitoring
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.RuntimeAdapter

  require Logger

  @providers [
    %{id: :ollama, name: "Ollama", icon: "cpu-chip", color: "blue"},
    %{id: :openai, name: "OpenAI", icon: "sparkles", color: "green"},
    %{id: :anthropic, name: "Anthropic", icon: "brain", color: "purple"},
    %{id: :lm_studio, name: "LM Studio", icon: "desktop-computer", color: "orange"}
  ]

  @default_provider :ollama
  @max_message_length 4000
  @typing_timeout 3000

  ## LiveView Lifecycle

  @impl true
  def mount(_params, session, socket) do
    session_id = Map.get(session, "session_id") || generate_session_id()

    if connected?(socket) do
      # Subscribe to runtime adapter responses for this session
      RuntimeAdapter.subscribe_session(session_id)

      # Subscribe to global runtime events for provider health
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "runtime_adapter:global")
    end

    socket =
      socket
      |> assign(:page_title, "Chat")
      |> assign(:session_id, session_id)
      |> assign(:current_message, "")
      |> assign(:selected_provider, @default_provider)
      |> assign(:providers, @providers)
      |> assign(:messages, [])
      |> assign(:streaming_response, nil)
      |> assign(:is_streaming, false)
      |> assign(:is_typing, false)
      |> assign(:typing_timer, nil)
      |> assign(:provider_health, %{})
      |> assign(:session_stats, %{})
      |> assign(:error, nil)
      |> assign(:show_settings, false)
      |> assign(:temperature, 0.7)
      |> assign(:max_tokens, 2000)
      |> load_conversation_history()
      |> load_provider_health()
      |> load_session_stats()

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  ## Event Handlers

  @impl true
  def handle_event("update_message", %{"message" => message}, socket) do
    # Limit message length
    truncated_message = String.slice(message, 0, @max_message_length)

    # Handle typing indicator
    socket = handle_typing_indicator(socket)

    {:noreply, assign(socket, :current_message, truncated_message)}
  end

  @impl true
  def handle_event("send_message", %{"message" => message}, socket) do
    message = String.trim(message)

    if message != "" and not socket.assigns.is_streaming do
      # Clear typing timer
      socket = clear_typing_timer(socket)

      # Add user message to conversation
      user_message = create_user_message(message, socket.assigns.session_id)
      messages = [user_message | socket.assigns.messages]

      # Send request to RuntimeAdapter
      send_request_result =
        RuntimeAdapter.send_request(
          provider: socket.assigns.selected_provider,
          prompt: message,
          session_id: socket.assigns.session_id,
          context: build_conversation_context(messages),
          temperature: socket.assigns.temperature,
          max_tokens: socket.assigns.max_tokens
        )

      socket =
        case send_request_result do
          {:ok, _response_data} ->
            socket
            |> assign(:messages, messages)
            |> assign(:current_message, "")
            |> assign(:is_streaming, true)
            |> assign(:streaming_response, nil)
            |> assign(:error, nil)

          {:error, reason} ->
            error_message = format_error_message(reason)

            socket
            |> assign(:error, error_message)
            |> assign(:is_streaming, false)
        end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("select_provider", %{"provider" => provider_str}, socket) do
    provider = String.to_existing_atom(provider_str)

    if provider in Enum.map(@providers, & &1.id) do
      {:noreply, assign(socket, :selected_provider, provider)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("toggle_settings", _params, socket) do
    {:noreply, assign(socket, :show_settings, not socket.assigns.show_settings)}
  end

  @impl true
  def handle_event("update_temperature", %{"temperature" => temp_str}, socket) do
    case Float.parse(temp_str) do
      {temperature, ""} when temperature >= 0.0 and temperature <= 2.0 ->
        {:noreply, assign(socket, :temperature, temperature)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("update_max_tokens", %{"max_tokens" => tokens_str}, socket) do
    case Integer.parse(tokens_str) do
      {max_tokens, ""} when max_tokens > 0 and max_tokens <= 8000 ->
        {:noreply, assign(socket, :max_tokens, max_tokens)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("clear_conversation", _params, socket) do
    socket =
      socket
      |> assign(:messages, [])
      |> assign(:current_message, "")
      |> assign(:streaming_response, nil)
      |> assign(:is_streaming, false)
      |> assign(:error, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_conversation", %{"format" => format}, socket) do
    case export_conversation(socket.assigns.messages, format) do
      {:ok, _content} ->
        # In a real implementation, this would trigger a download
        Logger.info("Conversation exported to #{format}")
        {:noreply, socket}

      {:error, reason} ->
        error_msg = "Export failed: #{inspect(reason)}"
        {:noreply, assign(socket, :error, error_msg)}
    end
  end

  @impl true
  def handle_event("retry_message", %{"message_id" => message_id}, socket) do
    case find_message_by_id(socket.assigns.messages, message_id) do
      %{type: :user, content: content} ->
        # Remove all messages after this one and retry
        messages_before = take_messages_before(socket.assigns.messages, message_id)

        socket =
          socket
          |> assign(:messages, messages_before)
          |> assign(:current_message, content)

        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  ## Info Handlers (PubSub)

  @impl true
  def handle_info({:runtime_response, session_id, response_data}, socket) do
    if session_id == socket.assigns.session_id do
      case response_data.type do
        :chunk ->
          # Streaming chunk received
          socket = handle_streaming_chunk(socket, response_data)
          {:noreply, socket}

        _ ->
          # Complete response received
          socket = handle_complete_response(socket, response_data)
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:runtime_activity, _session_id, _data}, socket) do
    # Update session stats when any activity occurs
    socket = load_session_stats(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:clear_typing, socket) do
    socket =
      socket
      |> assign(:is_typing, false)
      |> assign(:typing_timer, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:health_update, socket) do
    socket = load_provider_health(socket)
    {:noreply, socket}
  end

  ## Private Functions

  defp generate_session_id do
    "chat_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp create_user_message(content, session_id) do
    %{
      id: generate_message_id(),
      type: :user,
      content: content,
      timestamp: DateTime.utc_now(),
      session_id: session_id,
      metadata: %{
        word_count: content |> String.split() |> length(),
        character_count: String.length(content)
      }
    }
  end

  # Remove unused default value - always called with metrics explicitly
  defp create_assistant_message(content, provider, session_id, metrics) do
    %{
      id: generate_message_id(),
      type: :assistant,
      content: content,
      provider: provider,
      timestamp: DateTime.utc_now(),
      session_id: session_id,
      metadata:
        Map.merge(
          %{
            word_count: content |> String.split() |> length(),
            character_count: String.length(content)
          },
          metrics
        )
    }
  end

  defp generate_message_id do
    "msg_" <> (6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp build_conversation_context(messages) do
    # Build context from recent messages (last 10 for performance)
    recent_messages =
      messages
      |> Enum.take(10)
      |> Enum.reverse()
      |> Enum.map(fn msg ->
        role = if msg.type == :user, do: :user, else: :assistant
        %{role: role, content: msg.content}
      end)

    %{
      conversation_id: "chat_conversation",
      history: recent_messages
    }
  end

  defp handle_typing_indicator(socket) do
    # Clear existing timer
    socket = clear_typing_timer(socket)

    # Set typing state and start new timer
    timer_ref = Process.send_after(self(), :clear_typing, @typing_timeout)

    socket
    |> assign(:is_typing, true)
    |> assign(:typing_timer, timer_ref)
  end

  defp clear_typing_timer(socket) do
    if socket.assigns.typing_timer do
      Process.cancel_timer(socket.assigns.typing_timer)
    end

    socket
    |> assign(:is_typing, false)
    |> assign(:typing_timer, nil)
  end

  defp handle_streaming_chunk(socket, response_data) do
    current_response = socket.assigns.streaming_response || ""
    updated_response = current_response <> response_data.content

    assign(socket, :streaming_response, updated_response)
  end

  defp handle_complete_response(socket, response_data) do
    # Create assistant message from complete response
    assistant_message =
      create_assistant_message(
        response_data.content,
        response_data.provider,
        socket.assigns.session_id,
        %{
          duration_ms: response_data.duration_ms,
          request_id: response_data.request_id
        }
      )

    messages = [assistant_message | socket.assigns.messages]

    socket
    |> assign(:messages, messages)
    |> assign(:streaming_response, nil)
    |> assign(:is_streaming, false)
    |> assign(:error, nil)
    |> load_session_stats()
  end

  defp load_conversation_history(socket) do
    # In a real implementation, this would load from persistent storage
    # For now, start with empty conversation
    assign(socket, :messages, [])
  end

  defp load_provider_health(socket) do
    case RuntimeAdapter.health_check() do
      :ok ->
        # Get detailed provider stats
        stats = RuntimeAdapter.get_stats()
        provider_health = Map.get(stats, :provider_stats, %{})
        assign(socket, :provider_health, provider_health)

      {:error, _issues} ->
        # Set all providers as unhealthy
        unhealthy_status =
          Enum.reduce(@providers, %{}, fn provider, acc ->
            Map.put(acc, provider.id, %{available: false, healthy: false})
          end)

        assign(socket, :provider_health, unhealthy_status)
    end
  end

  defp load_session_stats(socket) do
    case RuntimeAdapter.get_session(socket.assigns.session_id) do
      {:ok, session} ->
        assign(socket, :session_stats, session)

      {:error, :not_found} ->
        assign(socket, :session_stats, %{
          request_count: 0,
          provider_stats: %{}
        })
    end
  end

  defp format_error_message(reason) do
    case reason do
      :provider_unavailable -> "Selected provider is currently unavailable"
      :circuit_open -> "Provider is temporarily unavailable (circuit breaker open)"
      :prompt_required -> "Please enter a message"
      :session_id_required -> "Session error - please refresh the page"
      {:timeout, _duration} -> "Request timed out - please try again"
      _ -> "An error occurred: #{inspect(reason)}"
    end
  end

  defp find_message_by_id(messages, message_id) do
    Enum.find(messages, fn msg -> msg.id == message_id end)
  end

  defp take_messages_before(messages, message_id) do
    messages
    |> Enum.reduce_while([], fn msg, acc ->
      if msg.id == message_id do
        {:halt, acc}
      else
        {:cont, [msg | acc]}
      end
    end)
    |> Enum.reverse()
  end

  defp export_conversation(messages, format) do
    case format do
      "json" ->
        {:ok, Jason.encode!(messages, pretty: true)}

      "markdown" ->
        markdown_content =
          messages
          |> Enum.reverse()
          |> Enum.map_join("\n\n", &format_message_markdown/1)

        {:ok, markdown_content}

      "txt" ->
        text_content =
          messages
          |> Enum.reverse()
          |> Enum.map_join("\n\n", &format_message_text/1)

        {:ok, text_content}

      _ ->
        {:error, :unsupported_format}
    end
  end

  defp format_message_markdown(message) do
    timestamp = DateTime.to_iso8601(message.timestamp)
    type_label = if message.type == :user, do: "User", else: "Assistant"

    header = "**#{type_label}** (#{timestamp})"
    content = String.trim(message.content)

    if message.type == :assistant and Map.has_key?(message, :provider) do
      "#{header} - #{message.provider}\n\n#{content}"
    else
      "#{header}\n\n#{content}"
    end
  end

  defp format_message_text(message) do
    timestamp = DateTime.to_iso8601(message.timestamp)
    type_label = if message.type == :user, do: "User", else: "Assistant"

    header = "#{type_label} (#{timestamp})"
    content = String.trim(message.content)

    if message.type == :assistant and Map.has_key?(message, :provider) do
      "#{header} - #{message.provider}:\n#{content}"
    else
      "#{header}:\n#{content}"
    end
  end

  # TODO(PLAT-UI): Re-enable when needed for template rendering
  # defp provider_health_icon(health) do
  #   case health do
  #     %{healthy: true} -> "check-circle"
  #     %{available: true} -> "exclamation-circle"
  #     _ -> "x-circle"
  #   end
  # end

  # defp provider_health_color(health) do
  #   case health do
  #     %{healthy: true} -> "text-green-500"
  #     %{available: true} -> "text-yellow-500"
  #     _ -> "text-red-500"
  #   end
  # end

  defp format_duration(nil), do: ""

  defp format_duration(duration_ms) when is_number(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      true -> "#{Float.round(duration_ms / 60_000, 1)}m"
    end
  end

  defp format_duration(_), do: ""

  # TODO(PLAT-UI): Re-enable when needed for template rendering
  # defp message_classes(message) do
  #   base_classes = "max-w-xs lg:max-w-md px-4 py-2 rounded-lg shadow-sm"
  #
  #   if message.type == :user do
  #     "#{base_classes} bg-blue-600 text-white ml-auto"
  #   else
  #     "#{base_classes} bg-gray-100 text-gray-900 mr-auto"
  #   end
  # end

  # defp provider_icon_class(provider_id) do
  #   provider = Enum.find(@providers, fn p -> p.id == provider_id end)
  #   color = if provider, do: provider.color, else: "gray"
  #   "text-#{color}-500"
  # end

  # defp word_count(text) when is_binary(text) do
  #   text |> String.split() |> length()
  # end
  # defp word_count(_), do: 0
end

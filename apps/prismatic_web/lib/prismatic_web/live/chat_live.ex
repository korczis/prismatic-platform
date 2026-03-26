defmodule PrismaticWeb.ChatLive do
  @moduledoc """
  Real-time Chat Interface with LLM Runtime Integration.

  Provides a modern chat interface that integrates with the Prismatic.LLM.RuntimeAdapter
  for seamless communication with multiple LLM providers. Features real-time streaming,
  session management, and comprehensive conversation history.

  ## Features

  - **Real-time Streaming**: Live response updates as LLM generates content via SSE
  - **Channel-based Streaming**: Phoenix Channel integration for smooth token delivery
  - **Multi-Provider Support**: Switch between Ollama, OpenAI, Anthropic, LM Studio
  - **Session Management**: Persistent conversation sessions with context
  - **Message History**: Complete conversation history with metadata
  - **Provider Health**: Real-time provider status and circuit breaker integration
  - **Response Metrics**: Token counts, response times, quality scores
  - **Export Options**: Save conversations to various formats
  - **Stream Interruption**: Stop button to cancel ongoing streams
  - **Mobile Responsive**: Optimized for mobile and desktop

  ## Usage

      # Navigate to /chat
      # Select LLM provider
      # Start typing in the message input
      # View real-time responses with smooth typing animation
      # Use stop button to interrupt streams
      # Access conversation history and metrics

  ## Streaming Architecture

  - **Channel Mode**: Uses PrismaticWeb.StreamingChannel for real-time token delivery
  - **Direct Mode**: Uses PubSub for RuntimeAdapter-based streaming
  - LiveView handles UI state, JavaScript hooks handle smooth animation
  - Automatic fallback between streaming modes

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
  # ZERO: Bounded allowlist for provider selection
  @known_chat_providers Map.new(@providers, fn p -> {Atom.to_string(p.id), p.id} end)

  @default_provider :ollama
  @max_message_length 4000
  @typing_timeout 3000
  # :channel for Phoenix Channel streaming, :pubsub for RuntimeAdapter
  @streaming_mode :channel

  ## LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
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
      |> assign(:streaming_mode, @streaming_mode)
      |> assign(:channel_connected, false)
      |> assign(:stream_task, nil)
      |> assign(:max_message_length, @max_message_length)
      |> load_conversation_history()
      |> load_provider_health()
      |> load_session_stats()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  ## Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_message", %{"message" => message}, socket) do
    # Limit message length
    truncated_message = String.slice(message, 0, @max_message_length)

    # Handle typing indicator
    socket = handle_typing_indicator(socket)

    {:noreply, assign(socket, :current_message, truncated_message)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message}, socket) do
    message = String.trim(message)

    if message != "" and not socket.assigns.is_streaming do
      # Clear typing timer
      socket = clear_typing_timer(socket)

      # Add user message to conversation
      user_message = create_user_message(message, socket.assigns.session_id)
      messages = [user_message | socket.assigns.messages]

      socket =
        socket
        |> assign(:messages, messages)
        |> assign(:current_message, "")
        |> assign(:is_streaming, true)
        |> assign(:streaming_response, nil)
        |> assign(:error, nil)

      # Choose streaming mode
      socket =
        case socket.assigns.streaming_mode do
          :channel ->
            # Channel-based streaming: push event to JS hook which will use the channel
            model = get_model_for_provider(socket.assigns.selected_provider)

            push_event(socket, "request_stream", %{
              prompt: message,
              model: model,
              temperature: socket.assigns.temperature,
              max_tokens: socket.assigns.max_tokens
            })

          :pubsub ->
            # RuntimeAdapter-based streaming via PubSub
            send_request_result =
              RuntimeAdapter.send_request(
                provider: socket.assigns.selected_provider,
                prompt: message,
                session_id: socket.assigns.session_id,
                context: build_conversation_context(messages),
                temperature: socket.assigns.temperature,
                max_tokens: socket.assigns.max_tokens
              )

            case send_request_result do
              {:ok, _response_data} ->
                socket

              {:error, reason} ->
                error_message = format_error_message(reason)

                socket
                |> assign(:error, error_message)
                |> assign(:is_streaming, false)
            end

          :direct ->
            # Direct OpenAI streaming (for testing)
            start_direct_stream(socket, message)
        end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider_str}, socket) do
    # ZERO: Use allowlist map instead of String.to_existing_atom
    provider = Map.get(@known_chat_providers, provider_str)

    if provider && provider in Enum.map(@providers, & &1.id) do
      {:noreply, assign(socket, :selected_provider, provider)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_settings", _params, socket) do
    {:noreply, assign(socket, :show_settings, not socket.assigns.show_settings)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_temperature", %{"temperature" => temp_str}, socket) do
    case Float.parse(temp_str) do
      {temperature, ""} when temperature >= 0.0 and temperature <= 2.0 ->
        {:noreply, assign(socket, :temperature, temperature)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_max_tokens", %{"max_tokens" => tokens_str}, socket) do
    case Integer.parse(tokens_str) do
      {max_tokens, ""} when max_tokens > 0 and max_tokens <= 8000 ->
        {:noreply, assign(socket, :max_tokens, max_tokens)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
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
  @spec handle_event(term(), term(), term()) :: term()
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
  @spec handle_event(term(), term(), term()) :: term()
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

  # ============================================================================
  # Channel Streaming Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("channel_connected", _params, socket) do
    Logger.debug("[ChatLive] Channel connected for session #{socket.assigns.session_id}")
    {:noreply, assign(socket, :channel_connected, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("channel_error", %{"error" => error}, socket) do
    Logger.warning("[ChatLive] Channel error: #{inspect(error)}")
    {:noreply, assign(socket, :channel_connected, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stream_token_received", %{"token" => _token, "content" => content}, socket) do
    # Update streaming response with accumulated content
    {:noreply, assign(socket, :streaming_response, content)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stream_started", _params, socket) do
    Logger.debug("[ChatLive] Stream started")
    {:noreply, assign(socket, :is_streaming, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stream_completed", %{"response" => response, "usage" => usage}, socket) do
    Logger.info("[ChatLive] Stream completed",
      response_length: String.length(response),
      tokens: Map.get(usage, "total_tokens", 0)
    )

    # Create assistant message from streamed response
    assistant_message =
      create_assistant_message(
        response,
        socket.assigns.selected_provider,
        socket.assigns.session_id,
        %{
          input_tokens: Map.get(usage, "input_tokens", 0),
          output_tokens: Map.get(usage, "output_tokens", 0),
          total_tokens: Map.get(usage, "total_tokens", 0)
        }
      )

    messages = [assistant_message | socket.assigns.messages]

    socket =
      socket
      |> assign(:messages, messages)
      |> assign(:streaming_response, nil)
      |> assign(:is_streaming, false)
      |> assign(:error, nil)
      |> load_session_stats()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stream_error_received", %{"error" => error}, socket) do
    Logger.error("[ChatLive] Stream error: #{error}")

    socket =
      socket
      |> assign(:error, "Streaming error: #{error}")
      |> assign(:is_streaming, false)
      |> assign(:streaming_response, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stream_stopped", %{"reason" => reason} = params, socket) do
    Logger.info("[ChatLive] Stream stopped: #{reason}")

    # If we have partial content, save it
    partial_content = Map.get(params, "partial_content", socket.assigns.streaming_response)

    socket =
      if partial_content && partial_content != [] do
        assistant_message =
          create_assistant_message(
            partial_content <> " [interrupted]",
            socket.assigns.selected_provider,
            socket.assigns.session_id,
            %{interrupted: true}
          )

        messages = [assistant_message | socket.assigns.messages]

        socket
        |> assign(:messages, messages)
        |> assign(:streaming_response, nil)
        |> assign(:is_streaming, false)
      else
        socket
        |> assign(:streaming_response, nil)
        |> assign(:is_streaming, false)
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_streaming", _params, socket) do
    # Cancel any ongoing stream task
    if socket.assigns.stream_task do
      Task.shutdown(socket.assigns.stream_task, :brutal_kill)
    end

    # Push event to JS hook to stop channel stream
    socket = push_event(socket, "stop_stream", %{})

    socket =
      socket
      |> assign(:stream_task, nil)
      |> assign(:is_streaming, false)

    {:noreply, socket}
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

  # Handle direct streaming messages
  @impl true
  def handle_info({:direct_stream_token, session_id, token}, socket) do
    if session_id == socket.assigns.session_id do
      current = socket.assigns.streaming_response || ""
      {:noreply, assign(socket, :streaming_response, current <> token)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:direct_stream_complete, session_id, response, usage}, socket) do
    if session_id == socket.assigns.session_id do
      assistant_message =
        create_assistant_message(
          response,
          socket.assigns.selected_provider,
          socket.assigns.session_id,
          %{
            input_tokens: Map.get(usage, :input_tokens, 0),
            output_tokens: Map.get(usage, :output_tokens, 0),
            total_tokens: Map.get(usage, :total_tokens, 0)
          }
        )

      messages = [assistant_message | socket.assigns.messages]

      socket =
        socket
        |> assign(:messages, messages)
        |> assign(:streaming_response, nil)
        |> assign(:is_streaming, false)
        |> assign(:stream_task, nil)
        |> load_session_stats()

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:direct_stream_error, session_id, reason}, socket) do
    if session_id == socket.assigns.session_id do
      socket =
        socket
        |> assign(:error, "Streaming error: #{inspect(reason)}")
        |> assign(:is_streaming, false)
        |> assign(:streaming_response, nil)
        |> assign(:stream_task, nil)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  # Handle task completion
  @impl true
  def handle_info({ref, _result}, socket) when is_reference(ref) do
    Process.demonitor(ref, [:flush])
    {:noreply, socket}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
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

  defp format_duration(nil), do: ""

  defp format_duration(duration_ms) when is_number(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      true -> "#{Float.round(duration_ms / 60_000, 1)}m"
    end
  end

  defp format_duration(_), do: ""

  # ============================================================================
  # Streaming Helper Functions
  # ============================================================================

  defp get_model_for_provider(provider) do
    case provider do
      :openai -> "gpt-4o"
      :anthropic -> "anthropic/claude-3-5-sonnet-20241022"
      :ollama -> "llama3.2:latest"
      :lm_studio -> "local-model"
      _ -> "gpt-4o"
    end
  end

  defp start_direct_stream(socket, prompt) do
    # Start async task for streaming via RuntimeAdapter
    liveview_pid = self()
    session_id = socket.assigns.session_id

    task =
      Task.async(fn ->
        runtime_opts = [
          tenant_id: "chat_live_direct",
          session_id: session_id,
          provider: socket.assigns.selected_provider,
          prompt: prompt,
          temperature: socket.assigns.temperature,
          max_tokens: socket.assigns.max_tokens,
          tags: %{operation: "direct_stream", liveview: true}
        ]

        case RuntimeAdapter.stream_request(runtime_opts) do
          {:ok, stream} ->
            # Consume stream and send tokens to LiveView
            accumulated_response =
              Enum.reduce(stream, "", fn chunk, acc ->
                token = extract_stream_token(chunk)
                send(liveview_pid, {:direct_stream_token, session_id, token})
                acc <> token
              end)

            usage = %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
            send(liveview_pid, {:direct_stream_complete, session_id, accumulated_response, usage})

          {:error, reason} ->
            send(liveview_pid, {:direct_stream_error, session_id, reason})
        end
      end)

    assign(socket, :stream_task, task)
  end

  # Extract token content from stream chunk
  defp extract_stream_token(%{content: content}), do: content
  defp extract_stream_token(chunk) when is_binary(chunk), do: chunk
  defp extract_stream_token(chunk) when is_map(chunk), do: Map.get(chunk, :content, inspect(chunk))
  defp extract_stream_token(_), do: ""
end

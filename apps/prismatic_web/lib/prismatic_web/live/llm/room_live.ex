defmodule PrismaticWeb.LLM.RoomLive do
  @moduledoc """
  IRC-style chat room interface for individual LLM channels.

  This LiveView manages individual chat rooms at /llm/:provider/:society/:channel,
  providing real-time messaging, slash commands, and AI interactions.

  ## Routes

  - `/llm/:provider/:society/:channel` - Specific channel room

  ## Socket Assigns

  - `provider` - Current provider atom
  - `society` - Society struct
  - `channel` - Channel struct
  - `current_user` - Current user struct
  - `online_users` - List of online users in channel
  - `typing_users` - List of currently typing users
  - `message_draft` - Current message being composed

  ## Events

  - `send_message` - Send message to channel
  - `typing` - User is typing notification
  - `slash_command` - Execute slash command
  - `scroll_to_bottom` - Scroll messages to bottom
  - `load_history` - Load older messages (pagination)

  ## Streaming

  Uses phx-update="stream" for:
  - Messages list (efficient real-time updates)
  - Online users list (presence tracking)

  ## Slash Commands

  Local interpretation (no server-side processing):
  - `/help` - Show available commands
  - `/agents` - List active agents
  - `/join <channel>` - Join different channel
  - `/nick <name>` - Change nickname
  - `/model <name>` - Switch AI model
  - `/clear` - Clear local message history
  - `/quit` - Leave channel

  ## Behaviour Integration

  Uses dependency injection via Application config:

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        llm_client: PrismaticWeb.LLM.Client.Stub,
        chat_log: PrismaticWeb.LLM.ChatLog.Stub,
        presence: PrismaticWeb.LLM.Presence.Stub

  Default implementations are stubs for offline development.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  # Behaviour modules (configured via Application env)
  @llm_client_module Application.compile_env(
                       :prismatic_web,
                       [__MODULE__, :llm_client],
                       PrismaticWeb.LLM.Client.Stub
                     )

  @chat_log_module Application.compile_env(
                     :prismatic_web,
                     [__MODULE__, :chat_log],
                     PrismaticWeb.LLM.ChatLog.Stub
                   )

  @presence_module Application.compile_env(
                     :prismatic_web,
                     [__MODULE__, :presence],
                     PrismaticWeb.LLM.Presence.Stub
                   )

  @messages_per_page 50
  @typing_timeout_ms 3000

  # ----------------------------------------------------------------------------
  # Lifecycle Callbacks
  # ----------------------------------------------------------------------------

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"provider" => provider_str, "society" => society_id, "channel" => channel_id}, session, socket) do
    provider = String.to_existing_atom(provider_str)

    if connected?(socket) do
      # Subscribe to channel messages
      Phoenix.PubSub.subscribe(
        Prismatic.PubSub,
        "llm:#{provider}:#{society_id}:#{channel_id}"
      )

      # Subscribe to presence updates
      Phoenix.PubSub.subscribe(
        Prismatic.PubSub,
        "llm:presence:#{provider}:#{society_id}:#{channel_id}"
      )

      # Track user presence
      @presence_module.track(self(), provider, society_id, channel_id, %{
        user_id: get_user_id(session),
        joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    end

    socket =
      socket
      |> assign(:provider, provider)
      |> assign(:society_id, society_id)
      |> assign(:channel_id, channel_id)
      |> assign(:current_user, get_current_user(session))
      |> assign(:message_draft, "")
      |> assign(:typing_users, [])
      |> assign(:online_users, [])
      |> assign(:current_stream_message, nil)
      |> stream(:messages, [])
      |> load_channel_info()
      |> load_message_history()
      |> load_online_users()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ----------------------------------------------------------------------------
  # Event Handlers
  # ----------------------------------------------------------------------------

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"content" => content}, socket) do
    content = String.trim(content)

    cond do
      # Empty message
      content == "" ->
        {:noreply, socket}

      # Slash command
      String.starts_with?(content, "/") ->
        handle_slash_command(content, socket)

      # Regular message
      true ->
        send_regular_message(content, socket)
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("typing", _params, socket) do
    # Broadcast typing notification
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "llm:presence:#{socket.assigns.provider}:#{socket.assigns.society_id}:#{socket.assigns.channel_id}",
      {:user_typing, socket.assigns.current_user}
    )

    # Schedule typing timeout
    Process.send_after(self(), :typing_timeout, @typing_timeout_ms)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_draft", %{"content" => content}, socket) do
    {:noreply, assign(socket, :message_draft, content)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_history", %{"before" => message_id}, socket) do
    {:noreply, load_older_messages(socket, message_id)}
  end

  # ----------------------------------------------------------------------------
  # Slash Command Handlers
  # ----------------------------------------------------------------------------

  defp handle_slash_command("/help", socket) do
    help_message = %{
      id: generate_message_id(),
      role: :system,
      content: """
      Available commands:
      /help - Show this help message
      /agents - List active agents
      /join <channel> - Join different channel
      /nick <name> - Change nickname
      /model <name> - Switch AI model
      /clear - Clear local message history
      /quit - Leave channel
      """,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> stream_insert(:messages, help_message, at: -1)
      |> assign(:message_draft, "")

    {:noreply, socket}
  end

  defp handle_slash_command("/agents", socket) do
    # PLAT-LLM: ✅ IMPLEMENTED - Error handling re-enabled for LLM client failures
    # Query active agents for this channel
    case @llm_client_module.list_agents(
           socket.assigns.provider,
           socket.assigns.society_id,
           socket.assigns.channel_id
         ) do
      {:ok, agents} ->
        agents_list = Enum.map_join(agents, "\n", fn agent -> "- #{agent.name}" end)

        message = %{
          id: generate_message_id(),
          role: :system,
          content: "Active agents:\n#{agents_list}",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        socket =
          socket
          |> stream_insert(:messages, message, at: -1)
          |> assign(:message_draft, "")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to fetch agents: #{inspect(reason)}")

        socket =
          socket
          |> put_flash(:error, "Failed to fetch agents")
          |> assign(:message_draft, "")

        {:noreply, socket}
    end
  end

  defp handle_slash_command("/join " <> channel_name, socket) do
    # Navigate to different channel
    socket =
      push_navigate(socket,
        to: ~p"/llm/#{socket.assigns.provider}/#{socket.assigns.society_id}/#{String.trim(channel_name)}"
      )

    {:noreply, socket}
  end

  defp handle_slash_command("/nick " <> new_nick, socket) do
    # Update user nickname (local only for stub)
    message = %{
      id: generate_message_id(),
      role: :system,
      content: "Nickname changed to: #{String.trim(new_nick)}",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> stream_insert(:messages, message, at: -1)
      |> assign(:message_draft, "")

    {:noreply, socket}
  end

  defp handle_slash_command("/model " <> model_name, socket) do
    # Switch AI model (local only for stub)
    message = %{
      id: generate_message_id(),
      role: :system,
      content: "Switched to model: #{String.trim(model_name)}",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> stream_insert(:messages, message, at: -1)
      |> assign(:message_draft, "")

    {:noreply, socket}
  end

  defp handle_slash_command("/clear", socket) do
    # Clear local message history
    {:noreply, socket |> stream(:messages, [], reset: true) |> assign(:message_draft, "")}
  end

  defp handle_slash_command("/quit", socket) do
    # Navigate back to hub
    {:noreply, push_navigate(socket, to: ~p"/llm/#{socket.assigns.provider}")}
  end

  defp handle_slash_command(unknown_command, socket) do
    message = %{
      id: generate_message_id(),
      role: :system,
      content: "Unknown command: #{unknown_command}. Type /help for available commands.",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> stream_insert(:messages, message, at: -1)
      |> assign(:message_draft, "")

    {:noreply, socket}
  end

  # ----------------------------------------------------------------------------
  # Message Handlers
  # ----------------------------------------------------------------------------

  defp send_regular_message(content, socket) do
    # PLAT-LLM: ✅ IMPLEMENTED - Error handling re-enabled for message sending failures
    message = %{
      id: generate_message_id(),
      role: :user,
      content: content,
      author: socket.assigns.current_user.name,
      author_id: socket.assigns.current_user.id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      provider: socket.assigns.provider,
      society_id: socket.assigns.society_id,
      channel_id: socket.assigns.channel_id
    }

    # Send message via LLM client
    case @llm_client_module.send(
           socket.assigns.provider,
           socket.assigns.society_id,
           socket.assigns.channel_id,
           message
         ) do
      {:ok, _} ->
        # Message will be received via PubSub broadcast
        {:noreply, assign(socket, :message_draft, "")}

      {:error, reason} ->
        Logger.error("Failed to send message: #{inspect(reason)}")

        socket =
          socket
          |> put_flash(:error, "Failed to send message")
          |> assign(:message_draft, content)

        {:noreply, socket}
    end
  end

  # ----------------------------------------------------------------------------
  # PubSub Message Handlers
  # ----------------------------------------------------------------------------

  @impl true
  def handle_info({:new_message, message}, socket) do
    # Stream new message to the list (at end)
    {:noreply, stream_insert(socket, :messages, message, at: -1)}
  end

  def handle_info({:user_typing, user}, socket) do
    # Add user to typing list if not already there
    typing_users =
      if user.id != socket.assigns.current_user.id and
           user.id not in Enum.map(socket.assigns.typing_users, & &1.id) do
        [user | socket.assigns.typing_users]
      else
        socket.assigns.typing_users
      end

    {:noreply, assign(socket, :typing_users, typing_users)}
  end

  def handle_info({:user_stopped_typing, user}, socket) do
    typing_users = Enum.reject(socket.assigns.typing_users, &(&1.id == user.id))
    {:noreply, assign(socket, :typing_users, typing_users)}
  end

  def handle_info({:presence_update, online_users}, socket) do
    {:noreply, assign(socket, :online_users, online_users)}
  end

  def handle_info(:typing_timeout, socket) do
    # Broadcast stop typing
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "llm:presence:#{socket.assigns.provider}:#{socket.assigns.society_id}:#{socket.assigns.channel_id}",
      {:user_stopped_typing, socket.assigns.current_user}
    )

    {:noreply, socket}
  end

  def handle_info({:stream_chunk, chunk}, socket) do
    # Handle streaming chunk from LLM Gateway
    # Accumulate chunks into current AI message
    current_stream = Map.get(socket.assigns, :current_stream_message)

    updated_socket =
      if current_stream do
        # Append chunk to existing stream message
        updated_message = %{current_stream | content: current_stream.content <> chunk}

        socket
        |> assign(:current_stream_message, updated_message)
        |> stream_insert(:messages, updated_message, at: -1)
      else
        # Start new stream message
        stream_message = %{
          id: "msg_stream_#{System.unique_integer([:positive, :monotonic])}",
          role: :assistant,
          content: chunk,
          author: "AI Assistant",
          author_id: "ai_assistant",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        socket
        |> assign(:current_stream_message, stream_message)
        |> stream_insert(:messages, stream_message, at: -1)
      end

    {:noreply, updated_socket}
  end

  def handle_info({:stream_complete}, socket) do
    # Streaming complete - finalize message
    {:noreply, assign(socket, :current_stream_message, nil)}
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp load_channel_info(socket) do
    # Load channel metadata (name, description, etc.)
    # For stub, just use defaults
    socket
    |> assign(:channel_name, socket.assigns.channel_id)
    |> assign(:society_name, socket.assigns.society_id)
  end

  defp load_message_history(socket) do
    case @chat_log_module.fetch(
           socket.assigns.provider,
           socket.assigns.society_id,
           socket.assigns.channel_id,
           limit: @messages_per_page
         ) do
      {:ok, messages} ->
        # Initialize stream with recent messages
        Enum.reduce(messages, socket, fn message, acc ->
          stream_insert(acc, :messages, message, at: -1)
        end)

      {:error, reason} ->
        Logger.warning("Failed to load message history: #{inspect(reason)}")
        socket
    end
  end

  defp load_older_messages(socket, before_message_id) do
    case @chat_log_module.fetch(
           socket.assigns.provider,
           socket.assigns.society_id,
           socket.assigns.channel_id,
           before: before_message_id,
           limit: @messages_per_page
         ) do
      {:ok, messages} ->
        # Insert older messages at the top
        Enum.reduce(messages, socket, fn message, acc ->
          stream_insert(acc, :messages, message, at: 0)
        end)

      {:error, reason} ->
        Logger.warning("Failed to load older messages: #{inspect(reason)}")
        socket
    end
  end

  defp load_online_users(socket) do
    case @presence_module.list(
           socket.assigns.provider,
           socket.assigns.society_id,
           socket.assigns.channel_id
         ) do
      {:ok, users} ->
        assign(socket, :online_users, users)

      {:error, _} ->
        assign(socket, :online_users, [])
    end
  end

  defp get_current_user(session) do
    # Extract user from session (stub for now)
    %{
      id: Map.get(session, "user_id", "user_#{:rand.uniform(10_000)}"),
      name: Map.get(session, "user_name", "Anonymous"),
      avatar: nil
    }
  end

  defp get_user_id(session), do: Map.get(session, "user_id", "user_#{:rand.uniform(10_000)}")

  defp generate_message_id, do: "msg_#{System.unique_integer([:positive, :monotonic])}"

  # ----------------------------------------------------------------------------
  # Template
  # ----------------------------------------------------------------------------

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex h-screen bg-gray-900 text-gray-100">
      <!-- Main Chat Area -->
      <div class="flex-1 flex flex-col">
        <!-- Header -->
        <div class="p-4 border-b border-gray-700 flex items-center justify-between">
          <div class="flex items-center space-x-3">
            <.link
              navigate={~p"/llm/#{@provider}"}
              class="text-gray-400 hover:text-gray-100 transition-colors"
            >
              <svg
                class="w-6 h-6"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M10 19l-7-7m0 0l7-7m-7 7h18"
                />
              </svg>
            </.link>
            <div>
              <h1 class="text-xl font-bold">
                <span class="text-gray-500">#</span>{@channel_name}
              </h1>
              <p class="text-sm text-gray-400">{@society_name} · {@provider}</p>
            </div>
          </div>

          <div class="flex items-center space-x-4">
            <span class="text-sm text-gray-400">
              {length(@online_users)} online
            </span>
          </div>
        </div>
        
    <!-- Messages Area -->
        <div
          id="messages-container"
          class="flex-1 overflow-y-auto p-4 space-y-4"
          phx-hook="ScrollToBottom"
        >
          <div id="messages" phx-update="stream">
            <.message_item
              :for={{dom_id, message} <- @streams.messages}
              id={dom_id}
              message={message}
            />
          </div>
          
    <!-- Typing Indicators -->
          <%= if length(@typing_users) > 0 do %>
            <div class="flex items-center space-x-2 text-sm text-gray-400 italic">
              <div class="flex space-x-1">
                <div
                  class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"
                  style="animation-delay: 0ms"
                >
                </div>
                <div
                  class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"
                  style="animation-delay: 150ms"
                >
                </div>
                <div
                  class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"
                  style="animation-delay: 300ms"
                >
                </div>
              </div>
              <span>
                {typing_indicator_text(@typing_users)}
              </span>
            </div>
          <% end %>
        </div>
        
    <!-- Message Input -->
        <div class="p-4 border-t border-gray-700">
          <form phx-submit="send_message" class="flex items-end space-x-2">
            <div class="flex-1">
              <textarea
                id="message-input"
                name="content"
                value={@message_draft}
                phx-change="update_draft"
                phx-hook="MessageInput"
                placeholder={"Message ##{@channel_name}"}
                class="w-full bg-gray-800 border border-gray-600 rounded-lg px-4 py-2 text-white focus:ring-2 focus:ring-blue-500 resize-none"
                rows="1"
                phx-debounce="500"
                phx-blur="typing"
              />
              <p class="text-xs text-gray-500 mt-1">
                Press Enter to send, Shift+Enter for new line
              </p>
            </div>
            <button
              type="submit"
              class="px-6 py-2 bg-blue-600 hover:bg-blue-700 rounded-lg font-medium transition-colors"
            >
              Send
            </button>
          </form>
        </div>
      </div>
      
    <!-- Right Sidebar - Online Users -->
      <div class="w-64 bg-gray-800 border-l border-gray-700 p-4">
        <h2 class="text-sm font-semibold text-gray-300 uppercase tracking-wide mb-4">
          Online - {length(@online_users)}
        </h2>

        <div class="space-y-2">
          <.online_user :for={user <- @online_users} user={user} />
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Component Helpers
  # ----------------------------------------------------------------------------

  defp message_item(assigns) do
    ~H"""
    <div id={@id} class="flex items-start space-x-3 group hover:bg-gray-800 -mx-2 px-2 py-1 rounded">
      <!-- Avatar -->
      <div class="flex-shrink-0 mt-1">
        <div class="w-10 h-10 rounded-full bg-blue-500 flex items-center justify-center text-white font-semibold">
          {avatar_initials(@message)}
        </div>
      </div>
      
    <!-- Message Content -->
      <div class="flex-1 min-w-0">
        <div class="flex items-baseline space-x-2">
          <span class="text-sm font-medium text-gray-100">
            {message_author(@message)}
          </span>
          <span class="text-xs text-gray-500">
            {format_message_time(@message.timestamp)}
          </span>
        </div>
        <div class="text-sm text-gray-300 mt-1 whitespace-pre-wrap break-words">
          {@message.content}
        </div>
      </div>
      
    <!-- Message Actions (visible on hover) -->
      <div class="opacity-0 group-hover:opacity-100 transition-opacity">
        <button class="text-gray-500 hover:text-gray-300 p-1">
          <svg
            class="w-4 h-4"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
            xmlns="http://www.w3.org/2000/svg"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M5 12h.01M12 12h.01M19 12h.01M6 12a1 1 0 11-2 0 1 1 0 012 0zm7 0a1 1 0 11-2 0 1 1 0 012 0zm7 0a1 1 0 11-2 0 1 1 0 012 0z"
            />
          </svg>
        </button>
      </div>
    </div>
    """
  end

  defp online_user(assigns) do
    ~H"""
    <div class="flex items-center space-x-2 p-2 rounded hover:bg-gray-700 transition-colors">
      <div class="relative">
        <div class="w-8 h-8 rounded-full bg-blue-500 flex items-center justify-center text-white text-xs font-semibold">
          {String.first(@user.name || "?")}
        </div>
        <div class="absolute bottom-0 right-0 w-3 h-3 bg-green-500 rounded-full border-2 border-gray-800"></div>
      </div>
      <span class="text-sm text-gray-100 truncate">{@user.name}</span>
    </div>
    """
  end

  defp avatar_initials(message) do
    case message.role do
      :user -> String.first(message.author || "U")
      :assistant -> "AI"
      :system -> "SYS"
      _ -> "?"
    end
  end

  defp message_author(message) do
    case message.role do
      :user -> message.author || "Unknown"
      :assistant -> "AI Assistant"
      :system -> "System"
      _ -> "Unknown"
    end
  end

  defp format_message_time(timestamp) do
    # Format as HH:MM
    Calendar.strftime(timestamp, "%H:%M")
  end

  defp typing_indicator_text(users) do
    case length(users) do
      1 -> "#{hd(users).name} is typing..."
      2 -> "#{hd(users).name} and #{hd(tl(users)).name} are typing..."
      n -> "#{n} people are typing..."
    end
  end
end

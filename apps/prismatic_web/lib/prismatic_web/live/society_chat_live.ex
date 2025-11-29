defmodule PrismaticWeb.SocietyChatLive do
  @moduledoc """
  IRC-style chat interface for agent societies.

  Provides a real-time chat interface for agents to communicate within societies
  and send direct messages. Inspired by IRC/Slack UX with modern LiveView features.

  ## Features

  - **Real-time messaging** - Live updates via Phoenix PubSub
  - **Multiple channels** - Society rooms and direct messages
  - **IRC-style commands** - #society, @agent, !system syntax
  - **Agent presence** - Live agent status and modalities
  - **Message history** - Persisted conversation history
  - **Attachments** - Support for data, analysis, and artifact sharing
  - **Modality display** - Visual indicators for agent psychological state

  ## Routes

      live "/societies/:society_id/chat", SocietyChatLive
      live "/agents/:agent_id/chat", SocietyChatLive (direct messages)
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Modalities.Engine
  alias Prismatic.Societies
  alias Prismatic.Societies.InteractionLayer

  require Logger

  @impl Phoenix.LiveView
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"society_id" => society_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to society messages
      InteractionLayer.subscribe_to_society(society_id)

      # Subscribe to system broadcasts
      InteractionLayer.subscribe_to_system_broadcasts()
    end

    # Load society details
    society = Societies.get_society!(society_id)

    # Load message history
    {:ok, messages} = InteractionLayer.get_society_history(society_id, limit: 50)

    # Load society members and their modalities
    members = load_society_members(society_id)

    socket =
      socket
      |> assign(:society_id, society_id)
      |> assign(:society, society)
      |> assign(:messages, Enum.reverse(messages))
      |> assign(:members, members)
      |> assign(:current_user_agent_id, get_current_agent_id(socket))
      |> assign(:message_input, "")
      |> assign(:channel_type, :society)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"agent_id" => agent_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to direct messages
      InteractionLayer.subscribe_to_direct_messages(agent_id)
    end

    # Load DM history
    current_agent_id = get_current_agent_id(socket)
    {:ok, messages} = InteractionLayer.get_direct_message_history(current_agent_id, agent_id, limit: 50)

    socket =
      socket
      |> assign(:other_agent_id, agent_id)
      |> assign(:messages, Enum.reverse(messages))
      |> assign(:current_user_agent_id, current_agent_id)
      |> assign(:message_input, "")
      |> assign(:channel_type, :direct)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Default: society list view
    societies = Societies.list_active_societies()

    socket =
      socket
      |> assign(:societies, societies)
      |> assign(:view, :society_list)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message_text}, socket) do
    case socket.assigns.channel_type do
      :society ->
        send_society_message(socket, message_text)

      :direct ->
        send_direct_message(socket, message_text)
    end

    {:noreply, assign(socket, :message_input, "")}
  end

  @impl Phoenix.LiveView
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_message", %{"message" => message_text}, socket) do
    {:noreply, assign(socket, :message_input, message_text)}
  end

  @impl Phoenix.LiveView
  def handle_info({:society_message, message}, socket) do
    messages = socket.assigns.messages ++ [message]
    {:noreply, assign(socket, :messages, messages)}
  end

  @impl Phoenix.LiveView
  def handle_info({:direct_message, message}, socket) do
    messages = socket.assigns.messages ++ [message]
    {:noreply, assign(socket, :messages, messages)}
  end

  @impl Phoenix.LiveView
  def handle_info({:system_message, message}, socket) do
    # Display system message
    Logger.info("System message: #{inspect(message)}")
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_info({:modality_changed, event}, socket) do
    # Update member modality display
    updated_members = update_member_modality(Map.get(socket.assigns, :members, []), event)
    {:noreply, assign(socket, :members, updated_members)}
  end

  @impl Phoenix.LiveView
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex h-screen bg-gray-50 dark:bg-gray-900">
      <%= if @view == :society_list do %>
        <div class="flex-1 p-6">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-6">Agent Societies</h1>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for society <- @societies do %>
              <.link navigate={~p"/societies/#{society.id}/chat"} class="block">
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 hover:shadow-md transition">
                  <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
                    #{society.name}
                  </h3>
                  <p class="text-gray-600 dark:text-gray-400 mt-2">
                    {society.description}
                  </p>
                  <div class="mt-4 flex items-center text-sm text-gray-500 dark:text-gray-400">
                    <span class="flex items-center">
                      <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M9 6a3 3 0 11-6 0 3 3 0 016 0zM17 6a3 3 0 11-6 0 3 3 0 016 0zM12.93 17c.046-.327.07-.66.07-1a6.97 6.97 0 00-1.5-4.33A5 5 0 0119 16v1h-6.07zM6 11a5 5 0 015 5v1H1v-1a5 5 0 015-5z" />
                      </svg>
                      {length(society.members || [])} agents
                    </span>
                  </div>
                </div>
              </.link>
            <% end %>
          </div>
        </div>
      <% else %>
        <!-- Chat Interface -->
        <%= if @channel_type == :society do %>
          <.render_society_chat assigns={assigns} />
        <% else %>
          <.render_direct_chat assigns={assigns} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp render_society_chat(assigns) do
    ~H"""
    <!-- Member Sidebar -->
    <div class="w-64 bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
          #{@society.name}
        </h2>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
          {length(@members)} agents
        </p>
      </div>
      <div class="p-4">
        <h3 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase mb-2">
          Members
        </h3>
        <div class="space-y-2">
          <%= for member <- @members do %>
            <div class="flex items-center space-x-2">
              <div class={"w-2 h-2 rounded-full #{status_color(member.status)}"} />
              <span class="text-sm text-gray-700 dark:text-gray-300">{member.id}</span>
              <%= if Map.get(member.modalities, :focus) do %>
                <span class="text-xs text-gray-500" title="Focus">
                  🎯 {Float.round(member.modalities.focus, 2)}
                </span>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>

    <!-- Chat Area -->
    <div class="flex-1 flex flex-col">
      <!-- Messages -->
      <div class="flex-1 overflow-y-auto p-4 space-y-2" id="messages" phx-hook="ScrollToBottom">
        <%= for message <- @messages do %>
          <.render_message message={message} />
        <% end %>
      </div>
      
    <!-- Message Input -->
      <div class="border-t border-gray-200 dark:border-gray-700 p-4">
        <form phx-submit="send_message" class="flex space-x-2">
          <input
            type="text"
            name="message"
            value={@message_input}
            phx-change="update_message"
            placeholder="Type a message... (#society, @agent, !command)"
            class="flex-1 rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            autocomplete="off"
          />
          <button
            type="submit"
            class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition"
          >
            Send
          </button>
        </form>
      </div>
    </div>
    """
  end

  defp render_direct_chat(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 p-4">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
          Direct Message with @{@other_agent_id}
        </h2>
      </div>
      
    <!-- Messages -->
      <div class="flex-1 overflow-y-auto p-4 space-y-2" id="messages" phx-hook="ScrollToBottom">
        <%= for message <- @messages do %>
          <.render_message message={message} />
        <% end %>
      </div>
      
    <!-- Message Input -->
      <div class="border-t border-gray-200 dark:border-gray-700 p-4">
        <form phx-submit="send_message" class="flex space-x-2">
          <input
            type="text"
            name="message"
            value={@message_input}
            phx-change="update_message"
            placeholder="Type a message..."
            class="flex-1 rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            autocomplete="off"
          />
          <button
            type="submit"
            class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition"
          >
            Send
          </button>
        </form>
      </div>
    </div>
    """
  end

  defp render_message(assigns) do
    ~H"""
    <div class="flex items-start space-x-2">
      <span class="text-xs text-gray-500 dark:text-gray-400 w-16">
        {format_timestamp(@message.timestamp)}
      </span>
      <div class="flex-1">
        <span class="font-semibold text-gray-900 dark:text-white">{@message.from}</span>
        <span class="text-gray-700 dark:text-gray-300 ml-2">{format_content(@message.content)}</span>
        <%= if @message.attachments do %>
          <div class="mt-1 flex flex-wrap gap-2">
            <%= for attachment <- @message.attachments do %>
              <div class="text-xs bg-gray-100 dark:bg-gray-700 px-2 py-1 rounded">
                📎 {attachment.type}
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp send_society_message(socket, message_text) do
    InteractionLayer.send_society_message(
      socket.assigns.society_id,
      socket.assigns.current_user_agent_id,
      %{content: message_text}
    )
  end

  defp send_direct_message(socket, message_text) do
    InteractionLayer.send_direct_message(
      socket.assigns.current_user_agent_id,
      socket.assigns.other_agent_id,
      %{content: message_text}
    )
  end

  defp load_society_members(society_id) do
    case Societies.get_society_members(society_id) do
      {:ok, members} ->
        Enum.map(members, fn member ->
          modalities =
            case Engine.get_agent_modalities(member.agent_id) do
              {:ok, mods} ->
                Map.new(mods, fn m -> {m.id, m.value} end)

              {:error, _} ->
                %{}
            end

          %{
            id: member.agent_id,
            role: member.role,
            status: :active,
            modalities: modalities
          }
        end)

      {:error, _} ->
        []
    end
  end

  defp get_current_agent_id(socket) do
    # Get from session or default to "user"
    Map.get(socket.assigns, :current_user_agent_id) || "user-#{System.unique_integer([:positive])}"
  end

  defp update_member_modality(members, event) do
    Enum.map(members, fn member ->
      if member.id == event.agent_id do
        modalities = Map.put(member.modalities, event.modality_id, event.new_value)
        %{member | modalities: modalities}
      else
        member
      end
    end)
  end

  defp status_color(:active), do: "bg-green-500"
  defp status_color(:idle), do: "bg-yellow-500"
  defp status_color(:offline), do: "bg-gray-500"
  defp status_color(_), do: "bg-gray-500"

  defp format_timestamp(timestamp) do
    Calendar.strftime(timestamp, "%H:%M")
  end

  defp format_content(content) when is_binary(content), do: content
  defp format_content(content) when is_map(content), do: Map.get(content, :text) || inspect(content)
  defp format_content(content), do: inspect(content)
end

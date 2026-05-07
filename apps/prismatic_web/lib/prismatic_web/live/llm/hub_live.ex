defmodule PrismaticWeb.LLM.HubLive do
  @moduledoc """
  IRC-style LLM Hub interface with provider selection, society list, and channel browsing.

  This LiveView serves as the landing page for the LLM interface at /llm and /llm/:provider.
  It provides a left sidebar with provider switcher, society list, and channel list,
  and a right panel showing welcome/empty state with recent activity.

  ## Routes

  - `/llm` - Default hub (uses first configured provider)
  - `/llm/:provider` - Hub for specific provider (openai, anthropic, ollama, etc.)

  ## Socket Assigns

  - `current_provider` - Currently selected provider atom
  - `providers` - List of configured providers
  - `societies` - List of available societies for current provider
  - `channels` - Map of society_id => channels for current provider
  - `recent_messages` - List of recent messages across all channels (max 50)
  - `user_status` - Map of user presence/typing status

  ## Events

  - `change_provider` - Switch to different provider (preserves state)
  - `join_channel` - Navigate to specific channel
  - `create_society` - Create new society (if allowed)
  - `create_channel` - Create new channel in society

  ## Streaming

  Uses phx-update="stream" for:
  - Recent messages list (efficient updates)
  - Society/channel lists (dynamic updates)

  ## Behaviour Integration

  Uses dependency injection via Application config:

      config :prismatic_web, PrismaticWeb.LLM.HubLive,
        society_directory: PrismaticWeb.LLM.SocietyDirectory.Stub,
        chat_log: PrismaticWeb.LLM.ChatLog.Stub,
        presence: PrismaticWeb.LLM.Presence.Stub

  Default implementations are stubs for offline development.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  # Behaviour modules (configured via Application env)
  @society_directory_module Application.compile_env(
                              :prismatic_web,
                              [__MODULE__, :society_directory],
                              PrismaticWeb.LLM.SocietyDirectory.Stub
                            )

  @chat_log_module Application.compile_env(
                     :prismatic_web,
                     [__MODULE__, :chat_log],
                     PrismaticWeb.LLM.ChatLog.Stub
                   )

  @default_provider :openai
  @recent_messages_limit 50
  @allowed_providers ~w(openai anthropic ollama lm_studio mock)

  defp safe_provider_atom(provider_str) when is_binary(provider_str) do
    if provider_str in @allowed_providers do
      String.to_existing_atom(provider_str)
    else
      @default_provider
    end
  end

  # ----------------------------------------------------------------------------
  # Lifecycle Callbacks
  # ----------------------------------------------------------------------------

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"provider" => provider_str}, _session, socket) do
    provider = safe_provider_atom(provider_str)

    if connected?(socket) do
      # Subscribe to presence updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:presence")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:societies")
    end

    socket =
      socket
      |> assign_providers()
      |> assign(:current_provider, provider)
      |> load_societies()
      |> load_channels()
      |> load_recent_messages()
      |> stream(:recent_messages, [])

    {:ok, socket}
  end

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Default to first configured provider
    mount(%{"provider" => Atom.to_string(@default_provider)}, nil, socket)
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"provider" => provider_str}, _uri, socket) do
    provider = safe_provider_atom(provider_str)

    socket =
      if provider == socket.assigns.current_provider do
        socket
      else
        socket
        |> assign(:current_provider, provider)
        |> load_societies()
        |> load_channels()
        |> load_recent_messages()
      end

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ----------------------------------------------------------------------------
  # Event Handlers
  # ----------------------------------------------------------------------------

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_provider", %{"provider" => provider_str}, socket) do
    provider = safe_provider_atom(provider_str)

    # Use push_navigate to preserve scroll position and state
    {:noreply, push_navigate(socket, to: ~p"/llm/#{provider}")}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("join_channel", %{"society" => society_id, "channel" => channel_id}, socket) do
    provider = socket.assigns.current_provider

    # Navigate to channel room
    {:noreply,
     push_navigate(socket,
       to: ~p"/llm/#{provider}/#{society_id}/#{channel_id}"
     )}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("create_society", %{"name" => name, "description" => desc}, socket) do
    provider = socket.assigns.current_provider

    case @society_directory_module.create_society(provider, name, desc) do
      {:ok, _society} ->
        socket =
          socket
          |> put_flash(:info, "Society '#{name}' created successfully")
          |> load_societies()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create society: #{reason}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("create_channel", %{"society" => society_id, "name" => name}, socket) do
    provider = socket.assigns.current_provider

    case @society_directory_module.create_channel(provider, society_id, name) do
      {:ok, _channel} ->
        socket =
          socket
          |> put_flash(:info, "Channel '#{name}' created successfully")
          |> load_channels()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create channel: #{reason}")}
    end
  end

  # ----------------------------------------------------------------------------
  # PubSub Message Handlers
  # ----------------------------------------------------------------------------

  @impl true
  def handle_info({:new_message, message}, socket) do
    # Stream new message to recent messages (at end)
    {:noreply, stream_insert(socket, :recent_messages, message, at: -1)}
  end

  def handle_info({:presence_update, user_status}, socket) do
    {:noreply, assign(socket, :user_status, user_status)}
  end

  def handle_info({:society_created, _society}, socket) do
    {:noreply, load_societies(socket)}
  end

  def handle_info({:channel_created, _channel}, socket) do
    {:noreply, load_channels(socket)}
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp assign_providers(socket) do
    # Load configured providers from application config
    providers =
      :prismatic_web
      |> Application.get_env(PrismaticWeb.LLM.Providers, [])
      |> Keyword.keys()

    assign(socket, :providers, providers)
  end

  defp load_societies(socket) do
    provider = socket.assigns.current_provider

    case @society_directory_module.list_societies(provider) do
      {:ok, societies} ->
        assign(socket, :societies, societies)

      {:error, reason} ->
        Logger.warning("Failed to load societies for #{provider}: #{inspect(reason)}")
        assign(socket, :societies, [])
    end
  end

  defp load_channels(socket) do
    provider = socket.assigns.current_provider
    societies = socket.assigns.societies

    # Load channels for each society
    channels =
      Enum.reduce(societies, %{}, fn society, acc ->
        case @society_directory_module.list_channels(provider, society.id) do
          {:ok, channels} ->
            Map.put(acc, society.id, channels)

          {:error, _} ->
            Map.put(acc, society.id, [])
        end
      end)

    assign(socket, :channels, channels)
  end

  defp load_recent_messages(socket) do
    provider = socket.assigns.current_provider

    case @chat_log_module.fetch_recent(provider, @recent_messages_limit) do
      {:ok, messages} ->
        # Initialize stream with recent messages
        Enum.reduce(messages, socket, fn message, acc ->
          stream_insert(acc, :recent_messages, message, at: -1)
        end)

      {:error, reason} ->
        Logger.warning("Failed to load recent messages: #{inspect(reason)}")
        socket
    end
  end

  # ----------------------------------------------------------------------------
  # Template
  # ----------------------------------------------------------------------------

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex h-screen bg-gray-900 text-gray-100">
      <!-- Left Sidebar -->
      <div class="w-80 bg-gray-800 border-r border-gray-700 flex flex-col">
        <!-- Provider Switcher -->
        <div class="p-4 border-b border-gray-700">
          <.provider_switcher
            current_provider={@current_provider}
            providers={@providers}
          />
        </div>
        
    <!-- Societies & Channels -->
        <div class="flex-1 overflow-y-auto">
          <.society_list
            societies={@societies}
            channels={@channels}
            current_provider={@current_provider}
          />
        </div>
        
    <!-- User Status -->
        <div class="p-4 border-t border-gray-700">
          <.user_status_bar user_status={Map.get(assigns, :user_status, %{})} />
        </div>
      </div>
      
    <!-- Right Panel - Welcome/Empty State -->
      <div class="flex-1 flex flex-col">
        <!-- Header -->
        <div class="p-4 border-b border-gray-700">
          <h1 class="text-2xl font-bold">LLM Hub - {format_provider(@current_provider)}</h1>
          <p class="text-gray-400 text-sm">
            Select a channel to start chatting, or create a new society
          </p>
        </div>
        
    <!-- Recent Activity -->
        <div class="flex-1 overflow-y-auto p-4">
          <h2 class="text-lg font-semibold mb-4">Recent Activity</h2>

          <div id="recent-messages" phx-update="stream" class="space-y-2">
            <.recent_message_item
              :for={{dom_id, message} <- @streams.recent_messages}
              id={dom_id}
              message={message}
            />
          </div>

          <%= if Enum.empty?(@streams.recent_messages) do %>
            <div class="text-center text-gray-500 py-12">
              <p class="text-lg">No recent activity</p>
              <p class="text-sm mt-2">Join a channel to start chatting</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Component Helpers
  # ----------------------------------------------------------------------------

  defp provider_switcher(assigns) do
    ~H"""
    <div>
      <label class="block text-sm font-medium text-gray-300 mb-2">Provider</label>
      <select
        class="w-full bg-gray-700 border border-gray-600 rounded px-3 py-2 text-white focus:ring-4 focus:ring-blue-500"
        phx-change="change_provider"
        name="provider"
      >
        <%= for provider <- @providers do %>
          <option value={provider} selected={provider == @current_provider}>
            {format_provider(provider)}
          </option>
        <% end %>
      </select>
    </div>
    """
  end

  defp society_list(assigns) do
    ~H"""
    <div class="py-2">
      <%= for society <- @societies do %>
        <div class="mb-4">
          <div class="px-4 py-2 font-semibold text-gray-300 text-sm uppercase tracking-wide">
            {society.name}
          </div>

          <%= for channel <- Map.get(@channels, society.id, []) do %>
            <button
              class="w-full text-left px-6 py-2 hover:bg-gray-700 transition-colors flex items-center space-x-2"
              phx-click="join_channel"
              phx-value-society={society.id}
              phx-value-channel={channel.id}
            >
              <span class="text-gray-400">#</span>
              <span class="text-gray-100">{channel.name}</span>
              <%= if channel.unread_count > 0 do %>
                <span class="ml-auto bg-blue-500 text-white text-xs rounded-full px-2 py-0.5">
                  {channel.unread_count}
                </span>
              <% end %>
            </button>
          <% end %>
        </div>
      <% end %>

      <%= if Enum.empty?(@societies) do %>
        <div class="px-4 py-8 text-center text-gray-500">
          <p class="text-sm">No societies available</p>
          <p class="text-xs mt-1">Create one to get started</p>
        </div>
      <% end %>
    </div>
    """
  end

  defp user_status_bar(assigns) do
    ~H"""
    <div class="flex items-center space-x-3">
      <div class="flex-shrink-0">
        <div class="w-10 h-10 rounded-full bg-blue-500 flex items-center justify-center text-white font-semibold">
          U
        </div>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-100 truncate">User</p>
        <p class="text-xs text-gray-400">Online</p>
      </div>
    </div>
    """
  end

  defp recent_message_item(assigns) do
    ~H"""
    <div id={@id} class="p-3 bg-gray-800 rounded hover:bg-gray-700 transition-colors cursor-pointer">
      <div class="flex items-start space-x-3">
        <div class="flex-shrink-0">
          <div class="w-8 h-8 rounded-full bg-blue-500 flex items-center justify-center text-white text-xs font-semibold">
            {String.first(@message.author || "?")}
          </div>
        </div>
        <div class="flex-1 min-w-0">
          <div class="flex items-baseline space-x-2">
            <span class="text-sm font-medium text-gray-100">{@message.author}</span>
            <span class="text-xs text-gray-500">
              in #{@message.channel} · {format_timestamp(@message.timestamp)}
            </span>
          </div>
          <p class="text-sm text-gray-300 mt-1 truncate">{@message.content}</p>
        </div>
      </div>
    </div>
    """
  end

  defp format_provider(provider) when is_atom(provider) do
    provider
    |> Atom.to_string()
    |> String.capitalize()
  end

  defp format_timestamp(timestamp) do
    # Format timestamp as relative time
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff = DateTime.diff(now, timestamp, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end
end

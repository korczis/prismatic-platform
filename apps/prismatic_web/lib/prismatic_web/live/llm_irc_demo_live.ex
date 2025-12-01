defmodule PrismaticWeb.LlmIrcDemoLive do
  @moduledoc """
  Demonstration LiveView for IRC-style LLM interface components.

  This module showcases all IRC-style components with realistic data
  and interaction patterns. Use this as a reference for building
  production LLM chat interfaces.

  ## Features

  - Multi-provider support (Claude, ChatGPT, Ollama, LM Studio)
  - Society and channel organization
  - Real-time message streaming
  - Typing indicators
  - Unread message counts
  - Auto-scrolling message history
  - Responsive design (mobile/tablet/desktop)
  - Dark mode support
  - Accessibility compliance

  ## Route

  Mount at `/llm-irc-demo` in your router:

      live "/llm-irc-demo", LlmIrcDemoLive
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.LlmIrcComponents

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "LLM IRC Demo")
     |> assign(:current_provider, :claude)
     |> assign(:available_providers, [:claude, :chatgpt, :ollama, :lm_studio])
     |> assign(:societies, mock_societies())
     |> assign(:current_society, nil)
     |> assign(:channels, [])
     |> assign(:current_channel, nil)
     |> stream(:messages, [])
     |> assign(:input_value, "")
     |> assign(:streaming, false)
     |> assign(:typing, false)
     |> assign(:loading_societies, false)
     |> assign(:loading_history, false)
     |> assign(:search_query, "")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider}, socket) do
    {:noreply, assign(socket, :current_provider, String.to_existing_atom(provider))}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_society", %{"society-id" => id}, socket) do
    society = Enum.find(socket.assigns.societies, &(&1.id == id))
    channels = mock_channels(id)

    {:noreply,
     socket
     |> assign(:current_society, society)
     |> assign(:channels, channels)
     |> assign(:current_channel, nil)
     |> stream(:messages, [], reset: true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_channel", %{"channel-id" => id}, socket) do
    channel = Enum.find(socket.assigns.channels, &(&1.id == id))
    messages = mock_messages(id)

    {:noreply,
     socket
     |> assign(:current_channel, channel)
     |> stream(:messages, messages, reset: true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_societies", %{"search_query" => query}, socket) do
    {:noreply, assign(socket, :search_query, query)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_input", %{"message" => value}, socket) do
    {:noreply, assign(socket, :input_value, value)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => content}, socket) do
    trimmed = String.trim(content)

    if trimmed != "" && socket.assigns.current_channel do
      # Add user message
      user_message = %{
        id: generate_id(),
        role: :user,
        content: trimmed,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        avatar_url: nil
      }

      # Simulate streaming response
      Process.send_after(self(), :start_typing, 500)
      Process.send_after(self(), {:add_assistant_message, trimmed}, 2000)

      {:noreply,
       socket
       |> stream_insert(:messages, user_message)
       |> assign(:input_value, "")
       |> assign(:streaming, true)}
    else
      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_history", _params, socket) do
    # Simulate loading more history
    {:noreply, assign(socket, :loading_history, true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_conversation", _params, socket) do
    {:noreply,
     socket
     |> stream(:messages, [], reset: true)
     |> assign(:input_value, "")}
  end

  @impl true
  def handle_info(:start_typing, socket) do
    {:noreply, assign(socket, :typing, true)}
  end

  def handle_info({:add_assistant_message, user_content}, socket) do
    assistant_message = %{
      id: generate_id(),
      role: :assistant,
      content: generate_response(user_content),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      avatar_url: nil
    }

    {:noreply,
     socket
     |> stream_insert(:messages, assistant_message)
     |> assign(:typing, false)
     |> assign(:streaming, false)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Top toolbar -->
      <div class="flex-none bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="p-4 flex items-center justify-between">
          <div class="flex items-center gap-4">
            <h1 class="text-xl font-bold text-gray-900 dark:text-white">
              LLM IRC Demo
            </h1>
            <.provider_switcher
              current_provider={@current_provider}
              providers={@available_providers}
              on_change={JS.push("select_provider")}
            />
          </div>

          <button
            type="button"
            phx-click="new_conversation"
            class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Chat
          </button>
        </div>
      </div>
      
    <!-- Main content area -->
      <div class="flex-1 flex overflow-hidden">
        <!-- Left sidebar: Societies & Channels -->
        <div class="w-80 flex-none border-r border-gray-200 dark:border-gray-700 overflow-hidden flex flex-col">
          <.society_list
            societies={filtered_societies(@societies, @search_query)}
            current_society={@current_society}
            loading={@loading_societies}
            search_query={@search_query}
            on_select={JS.push("select_society")}
            on_search={JS.push("search_societies")}
          />

          <%= if @current_society && !Enum.empty?(@channels) do %>
            <.channel_list
              channels={@channels}
              current_channel={@current_channel}
              on_select={JS.push("select_channel")}
            />
          <% end %>
        </div>
        
    <!-- Center: Message area -->
        <div class="flex-1 flex flex-col overflow-hidden">
          <%= if @current_channel do %>
            <%= if Enum.empty?(@messages) do %>
              <.empty_state
                title="Start a conversation"
                description={"Ask #{provider_label(@current_provider)} anything about #{@current_channel.name}"}
                cta_label="Send your first message"
                cta_action={JS.focus(to: "#message-input")}
                icon="hero-chat-bubble-left-right"
                recent_topics={[
                  %{id: "1", title: "How do I optimize queries?"},
                  %{id: "2", title: "Best practices for authentication"},
                  %{id: "3", title: "Debugging LiveView issues"}
                ]}
              />
            <% else %>
              <.message_stream
                streams={@streams}
                typing={@typing}
                loading_history={@loading_history}
                on_load_history={JS.push("load_history")}
              />
            <% end %>

            <.input_bar
              value={@input_value}
              placeholder={"Message #{@current_channel.name}..."}
              disabled={@streaming}
              on_submit={JS.push("send_message")}
              on_change={JS.push("update_input")}
              show_shortcuts={true}
              max_length={4000}
            />
          <% else %>
            <.empty_state
              title="No channel selected"
              description="Select a channel from the sidebar to start chatting"
              cta_label="Browse Societies"
              cta_action={JS.focus(to: "#society-search")}
              icon="hero-chat-bubble-left-ellipsis"
            />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp filtered_societies(societies, ""), do: societies

  defp filtered_societies(societies, query) do
    normalized_query = String.downcase(query)

    Enum.filter(societies, fn society ->
      String.contains?(String.downcase(society.name), normalized_query) ||
        String.contains?(String.downcase(society.description), normalized_query)
    end)
  end

  defp provider_label(:claude), do: "Claude"
  defp provider_label(:chatgpt), do: "ChatGPT"
  defp provider_label(:ollama), do: "Ollama"
  defp provider_label(:lm_studio), do: "LM Studio"
  defp provider_label(_), do: "AI"

  defp generate_id do
    16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  defp generate_response(user_content) do
    """
    I understand you're asking about: "#{user_content}"

    This is a demo response showing how the IRC-style interface handles messages.
    In production, this would connect to actual LLM providers like Claude, ChatGPT,
    Ollama, or LM Studio.

    Features demonstrated:
    - Markdown formatting with `code blocks`
    - Multi-line responses
    - Copy-to-clipboard functionality
    - Typing indicators
    - Auto-scrolling
    """
  end

  # ============================================================================
  # MOCK DATA
  # ============================================================================

  defp mock_societies do
    [
      %{
        id: "soc-1",
        name: "Engineering",
        description: "Software development and architecture discussions",
        channel_count: 5
      },
      %{
        id: "soc-2",
        name: "Data Science",
        description: "ML, AI, and data analysis",
        channel_count: 3
      },
      %{
        id: "soc-3",
        name: "Product",
        description: "Product strategy and roadmap planning",
        channel_count: 4
      },
      %{
        id: "soc-4",
        name: "Security",
        description: "Security research and best practices",
        channel_count: 2
      }
    ]
  end

  defp mock_channels("soc-1") do
    [
      %{
        id: "ch-1",
        name: "elixir",
        unread_count: 3,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-2",
        name: "phoenix",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-3",
        name: "liveview",
        unread_count: 7,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-4",
        name: "architecture",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-5",
        name: "database",
        unread_count: 1,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    ]
  end

  defp mock_channels("soc-2") do
    [
      %{
        id: "ch-6",
        name: "machine-learning",
        unread_count: 2,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-7",
        name: "nlp",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-8",
        name: "data-viz",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    ]
  end

  defp mock_channels("soc-3") do
    [
      %{
        id: "ch-9",
        name: "roadmap",
        unread_count: 5,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-10",
        name: "user-research",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-11",
        name: "metrics",
        unread_count: 2,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-12",
        name: "feedback",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    ]
  end

  defp mock_channels("soc-4") do
    [
      %{
        id: "ch-13",
        name: "vulnerabilities",
        unread_count: 1,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      },
      %{
        id: "ch-14",
        name: "compliance",
        unread_count: 0,
        last_message_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    ]
  end

  defp mock_channels(_), do: []

  defp mock_messages(_channel_id) do
    # Return empty for now - messages are generated through interaction
    []
  end
end

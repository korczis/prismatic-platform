defmodule PrismaticWeb.IdeLive.Browser do
  @moduledoc """
  Browser component for IDE workspace.

  Displays hierarchical tree of:
  - Societies → Agents → Conversations → Threads → Turns
  - Prompts → {slug} → {versions}
  - Blackboard Scopes

  Features:
  - Alt+Click to open new browser pane
  - Keyboard navigation (↑/↓/Enter)
  - Real-time updates from PubSub
  - Expandable tree nodes
  """

  use PrismaticWeb, :live_component

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmSocieties
  alias PrismaticWeb.Schemas.LlmThreads
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @impl true
  def mount(socket) do
    {:ok,
     assign(socket,
       expanded_nodes: MapSet.new(),
       tree_data: %{},
       loading: false
     )}
  end

  @impl true
  def update(%{pane_id: pane_id, selected: selected, active: active}, socket) do
    socket =
      assign(socket,
        pane_id: pane_id,
        selected: selected,
        active: active
      )

    # Load tree data if not already loaded
    socket =
      if map_size(socket.assigns.tree_data) == 0 do
        load_tree_data(socket)
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  def handle_event("node:expand", %{"node_id" => node_id}, socket) do
    expanded = MapSet.put(socket.assigns.expanded_nodes, node_id)
    socket = assign(socket, expanded_nodes: expanded)

    # Load children if needed
    socket = load_node_children(socket, node_id)

    {:noreply, socket}
  end

  @impl true
  def handle_event("node:collapse", %{"node_id" => node_id}, socket) do
    expanded = MapSet.delete(socket.assigns.expanded_nodes, node_id)
    {:noreply, assign(socket, expanded_nodes: expanded)}
  end

  @impl true
  def handle_event("node:select", %{"node_id" => node_id, "node_type" => node_type, "alt_key" => alt_key}, socket) do
    if alt_key == "true" do
      # Alt+Click: Open new browser pane
      send(self(), {:pane_new, %{type: "browser", data: %{type: node_type, id: node_id}}})
    else
      # Regular click: Select in current pane
      send(self(), {:browser_select, %{type: node_type, id: node_id}})
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("node:refresh", %{"node_id" => node_id}, socket) do
    socket = refresh_node(socket, node_id)
    {:noreply, socket}
  end

  # Private functions

  defp load_tree_data(socket) do
    assign(socket, loading: true)

    tree_data = %{
      "societies" => %{
        id: "societies",
        type: "root",
        name: "Societies",
        icon: "user-group",
        children: load_societies(),
        expanded: false
      },
      "prompts" => %{
        id: "prompts",
        type: "root",
        name: "Prompts",
        icon: "document-text",
        children: load_prompts(),
        expanded: false
      },
      "blackboard" => %{
        id: "blackboard",
        type: "root",
        name: "Blackboard",
        icon: "clipboard-list",
        children: load_blackboard_scopes(),
        expanded: false
      }
    }

    assign(socket,
      tree_data: tree_data,
      loading: false
    )
  end

  defp load_societies do
    # TODO: Replace with actual database query
    case Repo.all(LlmSocieties) do
      societies when is_list(societies) ->
        Enum.map(societies, fn society ->
          %{
            id: society.id,
            type: "society",
            name: society.name,
            icon: "user-group",
            description: society.description,
            children: [],
            has_children: true
          }
        end)

      _ ->
        []
    end
  rescue
    _ ->
      # Fallback to mock data if schema doesn't exist
      [
        %{
          id: "society-1",
          type: "society",
          name: "Core Operations",
          icon: "user-group",
          description: "Main operational society",
          children: [],
          has_children: true
        },
        %{
          id: "society-2",
          type: "society",
          name: "Research",
          icon: "user-group",
          description: "Research and development",
          children: [],
          has_children: true
        }
      ]
  end

  defp load_prompts do
    # TODO: Replace with actual prompt library query
    [
      %{
        id: "prompt-investigation",
        type: "prompt",
        name: "Investigation Frame",
        icon: "search",
        description: "Framework for investigation tasks",
        children: [],
        has_children: true
      },
      %{
        id: "prompt-summarizer",
        type: "prompt",
        name: "Content Summarizer",
        icon: "document-duplicate",
        description: "Summarize long content",
        children: [],
        has_children: true
      }
    ]
  end

  defp load_blackboard_scopes do
    # TODO: Replace with actual blackboard query
    [
      %{
        id: "bb-global",
        type: "blackboard_scope",
        name: "Global",
        icon: "globe",
        description: "Global knowledge scope",
        children: [],
        has_children: true
      },
      %{
        id: "bb-conversations",
        type: "blackboard_scope",
        name: "Conversations",
        icon: "chat",
        description: "Conversation-scoped knowledge",
        children: [],
        has_children: true
      }
    ]
  end

  defp load_node_children(socket, node_id) do
    _tree_data = socket.assigns.tree_data

    # Update tree_data with loaded children based on node type
    case String.split(node_id, "-") do
      ["society", society_id] ->
        children = load_agents_for_society(society_id)
        update_node_children(socket, node_id, children)

      ["agent", agent_id] ->
        children = load_conversations_for_agent(agent_id)
        update_node_children(socket, node_id, children)

      ["conversation", conversation_id] ->
        children = load_threads_for_conversation(conversation_id)
        update_node_children(socket, node_id, children)

      ["thread", thread_id] ->
        children = load_turns_for_thread(thread_id)
        update_node_children(socket, node_id, children)

      ["prompt", prompt_slug] ->
        children = load_prompt_versions(prompt_slug)
        update_node_children(socket, node_id, children)

      _ ->
        socket
    end
  end

  defp load_agents_for_society(society_id) do
    # TODO: Replace with actual database query
    [
      %{
        id: "agent-#{society_id}-1",
        type: "agent",
        name: "Claude Sonnet",
        icon: "cpu-chip",
        provider: "anthropic",
        model: "claude-3-sonnet-20240229",
        children: [],
        has_children: true
      },
      %{
        id: "agent-#{society_id}-2",
        type: "agent",
        name: "GPT-4",
        icon: "cpu-chip",
        provider: "openai",
        model: "gpt-4",
        children: [],
        has_children: true
      }
    ]
  end

  defp load_conversations_for_agent(agent_id) do
    # TODO: Replace with actual database query
    [
      %{
        id: "conversation-#{agent_id}-1",
        type: "conversation",
        name: "Investigation Task #1",
        icon: "chat-bubble-left-right",
        status: "active",
        created_at: "2024-01-15",
        children: [],
        has_children: true
      },
      %{
        id: "conversation-#{agent_id}-2",
        type: "conversation",
        name: "Analysis Session",
        icon: "chat-bubble-left-right",
        status: "completed",
        created_at: "2024-01-14",
        children: [],
        has_children: true
      }
    ]
  end

  defp load_threads_for_conversation(conversation_id) do
    # TODO: Replace with actual database query
    [
      %{
        id: "thread-#{conversation_id}-1",
        type: "thread",
        name: "Main Discussion",
        icon: "chat-bubble",
        turn_count: 8,
        status: "active",
        children: [],
        has_children: true
      },
      %{
        id: "thread-#{conversation_id}-2",
        type: "thread",
        name: "Follow-up Questions",
        icon: "chat-bubble",
        turn_count: 3,
        status: "completed",
        children: [],
        has_children: true
      }
    ]
  end

  defp load_turns_for_thread(thread_id) do
    # TODO: Replace with actual database query
    [
      %{
        id: "turn-#{thread_id}-1",
        type: "turn",
        name: "User: Initial question",
        icon: "user",
        role: "user",
        timestamp: "10:30 AM",
        children: [],
        has_children: false
      },
      %{
        id: "turn-#{thread_id}-2",
        type: "turn",
        name: "Assistant: Analysis",
        icon: "cpu-chip",
        role: "assistant",
        timestamp: "10:31 AM",
        children: [],
        has_children: false
      }
    ]
  end

  defp load_prompt_versions(prompt_slug) do
    # TODO: Replace with actual prompt versions query
    [
      %{
        id: "prompt-version-#{prompt_slug}-1",
        type: "prompt_version",
        name: "v1.2.0",
        icon: "tag",
        semver: "1.2.0",
        author: "admin",
        created_at: "2024-01-15",
        children: [],
        has_children: false
      },
      %{
        id: "prompt-version-#{prompt_slug}-2",
        type: "prompt_version",
        name: "v1.1.0",
        icon: "tag",
        semver: "1.1.0",
        author: "admin",
        created_at: "2024-01-10",
        children: [],
        has_children: false
      }
    ]
  end

  defp update_node_children(socket, _node_id, _children) do
    # This would update the tree_data with new children
    # For now, just return the socket as we're using mock data
    socket
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="h-full border-r border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800">
      <div class="p-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Browser</h3>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          Navigate societies, agents, and conversations
        </p>
        <!-- TODO: Implement tree navigation -->
        <div class="mt-4 text-sm text-gray-500">
          Browser component coming soon...
        </div>
      </div>
    </div>
    """
  end

  defp refresh_node(socket, _node_id) do
    # Refresh specific node data
    socket
  end

  # NOTE: Reserved for future UI enhancements with custom SVG icons
  @doc false
  defp get_icon_svg(icon_name) do
    case icon_name do
      "user-group" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" d="M18 18.72a9.094 9.094 0 003.741-.479 3 3 0 00-4.682-2.72m.94 3.198l.001.031c0 .225-.012.447-.037.666A11.944 11.944 0 0112 21c-2.17 0-4.207-.576-5.963-1.584A6.062 6.062 0 016 18.719m12 0a5.971 5.971 0 00-.941-3.197m0 0A5.995 5.995 0 0012 12.75a5.995 5.995 0 00-5.058 2.772m0 0a3 3 0 00-4.681 2.72 8.986 8.986 0 003.74.477m.94-3.197a5.971 5.971 0 00-.94 3.197M15 6.75a3 3 0 11-6 0 3 3 0 016 0zm6 3a2.25 2.25 0 11-4.5 0 2.25 2.25 0 014.5 0zm-13.5 0a2.25 2.25 0 11-4.5 0 2.25 2.25 0 014.5 0z" />)

      "cpu-chip" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" d="M8.25 3v1.5M4.5 8.25H3m18 0h-1.5M4.5 12H3m18 0h-1.5m-16.5 3.75H3m18 0h-1.5M8.25 19.5V21M12 3v1.5m0 15V21m3.75-18v1.5m0 15V21m-9-1.5h10.5a2.25 2.25 0 002.25-2.25V6.75a2.25 2.25 0 00-2.25-2.25H6.75A2.25 2.25 0 004.5 6.75v10.5a2.25 2.25 0 002.25 2.25zm.75-12h9v9h-9v-9z" />)

      "chat-bubble-left-right" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" d="M20.25 8.511c.884.284 1.5 1.128 1.5 2.097v4.286c0 1.136-.847 2.1-1.98 2.193-.34.027-.68.052-1.02.072v3.091l-3-3c-1.354 0-2.694-.055-4.02-.163a2.115 2.115 0 01-.825-.242m9.345-8.334a2.126 2.126 0 00-.476-.095 48.64 48.64 0 00-8.048 0c-1.131.094-1.976 1.057-1.976 2.192v4.286c0 .837.46 1.58 1.155 1.951m9.345-8.334V6.637c0-1.621-1.152-3.026-2.76-3.235A48.455 48.455 0 0011.25 3c-2.115 0-4.198.137-6.24.402-1.608.209-2.76 1.614-2.76 3.235v6.226c0 1.621 1.152 3.026 2.76 3.235.577.075 1.157.14 1.74.194V21l4.155-4.155" />)

      "document-text" ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m2.25 0H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9z" />)

      _ ->
        ~s(<path stroke-linecap="round" stroke-linejoin="round" d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m0 12.75h7.5m-7.5 3H12M10.5 2.25H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9z" />)
    end
  end
end

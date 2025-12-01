defmodule PrismaticWeb.AgentDetailLive do
  @moduledoc """
  LiveView for individual agent detail pages with interaction capabilities.

  Provides a comprehensive interface for:
  - Agent information and metadata
  - Chat/interaction with the agent
  - Performance metrics and history
  - Agent management controls
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.AgentRegistry

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => agent_id}, _session, socket) do
    case AgentRegistry.get_agent(agent_id) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Agent not found")
         |> push_navigate(to: ~p"/agents")}

      agent ->
        {:ok,
         socket
         |> assign(:agent, agent)
         |> assign(:active_tab, "overview")
         |> assign(:chat_messages, [])
         |> assign(:chat_input, "")
         |> assign(:performance_metrics, get_mock_performance_metrics())
         |> assign(:interaction_history, get_mock_interaction_history())}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message}, socket) when message != "" do
    # Mock chat functionality - in real implementation, this would interact with the agent
    user_message = %{
      id: System.unique_integer([:positive]),
      type: "user",
      content: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    agent_response = %{
      id: System.unique_integer([:positive]),
      type: "agent",
      content: generate_mock_response(message, socket.assigns.agent),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_messages = socket.assigns.chat_messages ++ [user_message, agent_response]

    {:noreply,
     socket
     |> assign(:chat_messages, updated_messages)
     |> assign(:chat_input, "")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_chat", _params, socket) do
    {:noreply, assign(socket, :chat_messages, [])}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:agent_detail}
          current_path={~p"/agents/#{@agent.id}"}
          page_title={@agent.name}
          parent_pages={[
          %{name: "Agent Registry", path: ~p"/agents"}
          ]}
        /> --%>
      </div>
      
    <!-- Agent Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-start justify-between">
            <div class="flex items-center space-x-4">
              <div class="h-16 w-16 rounded-full bg-blue-100 dark:bg-blue-900 flex items-center justify-center">
                <span class="text-2xl font-bold text-blue-600 dark:text-blue-300">
                  {String.first(@agent.name)}
                </span>
              </div>
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  {@agent.name}
                </h1>
                <p class="text-lg text-gray-600 dark:text-gray-300 mt-1">
                  {@agent.specialization}
                </p>
                <div class="flex items-center space-x-4 mt-2">
                  <span class={[
                    "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
                    status_badge_class(@agent.status)
                  ]}>
                    {@agent.status}
                  </span>
                  <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                    {@agent.classification}
                  </span>
                  <%= if @agent.tier do %>
                    <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                      Tier {@agent.tier}
                    </span>
                  <% end %>
                </div>
              </div>
            </div>
            <div class="flex space-x-3">
              <button class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                <.icon name="hero-cog-6-tooth" class="w-4 h-4 mr-2" /> Configure
              </button>
              <button class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700">
                <.icon name="hero-play" class="w-4 h-4 mr-2" /> Activate
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="border-b border-gray-200 dark:border-gray-700">
          <nav class="-mb-px flex space-x-8">
            <button
              phx-click="switch_tab"
              phx-value-tab="overview"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@active_tab == "overview",
                  do: "border-blue-500 text-blue-600 dark:text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                )
              ]}
            >
              Overview
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="chat"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@active_tab == "chat",
                  do: "border-blue-500 text-blue-600 dark:text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                )
              ]}
            >
              Chat & Interact
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="performance"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@active_tab == "performance",
                  do: "border-blue-500 text-blue-600 dark:text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                )
              ]}
            >
              Performance
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="history"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm",
                if(@active_tab == "history",
                  do: "border-blue-500 text-blue-600 dark:text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                )
              ]}
            >
              History
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab agent={@agent} />
          <% "chat" -> %>
            <.chat_tab messages={@chat_messages} input_value={@chat_input} agent={@agent} />
          <% "performance" -> %>
            <.performance_tab metrics={@performance_metrics} agent={@agent} />
          <% "history" -> %>
            <.history_tab history={@interaction_history} agent={@agent} />
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Components

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Main Information -->
      <div class="lg:col-span-2 space-y-6">
        <!-- Mission Statement -->
        <%= if @agent.mission_statement do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Mission Statement
            </h3>
            <p class="text-gray-600 dark:text-gray-300 italic">"{@agent.mission_statement}"</p>
          </div>
        <% end %>
        
    <!-- Capabilities -->
        <%= if @agent.capabilities && length(@agent.capabilities) > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Core Capabilities
            </h3>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
              <%= for capability <- @agent.capabilities do %>
                <div class="flex items-center space-x-2">
                  <.icon name="hero-check-circle" class="w-5 h-5 text-green-500" />
                  <span class="text-sm text-gray-600 dark:text-gray-300">{capability}</span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Primary Sources -->
        <%= if @agent.primary_sources && length(@agent.primary_sources) > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Primary Sources</h3>
            <div class="space-y-2">
              <%= for source <- @agent.primary_sources do %>
                <div class="flex items-center space-x-2">
                  <.icon name="hero-link" class="w-4 h-4 text-blue-500" />
                  <span class="text-sm text-gray-600 dark:text-gray-300">{source}</span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Sidebar -->
      <div class="space-y-6">
        <!-- Agent Details -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Agent Details</h3>
          <dl class="space-y-3">
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Agent ID</dt>
              <dd class="text-sm text-gray-900 dark:text-white font-mono">{@agent.id}</dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Authority Level</dt>
              <dd class="text-sm text-gray-900 dark:text-white">
                {@agent.authority_level || @agent.clearance_level || "Standard"}
              </dd>
            </div>
            <%= if @agent.languages && length(@agent.languages) > 0 do %>
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Languages</dt>
                <dd class="text-sm text-gray-900 dark:text-white">
                  {Enum.join(@agent.languages, ", ")}
                </dd>
              </div>
            <% end %>
            <%= if @agent.last_updated do %>
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Updated</dt>
                <dd class="text-sm text-gray-900 dark:text-white">{@agent.last_updated}</dd>
              </div>
            <% end %>
          </dl>
        </div>
        
    <!-- Success Metrics -->
        <%= if @agent.success_metrics && length(@agent.success_metrics) > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Success Metrics</h3>
            <div class="space-y-2">
              <%= for metric <- @agent.success_metrics do %>
                <div class="flex items-center space-x-2">
                  <.icon name="hero-chart-bar" class="w-4 h-4 text-purple-500" />
                  <span class="text-sm text-gray-600 dark:text-gray-300">{metric}</span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp chat_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 h-96 flex flex-col">
      <!-- Chat Header -->
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Chat with {@agent.name}</h3>
        <button
          phx-click="clear_chat"
          class="text-sm text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
        >
          Clear Chat
        </button>
      </div>
      
    <!-- Messages -->
      <div class="flex-1 overflow-y-auto p-6 space-y-4">
        <%= if length(@messages) == 0 do %>
          <div class="text-center text-gray-500 dark:text-gray-400">
            <.icon name="hero-chat-bubble-left-right" class="w-12 h-12 mx-auto mb-2 opacity-50" />
            <p>Start a conversation with {@agent.name}</p>
          </div>
        <% else %>
          <%= for message <- @messages do %>
            <div class={[
              "flex",
              if(message.type == "user", do: "justify-end", else: "justify-start")
            ]}>
              <div class={[
                "max-w-xs lg:max-w-md px-4 py-2 rounded-lg",
                if(message.type == "user",
                  do: "bg-blue-600 text-white",
                  else: "bg-gray-100 dark:bg-gray-700 text-gray-900 dark:text-white"
                )
              ]}>
                <p class="text-sm">{message.content}</p>
                <p class={[
                  "text-xs mt-1",
                  if(message.type == "user",
                    do: "text-blue-100",
                    else: "text-gray-500 dark:text-gray-400"
                  )
                ]}>
                  {Calendar.strftime(message.timestamp, "%H:%M")}
                </p>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
      
    <!-- Input -->
      <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
        <form phx-submit="send_message" class="flex space-x-3">
          <input
            type="text"
            name="message"
            value={@input_value}
            placeholder="Type your message..."
            class="flex-1 rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
          />
          <button
            type="submit"
            class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
          >
            <.icon name="hero-paper-airplane" class="w-4 h-4" />
          </button>
        </form>
      </div>
    </div>
    """
  end

  defp performance_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
      <%= for metric <- @metrics do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class={[
                "w-8 h-8 rounded-md flex items-center justify-center",
                metric.color
              ]}>
                <.icon name={metric.icon} class="w-5 h-5 text-white" />
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  {metric.name}
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {metric.value}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      <% end %>
    </div>

    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Performance Overview</h3>
      <div class="text-center py-12 text-gray-500 dark:text-gray-400">
        <.icon name="hero-chart-bar" class="w-12 h-12 mx-auto mb-2 opacity-50" />
        <p>Performance charts and detailed metrics would be displayed here</p>
        <p class="text-sm">Integration with monitoring systems required</p>
      </div>
    </div>
    """
  end

  defp history_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Interaction History</h3>
      </div>
      <div class="divide-y divide-gray-200 dark:divide-gray-700">
        <%= for interaction <- @history do %>
          <div class="px-6 py-4">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-3">
                <div class={[
                  "w-2 h-2 rounded-full",
                  case interaction.type do
                    "success" -> "bg-green-400"
                    "error" -> "bg-red-400"
                    "warning" -> "bg-yellow-400"
                    _ -> "bg-blue-400"
                  end
                ]}>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">
                    {interaction.action}
                  </p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    {interaction.description}
                  </p>
                </div>
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">
                {interaction.timestamp}
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper functions

  defp status_badge_class("ACTIVE"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp status_badge_class("PENDING_CREATION"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp status_badge_class("INACTIVE"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp generate_mock_response(message, agent) do
    responses = [
      "I understand your request regarding '#{String.slice(message, 0, 20)}...'. As #{agent.name}, I can help you with #{agent.specialization}.",
      "Thank you for reaching out. Based on my expertise in #{agent.specialization}, I can provide insights on your query.",
      "I'm processing your request. My capabilities include #{(agent.capabilities || []) |> Enum.take(2) |> Enum.join(" and ")}.",
      "As a #{agent.classification} agent, I'm well-equipped to handle this type of inquiry. Let me analyze your request."
    ]

    Enum.random(responses)
  end

  defp get_mock_performance_metrics do
    [
      %{
        name: "Response Time",
        value: "1.2s",
        icon: "hero-clock",
        color: "bg-blue-500"
      },
      %{
        name: "Success Rate",
        value: "98.5%",
        icon: "hero-check-circle",
        color: "bg-green-500"
      },
      %{
        name: "Total Queries",
        value: "1,247",
        icon: "hero-chat-bubble-left-right",
        color: "bg-purple-500"
      },
      %{
        name: "Uptime",
        value: "99.9%",
        icon: "hero-signal",
        color: "bg-indigo-500"
      }
    ]
  end

  defp get_mock_interaction_history do
    [
      %{
        action: "Query Processed",
        description: "Successfully processed OSINT query for business intelligence",
        timestamp: "2 hours ago",
        type: "success"
      },
      %{
        action: "Configuration Updated",
        description: "Agent parameters updated by system administrator",
        timestamp: "1 day ago",
        type: "info"
      },
      %{
        action: "Performance Alert",
        description: "Response time exceeded threshold for 5 minutes",
        timestamp: "2 days ago",
        type: "warning"
      },
      %{
        action: "System Integration",
        description: "Successfully integrated with new data source",
        timestamp: "3 days ago",
        type: "success"
      },
      %{
        action: "Error Recovered",
        description: "Temporary connection issue resolved automatically",
        timestamp: "1 week ago",
        type: "error"
      }
    ]
  end
end

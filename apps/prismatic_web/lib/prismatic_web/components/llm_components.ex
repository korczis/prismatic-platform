defmodule PrismaticWeb.Components.LlmComponents do
  @moduledoc """
  LLM Hub UI components for the chat interface, toolbar, and panels.

  This module provides reusable LiveView components for the LLM Hub interface,
  including chat interface, toolbar, sidebar panels, and various interactive elements.

  ## Components

  - `.llm_toolbar` - Top toolbar with actions and status indicators
  - `.left_panel` - Society and agent selection panel
  - `.chat_interface` - Main chat area with message history
  - `.right_panel` - Memory, search, and inspector panels
  - `.message` - Individual chat message component
  - `.typing_indicator` - Real-time typing animation
  - `.memory_panel` - Memory management interface
  - `.search_panel` - Search interface with filters
  - `.inspector_panel` - Conversation inspector and analytics

  ## Usage

  ```heex
  <.llm_toolbar
    current_society={@current_society}
    current_agent={@current_agent}
    status={@status}
    on_new_conversation={JS.push("new_conversation")}
  />
  ```
  """

  use Phoenix.Component
  use PrismaticWeb, :verified_routes

  import Phoenix.HTML
  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.JS

  attr :current_society, :map, default: nil
  attr :current_agent, :map, default: nil
  attr :status, :atom, default: :idle
  attr :on_new_conversation, JS, default: %JS{}
  attr :on_toggle_left_panel, JS, default: %JS{}
  attr :on_toggle_right_panel, JS, default: %JS{}
  attr :show_left_panel, :boolean, default: true
  attr :show_right_panel, :boolean, default: true

  @spec llm_toolbar(term()) :: term()
  def llm_toolbar(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-4 bg-white border-b border-gray-200 dark:bg-gray-800 dark:border-gray-700">
      <!-- Left side - Panel toggles and current selection -->
      <div class="flex items-center space-x-4">
        <button
          type="button"
          phx-click={@on_toggle_left_panel}
          class="p-2 text-gray-500 rounded-lg hover:text-gray-900 hover:bg-gray-100 dark:text-gray-400 dark:hover:text-white dark:hover:bg-gray-700"
          title="Toggle left panel"
        >
          <.icon name="hero-bars-3" class="w-5 h-5" />
        </button>

        <div class="flex items-center space-x-2 text-sm text-gray-600 dark:text-gray-400">
          <span class="font-medium">
            <%= if @current_society do %>
              {@current_society.name}
            <% else %>
              No Society
            <% end %>
          </span>
          <.icon name="hero-chevron-right" class="w-4 h-4" />
          <span class="font-medium">
            <%= if @current_agent do %>
              {@current_agent.name}
            <% else %>
              No Agent
            <% end %>
          </span>
        </div>
      </div>
      
    <!-- Center - Status indicator -->
      <div class="flex items-center space-x-2">
        <div class={[
          "flex items-center space-x-2 px-3 py-1 rounded-full text-sm font-medium",
          status_classes(@status)
        ]}>
          <div class={[
            "w-2 h-2 rounded-full",
            status_dot_classes(@status)
          ]}>
          </div>
          <span>{status_text(@status)}</span>
        </div>
      </div>
      
    <!-- Right side - Actions -->
      <div class="flex items-center space-x-2">
        <button
          type="button"
          phx-click={@on_new_conversation}
          class="inline-flex items-center px-3 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
        >
          <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Chat
        </button>

        <button
          type="button"
          phx-click={@on_toggle_right_panel}
          class="p-2 text-gray-500 rounded-lg hover:text-gray-900 hover:bg-gray-100 dark:text-gray-400 dark:hover:text-white dark:hover:bg-gray-700"
          title="Toggle right panel"
        >
          <.icon name="hero-squares-2x2" class="w-5 h-5" />
        </button>
      </div>
    </div>
    """
  end

  attr :societies, :list, required: true
  attr :agents, :list, required: true
  attr :conversations, :list, required: true
  attr :current_society, :map, default: nil
  attr :current_agent, :map, default: nil
  attr :current_conversation, :map, default: nil
  attr :show, :boolean, default: true

  @spec left_panel(term()) :: term()
  def left_panel(assigns) do
    ~H"""
    <div class={[
      "w-80 bg-white border-r border-gray-200 dark:bg-gray-800 dark:border-gray-700 flex flex-col",
      !@show && "hidden"
    ]}>
      <!-- Societies Section -->
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Societies</h3>
        <div class="space-y-2 max-h-32 overflow-y-auto">
          <%= for society <- @societies do %>
            <button
              type="button"
              phx-click="select_society"
              phx-value-society-id={society.id}
              class={[
                "w-full text-left px-3 py-2 rounded-lg text-sm",
                society_button_classes(society, @current_society)
              ]}
            >
              <div class="font-medium">{society.name}</div>
              <div class="text-xs text-gray-500 dark:text-gray-400 truncate">
                {society.description}
              </div>
            </button>
          <% end %>
        </div>
      </div>
      
    <!-- Agents Section -->
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Agents</h3>
        <div class="space-y-2 max-h-40 overflow-y-auto">
          <%= for agent <- @agents do %>
            <button
              type="button"
              phx-click="select_agent"
              phx-value-agent-id={agent.id}
              class={[
                "w-full text-left px-3 py-2 rounded-lg text-sm",
                agent_button_classes(agent, @current_agent)
              ]}
            >
              <div class="flex items-center justify-between">
                <div class="font-medium">{agent.name}</div>
                <span class={[
                  "px-2 py-1 text-xs rounded-full",
                  provider_badge_classes(agent.provider)
                ]}>
                  {String.upcase(to_string(agent.provider))}
                </span>
              </div>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                {agent.model}
              </div>
            </button>
          <% end %>
        </div>
      </div>
      
    <!-- Conversations Section -->
      <div class="flex-1 p-4 overflow-hidden flex flex-col">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Conversations</h3>
        <div class="flex-1 space-y-2 overflow-y-auto">
          <%= for conversation <- @conversations do %>
            <button
              type="button"
              phx-click="select_conversation"
              phx-value-conversation-id={conversation.id}
              class={[
                "w-full text-left px-3 py-2 rounded-lg text-sm",
                conversation_button_classes(conversation, @current_conversation)
              ]}
            >
              <div class="font-medium truncate">{conversation.title}</div>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                {format_datetime(conversation.updated_at)}
              </div>
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  attr :messages, :list, required: true
  attr :current_agent, :map, default: nil
  attr :streaming_message, :map, default: nil
  attr :typing, :boolean, default: false

  @spec chat_interface(term()) :: term()
  def chat_interface(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col">
      <!-- Messages area -->
      <div
        class="flex-1 overflow-y-auto p-4 space-y-4"
        id="messages-container"
        phx-hook="ScrollToBottom"
      >
        <%= for message <- @messages do %>
          <.message message={message} />
        <% end %>

        <%= if @streaming_message do %>
          <.message message={@streaming_message} streaming={true} />
        <% end %>

        <%= if @typing do %>
          <.typing_indicator />
        <% end %>
      </div>
      
    <!-- Input area -->
      <div class="border-t border-gray-200 dark:border-gray-700 p-4">
        <.live_component
          module={PrismaticWeb.Components.ChatInput}
          id="chat-input"
          current_agent={@current_agent}
        />
      </div>
    </div>
    """
  end

  attr :message, :map, required: true
  attr :streaming, :boolean, default: false

  @spec message(term()) :: term()
  def message(assigns) do
    ~H"""
    <div class={[
      "flex",
      @message.role == "user" && "justify-end",
      @message.role != "user" && "justify-start"
    ]}>
      <div class={[
        "max-w-3xl px-4 py-3 rounded-lg",
        message_classes(@message.role)
      ]}>
        <div class="flex items-start space-x-3">
          <div class={[
            "flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium",
            avatar_classes(@message.role)
          ]}>
            <%= if @message.role == "user" do %>
              <.icon name="hero-user" class="w-4 h-4" />
            <% else %>
              <.icon name="hero-cpu-chip" class="w-4 h-4" />
            <% end %>
          </div>

          <div class="flex-1 min-w-0">
            <div class="flex items-center justify-between mb-1">
              <div class="text-sm font-medium text-gray-900 dark:text-white">
                {message_author(@message)}
              </div>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                {format_datetime(@message.inserted_at)}
              </div>
            </div>

            <div class={[
              "text-sm text-gray-700 dark:text-gray-300",
              @streaming && "typing-animation"
            ]}>
              <%= if @message.content do %>
                <div class="prose prose-sm dark:prose-invert max-w-none">
                  {raw(format_message_content(@message.content))}
                </div>
              <% end %>

              <%= if @message.tool_calls && length(@message.tool_calls) > 0 do %>
                <div class="mt-2 space-y-2">
                  <%= for tool_call <- @message.tool_calls do %>
                    <div class="bg-gray-100 dark:bg-gray-700 rounded p-2 text-xs">
                      <div class="font-medium">Tool: {tool_call["function"]["name"]}</div>
                      <div class="text-gray-600 dark:text-gray-400 mt-1">
                        {tool_call["function"]["arguments"]}
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>

              <%= if @message.finish_reason do %>
                <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
                  Completed: {@message.finish_reason}
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec typing_indicator(term()) :: term()
  def typing_indicator(assigns) do
    ~H"""
    <div class="flex justify-start">
      <div class="max-w-3xl px-4 py-3 rounded-lg bg-gray-100 dark:bg-gray-700">
        <div class="flex items-center space-x-2">
          <div class="flex space-x-1">
            <div class="w-2 h-2 bg-gray-400 rounded-full animate-pulse"></div>
            <div class="w-2 h-2 bg-gray-400 rounded-full animate-pulse" style="animation-delay: 0.1s"></div>
            <div class="w-2 h-2 bg-gray-400 rounded-full animate-pulse" style="animation-delay: 0.2s"></div>
          </div>
          <span class="text-sm text-gray-500 dark:text-gray-400">AI is thinking...</span>
        </div>
      </div>
    </div>
    """
  end

  attr :active_tab, :atom, default: :memory
  attr :memory_stats, :map, default: %{}
  attr :search_results, :list, default: []
  attr :conversation_stats, :map, default: %{}
  attr :show, :boolean, default: true

  @spec right_panel(term()) :: term()
  def right_panel(assigns) do
    ~H"""
    <div class={[
      "w-80 bg-white border-l border-gray-200 dark:bg-gray-800 dark:border-gray-700 flex flex-col",
      !@show && "hidden"
    ]}>
      <!-- Tab navigation -->
      <div class="border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8 px-4" aria-label="Tabs">
          <button
            phx-click="switch_right_tab"
            phx-value-tab="memory"
            class={[
              "py-4 px-1 border-b-2 font-medium text-sm",
              tab_classes(@active_tab == :memory)
            ]}
          >
            Memory
          </button>
          <button
            phx-click="switch_right_tab"
            phx-value-tab="search"
            class={[
              "py-4 px-1 border-b-2 font-medium text-sm",
              tab_classes(@active_tab == :search)
            ]}
          >
            Search
          </button>
          <button
            phx-click="switch_right_tab"
            phx-value-tab="inspector"
            class={[
              "py-4 px-1 border-b-2 font-medium text-sm",
              tab_classes(@active_tab == :inspector)
            ]}
          >
            Inspector
          </button>
        </nav>
      </div>
      
    <!-- Tab content -->
      <div class="flex-1 overflow-hidden">
        <%= if @active_tab == :memory do %>
          <.memory_panel memory_stats={@memory_stats} />
        <% end %>

        <%= if @active_tab == :search do %>
          <.search_panel search_results={@search_results} />
        <% end %>

        <%= if @active_tab == :inspector do %>
          <.inspector_panel conversation_stats={@conversation_stats} />
        <% end %>
      </div>
    </div>
    """
  end

  attr :memory_stats, :map, required: true

  @spec memory_panel(term()) :: term()
  def memory_panel(assigns) do
    ~H"""
    <div class="p-4 h-full overflow-y-auto">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Memory Management</h3>
      
    <!-- Memory types -->
      <div class="space-y-4">
        <!-- Short-term memory -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Short-term</h4>
          <div class="text-xs text-gray-600 dark:text-gray-400">
            {Map.get(@memory_stats, :short_term, 0)} items
          </div>
          <div class="mt-2">
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
              <div
                class="bg-blue-600 h-2 rounded-full"
                style={"width: #{min(Map.get(@memory_stats, :short_term, 0) / 10 * 100, 100)}%"}
              >
              </div>
            </div>
          </div>
        </div>
        
    <!-- Long-term memory -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Long-term</h4>
          <div class="text-xs text-gray-600 dark:text-gray-400">
            {Map.get(@memory_stats, :long_term, 0)} items
          </div>
          <div class="mt-2">
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
              <div
                class="bg-green-600 h-2 rounded-full"
                style={"width: #{min(Map.get(@memory_stats, :long_term, 0) / 100 * 100, 100)}%"}
              >
              </div>
            </div>
          </div>
        </div>
        
    <!-- Vector memory -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Vector</h4>
          <div class="text-xs text-gray-600 dark:text-gray-400">
            {Map.get(@memory_stats, :vector, 0)} embeddings
          </div>
          <div class="mt-2">
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
              <div
                class="bg-purple-600 h-2 rounded-full"
                style={"width: #{min(Map.get(@memory_stats, :vector, 0) / 1000 * 100, 100)}%"}
              >
              </div>
            </div>
          </div>
        </div>
        
    <!-- Episodic memory -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Episodic</h4>
          <div class="text-xs text-gray-600 dark:text-gray-400">
            {Map.get(@memory_stats, :episodic, 0)} episodes
          </div>
          <div class="mt-2">
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
              <div
                class="bg-orange-600 h-2 rounded-full"
                style={"width: #{min(Map.get(@memory_stats, :episodic, 0) / 50 * 100, 100)}%"}
              >
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Memory actions -->
      <div class="mt-6 space-y-2">
        <button
          type="button"
          phx-click="clear_short_term_memory"
          class="w-full px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50 dark:bg-gray-600 dark:text-white dark:border-gray-500 dark:hover:bg-gray-700"
        >
          Clear Short-term
        </button>
        <button
          type="button"
          phx-click="consolidate_memory"
          class="w-full px-3 py-2 text-sm font-medium text-white bg-blue-600 border border-transparent rounded-md hover:bg-blue-700"
        >
          Consolidate Memory
        </button>
      </div>
    </div>
    """
  end

  attr :search_results, :list, required: true

  @spec search_panel(term()) :: term()
  def search_panel(assigns) do
    ~H"""
    <div class="p-4 h-full overflow-y-auto">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Search</h3>
      
    <!-- Search input -->
      <div class="mb-4">
        <form phx-submit="search_conversations">
          <div class="relative">
            <input
              type="text"
              name="query"
              placeholder="Search conversations..."
              class="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
            />
            <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
              <.icon name="hero-magnifying-glass" class="w-5 h-5 text-gray-400" />
            </div>
          </div>
        </form>
      </div>
      
    <!-- Search results -->
      <div class="space-y-3">
        <%= for result <- @search_results do %>
          <div
            class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
            phx-click="select_search_result"
            phx-value-result-id={result.id}
          >
            <div class="text-sm font-medium text-gray-900 dark:text-white truncate">
              {result.title}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">
              {String.slice(result.content || "", 0, 100)}...
            </div>
            <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
              Score: {Float.round(result.score || 0.0, 2)}
            </div>
          </div>
        <% end %>

        <%= if length(@search_results) == 0 do %>
          <div class="text-center text-gray-500 dark:text-gray-400 py-8">
            <.icon name="hero-magnifying-glass" class="w-12 h-12 mx-auto mb-4 opacity-50" />
            <p class="text-sm">Search conversations and prompts</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  attr :conversation_stats, :map, required: true

  @spec inspector_panel(term()) :: term()
  def inspector_panel(assigns) do
    ~H"""
    <div class="p-4 h-full overflow-y-auto">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Inspector</h3>
      
    <!-- Conversation stats -->
      <div class="space-y-4">
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Conversation Stats</h4>
          <div class="space-y-2 text-xs">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Messages:</span>
              <span class="font-medium">{Map.get(@conversation_stats, :message_count, 0)}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Total Tokens:</span>
              <span class="font-medium">{Map.get(@conversation_stats, :total_tokens, 0)}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Total Cost:</span>
              <span class="font-medium">
                ${Map.get(@conversation_stats, :total_cost, 0.0) |> Float.round(4)}
              </span>
            </div>
          </div>
        </div>
        
    <!-- Performance stats -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Performance</h4>
          <div class="space-y-2 text-xs">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Avg Response Time:</span>
              <span class="font-medium">{Map.get(@conversation_stats, :avg_response_time, 0)}ms</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Tokens/sec:</span>
              <span class="font-medium">{Map.get(@conversation_stats, :tokens_per_second, 0)}</span>
            </div>
          </div>
        </div>
        
    <!-- Model usage -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Model Usage</h4>
          <div class="space-y-2 text-xs">
            <%= for {model, count} <- Map.get(@conversation_stats, :model_usage, %{}) do %>
              <div class="flex justify-between">
                <span class="text-gray-600 dark:text-gray-400">{model}:</span>
                <span class="font-medium">{count}</span>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Tool usage -->
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Tool Usage</h4>
          <div class="space-y-2 text-xs">
            <%= for {tool, count} <- Map.get(@conversation_stats, :tool_usage, %{}) do %>
              <div class="flex justify-between">
                <span class="text-gray-600 dark:text-gray-400">{tool}:</span>
                <span class="font-medium">{count}</span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Export actions -->
      <div class="mt-6 space-y-2">
        <button
          type="button"
          phx-click="export_conversation"
          phx-value-format="json"
          class="w-full px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50 dark:bg-gray-600 dark:text-white dark:border-gray-500 dark:hover:bg-gray-700"
        >
          Export as JSON
        </button>
        <button
          type="button"
          phx-click="export_conversation"
          phx-value-format="markdown"
          class="w-full px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50 dark:bg-gray-600 dark:text-white dark:border-gray-500 dark:hover:bg-gray-700"
        >
          Export as Markdown
        </button>
      </div>
    </div>
    """
  end

  # Helper functions for component styling and logic

  defp status_classes(:idle), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_classes(:thinking), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_classes(:responding), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_classes(:error), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_dot_classes(:idle), do: "bg-gray-400"
  defp status_dot_classes(:thinking), do: "bg-yellow-400 animate-pulse"
  defp status_dot_classes(:responding), do: "bg-blue-400 animate-pulse"
  defp status_dot_classes(:error), do: "bg-red-400"

  defp status_text(:idle), do: "Ready"
  defp status_text(:thinking), do: "Thinking..."
  defp status_text(:responding), do: "Responding..."
  defp status_text(:error), do: "Error"

  defp society_button_classes(society, current_society) do
    if current_society && society.id == current_society.id do
      "bg-blue-100 text-blue-900 dark:bg-blue-900 dark:text-blue-300"
    else
      "text-gray-700 hover:bg-gray-100 dark:text-gray-300 dark:hover:bg-gray-700"
    end
  end

  defp agent_button_classes(agent, current_agent) do
    if current_agent && agent.id == current_agent.id do
      "bg-blue-100 text-blue-900 dark:bg-blue-900 dark:text-blue-300"
    else
      "text-gray-700 hover:bg-gray-100 dark:text-gray-300 dark:hover:bg-gray-700"
    end
  end

  defp conversation_button_classes(conversation, current_conversation) do
    if current_conversation && conversation.id == current_conversation.id do
      "bg-blue-100 text-blue-900 dark:bg-blue-900 dark:text-blue-300"
    else
      "text-gray-700 hover:bg-gray-100 dark:text-gray-300 dark:hover:bg-gray-700"
    end
  end

  defp provider_badge_classes(:openai), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp provider_badge_classes(:anthropic), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp provider_badge_classes(:ollama), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp provider_badge_classes(:lm_studio), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp provider_badge_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp message_classes("user"), do: "bg-blue-600 text-white"
  defp message_classes(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-900 dark:text-white"

  defp avatar_classes("user"), do: "bg-blue-600 text-white"
  defp avatar_classes(_), do: "bg-gray-300 dark:bg-gray-600 text-gray-700 dark:text-gray-300"

  defp tab_classes(true), do: "border-blue-500 text-blue-600 dark:border-blue-400 dark:text-blue-400"

  defp tab_classes(false),
    do:
      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"

  defp message_author(%{role: "user"}), do: "You"
  defp message_author(%{role: "assistant"}), do: "AI Assistant"
  defp message_author(%{role: "system"}), do: "System"
  defp message_author(_), do: "Unknown"

  defp format_datetime(nil), do: ""

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%m/%d %H:%M")
  end

  defp format_message_content(nil), do: ""

  defp format_message_content(content) when is_binary(content) do
    content
    |> String.replace("\n", "<br>")
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end

  defp format_message_content(_), do: ""

  # ===========================================================================
  # Local Provider Status Components - Transparent Credits Conservation
  # ===========================================================================

  @doc """
  Displays transparent local provider status indicator.

  Shows which local LLM providers (Ollama, LM Studio) are available,
  their status, and estimated credits savings from using local inference.

  ## Examples

      <.local_provider_status
        providers={@local_providers}
        active_provider={@active_provider}
        credits_saved={@credits_saved}
      />
  """
  attr :providers, :list, default: []
  attr :active_provider, :atom, default: nil
  attr :credits_saved, :float, default: 0.0
  attr :show_details, :boolean, default: false

  @spec local_provider_status(term()) :: term()
  def local_provider_status(assigns) do
    ~H"""
    <div class="bg-gradient-to-r from-green-50 to-emerald-50 dark:from-green-900/20 dark:to-emerald-900/20 border border-green-200 dark:border-green-800 rounded-lg p-4">
      <!-- Header with savings -->
      <div class="flex items-center justify-between mb-3">
        <div class="flex items-center space-x-2">
          <div class="w-8 h-8 bg-green-100 dark:bg-green-800 rounded-full flex items-center justify-center">
            <svg
              class="w-5 h-5 text-green-600 dark:text-green-400"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="1.5"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M5.25 14.25h13.5m-13.5 0a3 3 0 0 1-3-3m3 3a3 3 0 1 0 0 6h13.5a3 3 0 1 0 0-6m-16.5-3a3 3 0 0 1 3-3h13.5a3 3 0 0 1 3 3m-19.5 0a4.5 4.5 0 0 1 .9-2.7L5.737 5.1a3.375 3.375 0 0 1 2.7-1.35h7.126c1.062 0 2.062.5 2.7 1.35l2.587 3.45a4.5 4.5 0 0 1 .9 2.7m0 0a3 3 0 0 1-3 3m0 3h.008v.008h-.008v-.008Zm0-6h.008v.008h-.008v-.008Zm-3 6h.008v.008h-.008v-.008Zm0-6h.008v.008h-.008v-.008Z"
              />
            </svg>
          </div>
          <div>
            <h4 class="text-sm font-semibold text-green-800 dark:text-green-200">Local LLM Active</h4>
            <p class="text-xs text-green-600 dark:text-green-400">Zero cloud credits used</p>
          </div>
        </div>
        <%= if @credits_saved > 0 do %>
          <div class="text-right">
            <div class="text-lg font-bold text-green-700 dark:text-green-300">
              ${Float.round(@credits_saved, 2)}
            </div>
            <div class="text-xs text-green-600 dark:text-green-400">saved this session</div>
          </div>
        <% end %>
      </div>
      
    <!-- Provider Status Grid -->
      <div class="grid grid-cols-2 gap-2">
        <%= for provider <- @providers do %>
          <div class={[
            "flex items-center space-x-2 p-2 rounded-md transition-colors",
            provider_status_bg(Map.get(provider, :status), Map.get(provider, :name) == @active_provider)
          ]}>
            <div class={[
              "w-2 h-2 rounded-full",
              provider_status_dot(Map.get(provider, :status))
            ]}>
            </div>
            <div class="flex-1 min-w-0">
              <div class="text-xs font-medium text-gray-900 dark:text-white truncate">
                {provider_display_name(Map.get(provider, :name))}
              </div>
              <div class="text-xs text-gray-500 dark:text-gray-400">
                {provider_status_text(Map.get(provider, :status))}
              </div>
            </div>
            <%= if Map.get(provider, :name) == @active_provider do %>
              <span class="px-1.5 py-0.5 text-xs font-medium bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100 rounded">
                IN USE
              </span>
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Quick Stats -->
      <%= if @show_details do %>
        <div class="mt-3 pt-3 border-t border-green-200 dark:border-green-700">
          <div class="grid grid-cols-3 gap-2 text-center">
            <div>
              <div class="text-lg font-semibold text-green-700 dark:text-green-300">
                {count_available(@providers)}
              </div>
              <div class="text-xs text-green-600 dark:text-green-400">Available</div>
            </div>
            <div>
              <div class="text-lg font-semibold text-green-700 dark:text-green-300">
                {count_models(@providers)}
              </div>
              <div class="text-xs text-green-600 dark:text-green-400">Models</div>
            </div>
            <div>
              <div class="text-lg font-semibold text-green-700 dark:text-green-300">
                ∞
              </div>
              <div class="text-xs text-green-600 dark:text-green-400">Free Tokens</div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Compact local provider indicator for headers/toolbars.

  Shows a small indicator when local LLM is in use.
  """
  attr :active, :boolean, default: false
  attr :provider_name, :string, default: nil

  @spec local_provider_indicator(term()) :: term()
  def local_provider_indicator(assigns) do
    ~H"""
    <%= if @active do %>
      <div class="inline-flex items-center space-x-1.5 px-2 py-1 bg-green-100 dark:bg-green-900/50 text-green-800 dark:text-green-200 rounded-full text-xs font-medium">
        <div class="w-1.5 h-1.5 bg-green-500 rounded-full animate-pulse"></div>
        <span>Local</span>
        <%= if @provider_name do %>
          <span class="text-green-600 dark:text-green-400">({@provider_name})</span>
        <% end %>
      </div>
    <% else %>
      <div class="inline-flex items-center space-x-1.5 px-2 py-1 bg-blue-100 dark:bg-blue-900/50 text-blue-800 dark:text-blue-200 rounded-full text-xs font-medium">
        <div class="w-1.5 h-1.5 bg-blue-500 rounded-full"></div>
        <span>Cloud</span>
      </div>
    <% end %>
    """
  end

  @doc """
  Credits conservation summary component.

  Shows how much has been saved by using local LLM providers.
  """
  attr :total_saved, :float, default: 0.0
  attr :requests_local, :integer, default: 0
  attr :requests_cloud, :integer, default: 0
  attr :tokens_local, :integer, default: 0

  @spec credits_conservation_summary(term()) :: term()
  def credits_conservation_summary(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg p-4">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Credits Conservation</h3>
        <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200 rounded-full">
          Active
        </span>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <!-- Total Saved -->
        <div class="bg-green-50 dark:bg-green-900/30 rounded-lg p-3 text-center">
          <div class="text-2xl font-bold text-green-600 dark:text-green-400">
            ${Float.round(@total_saved, 2)}
          </div>
          <div class="text-xs text-green-700 dark:text-green-300 mt-1">Total Saved</div>
        </div>
        
    <!-- Local Requests -->
        <div class="bg-blue-50 dark:bg-blue-900/30 rounded-lg p-3 text-center">
          <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
            {@requests_local}
          </div>
          <div class="text-xs text-blue-700 dark:text-blue-300 mt-1">Local Requests</div>
        </div>
        
    <!-- Tokens Processed Locally -->
        <div class="bg-purple-50 dark:bg-purple-900/30 rounded-lg p-3 text-center">
          <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
            {format_tokens(@tokens_local)}
          </div>
          <div class="text-xs text-purple-700 dark:text-purple-300 mt-1">Free Tokens</div>
        </div>
        
    <!-- Cloud Fallback -->
        <div class="bg-gray-50 dark:bg-gray-700/50 rounded-lg p-3 text-center">
          <div class="text-2xl font-bold text-gray-600 dark:text-gray-400">
            {@requests_cloud}
          </div>
          <div class="text-xs text-gray-700 dark:text-gray-300 mt-1">Cloud Fallback</div>
        </div>
      </div>
      
    <!-- Efficiency Bar -->
      <div class="mt-4">
        <div class="flex justify-between text-xs text-gray-600 dark:text-gray-400 mb-1">
          <span>Local Usage Efficiency</span>
          <span>{local_efficiency_percent(@requests_local, @requests_cloud)}%</span>
        </div>
        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
          <div
            class="bg-green-500 h-2 rounded-full transition-all duration-300"
            style={"width: #{local_efficiency_percent(@requests_local, @requests_cloud)}%"}
          >
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for local provider components

  defp provider_status_bg(:available, true), do: "bg-green-100 dark:bg-green-800/50"
  defp provider_status_bg(:available, false), do: "bg-white dark:bg-gray-800"
  defp provider_status_bg(:unavailable, _), do: "bg-gray-100 dark:bg-gray-700"
  defp provider_status_bg(:error, _), do: "bg-red-50 dark:bg-red-900/30"
  defp provider_status_bg(_, _), do: "bg-gray-100 dark:bg-gray-700"

  defp provider_status_dot(:available), do: "bg-green-500"
  defp provider_status_dot(:unavailable), do: "bg-gray-400"
  defp provider_status_dot(:error), do: "bg-red-500"
  defp provider_status_dot(_), do: "bg-gray-400"

  defp provider_status_text(:available), do: "Ready"
  defp provider_status_text(:unavailable), do: "Offline"
  defp provider_status_text(:error), do: "Error"
  defp provider_status_text(_), do: "Unknown"

  defp provider_display_name("ollama"), do: "Ollama"
  defp provider_display_name("lmstudio"), do: "LM Studio"
  defp provider_display_name(name) when is_binary(name), do: String.capitalize(name)
  defp provider_display_name(name) when is_atom(name), do: name |> to_string() |> String.capitalize()
  defp provider_display_name(_), do: "Unknown"

  defp count_available(providers) do
    Enum.count(providers, fn p -> Map.get(p, :status) == :available end)
  end

  defp count_models(providers) do
    providers
    |> Enum.filter(fn p -> Map.get(p, :status) == :available end)
    |> Enum.map(fn p -> length(Map.get(p, :models, [])) end)
    |> Enum.sum()
  end

  defp format_tokens(tokens) when tokens >= 1_000_000, do: "#{Float.round(tokens / 1_000_000, 1)}M"
  defp format_tokens(tokens) when tokens >= 1_000, do: "#{Float.round(tokens / 1_000, 1)}K"
  defp format_tokens(tokens), do: "#{tokens}"

  defp local_efficiency_percent(local, cloud) do
    total = local + cloud
    if total > 0, do: round(local / total * 100), else: 0
  end
end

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
end

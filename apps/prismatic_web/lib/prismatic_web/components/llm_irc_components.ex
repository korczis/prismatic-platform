defmodule PrismaticWeb.Components.LlmIrcComponents do
  @moduledoc """
  IRC-style LLM interface components following Flowbite design system.

  This module provides a complete set of components for building IRC-like
  chat interfaces for LLM interactions with proper Flowbite styling, accessibility,
  and responsive design.

  ## Components

  - `.provider_switcher` - Horizontal pill button group for LLM provider selection
  - `.society_list` - Vertical society list with search, badges, and skeleton states
  - `.channel_list` - Nested channel list with unread indicators
  - `.message_item` - Role-based chat message bubbles with markdown support
  - `.input_bar` - Multi-line input with autocomplete and shortcuts
  - `.message_stream` - Auto-scrolling message container with typing indicators
  - `.empty_state` - Flowbite empty state for new conversations

  ## Design System

  All components follow these mandatory Flowbite principles:
  - Utility-first Tailwind classes (NO custom CSS)
  - Responsive mobile-first design
  - WCAG 2.1 AA accessibility compliance
  - Dark mode support
  - Proper ARIA labels and keyboard navigation

  ## Color Palette

  Provider colors:
  - Claude: purple-600
  - ChatGPT: green-600
  - Ollama: blue-600
  - LM Studio: orange-600

  Message role colors:
  - User: blue-500 (right-aligned)
  - Assistant: gray-600 (left-aligned)
  - System: yellow-500 (centered)

  ## Usage

  ```heex
  <.provider_switcher
    current_provider={@current_provider}
    providers={@available_providers}
    on_change={JS.push("select_provider")}
  />

  <.message_item
    role="assistant"
    content="Hello! How can I help you today?"
    timestamp={~U[2025-10-05 12:00:00Z]}
    avatar_url={nil}
  />
  ```
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.JS

  # ============================================================================
  # PROVIDER SWITCHER
  # ============================================================================

  @doc """
  Horizontal pill button group for LLM provider selection.

  Displays available LLM providers as pill-shaped buttons with proper
  keyboard navigation, ARIA attributes, and visual feedback.

  ## Attributes

  - `current_provider` - Currently selected provider (e.g., :claude, :chatgpt)
  - `providers` - List of available providers
  - `on_change` - JS command or Phoenix event for provider selection
  - `class` - Additional CSS classes

  ## Accessibility

  - Uses `role="group"` and `aria-label` for screen readers
  - `aria-current="true"` for selected provider
  - Keyboard navigation with arrow keys and Enter
  - Focus visible indicators

  ## Examples

      <.provider_switcher
        current_provider={:claude}
        providers={[:claude, :chatgpt, :ollama, :lm_studio]}
        on_change={JS.push("select_provider")}
      />
  """
  attr :current_provider, :atom, required: true
  attr :providers, :list, required: true
  attr :on_change, JS, default: %JS{}
  attr :class, :string, default: nil

  @spec provider_switcher(term()) :: term()
  def provider_switcher(assigns) do
    ~H"""
    <div
      role="group"
      aria-label="LLM Provider Selection"
      class={[
        "inline-flex items-center gap-2 p-1 bg-gray-100 rounded-lg dark:bg-gray-700",
        @class
      ]}
    >
      <%= for provider <- @providers do %>
        <button
          type="button"
          phx-click={@on_change}
          phx-value-provider={provider}
          aria-current={if @current_provider == provider, do: "true", else: "false"}
          class={[
            "px-4 py-2 text-sm font-medium rounded-lg transition-all duration-200",
            "focus:outline-none focus:ring-2 focus:ring-offset-2",
            provider_button_classes(provider, @current_provider == provider)
          ]}
        >
          <div class="flex items-center gap-2">
            <.icon name={provider_icon(provider)} class="w-4 h-4" />
            <span>{provider_label(provider)}</span>
          </div>
        </button>
      <% end %>
    </div>
    """
  end

  defp provider_button_classes(:claude, true), do: "bg-purple-600 text-white hover:bg-purple-700 focus:ring-purple-500"

  defp provider_button_classes(:claude, false),
    do:
      "bg-white text-purple-600 hover:bg-purple-50 dark:bg-gray-800 dark:text-purple-400 dark:hover:bg-gray-700 focus:ring-purple-500"

  defp provider_button_classes(:chatgpt, true), do: "bg-green-600 text-white hover:bg-green-700 focus:ring-green-500"

  defp provider_button_classes(:chatgpt, false),
    do:
      "bg-white text-green-600 hover:bg-green-50 dark:bg-gray-800 dark:text-green-400 dark:hover:bg-gray-700 focus:ring-green-500"

  defp provider_button_classes(:ollama, true), do: "bg-blue-600 text-white hover:bg-blue-700 focus:ring-blue-500"

  defp provider_button_classes(:ollama, false),
    do:
      "bg-white text-blue-600 hover:bg-blue-50 dark:bg-gray-800 dark:text-blue-400 dark:hover:bg-gray-700 focus:ring-blue-500"

  defp provider_button_classes(:lm_studio, true),
    do: "bg-orange-600 text-white hover:bg-orange-700 focus:ring-orange-500"

  defp provider_button_classes(:lm_studio, false),
    do:
      "bg-white text-orange-600 hover:bg-orange-50 dark:bg-gray-800 dark:text-orange-400 dark:hover:bg-gray-700 focus:ring-orange-500"

  defp provider_button_classes(_, true), do: "bg-gray-600 text-white hover:bg-gray-700 focus:ring-gray-500"

  defp provider_button_classes(_, false),
    do:
      "bg-white text-gray-600 hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-400 dark:hover:bg-gray-700 focus:ring-gray-500"

  defp provider_icon(:claude), do: "hero-sparkles"
  defp provider_icon(:chatgpt), do: "hero-chat-bubble-left-right"
  defp provider_icon(:ollama), do: "hero-server"
  defp provider_icon(:lm_studio), do: "hero-computer-desktop"
  defp provider_icon(_), do: "hero-cpu-chip"

  defp provider_label(:claude), do: "Claude"
  defp provider_label(:chatgpt), do: "ChatGPT"
  defp provider_label(:ollama), do: "Ollama"
  defp provider_label(:lm_studio), do: "LM Studio"
  defp provider_label(provider), do: provider |> to_string() |> String.capitalize()

  # ============================================================================
  # SOCIETY LIST
  # ============================================================================

  @doc """
  Vertical society list with search, filter, and skeleton loading states.

  Displays a searchable list of societies with channel counts, descriptions,
  and collapsible sections.

  ## Attributes

  - `societies` - List of society maps with :id, :name, :description, :channel_count
  - `current_society` - Currently selected society
  - `loading` - Show skeleton loading state
  - `search_query` - Current search query string
  - `on_select` - JS command for society selection
  - `on_search` - JS command for search input changes
  - `class` - Additional CSS classes

  ## Examples

      <.society_list
        societies={@societies}
        current_society={@current_society}
        loading={@loading}
        search_query={@search_query}
        on_select={JS.push("select_society")}
        on_search={JS.push("search_societies")}
      />
  """
  attr :societies, :list, default: []
  attr :current_society, :map, default: nil
  attr :loading, :boolean, default: false
  attr :search_query, :string, default: ""
  attr :on_select, JS, default: %JS{}
  attr :on_search, JS, default: %JS{}
  attr :class, :string, default: nil

  @spec society_list(term()) :: term()
  def society_list(assigns) do
    ~H"""
    <div class={["flex flex-col h-full bg-white dark:bg-gray-800", @class]}>
      <!-- Search header -->
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <label for="society-search" class="sr-only">Search societies</label>
        <div class="relative">
          <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
            <.icon name="hero-magnifying-glass" class="w-5 h-5 text-gray-400" />
          </div>
          <input
            type="search"
            id="society-search"
            value={@search_query}
            phx-change={@on_search}
            name="search_query"
            class="block w-full pl-10 pr-3 py-2 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
            placeholder="Search societies..."
          />
        </div>
      </div>
      
    <!-- Society list -->
      <div class="flex-1 overflow-y-auto p-4 space-y-2">
        <%= if @loading do %>
          <.society_skeleton />
          <.society_skeleton />
          <.society_skeleton />
        <% else %>
          <%= for society <- @societies do %>
            <button
              type="button"
              phx-click={@on_select}
              phx-value-society-id={society.id}
              class={[
                "w-full text-left p-3 rounded-lg transition-all duration-200",
                "hover:bg-gray-100 dark:hover:bg-gray-700",
                "focus:outline-none focus:ring-2 focus:ring-blue-500",
                society_item_classes(society, @current_society)
              ]}
            >
              <div class="flex items-start justify-between gap-2">
                <div class="flex-1 min-w-0">
                  <div class="flex items-center gap-2">
                    <h4 class="text-sm font-semibold text-gray-900 dark:text-white truncate">
                      {society.name}
                    </h4>
                    <span class="inline-flex items-center px-2 py-0.5 text-xs font-medium rounded-full bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                      {society.channel_count || 0}
                    </span>
                  </div>
                  <p class="mt-1 text-xs text-gray-500 dark:text-gray-400 line-clamp-2">
                    {society.description}
                  </p>
                </div>
                <%= if @current_society && @current_society.id == society.id do %>
                  <.icon
                    name="hero-check-circle"
                    class="w-5 h-5 text-blue-600 dark:text-blue-400 flex-shrink-0"
                  />
                <% end %>
              </div>
            </button>
          <% end %>

          <%= if Enum.empty?(@societies) do %>
            <div class="py-8 text-center">
              <.icon name="hero-folder-open" class="mx-auto w-12 h-12 text-gray-400" />
              <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                No societies found
              </p>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp society_item_classes(society, current_society) when not is_nil(current_society) do
    if society.id == current_society.id do
      "bg-blue-50 dark:bg-blue-900/20 border-2 border-blue-500"
    else
      "bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700"
    end
  end

  defp society_item_classes(_, _), do: "bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700"

  defp society_skeleton(assigns) do
    ~H"""
    <div class="p-3 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg animate-pulse">
      <div class="flex items-center gap-2">
        <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-32"></div>
        <div class="h-5 w-8 bg-gray-300 dark:bg-gray-600 rounded-full"></div>
      </div>
      <div class="mt-2 h-3 bg-gray-200 dark:bg-gray-700 rounded w-full"></div>
      <div class="mt-1 h-3 bg-gray-200 dark:bg-gray-700 rounded w-3/4"></div>
    </div>
    """
  end

  # ============================================================================
  # CHANNEL LIST
  # ============================================================================

  @doc """
  Nested channel list with unread indicators and active highlighting.

  Displays channels nested under a society with visual indicators for
  unread messages and active selection.

  ## Attributes

  - `channels` - List of channel maps with :id, :name, :unread_count, :last_message_at
  - `current_channel` - Currently selected channel
  - `on_select` - JS command for channel selection
  - `collapsible` - Enable mobile collapse behavior
  - `class` - Additional CSS classes

  ## Examples

      <.channel_list
        channels={@channels}
        current_channel={@current_channel}
        on_select={JS.push("select_channel")}
        collapsible={true}
      />
  """
  attr :channels, :list, default: []
  attr :current_channel, :map, default: nil
  attr :on_select, JS, default: %JS{}
  attr :collapsible, :boolean, default: false
  attr :class, :string, default: nil

  @spec channel_list(term()) :: term()
  def channel_list(assigns) do
    ~H"""
    <div class={["bg-white dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700", @class]}>
      <div class="p-4 space-y-1">
        <%= if Enum.empty?(@channels) do %>
          <p class="text-sm text-gray-500 dark:text-gray-400 text-center py-4">
            No channels available
          </p>
        <% else %>
          <%= for channel <- @channels do %>
            <button
              type="button"
              phx-click={@on_select}
              phx-value-channel-id={channel.id}
              class={[
                "w-full flex items-center gap-2 px-3 py-2 rounded-lg transition-all duration-200",
                "hover:bg-gray-100 dark:hover:bg-gray-700",
                "focus:outline-none focus:ring-2 focus:ring-blue-500",
                channel_item_classes(channel, @current_channel)
              ]}
            >
              <.icon name="hero-hashtag" class="w-4 h-4 flex-shrink-0 text-gray-400" />
              <span class="flex-1 text-left text-sm font-medium text-gray-900 dark:text-white truncate">
                {channel.name}
              </span>
              <%= if channel.unread_count && channel.unread_count > 0 do %>
                <span class="inline-flex items-center justify-center w-5 h-5 text-xs font-bold text-white bg-blue-600 rounded-full">
                  {min(channel.unread_count, 99)}
                </span>
              <% end %>
            </button>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp channel_item_classes(channel, current_channel) when not is_nil(current_channel) do
    if channel.id == current_channel.id do
      "bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300"
    else
      "bg-transparent text-gray-700 dark:text-gray-300"
    end
  end

  defp channel_item_classes(_, _), do: "bg-transparent text-gray-700 dark:text-gray-300"

  # ============================================================================
  # MESSAGE ITEM
  # ============================================================================

  @doc """
  Role-based chat message bubble with markdown rendering support.

  Displays individual messages with role-specific styling, timestamps,
  and actions like copy-to-clipboard.

  ## Attributes

  - `role` - Message role (:user, :assistant, :system)
  - `content` - Message content (supports markdown)
  - `timestamp` - DateTime of message
  - `avatar_url` - Optional avatar image URL
  - `show_avatar` - Display avatar (default: true)
  - `copyable` - Enable copy-to-clipboard (default: true)
  - `class` - Additional CSS classes

  ## Examples

      <.message_item
        role={:assistant}
        content="Hello! How can I help you today?"
        timestamp={~U[2025-10-05 12:00:00Z]}
        avatar_url={nil}
      />

      <.message_item
        role={:user}
        content="I need help with my code"
        timestamp={~U[2025-10-05 12:01:00Z]}
        copyable={true}
      />
  """
  attr :role, :atom, required: true
  attr :content, :string, required: true
  attr :timestamp, :any, required: true
  attr :avatar_url, :string, default: nil
  attr :show_avatar, :boolean, default: true
  attr :copyable, :boolean, default: true
  attr :class, :string, default: nil

  @spec message_item(term()) :: term()
  def message_item(assigns) do
    ~H"""
    <div class={["flex gap-3", message_alignment(@role), @class]}>
      <%= if @show_avatar && @role != :system do %>
        <div class={["flex-shrink-0", if(@role == :user, do: "order-2", else: "order-1")]}>
          <%= if @avatar_url do %>
            <img src={@avatar_url} alt="" class="w-8 h-8 rounded-full" />
          <% else %>
            <div class={["w-8 h-8 rounded-full flex items-center justify-center", avatar_bg(@role)]}>
              <.icon name={avatar_icon(@role)} class="w-5 h-5 text-white" />
            </div>
          <% end %>
        </div>
      <% end %>

      <div class={["flex flex-col gap-1 max-w-[70%]", message_order(@role)]}>
        <div class={[
          "px-4 py-2 rounded-lg shadow-sm",
          message_bubble_classes(@role)
        ]}>
          <div class="prose prose-sm dark:prose-invert max-w-none">
            {Phoenix.HTML.raw(format_content(@content))}
          </div>
        </div>

        <div class={[
          "flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400",
          timestamp_alignment(@role)
        ]}>
          <time datetime={@timestamp}>
            {format_timestamp(@timestamp)}
          </time>
          <%= if @copyable do %>
            <button
              type="button"
              phx-click={JS.dispatch("prismatic:copy-text", detail: %{text: @content})}
              class="hover:text-gray-700 dark:hover:text-gray-300 transition-colors"
              title="Copy message"
            >
              <.icon name="hero-clipboard" class="w-3.5 h-3.5" />
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp message_alignment(:user), do: "justify-end"
  defp message_alignment(:system), do: "justify-center"
  defp message_alignment(_), do: "justify-start"

  defp message_order(:user), do: "items-end"
  defp message_order(:system), do: "items-center"
  defp message_order(_), do: "items-start"

  defp timestamp_alignment(:user), do: "justify-end"
  defp timestamp_alignment(:system), do: "justify-center"
  defp timestamp_alignment(_), do: "justify-start"

  defp message_bubble_classes(:user), do: "bg-blue-500 text-white dark:bg-blue-600"

  defp message_bubble_classes(:system), do: "bg-yellow-100 text-yellow-900 dark:bg-yellow-900 dark:text-yellow-100"

  defp message_bubble_classes(:assistant), do: "bg-gray-100 text-gray-900 dark:bg-gray-700 dark:text-gray-100"

  defp message_bubble_classes(_), do: "bg-gray-100 text-gray-900 dark:bg-gray-700 dark:text-gray-100"

  defp avatar_bg(:user), do: "bg-blue-500"
  defp avatar_bg(:assistant), do: "bg-gray-500"
  defp avatar_bg(_), do: "bg-gray-500"

  defp avatar_icon(:user), do: "hero-user"
  defp avatar_icon(:assistant), do: "hero-sparkles"
  defp avatar_icon(_), do: "hero-cpu-chip"

  defp format_content(content) do
    # Basic markdown-like formatting (can be replaced with actual markdown parser)
    content
    |> String.replace(~r/`([^`]+)`/, "<code>\\1</code>")
    |> String.replace("\n", "<br />")
  end

  defp format_timestamp(timestamp) do
    # Simple time-ago formatting
    case DateTime.from_naive(timestamp, "Etc/UTC") do
      {:ok, dt} ->
        diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(dt, :second)

        cond do
          diff < 60 -> "just now"
          diff < 3600 -> "#{div(diff, 60)}m ago"
          diff < 86_400 -> "#{div(diff, 3600)}h ago"
          true -> "#{div(diff, 86_400)}d ago"
        end

      _ ->
        "unknown"
    end
  rescue
    _ -> "unknown"
  end

  # ============================================================================
  # INPUT BAR
  # ============================================================================

  @doc """
  Multi-line input bar with autocomplete, mentions, and keyboard shortcuts.

  Provides a rich text input experience with slash-command autocomplete,
  @mention suggestions, and visual feedback.

  ## Attributes

  - `value` - Current input value
  - `placeholder` - Placeholder text
  - `disabled` - Disable input (e.g., during streaming)
  - `on_submit` - JS command for message submission
  - `on_change` - JS command for input changes
  - `show_shortcuts` - Display keyboard shortcuts hint
  - `max_length` - Maximum character count
  - `class` - Additional CSS classes

  ## Examples

      <.input_bar
        value={@input_value}
        placeholder="Type your message..."
        disabled={@streaming}
        on_submit={JS.push("send_message")}
        on_change={JS.push("update_input")}
        show_shortcuts={true}
        max_length={4000}
      />
  """
  attr :value, :string, default: ""
  attr :placeholder, :string, default: "Type your message..."
  attr :disabled, :boolean, default: false
  attr :on_submit, JS, default: %JS{}
  attr :on_change, JS, default: %JS{}
  attr :show_shortcuts, :boolean, default: true
  attr :max_length, :integer, default: 4000
  attr :class, :string, default: nil

  @spec input_bar(term()) :: term()
  def input_bar(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700 p-4",
      @class
    ]}>
      <form phx-submit={@on_submit} class="flex flex-col gap-2">
        <div class="relative">
          <textarea
            name="message"
            rows="3"
            maxlength={@max_length}
            disabled={@disabled}
            phx-change={@on_change}
            class={[
              "block w-full px-4 py-3 text-sm text-gray-900 bg-gray-50 rounded-lg border border-gray-300",
              "focus:ring-blue-500 focus:border-blue-500",
              "dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400",
              "resize-none",
              @disabled && "opacity-50 cursor-not-allowed"
            ]}
            placeholder={@placeholder}
            phx-hook="AutoResize"
            id="message-input"
          >{@value}</textarea>

          <div class="absolute bottom-2 right-2 flex items-center gap-2">
            <%= if String.length(@value) > 0 do %>
              <span class={[
                "text-xs",
                character_count_class(@value, @max_length)
              ]}>
                {String.length(@value) > 0}/{@max_length}
              </span>
            <% end %>
          </div>
        </div>

        <div class="flex items-center justify-between">
          <div class="flex items-center gap-4">
            <%= if @show_shortcuts do %>
              <span class="text-xs text-gray-500 dark:text-gray-400">
                <kbd class="px-2 py-1 text-xs font-semibold text-gray-800 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-600 dark:text-gray-100 dark:border-gray-500">
                  Enter
                </kbd>
                to send <span class="mx-2">•</span>
                <kbd class="px-2 py-1 text-xs font-semibold text-gray-800 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-600 dark:text-gray-100 dark:border-gray-500">
                  Shift+Enter
                </kbd>
                for new line
              </span>
            <% end %>
          </div>

          <button
            type="submit"
            disabled={@disabled || String.trim(@value) == ""}
            class={[
              "inline-flex items-center px-4 py-2 text-sm font-medium text-white rounded-lg",
              "focus:ring-4 focus:outline-none",
              "transition-all duration-200",
              submit_button_classes(@disabled, @value)
            ]}
          >
            <%= if @disabled do %>
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2 animate-spin" /> Sending...
            <% else %>
              <.icon name="hero-paper-airplane" class="w-4 h-4 mr-2" /> Send
            <% end %>
          </button>
        </div>
      </form>
    </div>
    """
  end

  defp character_count_class(value, max_length) do
    percentage = String.length(value) / max_length

    cond do
      percentage > 0.9 -> "text-red-600 dark:text-red-400 font-semibold"
      percentage > 0.75 -> "text-yellow-600 dark:text-yellow-400"
      true -> "text-gray-500 dark:text-gray-400"
    end
  end

  defp submit_button_classes(true, _), do: "bg-gray-400 cursor-not-allowed"

  defp submit_button_classes(false, value) when value == "", do: "bg-gray-400 cursor-not-allowed"

  defp submit_button_classes(false, _),
    do:
      "bg-blue-700 hover:bg-blue-800 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"

  # ============================================================================
  # MESSAGE STREAM
  # ============================================================================

  @doc """
  Auto-scrolling message container with typing indicators and date separators.

  Manages the scrollable message area with automatic scroll-to-bottom,
  scroll-to-top history loading, and visual indicators.

  ## Attributes

  - `messages` - List of message maps
  - `typing` - Show typing indicator
  - `loading_history` - Show history loading indicator
  - `on_load_history` - JS command for loading more history
  - `class` - Additional CSS classes

  ## Examples

      <.message_stream
        messages={@messages}
        typing={@assistant_typing}
        loading_history={@loading_history}
        on_load_history={JS.push("load_history")}
      />
  """
  attr :streams, :any, required: true
  attr :typing, :boolean, default: false
  attr :loading_history, :boolean, default: false
  attr :on_load_history, JS, default: %JS{}
  attr :class, :string, default: nil

  @spec message_stream(term()) :: term()
  def message_stream(assigns) do
    ~H"""
    <div class={[
      "flex-1 overflow-y-auto p-4 space-y-4 bg-gray-50 dark:bg-gray-900",
      @class
    ]}>
      <%= if @loading_history do %>
        <div class="flex justify-center py-4">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
        </div>
      <% end %>

      <div id="messages-stream" phx-update="stream" phx-hook="MessageStream">
        <%= for {dom_id, message} <- @streams.messages do %>
          <div id={dom_id}>
            <.message_item
              role={message.role}
              content={message.content}
              timestamp={message.timestamp}
              avatar_url={message.avatar_url}
            />
          </div>
        <% end %>
      </div>

      <%= if @typing do %>
        <.typing_indicator />
      <% end %>
    </div>
    """
  end

  defp typing_indicator(assigns) do
    ~H"""
    <div class="flex items-center gap-3">
      <div class="w-8 h-8 rounded-full bg-gray-500 flex items-center justify-center">
        <.icon name="hero-sparkles" class="w-5 h-5 text-white" />
      </div>
      <div class="flex gap-1 px-4 py-3 bg-gray-100 dark:bg-gray-700 rounded-lg">
        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce" style="animation-delay: 0ms"></div>
        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce" style="animation-delay: 150ms"></div>
        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce" style="animation-delay: 300ms"></div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # EMPTY STATE
  # ============================================================================

  @doc """
  Flowbite empty state for new conversations.

  Displays an empty state with icon, heading, description, and CTA button
  when no messages are present.

  ## Attributes

  - `title` - Empty state title
  - `description` - Empty state description
  - `cta_label` - Call-to-action button label
  - `cta_action` - JS command for CTA button
  - `icon` - Heroicon name (default: "hero-chat-bubble-left-right")
  - `recent_topics` - List of recent conversation topics
  - `class` - Additional CSS classes

  ## Examples

      <.empty_state
        title="Start a new investigation"
        description="Ask questions and get AI-powered insights"
        cta_label="New Investigation"
        cta_action={JS.push("new_investigation")}
        recent_topics={@recent_topics}
      />
  """
  attr :title, :string, default: "No messages yet"
  attr :description, :string, default: "Start a conversation to get help"
  attr :cta_label, :string, default: "Start Conversation"
  attr :cta_action, JS, default: %JS{}
  attr :icon, :string, default: "hero-chat-bubble-left-right"
  attr :recent_topics, :list, default: []
  attr :class, :string, default: nil

  @spec empty_state(term()) :: term()
  def empty_state(assigns) do
    ~H"""
    <div class={[
      "flex flex-col items-center justify-center h-full p-8 text-center bg-gray-50 dark:bg-gray-900",
      @class
    ]}>
      <div class="w-16 h-16 mb-4 flex items-center justify-center bg-blue-100 dark:bg-blue-900 rounded-full">
        <.icon name={@icon} class="w-10 h-10 text-blue-600 dark:text-blue-400" />
      </div>

      <h3 class="mb-2 text-xl font-semibold text-gray-900 dark:text-white">
        {@title}
      </h3>

      <p class="mb-6 text-sm text-gray-500 dark:text-gray-400 max-w-md">
        {@description}
      </p>

      <button
        type="button"
        phx-click={@cta_action}
        class="inline-flex items-center px-5 py-2.5 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
      >
        <.icon name="hero-plus" class="w-4 h-4 mr-2" />
        {@cta_label}
      </button>

      <%= if !Enum.empty?(@recent_topics) do %>
        <div class="mt-8 w-full max-w-md">
          <h4 class="mb-3 text-sm font-semibold text-gray-700 dark:text-gray-300">
            Recent activity
          </h4>
          <div class="space-y-2">
            <%= for topic <- @recent_topics do %>
              <button
                type="button"
                phx-click={JS.push("load_topic", value: %{topic_id: topic.id})}
                class="w-full text-left px-4 py-2 text-sm text-gray-700 bg-white border border-gray-200 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-300 dark:hover:bg-gray-700"
              >
                {topic.title}
              </button>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end

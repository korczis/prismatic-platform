defmodule PrismaticWeb.Components.InvestigationUI do
  @moduledoc """
  Reusable UI components for the Investigation Platform (Slack-like OSINT interface).

  This module provides a comprehensive set of components for building
  investigation dashboards, agent coordination, and collaborative intelligence
  gathering interfaces.

  ## Component Categories

  - **Layout Components**: Sidebar, main content area, split panels
  - **Status Indicators**: Agent status, health badges, progress indicators
  - **Cards**: Investigation cards, agent cards, evidence cards
  - **Interactive Components**: Chat messages, thread displays, command palette
  - **Data Visualization**: Status gauges, progress bars, timeline displays

  All components follow Flowbite design patterns and support dark mode.
  """

  use Phoenix.Component

  use Phoenix.VerifiedRoutes,
    endpoint: PrismaticWeb.Endpoint,
    router: PrismaticWeb.Router,
    statics: PrismaticWeb.static_paths()

  # ============================================================================
  # Layout Components
  # ============================================================================

  @doc """
  Renders the investigation platform sidebar with channels, agents, and utilities.

  ## Examples

      <.investigation_sidebar
        active_case="case-123"
        current_channel={:plan}
        agents={@agents}
      />

  ## Attributes

    * `active_case` (string) - Active investigation case ID
    * `current_channel` (atom) - Currently selected channel
    * `agents` (list) - List of agent status maps
  """
  attr :active_case, :string, required: true
  attr :current_channel, :atom, default: nil
  attr :agents, :list, default: []
  attr :class, :string, default: ""

  @spec investigation_sidebar(term()) :: term()
  def investigation_sidebar(assigns) do
    ~H"""
    <aside class={[
      "fixed top-16 left-0 z-30 w-64 h-[calc(100vh-4rem)] overflow-y-auto transition-transform",
      "bg-gray-50 dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700",
      @class
    ]}>
      <!-- Active Case Header -->
      <div class="px-4 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-2 min-w-0">
            <span class="text-sm font-semibold text-gray-900 dark:text-white truncate">
              #{@active_case}
            </span>
            <.status_badge status={:active} size={:sm} />
          </div>
          <button
            type="button"
            class="p-1.5 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
            title="Case settings"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
              />
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
              />
            </svg>
          </button>
        </div>
      </div>
      <!-- Channels Section -->
      <div class="px-3 py-4">
        <h3 class="mb-2 text-xs font-semibold text-gray-500 uppercase dark:text-gray-400">
          Channels
        </h3>
        <ul class="space-y-1">
          <.channel_link
            channel={:plan}
            icon="clipboard-document-list"
            label="plan"
            current={@current_channel}
          />
          <.channel_link
            channel={:evidence}
            icon="folder-open"
            label="evidence"
            current={@current_channel}
          />
          <.channel_link
            channel={:graph}
            icon="share"
            label="graph"
            current={@current_channel}
          />
          <.channel_link
            channel={:metrics}
            icon="chart-bar"
            label="metrics"
            current={@current_channel}
          />
          <.channel_link
            channel={:mendel}
            icon="beaker"
            label="mendel"
            current={@current_channel}
          />
          <.channel_link
            channel={:threads}
            icon="chat-bubble-left-right"
            label="threads"
            current={@current_channel}
          />
        </ul>
      </div>
      <!-- Agents Section -->
      <div class="px-3 py-4 border-t border-gray-200 dark:border-gray-700">
        <h3 class="mb-2 text-xs font-semibold text-gray-500 uppercase dark:text-gray-400">
          Agents
        </h3>
        <ul class="space-y-1">
          <li>
            <button
              type="button"
              class="flex items-center justify-between w-full px-3 py-2 text-sm font-medium text-gray-900 rounded-lg hover:bg-gray-100 dark:text-white dark:hover:bg-gray-700 transition-colors"
            >
              <div class="flex items-center gap-2 min-w-0">
                <.agent_avatar name="you" status={:online} />
                <span class="truncate">you</span>
              </div>
              <span class="text-xs text-gray-500 dark:text-gray-400">(owner)</span>
            </button>
          </li>

          <%= for agent <- @agents do %>
            <li>
              <button
                type="button"
                class="flex items-center justify-between w-full px-3 py-2 text-sm font-medium text-gray-900 rounded-lg hover:bg-gray-100 dark:text-white dark:hover:bg-gray-700 transition-colors"
              >
                <div class="flex items-center gap-2 min-w-0">
                  <.agent_avatar name={agent.name} status={agent.status} />
                  <span class="truncate">@{agent.name}</span>
                </div>
                <%= if Map.get(agent, :badge) do %>
                  <span class="text-xs text-gray-500 dark:text-gray-400">
                    ({agent.badge})
                  </span>
                <% end %>
              </button>
            </li>
          <% end %>
        </ul>
      </div>
      <!-- Utility Menu -->
      <div class="px-3 py-4 border-t border-gray-200 dark:border-gray-700">
        <ul class="space-y-1">
          <.utility_link icon="magnifying-glass" label="SEARCH" />
          <.utility_link icon="chart-bar" label="GRAPH VIEW" />
          <.utility_link icon="document-duplicate" label="FILES" />
          <.utility_link icon="cog-6-tooth" label="SETTINGS" />
        </ul>
      </div>
    </aside>
    """
  end

  # ============================================================================
  # Status Components
  # ============================================================================

  @doc """
  Renders a status badge with customizable color and size.

  ## Examples

      <.status_badge status={:active} />
      <.status_badge status={:running} size={:lg} />

  ## Attributes

    * `status` (atom) - Status type (:active, :running, :complete, :error, :queued)
    * `size` (atom) - Badge size (:sm, :md, :lg)
  """
  attr :status, :atom, required: true
  attr :size, :atom, default: :md

  @spec status_badge(term()) :: term()
  def status_badge(assigns) do
    {color_classes, label} =
      case assigns.status do
        :active ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "active"}

        :running ->
          {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300", "running"}

        :complete ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "complete"}

        :error ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "error"}

        :queued ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "queued"}

        :pending ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "pending"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "unknown"}
      end

    size_classes =
      case assigns.size do
        :sm -> "px-2 py-0.5 text-xs"
        :md -> "px-2.5 py-0.5 text-sm"
        :lg -> "px-3 py-1 text-base"
      end

    assigns = assign(assigns, color_classes: color_classes, label: label, size_classes: size_classes)

    ~H"""
    <span class={[
      "inline-flex items-center font-medium rounded",
      @color_classes,
      @size_classes
    ]}>
      {@label}
    </span>
    """
  end

  @doc """
  Renders an agent avatar with online status indicator.

  ## Examples

      <.agent_avatar name="ares" status={:online} />
      <.agent_avatar name="mendel" status={:busy} size={:lg} />
  """
  attr :name, :string, required: true
  attr :status, :atom, default: :offline
  attr :size, :atom, default: :md

  @spec agent_avatar(term()) :: term()
  def agent_avatar(assigns) do
    {avatar_size, dot_size, initials_size} =
      case assigns.size do
        :sm -> {"w-6 h-6", "w-2 h-2", "text-xs"}
        :md -> {"w-8 h-8", "w-2.5 h-2.5", "text-sm"}
        :lg -> {"w-10 h-10", "w-3 h-3", "text-base"}
      end

    status_color =
      case assigns.status do
        :online -> "bg-green-500"
        :busy -> "bg-yellow-500"
        :away -> "bg-gray-400"
        :offline -> "bg-gray-300"
        _ -> "bg-gray-300"
      end

    # Generate avatar color based on name
    avatar_color =
      case String.downcase(assigns.name) do
        "you" -> "bg-blue-500"
        "ares" -> "bg-green-500"
        "mendel" -> "bg-purple-500"
        "osint" -> "bg-red-500"
        "reporter" -> "bg-yellow-500"
        "cuzk" -> "bg-orange-500"
        _ -> "bg-gray-500"
      end

    initials =
      assigns.name
      |> String.slice(0, 1)
      |> String.upcase()

    assigns =
      assign(assigns,
        avatar_size: avatar_size,
        dot_size: dot_size,
        initials_size: initials_size,
        status_color: status_color,
        avatar_color: avatar_color,
        initials: initials
      )

    ~H"""
    <div class="relative">
      <div class={[
        "rounded-full flex items-center justify-center text-white font-bold",
        @avatar_size,
        @avatar_color,
        @initials_size
      ]}>
        {@initials}
      </div>
      <span class={[
        "absolute bottom-0 right-0 rounded-full border-2 border-white dark:border-gray-800",
        @dot_size,
        @status_color
      ]}>
      </span>
    </div>
    """
  end

  # ============================================================================
  # Card Components
  # ============================================================================

  @doc """
  Renders an investigation card with metadata and actions.

  ## Examples

      <.investigation_card
        title="TND-2025-001"
        description="Ministry of Transport - Road maintenance"
        metadata={[
          {"Deadline", "2025-02-12"},
          {"Bidders", "7"},
          {"Risk", "0.42"}
        ]}
        actions={[
          {"Open", nil},
          {"Compare bids", nil},
          {"Risk", nil}
        ]}
      />
  """
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :metadata, :list, default: []
  attr :actions, :list, default: []
  attr :badge, :map, default: nil

  @spec investigation_card(term()) :: term()
  def investigation_card(assigns) do
    ~H"""
    <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm hover:shadow-md transition-shadow dark:bg-gray-800 dark:border-gray-700">
      <div class="flex items-start justify-between mb-4">
        <div class="min-w-0 flex-1">
          <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-2">
            {@title}
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            {@description}
          </p>
        </div>
        <%= if @badge do %>
          <.status_badge status={@badge.status} />
        <% end %>
      </div>

      <%= if @metadata != [] do %>
        <div class="flex items-center gap-4 mb-4 text-sm text-gray-600 dark:text-gray-400 flex-wrap">
          <%= for {label, value} <- @metadata do %>
            <span>{label}: <span class="font-medium">{value}</span></span>
          <% end %>
        </div>
      <% end %>

      <%= if @actions != [] do %>
        <div class="flex flex-wrap gap-2">
          <%= for {label, _handler} <- @actions do %>
            <button
              type="button"
              class="px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 transition-colors"
            >
              {label}
            </button>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Private Components
  # ============================================================================

  attr :channel, :atom, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :current, :atom, default: nil

  defp channel_link(assigns) do
    is_active = assigns.channel == assigns.current

    assigns = assign(assigns, is_active: is_active)

    ~H"""
    <li>
      <.link
        navigate={"/investigations/#{@channel}"}
        class={[
          "flex items-center gap-2 px-3 py-2 text-sm font-medium rounded-lg transition-colors",
          if(@is_active,
            do:
              "text-indigo-600 dark:text-indigo-400 bg-indigo-50 dark:bg-indigo-900/50 border border-indigo-200 dark:border-indigo-700",
            else: "text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
          )
        ]}
      >
        <.heroicon name={@icon} class="w-4 h-4" />
        <span>#{@label}</span>
      </.link>
    </li>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true

  defp utility_link(assigns) do
    ~H"""
    <li>
      <button
        type="button"
        class="flex items-center gap-2 w-full px-3 py-2 text-sm font-medium text-gray-700 rounded-lg hover:bg-gray-100 dark:text-gray-300 dark:hover:bg-gray-700 transition-colors"
      >
        <.heroicon name={@icon} class="w-5 h-5" />
        <span>{@label}</span>
      </button>
    </li>
    """
  end

  # Simple heroicon wrapper
  attr :name, :string, required: true
  attr :class, :string, default: "w-5 h-5"

  defp heroicon(assigns) do
    # Map common icon names to SVG paths
    icon_path =
      case assigns.name do
        "clipboard-document-list" ->
          "M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"

        "folder-open" ->
          "M5 19a2 2 0 01-2-2V7a2 2 0 012-2h4l2 2h4a2 2 0 012 2v1M5 19h14a2 2 0 002-2v-5a2 2 0 00-2-2H9a2 2 0 00-2 2v5a2 2 0 01-2 2z"

        "share" ->
          "M8.684 13.342C8.886 12.938 9 12.482 9 12c0-.482-.114-.938-.316-1.342m0 2.684a3 3 0 110-2.684m0 2.684l6.632 3.316m-6.632-6l6.632-3.316m0 0a3 3 0 105.367-2.684 3 3 0 00-5.367 2.684zm0 9.316a3 3 0 105.368 2.684 3 3 0 00-5.368-2.684z"

        "chart-bar" ->
          "M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"

        "beaker" ->
          "M19.428 15.428a2 2 0 00-1.022-.547l-2.387-.477a6 6 0 00-3.86.517l-.318.158a6 6 0 01-3.86.517L6.05 15.21a2 2 0 00-1.806.547M8 4h8l-1 1v5.172a2 2 0 00.586 1.414l5 5c1.26 1.26.367 3.414-1.415 3.414H4.828c-1.782 0-2.674-2.154-1.414-3.414l5-5A2 2 0 009 10.172V5L8 4z"

        "chat-bubble-left-right" ->
          "M20 2H4c-1.1 0-1.99.9-1.99 2L2 22l4-4h14c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2zM6 9h12v2H6V9zm8 5H6v-2h8v2zm4-6H6V6h12v2z"

        "magnifying-glass" ->
          "M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"

        "document-duplicate" ->
          "M8 7v8a2 2 0 002 2h6M8 7V5a2 2 0 012-2h4.586a1 1 0 01.707.293l4.414 4.414a1 1 0 01.293.707V15a2 2 0 01-2 2h-2M8 7H6a2 2 0 00-2 2v10a2 2 0 002 2h8a2 2 0 002-2v-2"

        "cog-6-tooth" ->
          "M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z M15 12a3 3 0 11-6 0 3 3 0 016 0z"

        _ ->
          "M12 6v6m0 0v6m0-6h6m-6 0H6"
      end

    assigns = assign(assigns, icon_path: icon_path)

    ~H"""
    <svg
      class={@class}
      fill="none"
      viewBox="0 0 24 24"
      stroke-width="2"
      stroke="currentColor"
    >
      <path stroke-linecap="round" stroke-linejoin="round" d={@icon_path} />
    </svg>
    """
  end
end

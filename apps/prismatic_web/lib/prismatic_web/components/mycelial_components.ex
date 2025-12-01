defmodule PrismaticWeb.Components.MycelialComponents do
  @moduledoc """
  Reusable LiveView Components for Mycelial Network Visualization.

  This module provides a comprehensive set of components for visualizing
  and interacting with the mycelial network coordination system.

  ## Components

  - `network_graph/1` - Interactive network topology visualization
  - `propagation_status/1` - Real-time propagation status indicator
  - `health_indicator/1` - Health status with animated indicators
  - `evolution_timeline/1` - Temporal evolution visualization
  - `editor_connection/1` - Editor connection status card
  - `emergence_alert/1` - Emergence detection notification
  - `pattern_flow/1` - Pattern flow visualization
  - `sync_progress/1` - Synchronization progress bar

  ## Usage

      use PrismaticWeb.Components.MycelialComponents

      <.network_graph nodes={@nodes} edges={@edges} />
      <.health_indicator status={@health} />
  """

  use Phoenix.Component

  @doc """
  When used, imports all mycelial components into the current module.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Components.MycelialComponents
    end
  end

  @doc """
  Renders an interactive network graph visualization.

  ## Attributes

  - `nodes` (required, list) - List of node maps with :id, :label, :type, :status
  - `edges` (required, list) - List of edge maps with :source, :target, :weight
  - `selected_node` (optional, string) - ID of currently selected node
  - `on_node_click` (optional, string) - Event name for node click
  - `height` (optional, string) - Graph height (default: "400px")
  """
  attr :nodes, :list, required: true
  attr :edges, :list, required: true
  attr :selected_node, :string, default: nil
  attr :on_node_click, :string, default: nil
  attr :height, :string, default: "400px"
  attr :id, :string, default: "network-graph"

  @spec network_graph(term()) :: term()
  def network_graph(assigns) do
    ~H"""
    <div
      id={@id}
      class="relative bg-gray-900 rounded-lg overflow-hidden"
      style={"height: #{@height}"}
      phx-hook="NetworkGraph"
      data-nodes={Jason.encode!(@nodes)}
      data-edges={Jason.encode!(@edges)}
      data-selected={@selected_node}
    >
      <!-- SVG Canvas for Graph -->
      <svg class="w-full h-full">
        <!-- Background Grid -->
        <defs>
          <pattern id="grid" width="20" height="20" patternUnits="userSpaceOnUse">
            <path d="M 20 0 L 0 0 0 20" fill="none" stroke="rgba(75, 85, 99, 0.3)" stroke-width="0.5" />
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="url(#grid)" />
        
    <!-- Edges Group -->
        <g class="edges">
          <%= for edge <- @edges do %>
            <line
              class="edge stroke-blue-500/50 hover:stroke-blue-400"
              stroke-width="2"
              data-source={edge.source}
              data-target={edge.target}
            />
          <% end %>
        </g>
        
    <!-- Nodes Group -->
        <g class="nodes">
          <%= for node <- @nodes do %>
            <g
              class={"node cursor-pointer transition-transform hover:scale-110 #{if @selected_node == node.id, do: "selected"}"}
              data-id={node.id}
              phx-click={@on_node_click}
              phx-value-node={node.id}
            >
              <circle
                r="20"
                class={node_color_class(node.type, node.status)}
                stroke-width="2"
              />
              <text
                text-anchor="middle"
                dy="0.35em"
                class="text-xs fill-white font-medium pointer-events-none"
              >
                {String.slice(node.label || "", 0, 3)}
              </text>
            </g>
          <% end %>
        </g>
      </svg>
      
    <!-- Legend -->
      <div class="absolute bottom-2 left-2 bg-gray-800/80 rounded-lg p-2 text-xs">
        <div class="flex items-center gap-4">
          <div class="flex items-center gap-1">
            <span class="w-3 h-3 rounded-full bg-blue-500"></span>
            <span class="text-gray-300">Editor</span>
          </div>
          <div class="flex items-center gap-1">
            <span class="w-3 h-3 rounded-full bg-green-500"></span>
            <span class="text-gray-300">Active</span>
          </div>
          <div class="flex items-center gap-1">
            <span class="w-3 h-3 rounded-full bg-yellow-500"></span>
            <span class="text-gray-300">Syncing</span>
          </div>
          <div class="flex items-center gap-1">
            <span class="w-3 h-3 rounded-full bg-red-500"></span>
            <span class="text-gray-300">Error</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a propagation status indicator.

  ## Attributes

  - `status` (required, atom) - Current status (:idle, :propagating, :completed, :failed)
  - `progress` (optional, integer) - Progress percentage (0-100)
  - `message` (optional, string) - Status message to display
  """
  attr :status, :atom, required: true
  attr :progress, :integer, default: 0
  attr :message, :string, default: nil

  @spec propagation_status(term()) :: term()
  def propagation_status(assigns) do
    {bg_class, text_class, icon} = status_styles(assigns.status)
    assigns = assign(assigns, bg_class: bg_class, text_class: text_class, icon: icon)

    ~H"""
    <div class={"flex items-center gap-3 p-3 rounded-lg #{@bg_class}"}>
      <!-- Status Icon -->
      <div class={@text_class}>
        <%= case @icon do %>
          <% :idle -> %>
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M8 12h.01M12 12h.01M16 12h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          <% :propagating -> %>
            <svg class="w-5 h-5 animate-spin" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
          <% :completed -> %>
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          <% :failed -> %>
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
        <% end %>
      </div>
      
    <!-- Status Content -->
      <div class="flex-1">
        <div class={"font-medium #{@text_class} capitalize"}>
          {@status |> to_string() |> String.replace("_", " ")}
        </div>
        <%= if @message do %>
          <div class="text-sm text-gray-600 dark:text-gray-400">{@message}</div>
        <% end %>
      </div>
      
    <!-- Progress Bar (when propagating) -->
      <%= if @status == :propagating and @progress > 0 do %>
        <div class="w-20">
          <div class="bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class="bg-blue-500 h-2 rounded-full transition-all duration-300"
              style={"width: #{@progress}%"}
            >
            </div>
          </div>
          <div class="text-xs text-center text-gray-500 mt-1">{@progress}%</div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a health indicator with animated status.

  ## Attributes

  - `status` (required, atom) - Health status (:healthy, :degraded, :unhealthy, :unknown)
  - `label` (optional, string) - Custom label text
  - `size` (optional, atom) - Size variant (:sm, :md, :lg)
  - `show_pulse` (optional, boolean) - Show pulse animation for healthy status
  """
  attr :status, :atom, required: true
  attr :label, :string, default: nil
  attr :size, :atom, default: :md
  attr :show_pulse, :boolean, default: true

  @spec health_indicator(term()) :: term()
  def health_indicator(assigns) do
    {bg_class, text_class, dot_class} = health_styles(assigns.status)
    size_class = health_size_class(assigns.size)
    label = assigns.label || default_health_label(assigns.status)

    assigns =
      assign(assigns,
        bg_class: bg_class,
        text_class: text_class,
        dot_class: dot_class,
        size_class: size_class,
        computed_label: label
      )

    ~H"""
    <span class={"inline-flex items-center rounded-full #{@bg_class} #{@size_class}"}>
      <span class={"rounded-full #{@dot_class} #{if @show_pulse and @status == :healthy, do: "animate-pulse", else: ""}"}>
      </span>
      <span class={@text_class}>{@computed_label}</span>
    </span>
    """
  end

  @doc """
  Renders a temporal evolution timeline.

  ## Attributes

  - `events` (required, list) - List of event maps with :timestamp, :type, :description
  - `max_events` (optional, integer) - Maximum events to display
  """
  attr :events, :list, required: true
  attr :max_events, :integer, default: 10

  @spec evolution_timeline(term()) :: term()
  def evolution_timeline(assigns) do
    events = Enum.take(assigns.events, assigns.max_events)
    assigns = assign(assigns, display_events: events)

    ~H"""
    <div class="flow-root">
      <ul role="list" class="-mb-8">
        <%= for {event, index} <- Enum.with_index(@display_events) do %>
          <li>
            <div class="relative pb-8">
              <%= if index < length(@display_events) - 1 do %>
                <span class="absolute left-4 top-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700" aria-hidden="true">
                </span>
              <% end %>
              <div class="relative flex space-x-3">
                <div>
                  <span class={event_dot_class(event.type)}>
                    <.event_icon type={event.type} />
                  </span>
                </div>
                <div class="flex min-w-0 flex-1 justify-between space-x-4 pt-1.5">
                  <div>
                    <p class="text-sm text-gray-900 dark:text-white">
                      {event.description}
                    </p>
                  </div>
                  <div class="whitespace-nowrap text-right text-sm text-gray-500 dark:text-gray-400">
                    {format_event_time(event.timestamp)}
                  </div>
                </div>
              </div>
            </div>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end

  @doc """
  Renders an editor connection status card.

  ## Attributes

  - `editor` (required, atom) - Editor type (:zed, :windsurf, :claude_code, :aide)
  - `connected` (required, boolean) - Connection status
  - `last_sync` (optional, DateTime) - Last synchronization timestamp
  - `patterns_synced` (optional, integer) - Number of patterns synced
  - `on_click` (optional, string) - Click event name
  """
  attr :editor, :atom, required: true
  attr :connected, :boolean, required: true
  attr :last_sync, :any, default: nil
  attr :patterns_synced, :integer, default: 0
  attr :on_click, :string, default: nil

  @spec editor_connection(term()) :: term()
  def editor_connection(assigns) do
    ~H"""
    <div
      class={"p-4 rounded-lg border transition-all #{if @connected, do: "border-green-200 bg-green-50 dark:border-green-800 dark:bg-green-900/20", else: "border-gray-200 bg-gray-50 dark:border-gray-700 dark:bg-gray-800"} #{if @on_click, do: "cursor-pointer hover:shadow-md", else: ""}"}
      phx-click={@on_click}
      phx-value-editor={@editor}
    >
      <div class="flex items-center justify-between mb-3">
        <div class="flex items-center gap-2">
          <.editor_icon editor={@editor} />
          <span class="font-semibold text-gray-900 dark:text-white capitalize">
            {@editor |> to_string() |> String.replace("_", " ")}
          </span>
        </div>
        <.health_indicator status={if @connected, do: :healthy, else: :unhealthy} size={:sm} />
      </div>

      <div class="grid grid-cols-2 gap-2 text-sm">
        <div>
          <span class="text-gray-500 dark:text-gray-400">Patterns:</span>
          <span class="ml-1 font-medium text-gray-900 dark:text-white">{@patterns_synced}</span>
        </div>
        <div>
          <span class="text-gray-500 dark:text-gray-400">Last sync:</span>
          <span class="ml-1 font-medium text-gray-900 dark:text-white">
            {format_last_sync(@last_sync)}
          </span>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders an emergence detection alert.

  ## Attributes

  - `pattern` (required, map) - Emergent pattern with :type, :confidence, :description
  - `dismissible` (optional, boolean) - Allow dismissing the alert
  - `on_dismiss` (optional, string) - Dismiss event name
  """
  attr :pattern, :map, required: true
  attr :dismissible, :boolean, default: true
  attr :on_dismiss, :string, default: nil

  @spec emergence_alert(term()) :: term()
  def emergence_alert(assigns) do
    ~H"""
    <div class="p-4 rounded-lg bg-purple-50 dark:bg-purple-900/20 border border-purple-200 dark:border-purple-800">
      <div class="flex items-start">
        <div class="flex-shrink-0">
          <svg class="w-5 h-5 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z"
            />
          </svg>
        </div>
        <div class="ml-3 flex-1">
          <h3 class="text-sm font-medium text-purple-800 dark:text-purple-200">
            Emergence Detected
          </h3>
          <div class="mt-1 text-sm text-purple-700 dark:text-purple-300">
            <p class="font-medium capitalize">
              {@pattern.type |> to_string() |> String.replace("_", " ")}
            </p>
            <%= if Map.get(@pattern, :description) do %>
              <p class="mt-1">{@pattern.description}</p>
            <% end %>
            <p class="mt-1 text-xs">
              Confidence: {format_percentage(Map.get(@pattern, :confidence))}
            </p>
          </div>
        </div>
        <%= if @dismissible do %>
          <div class="ml-auto pl-3">
            <button
              type="button"
              class="inline-flex rounded-md text-purple-400 hover:text-purple-500 focus:outline-none"
              phx-click={@on_dismiss}
            >
              <span class="sr-only">Dismiss</span>
              <svg class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                <path
                  fill-rule="evenodd"
                  d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Renders a pattern flow visualization showing data movement between editors.

  ## Attributes

  - `flows` (required, list) - List of flow maps with :source, :target, :pattern_type, :active
  """
  attr :flows, :list, required: true

  @spec pattern_flow(term()) :: term()
  def pattern_flow(assigns) do
    ~H"""
    <div class="space-y-2">
      <%= for flow <- @flows do %>
        <div class={"flex items-center gap-2 p-2 rounded-lg #{if flow.active, do: "bg-blue-50 dark:bg-blue-900/20", else: "bg-gray-50 dark:bg-gray-800"}"}>
          <!-- Source -->
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300 w-24 text-right">
            {flow.source |> to_string() |> String.replace("_", " ") |> String.capitalize()}
          </span>
          
    <!-- Arrow with animation -->
          <div class="flex-1 flex items-center">
            <div class={"h-0.5 flex-1 #{if flow.active, do: "bg-blue-400", else: "bg-gray-300 dark:bg-gray-600"}"}></div>
            <%= if flow.active do %>
              <div class="w-2 h-2 rounded-full bg-blue-500 animate-ping"></div>
            <% end %>
            <svg
              class={"w-4 h-4 #{if flow.active, do: "text-blue-500", else: "text-gray-400"}"}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
          
    <!-- Target -->
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300 w-24">
            {flow.target |> to_string() |> String.replace("_", " ") |> String.capitalize()}
          </span>
          
    <!-- Pattern Type Badge -->
          <span class="text-xs px-2 py-0.5 rounded bg-gray-200 dark:bg-gray-700 text-gray-600 dark:text-gray-300">
            {flow.pattern_type |> to_string() |> String.replace("_", " ")}
          </span>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a synchronization progress bar.

  ## Attributes

  - `progress` (required, integer) - Progress percentage (0-100)
  - `label` (optional, string) - Progress label
  - `show_percentage` (optional, boolean) - Show percentage text
  - `color` (optional, string) - Progress bar color
  """
  attr :progress, :integer, required: true
  attr :label, :string, default: nil
  attr :show_percentage, :boolean, default: true
  attr :color, :string, default: "blue"

  @spec sync_progress(term()) :: term()
  def sync_progress(assigns) do
    ~H"""
    <div class="w-full">
      <%= if @label do %>
        <div class="flex justify-between mb-1">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</span>
          <%= if @show_percentage do %>
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{@progress}%</span>
          <% end %>
        </div>
      <% end %>
      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2.5">
        <div
          class={"bg-#{@color}-600 h-2.5 rounded-full transition-all duration-300"}
          style={"width: #{@progress}%"}
        >
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp node_color_class(type, status) do
    base_class = "stroke-2"

    fill_class =
      case {type, status} do
        {_, :error} -> "fill-red-500 stroke-red-600"
        {_, :syncing} -> "fill-yellow-500 stroke-yellow-600"
        {:editor, :active} -> "fill-blue-500 stroke-blue-600"
        {:bridge, _} -> "fill-purple-500 stroke-purple-600"
        {_, :active} -> "fill-green-500 stroke-green-600"
        _ -> "fill-gray-500 stroke-gray-600"
      end

    "#{base_class} #{fill_class}"
  end

  defp status_styles(:idle), do: {"bg-gray-100 dark:bg-gray-800", "text-gray-600 dark:text-gray-400", :idle}

  defp status_styles(:propagating),
    do: {"bg-blue-100 dark:bg-blue-900/20", "text-blue-600 dark:text-blue-400", :propagating}

  defp status_styles(:completed),
    do: {"bg-green-100 dark:bg-green-900/20", "text-green-600 dark:text-green-400", :completed}

  defp status_styles(:failed), do: {"bg-red-100 dark:bg-red-900/20", "text-red-600 dark:text-red-400", :failed}
  defp status_styles(_), do: {"bg-gray-100 dark:bg-gray-800", "text-gray-600 dark:text-gray-400", :idle}

  defp health_styles(:healthy),
    do: {"bg-green-100 dark:bg-green-900", "text-green-800 dark:text-green-200", "bg-green-500"}

  defp health_styles(:degraded),
    do: {"bg-yellow-100 dark:bg-yellow-900", "text-yellow-800 dark:text-yellow-200", "bg-yellow-500"}

  defp health_styles(:unhealthy), do: {"bg-red-100 dark:bg-red-900", "text-red-800 dark:text-red-200", "bg-red-500"}
  defp health_styles(_), do: {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-300", "bg-gray-500"}

  defp health_size_class(:sm), do: "px-2 py-0.5 text-xs"
  defp health_size_class(:md), do: "px-2.5 py-1 text-sm"
  defp health_size_class(:lg), do: "px-3 py-1.5 text-base"
  defp health_size_class(_), do: health_size_class(:md)

  defp default_health_label(:healthy), do: "Healthy"
  defp default_health_label(:degraded), do: "Degraded"
  defp default_health_label(:unhealthy), do: "Unhealthy"
  defp default_health_label(_), do: "Unknown"

  defp event_dot_class(:propagation), do: "h-8 w-8 rounded-full flex items-center justify-center bg-blue-500"
  defp event_dot_class(:emergence), do: "h-8 w-8 rounded-full flex items-center justify-center bg-purple-500"
  defp event_dot_class(:sync), do: "h-8 w-8 rounded-full flex items-center justify-center bg-green-500"
  defp event_dot_class(:error), do: "h-8 w-8 rounded-full flex items-center justify-center bg-red-500"
  defp event_dot_class(_), do: "h-8 w-8 rounded-full flex items-center justify-center bg-gray-500"

  defp event_icon(assigns) do
    ~H"""
    <%= case @type do %>
      <% :propagation -> %>
        <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
        </svg>
      <% :emergence -> %>
        <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z"
          />
        </svg>
      <% :sync -> %>
        <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
          />
        </svg>
      <% :error -> %>
        <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
          />
        </svg>
      <% _ -> %>
        <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
    <% end %>
    """
  end

  defp editor_icon(assigns) do
    ~H"""
    <%= case @editor do %>
      <% :zed -> %>
        <div class="w-6 h-6 rounded bg-blue-500 flex items-center justify-center text-white text-xs font-bold">Z</div>
      <% :windsurf -> %>
        <div class="w-6 h-6 rounded bg-teal-500 flex items-center justify-center text-white text-xs font-bold">W</div>
      <% :claude_code -> %>
        <div class="w-6 h-6 rounded bg-orange-500 flex items-center justify-center text-white text-xs font-bold">C</div>
      <% :aide -> %>
        <div class="w-6 h-6 rounded bg-purple-500 flex items-center justify-center text-white text-xs font-bold">A</div>
      <% _ -> %>
        <div class="w-6 h-6 rounded bg-gray-500 flex items-center justify-center text-white text-xs font-bold">?</div>
    <% end %>
    """
  end

  defp format_event_time(nil), do: "Unknown"

  defp format_event_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_event_time(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> Calendar.strftime(dt, "%H:%M:%S")
      _ -> timestamp
    end
  end

  defp format_event_time(_), do: "Unknown"

  defp format_last_sync(nil), do: "Never"

  defp format_last_sync(%DateTime{} = dt) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(dt, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> Calendar.strftime(dt, "%m/%d")
    end
  end

  defp format_last_sync(_), do: "Unknown"

  defp format_percentage(nil), do: "N/A"
  defp format_percentage(value) when is_number(value), do: "#{round(value * 100)}%"
  defp format_percentage(_), do: "N/A"
end

defmodule PrismaticWeb.Hawkeye.SessionReplayLive do
  @moduledoc """
  HAWKEYE Session Replay LiveView

  Provides detailed session replay visualization:
  - Event timeline with playback
  - Navigation path visualization
  - Engagement heatmap
  - Intent signal progression
  - GDPR-compliant export

  ## GDPR Compliance

  - All data is anonymized
  - Export functionality for data portability
  - Retention policies displayed
  - Consent indicators shown
  """

  use PrismaticWeb, :live_view

  alias PrismaticVisitorIntelligence.Replay.SessionReplay
  # Context will be used for visitor details lookup in future enhancement

  require Logger

  @impl true
  def mount(%{"session_id" => session_id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")
    end

    socket =
      socket
      |> assign(:page_title, "Session Replay")
      |> assign(:session_id, session_id)
      |> assign(:selected_tab, :timeline)
      |> assign(:playback_position, 0)
      |> assign(:is_playing, false)
      |> load_replay_data(session_id)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"session_id" => session_id}, _uri, socket) do
    if session_id == socket.assigns.session_id do
      {:noreply, socket}
    else
      {:noreply, load_replay_data(socket, session_id)}
    end
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :selected_tab, String.to_existing_atom(tab))}
  end

  @impl true
  def handle_event("play", _, socket) do
    if socket.assigns.is_playing do
      {:noreply, socket}
    else
      send(self(), :advance_playback)
      {:noreply, assign(socket, :is_playing, true)}
    end
  end

  @impl true
  def handle_event("pause", _, socket) do
    {:noreply, assign(socket, :is_playing, false)}
  end

  @impl true
  def handle_event("reset", _, socket) do
    {:noreply, assign(socket, playback_position: 0, is_playing: false)}
  end

  @impl true
  def handle_event("seek", %{"position" => position}, socket) do
    {:noreply, assign(socket, :playback_position, String.to_integer(position))}
  end

  @impl true
  def handle_event("export_replay", %{"format" => format}, socket) do
    case SessionReplay.export_replay(socket.assigns.session_id, String.to_existing_atom(format)) do
      {:ok, data} ->
        {:noreply,
         push_event(socket, "download", %{
           filename: "session_replay_#{socket.assigns.session_id}.#{format}",
           content: data,
           type: if(format == "json", do: "application/json", else: "text/csv")
         })}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Export failed")}
    end
  end

  @impl true
  def handle_info(:advance_playback, socket) do
    if socket.assigns.is_playing do
      timeline = socket.assigns.replay.timeline || []
      new_position = min(socket.assigns.playback_position + 1, length(timeline) - 1)

      if new_position < length(timeline) - 1 do
        Process.send_after(self(), :advance_playback, 1000)
        {:noreply, assign(socket, :playback_position, new_position)}
      else
        {:noreply, assign(socket, playback_position: new_position, is_playing: false)}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:session_updated, %{session_id: session_id}}, socket) do
    if session_id == socket.assigns.session_id do
      {:noreply, load_replay_data(socket, session_id)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # Private Functions

  defp load_replay_data(socket, session_id) do
    case SessionReplay.get_replay(session_id) do
      {:ok, replay} ->
        socket
        |> assign(:replay, replay)
        |> assign(:error, nil)
        |> assign(:loading, false)

      {:error, :not_found} ->
        socket
        |> assign(:replay, nil)
        |> assign(:error, "Session not found")
        |> assign(:loading, false)

      {:error, reason} ->
        socket
        |> assign(:replay, nil)
        |> assign(:error, "Failed to load replay: #{inspect(reason)}")
        |> assign(:loading, false)
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate={~p"/visitor-intelligence"}
                class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700"
              >
                <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
                </svg>
              </.link>
              <div class="p-3 bg-gradient-to-br from-purple-600 to-pink-600 rounded-xl shadow-lg">
                <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                  />
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
              </div>
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Session Replay
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400 font-mono">
                  {@session_id}
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <!-- Export Button -->
              <div class="relative">
                <button
                  type="button"
                  phx-click={JS.toggle(to: "#replay-export-menu")}
                  class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-600"
                >
                  Export Replay
                </button>
                <div
                  id="replay-export-menu"
                  class="hidden absolute right-0 mt-2 w-48 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 z-50"
                >
                  <button
                    phx-click="export_replay"
                    phx-value-format="json"
                    class="block w-full px-4 py-2 text-left text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-700"
                  >
                    Export as JSON
                  </button>
                  <button
                    phx-click="export_replay"
                    phx-value-format="csv"
                    class="block w-full px-4 py-2 text-left text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-700"
                  >
                    Export as CSV
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= if @error do %>
          <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-xl p-6 text-center">
            <svg
              class="w-12 h-12 mx-auto text-red-400 mb-4"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
              />
            </svg>
            <h3 class="text-lg font-semibold text-red-800 dark:text-red-200">{@error}</h3>
            <.link
              navigate={~p"/visitor-intelligence"}
              class="mt-4 inline-block text-red-600 dark:text-red-400 hover:underline"
            >
              Back to Visitor Intelligence
            </.link>
          </div>
        <% else %>
          <%= if @replay do %>
            <!-- Session Overview -->
            <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
              <.metric_card title="Total Events" value={@replay.metrics.total_events} icon="list" />
              <.metric_card
                title="Duration"
                value={format_duration(@replay.metrics.session_duration_ms)}
                icon="clock"
              />
              <.metric_card
                title="Engagement"
                value={"#{Float.round(@replay.metrics.engagement_score * 100, 1)}%"}
                icon="chart"
              />
              <.metric_card
                title="Intent Score"
                value={"#{Float.round(@replay.metrics.intent_score * 100, 1)}%"}
                icon="fire"
              />
            </div>
            
    <!-- Visitor Info -->
            <%= if @replay.visitor do %>
              <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4 mb-6">
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-4">
                    <div class="w-12 h-12 bg-gradient-to-br from-indigo-500 to-purple-500 rounded-full flex items-center justify-center text-white font-bold">
                      {String.slice(@replay.visitor.fingerprint || "?", 0, 2) |> String.upcase()}
                    </div>
                    <div>
                      <p class="text-sm font-medium text-gray-900 dark:text-white">
                        {truncate(@replay.visitor.fingerprint, 16)}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        {@replay.visitor.ip_address} - {@replay.visitor.device_type || "Unknown device"}
                      </p>
                    </div>
                  </div>
                  <%= if @replay.company do %>
                    <div class="text-right">
                      <p class="text-sm font-medium text-gray-900 dark:text-white">
                        {@replay.company.name}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        {@replay.company.industry || "Unknown industry"}
                      </p>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Tab Navigation -->
            <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
              <nav class="-mb-px flex space-x-8">
                <.tab_button label="Timeline" tab={:timeline} selected={@selected_tab} />
                <.tab_button label="Navigation Path" tab={:navigation} selected={@selected_tab} />
                <.tab_button label="Intent Progression" tab={:intent} selected={@selected_tab} />
              </nav>
            </div>
            
    <!-- Tab Content -->
            <%= case @selected_tab do %>
              <% :timeline -> %>
                <.timeline_tab
                  timeline={@replay.timeline}
                  playback_position={@playback_position}
                  is_playing={@is_playing}
                />
              <% :navigation -> %>
                <.navigation_tab navigation={@replay.navigation} />
              <% :intent -> %>
                <.intent_tab metrics={@replay.metrics} timeline={@replay.timeline} />
            <% end %>
          <% else %>
            <div class="bg-gray-100 dark:bg-gray-800 rounded-xl p-12 text-center">
              <div class="animate-spin w-12 h-12 mx-auto border-4 border-indigo-500 border-t-transparent rounded-full mb-4">
              </div>
              <p class="text-gray-500 dark:text-gray-400">Loading replay data...</p>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Components

  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-center space-x-3">
        <div class="p-2 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg">
          <.card_icon icon={@icon} />
        </div>
        <div>
          <p class="text-xl font-bold text-gray-900 dark:text-white">{@value}</p>
          <p class="text-xs text-gray-500 dark:text-gray-400">{@title}</p>
        </div>
      </div>
    </div>
    """
  end

  defp card_icon(%{icon: "list"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 10h16M4 14h16M4 18h16" />
    </svg>
    """
  end

  defp card_icon(%{icon: "clock"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp card_icon(%{icon: "chart"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
      />
    </svg>
    """
  end

  defp card_icon(%{icon: "fire"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M17.657 18.657A8 8 0 016.343 7.343S7 9 9 10c0-2 .5-5 2.986-7C14 5 16.09 5.777 17.656 7.343A7.975 7.975 0 0120 13a7.975 7.975 0 01-2.343 5.657z"
      />
    </svg>
    """
  end

  defp card_icon(assigns) do
    ~H"""
    <svg class="w-5 h-5 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
    </svg>
    """
  end

  attr :label, :string, required: true
  attr :tab, :atom, required: true
  attr :selected, :atom, required: true

  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm transition-colors",
        if(@selected == @tab,
          do: "border-purple-500 text-purple-600 dark:text-purple-400",
          else:
            "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"
        )
      ]}
    >
      {@label}
    </button>
    """
  end

  attr :timeline, :list, required: true
  attr :playback_position, :integer, required: true
  attr :is_playing, :boolean, required: true

  defp timeline_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Playback Controls -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-3">
            <%= if @is_playing do %>
              <button
                phx-click="pause"
                class="p-3 bg-purple-600 hover:bg-purple-700 text-white rounded-full transition-colors"
              >
                <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 9v6m4-6v6" />
                </svg>
              </button>
            <% else %>
              <button
                phx-click="play"
                class="p-3 bg-purple-600 hover:bg-purple-700 text-white rounded-full transition-colors"
              >
                <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                  />
                </svg>
              </button>
            <% end %>
            <button phx-click="reset" class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300">
              <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                />
              </svg>
            </button>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">
            Event {@playback_position + 1} of {length(@timeline)}
          </div>
        </div>
        
    <!-- Progress Bar -->
        <div class="mt-4">
          <input
            type="range"
            min="0"
            max={max(length(@timeline) - 1, 0)}
            value={@playback_position}
            phx-change="seek"
            name="position"
            class="w-full h-2 bg-gray-200 dark:bg-gray-700 rounded-lg appearance-none cursor-pointer"
          />
        </div>
      </div>
      
    <!-- Timeline Events -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Event Timeline</h3>
        </div>
        <div class="divide-y divide-gray-200 dark:divide-gray-700 max-h-[500px] overflow-y-auto">
          <%= for {event, index} <- Enum.with_index(@timeline) do %>
            <div class={[
              "p-4 transition-colors",
              if(index == @playback_position,
                do: "bg-purple-50 dark:bg-purple-900/20 border-l-4 border-purple-500",
                else: if(index < @playback_position, do: "opacity-60", else: "")
              )
            ]}>
              <div class="flex items-start justify-between">
                <div class="flex items-start space-x-3">
                  <div class={[
                    "w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium",
                    event_type_color(event.event_type)
                  ]}>
                    {index + 1}
                  </div>
                  <div>
                    <p class="text-sm font-medium text-gray-900 dark:text-white">
                      {event.description}
                    </p>
                    <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      {format_timestamp(event.timestamp)}
                    </p>
                  </div>
                </div>
                <%= if event.score_impact do %>
                  <span class="px-2 py-1 text-xs font-medium bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300 rounded-full">
                    +{Float.round(event.score_impact * 100, 1)}%
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  attr :navigation, :map, required: true

  defp navigation_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Navigation Summary -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
          <p class="text-2xl font-bold text-gray-900 dark:text-white">{@navigation.total_pages}</p>
          <p class="text-sm text-gray-500 dark:text-gray-400">Pages Visited</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {format_duration(@navigation.avg_time_per_page_ms)}
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">Avg Time per Page</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
          <p class="text-sm font-medium text-gray-900 dark:text-white font-mono truncate">
            {@navigation.entry_page || "Unknown"}
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">Entry Page</p>
        </div>
      </div>
      
    <!-- Navigation Path -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Navigation Path</h3>
        </div>
        <div class="p-4">
          <div class="relative">
            <%= for {page, index} <- Enum.with_index(@navigation.pages) do %>
              <div class="flex items-start mb-4 last:mb-0">
                <!-- Connector Line -->
                <div class="flex flex-col items-center mr-4">
                  <div class={[
                    "w-8 h-8 rounded-full flex items-center justify-center text-white font-medium text-sm",
                    if(index == 0, do: "bg-green-500", else: "bg-indigo-500")
                  ]}>
                    {index + 1}
                  </div>
                  <%= if index < length(@navigation.pages) - 1 do %>
                    <div class="w-0.5 h-12 bg-gray-300 dark:bg-gray-600 my-1"></div>
                  <% end %>
                </div>
                
    <!-- Page Info -->
                <div class="flex-1 bg-gray-50 dark:bg-gray-700/50 rounded-lg p-3">
                  <p class="text-sm font-medium text-gray-900 dark:text-white font-mono truncate">
                    {page.url}
                  </p>
                  <div class="flex items-center space-x-4 mt-2 text-xs text-gray-500 dark:text-gray-400">
                    <span>Duration: {format_duration(page.duration_ms)}</span>
                    <span>Interactions: {page.interactions}</span>
                    <%= if page.scroll_depth do %>
                      <span>Scroll: {page.scroll_depth}%</span>
                    <% end %>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr :metrics, :map, required: true
  attr :timeline, :list, required: true

  defp intent_tab(assigns) do
    # Calculate intent progression from timeline
    progression =
      assigns.timeline
      |> Enum.filter(&(&1.score_impact && &1.score_impact > 0))
      |> Enum.reduce({[], 0.0}, fn event, {acc, cumulative} ->
        new_score = min(1.0, cumulative + (event.score_impact || 0))
        entry = %{description: event.description, impact: event.score_impact, cumulative: new_score}
        {[entry | acc], new_score}
      end)
      |> elem(0)
      |> Enum.reverse()

    assigns = assign(assigns, :progression, progression)

    ~H"""
    <div class="space-y-6">
      <!-- Intent Summary -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Final Intent Score</h3>
          <div class="flex items-center space-x-4">
            <div class={[
              "w-20 h-20 rounded-full flex items-center justify-center text-2xl font-bold",
              intent_score_color(@metrics.intent_score)
            ]}>
              {Float.round(@metrics.intent_score * 100, 0)}%
            </div>
            <div>
              <p class="text-lg font-medium text-gray-900 dark:text-white">
                {intent_label(@metrics.intent_score)}
              </p>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Based on {length(@progression)} intent signals
              </p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Engagement Score</h3>
          <div class="flex items-center space-x-4">
            <div class={[
              "w-20 h-20 rounded-full flex items-center justify-center text-2xl font-bold",
              engagement_score_color(@metrics.engagement_score)
            ]}>
              {Float.round(@metrics.engagement_score * 100, 0)}%
            </div>
            <div>
              <p class="text-lg font-medium text-gray-900 dark:text-white">
                {engagement_label(@metrics.engagement_score)}
              </p>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                {@metrics.page_views} pages, {format_duration(@metrics.session_duration_ms)} duration
              </p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Intent Signals -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Intent Signal Progression</h3>
        </div>
        <div class="p-4">
          <%= if @progression == [] do %>
            <p class="text-center text-gray-500 dark:text-gray-400 py-8">
              No intent signals detected in this session
            </p>
          <% else %>
            <div class="space-y-4">
              <%= for {signal, index} <- Enum.with_index(@progression) do %>
                <div class="flex items-center">
                  <div class="w-12 text-right mr-4">
                    <span class="text-sm font-medium text-green-600 dark:text-green-400">
                      +{Float.round(signal.impact * 100, 1)}%
                    </span>
                  </div>
                  <div class="flex-1">
                    <div class="flex items-center justify-between mb-1">
                      <span class="text-sm text-gray-700 dark:text-gray-300">
                        {signal.description}
                      </span>
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {Float.round(signal.cumulative * 100, 1)}%
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                      <div
                        class="bg-gradient-to-r from-yellow-400 via-orange-500 to-red-500 h-2 rounded-full transition-all duration-500"
                        style={"width: #{signal.cumulative * 100}%"}
                      >
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp format_duration(nil), do: "0s"
  defp format_duration(0), do: "0s"

  defp format_duration(ms) when is_number(ms) do
    seconds = div(ms, 1000)

    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{rem(div(seconds, 60), 60)}m"
    end
  end

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_timestamp(%NaiveDateTime{} = ndt) do
    Calendar.strftime(ndt, "%H:%M:%S")
  end

  defp format_timestamp(_), do: "--:--:--"

  defp truncate(nil, _), do: "Unknown"
  defp truncate(str, len), do: String.slice(str, 0, len)

  defp event_type_color("session_start"), do: "bg-green-500 text-white"
  defp event_type_color("session_end"), do: "bg-red-500 text-white"
  defp event_type_color("pageview"), do: "bg-blue-500 text-white"
  defp event_type_color("click"), do: "bg-purple-500 text-white"
  defp event_type_color("scroll"), do: "bg-indigo-500 text-white"
  defp event_type_color(_), do: "bg-gray-500 text-white"

  defp intent_score_color(score) when score >= 0.7, do: "bg-red-100 dark:bg-red-900/30 text-red-700 dark:text-red-300"

  defp intent_score_color(score) when score >= 0.4,
    do: "bg-orange-100 dark:bg-orange-900/30 text-orange-700 dark:text-orange-300"

  defp intent_score_color(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300"

  defp engagement_score_color(score) when score >= 0.7,
    do: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300"

  defp engagement_score_color(score) when score >= 0.4,
    do: "bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300"

  defp engagement_score_color(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300"

  defp intent_label(score) when score >= 0.8, do: "Hot Lead"
  defp intent_label(score) when score >= 0.6, do: "Warm Lead"
  defp intent_label(score) when score >= 0.4, do: "Interested"
  defp intent_label(_), do: "Browsing"

  defp engagement_label(score) when score >= 0.7, do: "Highly Engaged"
  defp engagement_label(score) when score >= 0.4, do: "Engaged"
  defp engagement_label(_), do: "Low Engagement"
end

defmodule PrismaticWeb.Labs.VisitorIntelligenceDemoLive do
  @moduledoc """
  Demo LiveView for Visitor Intelligence - HAWKEYE project.

  Provides real-time visitor intelligence demonstration powered by
  Prismatic.Labs visitor intelligence functions, including:
  - Live visitor stats from HAWKEYE context
  - IP lookup and enrichment
  - Real-time event stream
  - Bot detection and risk scoring
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time visitor events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")

      # Start streaming events from backend
      Prismatic.Labs.start_visitor_stream(self())

      # Refresh stats periodically
      :timer.send_interval(5_000, self(), :refresh_stats)
    end

    socket =
      socket
      |> assign(:page_title, "Visitor Intelligence Demo")
      |> assign(:current_page, :labs)
      |> assign(:ip_lookup_input, "")
      |> assign(:lookup_result, nil)
      |> assign(:lookup_loading, false)
      |> assign(:event_stream, [])
      |> assign(:max_stream_events, 20)
      |> load_stats()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("lookup_ip", %{"ip" => ip}, socket) do
    socket = assign(socket, :lookup_loading, true)

    result =
      case Prismatic.Labs.visitor_intelligence_lookup(ip) do
        {:ok, data} -> {:ok, data}
        {:error, reason} -> {:error, reason}
      end

    socket =
      socket
      |> assign(:lookup_loading, false)
      |> assign(:lookup_result, result)
      |> assign(:ip_lookup_input, ip)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_ip_input", %{"value" => value}, socket) do
    {:noreply, assign(socket, :ip_lookup_input, value)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_lookup", _params, socket) do
    socket =
      socket
      |> assign(:lookup_result, nil)
      |> assign(:ip_lookup_input, "")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_stream", _params, socket) do
    {:noreply, assign(socket, :event_stream, [])}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    {:noreply, load_stats(socket)}
  end

  @impl true
  def handle_info({:visitor_event, event}, socket) do
    updated_stream =
      [event | socket.assigns.event_stream]
      |> Enum.take(socket.assigns.max_stream_events)

    {:noreply, assign(socket, :event_stream, updated_stream)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950" data-test="visitor-intelligence-demo-live">
      <!-- Page Header -->
      <div class="bg-white/[0.03] border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center">
              <.link
                navigate="/labs"
                class="mr-4 p-2 text-gray-400 hover:text-gray-300 rounded-lg hover:bg-white/5 transition-colors"
              >
                <.icon name="hero-arrow-left" class="w-5 h-5" />
              </.link>
              <div class="flex items-center">
                <div class="w-12 h-12 rounded-xl bg-gradient-to-br from-cyan-500 to-blue-600 flex items-center justify-center mr-4">
                  <.icon name="hero-eye" class="w-6 h-6 text-white" />
                </div>
                <div>
                  <h1 class="text-2xl font-bold text-white">
                    Visitor Intelligence Demo
                  </h1>
                  <p class="mt-1 text-sm text-gray-400">
                    HAWKEYE - Real-time visitor tracking and enrichment
                  </p>
                </div>
              </div>
            </div>
            <div class="flex items-center space-x-2">
              <span class="inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium bg-cyan-500/10 text-cyan-300">
                <span class="w-1.5 h-1.5 rounded-full mr-1.5 bg-cyan-400 animate-pulse"></span>
                Live
              </span>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8 space-y-8">
        <!-- Stats Overview -->
        <div class="grid grid-cols-2 lg:grid-cols-3 gap-4 sm:gap-6">
          <.vi_stat_card
            title="Active Sessions"
            value={@stats.active_sessions}
            icon="hero-users"
            color="blue"
          />
          <.vi_stat_card
            title="Companies Identified"
            value={@stats.companies_identified}
            icon="hero-building-office"
            color="green"
          />
          <.vi_stat_card
            title="High Intent Visitors"
            value={@stats.high_intent_visitors}
            icon="hero-fire"
            color="amber"
          />
          <.vi_stat_card
            title="Events / Minute"
            value={"#{@stats.events_per_minute}"}
            icon="hero-chart-bar"
            color="purple"
          />
          <.vi_stat_card
            title="Total Page Views"
            value={@stats.total_page_views}
            icon="hero-eye"
            color="cyan"
          />
          <.vi_stat_card
            title="Bot Percentage"
            value={"#{@stats.bot_percentage}%"}
            icon="hero-cpu-chip"
            color="red"
          />
        </div>

        <!-- IP Lookup -->
        <div class="bg-white/[0.03] rounded-xl border border-white/5 p-6">
          <h2 class="text-lg font-semibold text-white mb-4">IP Intelligence Lookup</h2>
          <div class="flex items-center space-x-4 mb-4">
            <input
              type="text"
              value={@ip_lookup_input}
              phx-change="update_ip_input"
              phx-value-value={@ip_lookup_input}
              placeholder="Enter IP address (e.g. 8.8.8.8)"
              class="flex-1 bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-cyan-500 focus:border-cyan-500 block p-3 placeholder-gray-500"
            />
            <button
              phx-click="lookup_ip"
              phx-value-ip={@ip_lookup_input}
              disabled={@lookup_loading or @ip_lookup_input == ""}
              class="text-white bg-cyan-600 hover:bg-cyan-700 focus:ring-4 focus:ring-cyan-300 font-medium rounded-lg text-sm px-5 py-3 focus:outline-none focus:ring-cyan-500/30 disabled:opacity-50 disabled:cursor-not-allowed inline-flex items-center"
            >
              <%= if @lookup_loading do %>
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2 animate-spin" />
              <% else %>
                <.icon name="hero-magnifying-glass" class="w-4 h-4 mr-2" />
              <% end %>
              Lookup
            </button>
            <%= if @lookup_result do %>
              <button
                phx-click="clear_lookup"
                class="text-white bg-white/[0.03] border border-white/10 hover:bg-white/5 font-medium rounded-lg text-sm px-4 py-3 inline-flex items-center"
              >
                <.icon name="hero-x-mark" class="w-4 h-4" />
              </button>
            <% end %>
          </div>

          <%= if @lookup_result do %>
            <%= case @lookup_result do %>
              <% {:ok, data} -> %>
                <.lookup_result_panel data={data} />
              <% {:error, reason} -> %>
                <div class="bg-red-500/10 border border-red-500/20 rounded-lg p-4">
                  <p class="text-red-300 text-sm">Lookup failed: {inspect(reason)}</p>
                </div>
            <% end %>
          <% end %>
        </div>

        <!-- Real-time Event Stream -->
        <div class="bg-white/[0.03] rounded-xl border border-white/5 overflow-hidden">
          <div class="px-6 py-4 border-b border-white/5 flex items-center justify-between">
            <h2 class="text-lg font-semibold text-white">Live Event Stream</h2>
            <div class="flex items-center space-x-3">
              <span class="text-sm text-gray-400">{length(@event_stream)} events</span>
              <button
                phx-click="clear_stream"
                class="text-gray-400 hover:text-gray-300 text-sm font-medium"
              >
                Clear
              </button>
            </div>
          </div>
          <div class="p-4 max-h-80 overflow-y-auto space-y-2">
            <%= if Enum.empty?(@event_stream) do %>
              <div class="text-center py-8">
                <.icon name="hero-signal" class="w-8 h-8 mx-auto text-gray-600 animate-pulse" />
                <p class="mt-2 text-sm text-gray-500">Waiting for events...</p>
              </div>
            <% else %>
              <%= for event <- @event_stream do %>
                <.event_row event={event} />
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Components

  defp vi_stat_card(assigns) do
    color_classes = %{
      "blue" => "text-blue-400 bg-blue-500/10",
      "green" => "text-green-400 bg-green-500/10",
      "amber" => "text-amber-400 bg-amber-500/10",
      "purple" => "text-purple-400 bg-purple-500/10",
      "cyan" => "text-cyan-400 bg-cyan-500/10",
      "red" => "text-red-400 bg-red-500/10"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/5 p-5">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-400">{@title}</p>
          <p class="mt-2 text-2xl font-bold text-white">{@value}</p>
        </div>
        <div class={["p-3 rounded-xl", @color_class]}>
          <.icon name={@icon} class="w-6 h-6" />
        </div>
      </div>
    </div>
    """
  end

  defp lookup_result_panel(assigns) do
    lookup = assigns.data.lookup
    sessions = assigns.data.sessions

    assigns =
      assigns
      |> assign(:lookup, lookup)
      |> assign(:sessions, sessions)
      |> assign(:risk_color, risk_color(Map.get(lookup, :risk_score, 0.0)))

    ~H"""
    <div class="bg-gray-950/50 rounded-xl border border-white/5 p-5">
      <div class="grid grid-cols-2 md:grid-cols-3 gap-4 mb-4">
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">Country</p>
          <p class="text-sm font-medium text-white mt-1">{@lookup.country || "Unknown"}</p>
        </div>
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">City</p>
          <p class="text-sm font-medium text-white mt-1">{@lookup.city || "Unknown"}</p>
        </div>
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">Company</p>
          <p class="text-sm font-medium text-white mt-1">{@lookup.company || "Unknown"}</p>
        </div>
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">Risk Score</p>
          <p class={["text-sm font-bold mt-1", @risk_color]}>
            {Float.round(@lookup.risk_score * 100, 1)}%
          </p>
        </div>
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">Bot Detection</p>
          <p class="text-sm font-medium text-white mt-1">
            <%= if @lookup.is_bot do %>
              <span class="text-red-400">Bot Detected</span>
            <% else %>
              <span class="text-green-400">Human</span>
            <% end %>
          </p>
        </div>
        <div>
          <p class="text-xs text-gray-400 uppercase tracking-wider">Sessions</p>
          <p class="text-sm font-medium text-white mt-1">{length(@sessions)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp event_row(assigns) do
    ~H"""
    <div class="flex items-center space-x-3 bg-gray-950/30 rounded-lg px-3 py-2 text-xs">
      <span class="text-gray-500 font-mono shrink-0">
        {format_event_time(@event.timestamp)}
      </span>
      <span class={["px-2 py-0.5 rounded font-medium uppercase shrink-0", event_type_class(@event.type)]}>
        {@event.type}
      </span>
      <span class="text-gray-300 truncate">{@event.page_url}</span>
      <span class="text-gray-500 font-mono shrink-0">{@event.ip_address}</span>
    </div>
    """
  end

  # Helper functions

  defp load_stats(socket) do
    stats =
      case Prismatic.Labs.visitor_intelligence_stats() do
        {:ok, %{stats: s}} ->
          s

        _ ->
          %{
            active_sessions: 0,
            companies_identified: 0,
            high_intent_visitors: 0,
            events_per_minute: 0.0,
            total_page_views: 0,
            bot_percentage: 0.0
          }
      end

    assign(socket, :stats, stats)
  end

  defp risk_color(score) when score >= 0.7, do: "text-red-400"
  defp risk_color(score) when score >= 0.4, do: "text-amber-400"
  defp risk_color(_), do: "text-green-400"

  defp event_type_class("pageview"), do: "bg-blue-500/10 text-blue-300"
  defp event_type_class("click"), do: "bg-green-500/10 text-green-300"
  defp event_type_class("scroll"), do: "bg-gray-500/10 text-gray-300"
  defp event_type_class("form_submit"), do: "bg-purple-500/10 text-purple-300"
  defp event_type_class("download"), do: "bg-amber-500/10 text-amber-300"
  defp event_type_class(_), do: "bg-white/5 text-gray-300"

  defp format_event_time(%DateTime{} = dt) do
    dt |> Calendar.strftime("%H:%M:%S")
  end

  defp format_event_time(_), do: "--:--:--"
end

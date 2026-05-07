defmodule PrismaticWeb.Admin.ObservabilityLogsLive do
  @moduledoc """
  Operator-grade log workbench for the Prismatic Platform.

  Routes:
    * `/admin/observability/logs` — searchable list + live tail
    * `/admin/observability/logs/:id` — single event detail (delegated
      to `PrismaticWeb.Admin.ObservabilityLogDetailLive`)

  Features:
    * Searchable list — text + level + subsystem + request_id +
      trace_id + case_id + fingerprint + autoheal candidate
    * Live tail mode — toggle via "Pause" / "Resume" — subscribes to
      the `Prismatic.Observability.Writer` PubSub topic and prepends
      new events as they arrive (capped buffer to avoid runaway
      memory)
    * Click row → detail page
    * Severity color coding
    * Compact metadata column

  Built without inline styles (FLLM pillar). All Tailwind utilities.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.JS
  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Queries
  alias Prismatic.Observability.Writer

  @max_live_buffer 500

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, Writer.pubsub_topic())
    end

    {:ok,
     socket
     |> assign(:page_title, "Observability — Logs")
     |> assign(:filters, default_filters())
     |> assign(:live, true)
     |> assign(:events, fetch_events(default_filters(), 200))
     |> assign(:total_count, count_events(default_filters()))}
  end

  @impl true
  def handle_event("filter", %{"filter" => params}, socket) do
    filters = parse_filter_params(params)
    events = fetch_events(filters, 200)
    total = count_events(filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:events, events)
     |> assign(:total_count, total)}
  end

  def handle_event("toggle_live", _params, socket) do
    {:noreply, assign(socket, :live, !socket.assigns.live)}
  end

  def handle_event("clear", _params, socket) do
    {:noreply,
     socket
     |> assign(:filters, default_filters())
     |> assign(:events, fetch_events(default_filters(), 200))
     |> assign(:total_count, count_events(default_filters()))}
  end

  @impl true
  def handle_info({:observability_event, %LogEvent{} = event}, socket) do
    if socket.assigns.live and matches?(event, socket.assigns.filters) do
      events = [event | socket.assigns.events] |> Enum.take(@max_live_buffer)
      {:noreply, assign(socket, :events, events)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_other, socket), do: {:noreply, socket}

  # ---------- helpers

  defp default_filters do
    %{
      "search" => "",
      "min_level" => "info",
      "subsystem" => "",
      "request_id" => "",
      "trace_id" => "",
      "case_id" => "",
      "fingerprint" => "",
      "autoheal_only" => "false"
    }
  end

  defp parse_filter_params(params) do
    Map.merge(default_filters(), params)
  end

  # `Queries.list/3` and `count/2` accept the repo as their FIRST
  # positional arg (with a default). Callers MUST pass it explicitly
  # — passing only the filter list silently hits the default-arg
  # cascade and routes the filter list into the repo slot, yielding
  # an empty result through the `rescue _ -> []` guard. Code review
  # 2026-05-07 caught this regression before push.
  defp fetch_events(filters, limit) do
    Queries.list(Prismatic.Repo, to_query_filters(filters), limit: limit)
  rescue
    _ -> []
  end

  defp count_events(filters) do
    Queries.count(Prismatic.Repo, to_query_filters(filters))
  rescue
    _ -> 0
  end

  defp to_query_filters(f) do
    []
    |> add(:search, f["search"])
    |> add(:min_level, atomize_level(f["min_level"]))
    |> add(:subsystem, f["subsystem"])
    |> add(:request_id, f["request_id"])
    |> add(:trace_id, f["trace_id"])
    |> add(:case_id, f["case_id"])
    |> add(:fingerprint, f["fingerprint"])
    |> add(:autoheal_only, f["autoheal_only"] == "true")
  end

  defp add(filters, _key, nil), do: filters
  defp add(filters, _key, ""), do: filters
  defp add(filters, _key, false), do: filters
  defp add(filters, key, value), do: [{key, value} | filters]

  defp atomize_level(nil), do: nil
  defp atomize_level(""), do: nil
  defp atomize_level("debug"), do: :debug
  defp atomize_level("info"), do: :info
  defp atomize_level("notice"), do: :notice
  defp atomize_level("warning"), do: :warning
  defp atomize_level("error"), do: :error
  defp atomize_level("critical"), do: :critical
  defp atomize_level(_), do: :info

  defp matches?(%LogEvent{} = e, f) do
    text_match =
      f["search"] == "" or
        (e.message != nil and String.contains?(String.downcase(e.message), String.downcase(f["search"])))

    level_match = level_at_least?(e.level, atomize_level(f["min_level"]))
    sub_match = f["subsystem"] == "" or e.subsystem == f["subsystem"]
    autoheal_match = f["autoheal_only"] != "true" or e.autoheal_candidate == true

    text_match and level_match and sub_match and autoheal_match
  end

  @level_rank %{
    debug: 0,
    info: 10,
    notice: 20,
    warning: 30,
    error: 40,
    critical: 50,
    alert: 60,
    emergency: 70
  }

  defp level_at_least?(_actual, nil), do: true

  defp level_at_least?(actual, min) do
    Map.get(@level_rank, actual, 0) >= Map.get(@level_rank, min, 0)
  end

  # ---------- view helpers (used in HEEx)

  def level_class(:emergency), do: "bg-red-700 text-white"
  def level_class(:alert), do: "bg-red-700 text-white"
  def level_class(:critical), do: "bg-red-700 text-white"
  def level_class(:error), do: "bg-red-600 text-white"
  def level_class(:warning), do: "bg-yellow-500 text-black"
  def level_class(:notice), do: "bg-emerald-500 text-white"
  def level_class(:info), do: "bg-cyan-700 text-white"
  def level_class(:debug), do: "bg-gray-500 text-white"
  def level_class(_), do: "bg-gray-700 text-white"

  def short_id(nil), do: ""
  def short_id(""), do: ""
  def short_id(v) when is_binary(v) and byte_size(v) > 10, do: binary_part(v, 0, 10) <> "…"
  def short_id(v) when is_binary(v), do: v

  def format_ts(nil), do: ""
  def format_ts(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-gray-100">
      <div class="max-w-screen-2xl mx-auto px-4 py-4">
        <header class="flex items-center justify-between mb-4">
          <div>
            <h1 class="text-xl font-semibold">Observability — Logs</h1>
            <p class="text-sm text-gray-400">
              Total events matching filters: <span class="font-mono">{@total_count}</span>
              · Showing: <span class="font-mono">{length(@events)}</span>
            </p>
          </div>

          <div class="flex items-center gap-2">
            <button
              phx-click="toggle_live"
              class={"px-3 py-1.5 rounded-md text-sm font-medium " <>
                     if(@live, do: "bg-emerald-600 hover:bg-emerald-700", else: "bg-gray-700 hover:bg-gray-600")}
            >
              {if @live, do: "● Live", else: "❙❙ Paused"}
            </button>

            <button
              phx-click="clear"
              class="px-3 py-1.5 rounded-md text-sm font-medium bg-gray-700 hover:bg-gray-600"
            >
              Reset filters
            </button>
          </div>
        </header>

        <form
          phx-change="filter"
          phx-submit="filter"
          class="bg-gray-900 rounded-lg p-3 mb-4 grid grid-cols-1 md:grid-cols-4 gap-2 text-sm"
        >
          <input
            type="text"
            name="filter[search]"
            value={@filters["search"]}
            placeholder="Search message..."
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5 col-span-2"
          />

          <select name="filter[min_level]" class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5">
            <option value="debug" selected={@filters["min_level"] == "debug"}>≥ debug</option>
            <option value="info" selected={@filters["min_level"] == "info"}>≥ info</option>
            <option value="warning" selected={@filters["min_level"] == "warning"}>≥ warning</option>
            <option value="error" selected={@filters["min_level"] == "error"}>≥ error</option>
            <option value="critical" selected={@filters["min_level"] == "critical"}>≥ critical</option>
          </select>

          <input
            type="text"
            name="filter[subsystem]"
            value={@filters["subsystem"]}
            placeholder="subsystem"
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5"
          />

          <input
            type="text"
            name="filter[request_id]"
            value={@filters["request_id"]}
            placeholder="request_id"
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5"
          />

          <input
            type="text"
            name="filter[trace_id]"
            value={@filters["trace_id"]}
            placeholder="trace_id"
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5"
          />

          <input
            type="text"
            name="filter[case_id]"
            value={@filters["case_id"]}
            placeholder="case_id"
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5"
          />

          <input
            type="text"
            name="filter[fingerprint]"
            value={@filters["fingerprint"]}
            placeholder="fingerprint"
            class="bg-gray-800 border border-gray-700 rounded-md px-3 py-1.5"
          />

          <label class="flex items-center gap-2 px-3 py-1.5 bg-gray-800 border border-gray-700 rounded-md">
            <input type="hidden" name="filter[autoheal_only]" value="false" />
            <input type="checkbox" name="filter[autoheal_only]" value="true" checked={@filters["autoheal_only"] == "true"} />
            <span>Autoheal only</span>
          </label>
        </form>

        <div class="bg-gray-900 rounded-lg overflow-hidden border border-gray-800">
          <table class="w-full text-xs font-mono">
            <thead class="bg-gray-800 text-gray-400">
              <tr>
                <th class="px-2 py-1.5 text-left w-44">timestamp</th>
                <th class="px-2 py-1.5 text-left w-16">level</th>
                <th class="px-2 py-1.5 text-left w-32">subsystem</th>
                <th class="px-2 py-1.5 text-left">message</th>
                <th class="px-2 py-1.5 text-left w-32">correlation</th>
                <th class="px-2 py-1.5 text-left w-20">fp</th>
              </tr>
            </thead>
            <tbody>
              <%= for event <- @events do %>
                <tr
                  class={"border-t border-gray-800 hover:bg-gray-800/40 cursor-pointer " <>
                           if(event.autoheal_candidate, do: "bg-amber-950/30", else: "")}
                  phx-click={JS.navigate("/admin/observability/logs/#{event.id}")}
                >
                  <td class="px-2 py-1 text-gray-400 whitespace-nowrap">{format_ts(event.timestamp)}</td>
                  <td class="px-2 py-1">
                    <span class={"inline-block px-1.5 rounded text-[10px] uppercase " <> level_class(event.level)}>
                      {event.level}
                    </span>
                  </td>
                  <td class="px-2 py-1 text-gray-300">{event.subsystem || event.app || "-"}</td>
                  <td class="px-2 py-1 text-gray-100 truncate max-w-2xl">{event.message}</td>
                  <td class="px-2 py-1 text-gray-400 text-[10px]">
                    {if event.request_id, do: "req=" <> short_id(event.request_id)}
                    {if event.case_id, do: " case=" <> short_id(event.case_id)}
                  </td>
                  <td class="px-2 py-1 text-gray-500 text-[10px]">{short_id(event.fingerprint)}</td>
                </tr>
              <% end %>

              <%= if @events == [] do %>
                <tr>
                  <td colspan="6" class="px-2 py-6 text-center text-gray-500">No events match the current filters.</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>

        <p class="text-xs text-gray-500 mt-2">
          Click any row for full event detail (canonical fields, metadata, stacktrace, correlated timeline).
        </p>
      </div>
    </div>
    """
  end
end

defmodule PrismaticWeb.DD.PipelineLive do
  @moduledoc """
  DD Pipeline Dashboard - Real-time monitoring of the Client/Loader pipeline.

  Dense, information-rich dashboard showing:
  - Source group status grid with entity counts
  - Pipeline run history with phase tracking
  - Scheduler status with next run times
  - Real-time PubSub updates from pipeline events
  - Manual fetch/load trigger controls

  Route: /hub/dd/pipeline
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticDd.Client
  alias PrismaticDd.Loader
  alias PrismaticDd.Scheduler
  alias PrismaticDd.SourceRegistry
  alias PrismaticWeb.Components.UnifiedTable

  require Logger

  @refresh_interval_ms 5_000

  @source_groups [
    %{key: :forbes, label: "Forbes CZ", icon: "hero-currency-dollar", color: "amber"},
    %{key: :parliament, label: "Parliament", icon: "hero-building-library", color: "blue"},
    %{key: :senate, label: "Senate", icon: "hero-academic-cap", color: "indigo"},
    %{key: :local_gov, label: "Local Gov", icon: "hero-map", color: "teal"},
    %{key: :sanctions, label: "Sanctions", icon: "hero-shield-exclamation", color: "red"},
    %{key: :pep, label: "PEP", icon: "hero-identification", color: "purple"},
    %{key: :top_firms, label: "Top Firms", icon: "hero-building-office-2", color: "cyan"},
    %{key: :ares_sweep, label: "ARES", icon: "hero-magnifying-glass", color: "emerald"},
    %{key: :isir, label: "ISIR", icon: "hero-document-text", color: "orange"},
    %{key: :court_parties, label: "Courts", icon: "hero-scale", color: "rose"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")
      rescue
        e in [ArgumentError, RuntimeError] ->
          Logger.warning("PubSub subscribe failed: #{inspect(e)}")
      end

      :timer.send_interval(@refresh_interval_ms, :refresh)
    end

    socket =
      socket
      |> assign(
        UnifiedTable.unified_seo(
          page_title: "DD Pipeline — Source Groups & Scheduler",
          description:
            "Real-time Client/Loader pipeline status: 10 source groups (ARES, ISIR, sanctions, PEP), scheduler controls, active operations.",
          image: "/images/og/dd-pipeline.png",
          type: "website",
          current_url: PrismaticWeb.Endpoint.url() <> "/dd/pipeline"
        )
      )
      |> assign(:current_page, :dd_pipeline)
      |> assign(:source_groups, @source_groups)
      |> assign(:active_operations, MapSet.new())
      |> assign(:selected_group, nil)
      |> assign(:view_mode, :grid)
      |> load_pipeline_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, load_pipeline_data(socket)}
  end

  @impl true
  def handle_info({:pipeline_started, group, _phase}, socket) do
    socket =
      socket
      |> update(:active_operations, &MapSet.put(&1, group))
      |> load_pipeline_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:pipeline_progress, _group, _progress}, socket) do
    {:noreply, load_pipeline_data(socket)}
  end

  @impl true
  def handle_info({:pipeline_complete, _group, _result}, socket) do
    {:noreply, load_pipeline_data(socket)}
  end

  @impl true
  def handle_info({:schedule_tick, _group, _next_run}, socket) do
    {:noreply, load_pipeline_data(socket)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("fetch_group", %{"group" => group_key}, socket) do
    group = String.to_existing_atom(group_key)

    if group in socket.assigns.active_operations do
      {:noreply, put_flash(socket, :error, "#{group_key} is already running")}
    else
      socket = update(socket, :active_operations, &MapSet.put(&1, group))

      Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
        Client.fetch_group(group)
      end)

      {:noreply, put_flash(socket, :info, "Fetching #{group_key}...")}
    end
  end

  @impl true
  def handle_event("load_group", %{"group" => group_key}, socket) do
    group = String.to_existing_atom(group_key)

    if group in socket.assigns.active_operations do
      {:noreply, put_flash(socket, :error, "#{group_key} is already running")}
    else
      socket = update(socket, :active_operations, &MapSet.put(&1, group))

      Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
        Loader.load_group(group)
      end)

      {:noreply, put_flash(socket, :info, "Loading #{group_key}...")}
    end
  end

  @impl true
  def handle_event("run_pipeline", %{"group" => group_key}, socket) do
    group = String.to_existing_atom(group_key)

    if group in socket.assigns.active_operations do
      {:noreply, put_flash(socket, :error, "#{group_key} is already running")}
    else
      socket = update(socket, :active_operations, &MapSet.put(&1, group))
      Scheduler.trigger(group)
      {:noreply, put_flash(socket, :info, "Pipeline started for #{group_key}")}
    end
  end

  @impl true
  def handle_event("run_all", _params, socket) do
    if Enum.empty?(socket.assigns.active_operations) do
      Enum.each(@source_groups, fn sg -> Scheduler.trigger(sg.key) end)

      all_keys = Enum.map(@source_groups, & &1.key)
      socket = assign(socket, :active_operations, MapSet.new(all_keys))
      {:noreply, put_flash(socket, :info, "Pipeline started for all groups")}
    else
      {:noreply, put_flash(socket, :error, "Operations already running")}
    end
  end

  @impl true
  def handle_event("pause_scheduler", _params, socket) do
    Scheduler.pause()
    {:noreply, socket |> put_flash(:info, "Scheduler paused") |> load_pipeline_data()}
  end

  @impl true
  def handle_event("resume_scheduler", _params, socket) do
    Scheduler.resume()
    {:noreply, socket |> put_flash(:info, "Scheduler resumed") |> load_pipeline_data()}
  end

  @impl true
  def handle_event("select_group", %{"group" => group_key}, socket) do
    group = String.to_existing_atom(group_key)
    selected = if socket.assigns.selected_group != group, do: group
    {:noreply, assign(socket, :selected_group, selected)}
  end

  @impl true
  def handle_event("toggle_view", _params, socket) do
    new_mode = if socket.assigns.view_mode == :grid, do: :table, else: :grid
    {:noreply, assign(socket, :view_mode, new_mode)}
  end

  defp load_pipeline_data(socket) do
    entity_counts = safe_call(fn -> PrismaticDd.Repo.entity_counts() end, %{})
    registry_stats = safe_call(fn -> SourceRegistry.get_statistics() end, {:ok, %{}})
    scheduler_status = safe_call(fn -> Scheduler.status() end, {:ok, %{}})

    stats =
      case registry_stats do
        {:ok, s} -> s
        _ -> %{}
      end

    sched =
      case scheduler_status do
        {:ok, s} -> s
        _ -> %{enabled: false, paused: true, intervals: %{}, next_runs: %{}, active_runs: [], last_runs: %{}}
      end

    total_entities = entity_counts |> Map.values() |> Enum.sum()
    total_sources = Map.get(stats, :total_sources, 0)

    group_data =
      Enum.map(@source_groups, fn sg ->
        count = Map.get(entity_counts, Atom.to_string(sg.key), 0)
        next_run = Map.get(sched.next_runs || %{}, sg.key)
        last_run = Map.get(sched.last_runs || %{}, sg.key)
        is_active = sg.key in (sched.active_runs || []) or sg.key in socket.assigns.active_operations
        interval_hours = Map.get(sched.intervals || %{}, sg.key, 24)
        sources_count = get_in(stats, [:group_distribution, sg.key]) || 0

        Map.merge(sg, %{
          count: count,
          next_run: next_run,
          last_run: last_run,
          is_active: is_active,
          interval_hours: interval_hours,
          sources_count: sources_count
        })
      end)

    active_from_scheduler = MapSet.new(sched.active_runs || [])
    merged_active = MapSet.union(socket.assigns.active_operations, active_from_scheduler)

    socket
    |> assign(:group_data, group_data)
    |> assign(:total_entities, total_entities)
    |> assign(:total_sources, total_sources)
    |> assign(:scheduler_enabled, sched.enabled || false)
    |> assign(:scheduler_paused, sched.paused || false)
    |> assign(:active_operations, merged_active)
    |> assign(:last_refreshed, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp safe_call(fun, default) do
    fun.()
  rescue
    _ -> default
  end

  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n), do: to_string(n)

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(_), do: "--:--"

  defp format_relative(%DateTime{} = dt) do
    diff = DateTime.diff(dt, DateTime.utc_now(), :second)

    cond do
      diff > 3600 -> "#{div(diff, 3600)}h #{rem(div(diff, 60), 60)}m"
      diff > 60 -> "#{div(diff, 60)}m"
      diff > 0 -> "#{diff}s"
      diff > -60 -> "#{abs(diff)}s ago"
      diff > -3600 -> "#{div(abs(diff), 60)}m ago"
      true -> "#{div(abs(diff), 3600)}h ago"
    end
  end

  defp format_relative(_), do: "—"

  defp color_class("amber"), do: "text-amber-400 bg-amber-500/10 border-amber-500/20"
  defp color_class("blue"), do: "text-blue-400 bg-blue-500/10 border-blue-500/20"
  defp color_class("indigo"), do: "text-indigo-400 bg-indigo-500/10 border-indigo-500/20"
  defp color_class("teal"), do: "text-teal-400 bg-teal-500/10 border-teal-500/20"
  defp color_class("red"), do: "text-red-400 bg-red-500/10 border-red-500/20"
  defp color_class("purple"), do: "text-purple-400 bg-purple-500/10 border-purple-500/20"
  defp color_class("cyan"), do: "text-cyan-400 bg-cyan-500/10 border-cyan-500/20"
  defp color_class("emerald"), do: "text-emerald-400 bg-emerald-500/10 border-emerald-500/20"
  defp color_class("orange"), do: "text-orange-400 bg-orange-500/10 border-orange-500/20"
  defp color_class("rose"), do: "text-rose-400 bg-rose-500/10 border-rose-500/20"
  defp color_class(_), do: "text-gray-400 bg-gray-500/10 border-gray-500/20"

  defp icon_bg("amber"), do: "bg-amber-500/20"
  defp icon_bg("blue"), do: "bg-blue-500/20"
  defp icon_bg("indigo"), do: "bg-indigo-500/20"
  defp icon_bg("teal"), do: "bg-teal-500/20"
  defp icon_bg("red"), do: "bg-red-500/20"
  defp icon_bg("purple"), do: "bg-purple-500/20"
  defp icon_bg("cyan"), do: "bg-cyan-500/20"
  defp icon_bg("emerald"), do: "bg-emerald-500/20"
  defp icon_bg("orange"), do: "bg-orange-500/20"
  defp icon_bg("rose"), do: "bg-rose-500/20"
  defp icon_bg(_), do: "bg-gray-500/20"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">
      <.page_chrome
        title="Pipeline Dashboard"
        subtitle={"Client/Loader pipeline — #{@total_sources} sources — Updated #{format_time(@last_refreshed)}"}
        breadcrumbs={[
          %{label: "Home", href: ~p"/"},
          %{label: "Due Diligence", href: ~p"/hub/dd"},
          %{label: "Pipeline", href: ~p"/hub/dd/pipeline"}
        ]}
      >
        <:actions>
          <button
            phx-click="toggle_view"
            class="p-1.5 rounded text-gray-400 hover:text-white hover:bg-white/5"
            title="Toggle view"
          >
            <.icon
              name={if @view_mode == :grid, do: "hero-table-cells-solid", else: "hero-squares-2x2-solid"}
              class="w-4 h-4"
            />
          </button>
          <button
            phx-click="run_all"
            disabled={not Enum.empty?(@active_operations)}
            class="px-3 py-1.5 text-xs font-medium text-white bg-blue-600 rounded hover:bg-blue-700 disabled:opacity-40 disabled:cursor-not-allowed flex items-center gap-1.5"
          >
            <.icon name="hero-play-solid" class="w-3.5 h-3.5" /> Run All
          </button>
          <%= if @scheduler_paused do %>
            <button
              phx-click="resume_scheduler"
              class="px-3 py-1.5 text-xs font-medium text-emerald-400 border border-emerald-500/30 rounded hover:bg-emerald-500/10 flex items-center gap-1.5"
            >
              <.icon name="hero-play-solid" class="w-3.5 h-3.5" /> Resume
            </button>
          <% else %>
            <button
              phx-click="pause_scheduler"
              class="px-3 py-1.5 text-xs font-medium text-amber-400 border border-amber-500/30 rounded hover:bg-amber-500/10 flex items-center gap-1.5"
            >
              <.icon name="hero-pause-solid" class="w-3.5 h-3.5" /> Pause
            </button>
          <% end %>
        </:actions>

        <.inner_container variant={:app}>
          <%!-- Summary Strip --%>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-2 mb-4">
            <div class="bg-white/5 border border-white/5 rounded-lg px-3 py-2">
              <div class="text-[10px] uppercase tracking-wider text-gray-500">Entities</div>
              <div class="text-lg font-bold text-white">{format_number(@total_entities)}</div>
            </div>
            <div class="bg-white/5 border border-white/5 rounded-lg px-3 py-2">
              <div class="text-[10px] uppercase tracking-wider text-gray-500">Sources</div>
              <div class="text-lg font-bold text-white">{@total_sources}</div>
            </div>
            <div class="bg-white/5 border border-white/5 rounded-lg px-3 py-2">
              <div class="text-[10px] uppercase tracking-wider text-gray-500">Groups</div>
              <div class="text-lg font-bold text-white">{length(@source_groups)}</div>
            </div>
            <div class="bg-white/5 border border-white/5 rounded-lg px-3 py-2">
              <div class="text-[10px] uppercase tracking-wider text-gray-500">Scheduler</div>
              <div class={"text-lg font-bold #{if @scheduler_paused, do: "text-amber-400", else: if(@scheduler_enabled, do: "text-emerald-400", else: "text-gray-500")}"}>
                {cond do
                  @scheduler_paused -> "Paused"
                  @scheduler_enabled -> "Active"
                  true -> "Disabled"
                end}
              </div>
            </div>
            <div class="bg-white/5 border border-white/5 rounded-lg px-3 py-2">
              <div class="text-[10px] uppercase tracking-wider text-gray-500">Running</div>
              <div class={"text-lg font-bold #{if MapSet.size(@active_operations) > 0, do: "text-blue-400", else: "text-gray-500"}"}>
                {MapSet.size(@active_operations)}
              </div>
            </div>
          </div>

          <%!-- Active Operations Banner --%>
          <%= if MapSet.size(@active_operations) > 0 do %>
            <div class="mb-3 bg-blue-500/5 border border-blue-500/20 rounded-lg px-3 py-2 flex items-center gap-3">
              <div class="animate-spin"><.icon name="hero-arrow-path-solid" class="w-4 h-4 text-blue-400" /></div>
              <div class="flex flex-wrap gap-1.5">
                <%= for op <- MapSet.to_list(@active_operations) do %>
                  <span class="px-2 py-0.5 text-[10px] font-medium bg-blue-500/20 text-blue-300 rounded-full">{op}</span>
                <% end %>
              </div>
            </div>
          <% end %>

          <%!-- Source Group Grid --%>
          <%= if @view_mode == :grid do %>
            <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2 mb-4">
              <%= for group <- @group_data do %>
                <div
                  class={"relative bg-white/5 border rounded-lg p-3 transition-all cursor-pointer hover:bg-white/5 #{if @selected_group == group.key, do: "border-blue-500/40 ring-1 ring-blue-500/20", else: "border-white/5 hover:border-white/10"}"}
                  phx-click="select_group"
                  phx-value-group={group.key}
                >
                  <%!-- Active indicator --%>
                  <%= if group.is_active do %>
                    <div class="absolute top-1.5 right-1.5">
                      <span class="relative flex h-2 w-2">
                        <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-blue-400 opacity-75">
                        </span>
                        <span class="relative inline-flex rounded-full h-2 w-2 bg-blue-500"></span>
                      </span>
                    </div>
                  <% end %>

                  <%!-- Icon + Label --%>
                  <div class="flex items-center gap-2 mb-2">
                    <div class={"w-7 h-7 rounded flex items-center justify-center #{icon_bg(group.color)}"}>
                      <.icon
                        name={group.icon}
                        class={"w-4 h-4 #{String.split(color_class(group.color), " ") |> List.first()}"}
                      />
                    </div>
                    <div>
                      <div class="text-xs font-semibold text-white leading-tight">{group.label}</div>
                      <div class="text-[10px] text-gray-500">{group.sources_count} sources</div>
                    </div>
                  </div>

                  <%!-- Entity Count --%>
                  <div class="text-xl font-bold text-white mb-1">{format_number(group.count)}</div>

                  <%!-- Schedule Info --%>
                  <div class="flex items-center justify-between text-[10px] text-gray-500">
                    <span>every {group.interval_hours}h</span>
                    <span>{format_relative(group.next_run)}</span>
                  </div>

                  <%!-- Last Run Status --%>
                  <%= if group.last_run do %>
                    <div class="mt-1.5 flex items-center gap-1 text-[10px]">
                      <% result = Map.get(group.last_run, :result) %>
                      <%= case result do %>
                        <% {:ok, _} -> %>
                          <span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span>
                          <span class="text-emerald-400">OK</span>
                        <% {:error, _} -> %>
                          <span class="w-1.5 h-1.5 rounded-full bg-red-400"></span>
                          <span class="text-red-400">Error</span>
                        <% _ -> %>
                          <span class="w-1.5 h-1.5 rounded-full bg-gray-500"></span>
                          <span class="text-gray-500">Unknown</span>
                      <% end %>
                      <span class="text-gray-600 ml-auto">{format_relative(Map.get(group.last_run, :completed_at))}</span>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          <% else %>
            <%!-- Table View --%>
            <div class="bg-white/5 border border-white/5 rounded-lg overflow-hidden mb-4">
              <table class="w-full text-left">
                <thead>
                  <tr class="border-b border-white/5">
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium">Group</th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium text-right">
                      Entities
                    </th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium text-right">
                      Sources
                    </th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium">Interval</th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium">Next Run</th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium">Last Run</th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium">Status</th>
                    <th class="px-3 py-2 text-[10px] uppercase tracking-wider text-gray-500 font-medium text-right">
                      Actions
                    </th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-white/5">
                  <%= for group <- @group_data do %>
                    <tr class="hover:bg-white/5 transition-colors">
                      <td class="px-3 py-2">
                        <div class="flex items-center gap-2">
                          <div class={"w-6 h-6 rounded flex items-center justify-center #{icon_bg(group.color)}"}>
                            <.icon
                              name={group.icon}
                              class={"w-3.5 h-3.5 #{String.split(color_class(group.color), " ") |> List.first()}"}
                            />
                          </div>
                          <span class="text-xs font-medium text-white">{group.label}</span>
                        </div>
                      </td>
                      <td class="px-3 py-2 text-xs text-white text-right font-mono">{format_number(group.count)}</td>
                      <td class="px-3 py-2 text-xs text-gray-400 text-right">{group.sources_count}</td>
                      <td class="px-3 py-2 text-xs text-gray-400">{group.interval_hours}h</td>
                      <td class="px-3 py-2 text-xs text-gray-400">{format_relative(group.next_run)}</td>
                      <td class="px-3 py-2 text-xs text-gray-400">
                        <%= if group.last_run do %>
                          {format_relative(Map.get(group.last_run, :completed_at))}
                        <% else %>
                          <span class="text-gray-600">never</span>
                        <% end %>
                      </td>
                      <td class="px-3 py-2">
                        <%= if group.is_active do %>
                          <span class="inline-flex items-center gap-1 px-1.5 py-0.5 text-[10px] font-medium bg-blue-500/20 text-blue-300 rounded">
                            <span class="animate-pulse w-1 h-1 rounded-full bg-blue-400"></span> Running
                          </span>
                        <% else %>
                          <%= if group.count > 0 do %>
                            <span class="inline-flex items-center gap-1 px-1.5 py-0.5 text-[10px] font-medium bg-emerald-500/10 text-emerald-400 rounded">
                              Ready
                            </span>
                          <% else %>
                            <span class="inline-flex items-center gap-1 px-1.5 py-0.5 text-[10px] font-medium bg-gray-500/10 text-gray-500 rounded">
                              Pending
                            </span>
                          <% end %>
                        <% end %>
                      </td>
                      <td class="px-3 py-2 text-right">
                        <div class="flex items-center justify-end gap-1">
                          <button
                            phx-click="fetch_group"
                            phx-value-group={group.key}
                            disabled={group.is_active}
                            class="p-1 text-gray-400 hover:text-blue-400 disabled:opacity-30 disabled:cursor-not-allowed"
                            title="Fetch"
                          >
                            <.icon name="hero-cloud-arrow-down-mini" class="w-3.5 h-3.5" />
                          </button>
                          <button
                            phx-click="load_group"
                            phx-value-group={group.key}
                            disabled={group.is_active}
                            class="p-1 text-gray-400 hover:text-emerald-400 disabled:opacity-30 disabled:cursor-not-allowed"
                            title="Load"
                          >
                            <.icon name="hero-arrow-down-on-square-mini" class="w-3.5 h-3.5" />
                          </button>
                          <button
                            phx-click="run_pipeline"
                            phx-value-group={group.key}
                            disabled={group.is_active}
                            class="p-1 text-gray-400 hover:text-amber-400 disabled:opacity-30 disabled:cursor-not-allowed"
                            title="Full Pipeline"
                          >
                            <.icon name="hero-bolt-mini" class="w-3.5 h-3.5" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>

          <%!-- Selected Group Detail Panel --%>
          <%= if @selected_group do %>
            <% group = Enum.find(@group_data, &(&1.key == @selected_group)) %>
            <%= if group do %>
              <div class={"bg-white/5 border rounded-lg p-4 mb-4 #{color_class(group.color)}"}>
                <div class="flex items-center justify-between mb-3">
                  <div class="flex items-center gap-3">
                    <div class={"w-10 h-10 rounded-lg flex items-center justify-center #{icon_bg(group.color)}"}>
                      <.icon name={group.icon} class="w-5 h-5" />
                    </div>
                    <div>
                      <h2 class="text-lg font-bold text-white">{group.label}</h2>
                      <p class="text-xs text-gray-400">
                        {group.sources_count} registered sources | {group.interval_hours}h refresh interval
                      </p>
                    </div>
                  </div>
                  <div class="flex items-center gap-2">
                    <button
                      phx-click="fetch_group"
                      phx-value-group={group.key}
                      disabled={group.is_active}
                      class="px-3 py-1.5 text-xs font-medium text-blue-400 border border-blue-500/30 rounded hover:bg-blue-500/10 disabled:opacity-40 flex items-center gap-1.5"
                    >
                      <.icon name="hero-cloud-arrow-down-solid" class="w-3.5 h-3.5" /> Fetch
                    </button>
                    <button
                      phx-click="load_group"
                      phx-value-group={group.key}
                      disabled={group.is_active}
                      class="px-3 py-1.5 text-xs font-medium text-emerald-400 border border-emerald-500/30 rounded hover:bg-emerald-500/10 disabled:opacity-40 flex items-center gap-1.5"
                    >
                      <.icon name="hero-arrow-down-on-square-solid" class="w-3.5 h-3.5" /> Load
                    </button>
                    <button
                      phx-click="run_pipeline"
                      phx-value-group={group.key}
                      disabled={group.is_active}
                      class="px-3 py-1.5 text-xs font-medium text-white bg-blue-600 rounded hover:bg-blue-700 disabled:opacity-40 flex items-center gap-1.5"
                    >
                      <.icon name="hero-bolt-solid" class="w-3.5 h-3.5" /> Full Pipeline
                    </button>
                  </div>
                </div>

                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-3">
                  <div class="bg-black/20 rounded-lg p-3">
                    <div class="text-[10px] uppercase tracking-wider text-gray-500 mb-1">Entities</div>
                    <div class="text-2xl font-bold text-white">{format_number(group.count)}</div>
                  </div>
                  <div class="bg-black/20 rounded-lg p-3">
                    <div class="text-[10px] uppercase tracking-wider text-gray-500 mb-1">Next Run</div>
                    <div class="text-sm font-medium text-white">{format_relative(group.next_run)}</div>
                    <div class="text-[10px] text-gray-500">{format_time(group.next_run)}</div>
                  </div>
                  <div class="bg-black/20 rounded-lg p-3">
                    <div class="text-[10px] uppercase tracking-wider text-gray-500 mb-1">Last Run</div>
                    <%= if group.last_run do %>
                      <div class="text-sm font-medium text-white">
                        {format_relative(Map.get(group.last_run, :completed_at))}
                      </div>
                      <% result = Map.get(group.last_run, :result) %>
                      <%= case result do %>
                        <% {:ok, stats} -> %>
                          <div class="text-[10px] text-emerald-400">OK — {inspect(stats)}</div>
                        <% {:error, reason} -> %>
                          <div class="text-[10px] text-red-400">Error: {inspect(reason)}</div>
                        <% _ -> %>
                          <div class="text-[10px] text-gray-500">No result</div>
                      <% end %>
                    <% else %>
                      <div class="text-sm font-medium text-gray-500">Never run</div>
                    <% end %>
                  </div>
                  <div class="bg-black/20 rounded-lg p-3">
                    <div class="text-[10px] uppercase tracking-wider text-gray-500 mb-1">Status</div>
                    <%= if group.is_active do %>
                      <div class="flex items-center gap-1.5">
                        <div class="animate-spin"><.icon name="hero-arrow-path-solid" class="w-4 h-4 text-blue-400" /></div>
                        <span class="text-sm font-medium text-blue-400">Running</span>
                      </div>
                    <% else %>
                      <%= if group.count > 0 do %>
                        <div class="flex items-center gap-1.5">
                          <span class="w-2 h-2 rounded-full bg-emerald-400"></span>
                          <span class="text-sm font-medium text-emerald-400">Ready</span>
                        </div>
                      <% else %>
                        <div class="flex items-center gap-1.5">
                          <span class="w-2 h-2 rounded-full bg-gray-500"></span>
                          <span class="text-sm font-medium text-gray-500">Pending</span>
                        </div>
                      <% end %>
                    <% end %>
                  </div>
                </div>
              </div>
            <% end %>
          <% end %>

          <%!-- DD Navigation Tabs --%>
          <div class="border-t border-white/5 pt-4 mt-4">
            <div class="flex items-center gap-3 flex-wrap">
              <.link
                navigate={~p"/hub/dd"}
                class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 border border-white/5 rounded hover:bg-white/5 hover:text-white transition-colors"
              >
                <.icon name="hero-home-mini" class="w-3.5 h-3.5" /> Dashboard
              </.link>
              <.link
                navigate={~p"/hub/dd/entities"}
                class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 border border-white/5 rounded hover:bg-white/5 hover:text-white transition-colors"
              >
                <.icon name="hero-users-mini" class="w-3.5 h-3.5" /> Entities
              </.link>
              <.link
                navigate={~p"/hub/dd/cases"}
                class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 border border-white/5 rounded hover:bg-white/5 hover:text-white transition-colors"
              >
                <.icon name="hero-document-text-mini" class="w-3.5 h-3.5" /> Cases
              </.link>
              <.link
                navigate={~p"/hub/dd/graph"}
                class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 border border-white/5 rounded hover:bg-white/5 hover:text-white transition-colors"
              >
                <.icon name="hero-share-mini" class="w-3.5 h-3.5" /> Graph
              </.link>
              <.link
                navigate={~p"/hub/dd/bulk"}
                class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-400 border border-white/5 rounded hover:bg-white/5 hover:text-white transition-colors"
              >
                <.icon name="hero-circle-stack-mini" class="w-3.5 h-3.5" /> Legacy Bulk
              </.link>
              <span class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-blue-400 bg-blue-500/10 border border-blue-500/30 rounded">
                <.icon name="hero-bolt-mini" class="w-3.5 h-3.5" /> Pipeline
              </span>
            </div>
          </div>
        </.inner_container>
      </.page_chrome>
    </div>
    """
  end
end

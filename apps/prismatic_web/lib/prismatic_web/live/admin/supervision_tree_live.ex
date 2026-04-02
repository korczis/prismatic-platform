# TACH:PROPERTY_OK - LiveView module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Phoenix LiveView callbacks (mount/render/handle_*) are self-documenting
# OTEL:NO_LOGGING_OK - This IS the observability UI itself
# KNOW:INTERNAL - Admin-only infrastructure UI, no external knowledge coverage needed
# REAL:FALLBACK_OK - Rescue blocks return safe defaults for UI resilience
defmodule PrismaticWeb.Admin.SupervisionTreeLive do
  @moduledoc """
  Supervision tree visualization dashboard.

  Displays the OTP supervision tree with:
  - Collapsible tree structure (supervisors and workers)
  - Process info: memory, message queue length, status
  - Restart frequency tracking from PatternTracker data
  - Real-time updates via SupervisionIntrospector ETS cache

  Part of Prismatic Singularity Pillar 1: Self-Monitoring.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Singularity.SupervisionIntrospector

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(10_000, self(), :refresh_tree)
    end

    {:ok, tree} = SupervisionIntrospector.tree()
    {:ok, summary} = SupervisionIntrospector.summary()
    {:ok, restart_stats} = SupervisionIntrospector.restart_stats()

    {:ok,
     socket
     |> assign(:page_title, "Supervision Tree")
     |> assign(:tree, tree)
     |> assign(:summary, summary)
     |> assign(:restart_stats, restart_stats)
     |> assign(:expanded, MapSet.new())
     |> assign(:selected_process, nil)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_node", %{"name" => name}, socket) do
    expanded =
      if MapSet.member?(socket.assigns.expanded, name) do
        MapSet.delete(socket.assigns.expanded, name)
      else
        MapSet.put(socket.assigns.expanded, name)
      end

    {:noreply, assign(socket, :expanded, expanded)}
  end

  def handle_event("expand_all", _params, socket) do
    all_names = collect_supervisor_names(socket.assigns.tree)
    {:noreply, assign(socket, :expanded, MapSet.new(all_names))}
  end

  def handle_event("collapse_all", _params, socket) do
    {:noreply, assign(socket, :expanded, MapSet.new())}
  end

  def handle_event("select_process", %{"name" => name}, socket) do
    info =
      try do
        # SEAL: use String.to_existing_atom for safe atom conversion
        atom_name = String.to_existing_atom(name)

        case SupervisionIntrospector.process_info(atom_name) do
          {:ok, info} -> info
          _ -> nil
        end
      rescue
        ArgumentError -> nil
      end

    {:noreply, assign(socket, :selected_process, info)}
  end

  def handle_event("close_detail", _params, socket) do
    {:noreply, assign(socket, :selected_process, nil)}
  end

  @impl true
  def handle_info(:refresh_tree, socket) do
    {:ok, tree} = SupervisionIntrospector.tree()
    {:ok, summary} = SupervisionIntrospector.summary()
    {:ok, restart_stats} = SupervisionIntrospector.restart_stats()

    {:noreply,
     socket
     |> assign(:tree, tree)
     |> assign(:summary, summary)
     |> assign(:restart_stats, restart_stats)}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-white">Supervision Tree</h1>
            <p class="mt-1 text-sm text-gray-400">OTP process hierarchy with health monitoring</p>
          </div>
          <div class="flex items-center gap-3">
            <.link
              navigate={~p"/admin/error-feed"}
              class="px-4 py-2 rounded-lg text-sm font-medium bg-gray-700 hover:bg-gray-600 text-white"
            >
              Error Feed
            </.link>
            <button
              phx-click="expand_all"
              class="px-4 py-2 rounded-lg text-sm font-medium bg-blue-600 hover:bg-blue-700 text-white"
            >
              Expand All
            </button>
            <button
              phx-click="collapse_all"
              class="px-4 py-2 rounded-lg text-sm font-medium bg-gray-700 hover:bg-gray-600 text-white"
            >
              Collapse All
            </button>
          </div>
        </div>
      </div>

      <div class="mb-6 grid grid-cols-2 sm:grid-cols-4 gap-4">
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-xs text-gray-400 mb-1">Total Processes</div>
          <div class="text-2xl font-bold text-cyan-400">{Map.get(@summary, :total_processes, 0)}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-xs text-gray-400 mb-1">Supervisors</div>
          <div class="text-2xl font-bold text-blue-400">{Map.get(@summary, :total_supervisors, 0)}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-xs text-gray-400 mb-1">Workers</div>
          <div class="text-2xl font-bold text-green-400">{Map.get(@summary, :total_workers, 0)}</div>
        </div>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="text-xs text-gray-400 mb-1">Restarts (1h)</div>
          <div class={"text-2xl font-bold #{if Map.get(@summary, :restarts_1h, 0) > 0, do: "text-red-400 animate-pulse", else: "text-green-400"}"}>
            {Map.get(@summary, :restarts_1h, 0)}
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div class="lg:col-span-2">
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5">
              <h2 class="text-lg font-semibold text-white">Process Hierarchy</h2>
            </div>
            <div class="max-h-[700px] overflow-y-auto p-4">
              <%= if Enum.empty?(@tree) do %>
                <div class="p-8 text-center text-gray-500">Supervision tree loading...</div>
              <% else %>
                <%= for node <- @tree do %>
                  <.tree_node node={node} expanded={@expanded} restart_stats={@restart_stats} depth={0} />
                <% end %>
              <% end %>
            </div>
          </div>
        </div>

        <div class="space-y-4">
          <div class="bg-white/[0.03] rounded-lg overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5 flex items-center justify-between">
              <h2 class="text-sm font-semibold text-white">Process Detail</h2>
              <%= if @selected_process do %>
                <button phx-click="close_detail" class="text-xs text-gray-400 hover:text-white">Close</button>
              <% end %>
            </div>
            <div class="p-4">
              <%= if @selected_process do %>
                <div class="space-y-3">
                  <div>
                    <div class="text-xs text-gray-400">Name</div>
                    <div class="text-sm text-white font-mono">{@selected_process.name}</div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">PID</div>
                    <div class="text-sm text-gray-300 font-mono">{@selected_process.pid}</div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">Memory</div>
                    <div class="text-sm text-gray-300">{format_bytes(@selected_process.memory)}</div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">Message Queue</div>
                    <div class={"text-sm #{if @selected_process.message_queue_len > 100, do: "text-red-400", else: "text-gray-300"}"}>
                      {@selected_process.message_queue_len}
                    </div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">Current Function</div>
                    <div class="text-xs text-gray-300 font-mono truncate">{@selected_process.current_function}</div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">Reductions</div>
                    <div class="text-sm text-gray-300">{format_number(@selected_process.reductions)}</div>
                  </div>
                  <div>
                    <div class="text-xs text-gray-400">Heap Size</div>
                    <div class="text-sm text-gray-300">{format_bytes(@selected_process.total_heap_size * 8)}</div>
                  </div>
                </div>
              <% else %>
                <div class="text-center text-gray-500 text-xs py-6">Click a process to see details</div>
              <% end %>
            </div>
          </div>

          <%= if map_size(@restart_stats) > 0 do %>
            <div class="bg-white/[0.03] rounded-lg overflow-hidden">
              <div class="px-4 py-3 border-b border-white/5">
                <h2 class="text-sm font-semibold text-white flex items-center gap-2">
                  <span class="w-2 h-2 rounded-full bg-red-500"></span> Crash Patterns
                </h2>
              </div>
              <div class="max-h-[200px] overflow-y-auto divide-y divide-white/5">
                <%= for {module, stats} <- Enum.sort_by(@restart_stats, fn {_, s} -> s.count_1h end, :desc) do %>
                  <div class="px-4 py-2">
                    <p class="text-xs text-gray-300 font-mono truncate">{module}</p>
                    <div class="flex gap-4 mt-1 text-xs">
                      <span class={"#{if stats.count_1h > 0, do: "text-red-400", else: "text-gray-500"}"}>
                        1h: {stats.count_1h}
                      </span>
                      <span class="text-gray-500">24h: {stats.count_24h}</span>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp tree_node(assigns) do
    ~H"""
    <div class={"#{if @depth > 0, do: "ml-4 border-l border-white/5 pl-3", else: ""}"}>
      <div class="flex items-center gap-2 py-1 hover:bg-white/[0.02] rounded px-2 group">
        <%= if @node.type == :supervisor && @node.children != [] do %>
          <button
            phx-click="toggle_node"
            phx-value-name={@node.name}
            class="text-gray-400 hover:text-white w-4 h-4 flex items-center justify-center"
          >
            <%= if MapSet.member?(@expanded, @node.name) do %>
              <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z" />
              </svg>
            <% else %>
              <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                <path d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z" />
              </svg>
            <% end %>
          </button>
        <% else %>
          <span class="w-4"></span>
        <% end %>

        <span class={"text-xs px-1.5 py-0.5 rounded font-medium #{type_badge_class(@node.type, @node.status)}"}>
          {if @node.type == :supervisor, do: "SUP", else: "WRK"}
        </span>

        <button
          phx-click="select_process"
          phx-value-name={@node.name}
          class="text-xs text-gray-300 font-mono truncate hover:text-white"
          title={@node.name}
        >
          {short_name(@node.name)}
        </button>

        <%= if @node.status == :restarting do %>
          <span class="text-xs text-yellow-400 animate-pulse">restarting</span>
        <% end %>
        <%= if @node.message_queue_len > 100 do %>
          <span class="text-xs text-red-400" title={"Queue: #{@node.message_queue_len}"}>Q:{@node.message_queue_len}</span>
        <% end %>

        <% restart_count = get_restart_count(@restart_stats, @node.name) %>
        <%= if restart_count > 0 do %>
          <span class="text-xs text-red-400 font-bold">{restart_count}x</span>
        <% end %>

        <span class="text-xs text-gray-600 hidden group-hover:inline">{format_bytes(@node.memory)}</span>
      </div>

      <%= if @node.type == :supervisor && MapSet.member?(@expanded, @node.name) do %>
        <%= for child <- @node.children do %>
          <.tree_node node={child} expanded={@expanded} restart_stats={@restart_stats} depth={@depth + 1} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp type_badge_class(:supervisor, :running), do: "bg-blue-500/10 text-blue-300"
  defp type_badge_class(:worker, :running), do: "bg-green-500/10 text-green-300"
  defp type_badge_class(_, :restarting), do: "bg-yellow-500/10 text-yellow-300"
  defp type_badge_class(_, :undefined), do: "bg-gray-500/10 text-gray-400"
  defp type_badge_class(_, :dead), do: "bg-red-500/10 text-red-300"
  defp type_badge_class(_, _), do: "bg-gray-500/10 text-gray-300"

  defp short_name(name) do
    name
    |> String.replace("Elixir.", "")
    |> String.split(".")
    |> Enum.take(-2)
    |> Enum.join(".")
  end

  defp get_restart_count(stats, name) do
    short = short_name(name)

    Enum.reduce(stats, 0, fn {module, s}, acc ->
      if String.contains?(module, short), do: acc + Map.get(s, :count_1h, 0), else: acc
    end)
  end

  defp collect_supervisor_names(nodes) do
    Enum.flat_map(nodes, fn node ->
      if node.type == :supervisor do
        [node.name | collect_supervisor_names(Map.get(node, :children, []))]
      else
        []
      end
    end)
  end

  defp format_bytes(bytes) when is_integer(bytes) and bytes >= 1_048_576, do: "#{Float.round(bytes / 1_048_576, 1)} MB"
  defp format_bytes(bytes) when is_integer(bytes) and bytes >= 1024, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes) when is_integer(bytes), do: "#{bytes} B"
  defp format_bytes(_), do: "0 B"

  defp format_number(n) when is_integer(n) and n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when is_integer(n) and n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n) when is_integer(n), do: "#{n}"
  defp format_number(_), do: "0"
end

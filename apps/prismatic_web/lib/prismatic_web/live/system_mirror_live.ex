defmodule PrismaticWeb.SystemMirrorLive do
  @moduledoc """
  System Mirror UI - Introspective interface showing real BEAM/OTP system data.

  Displays live memory usage, process counts, and application health
  from the running Erlang VM. All data is sourced from `:erlang.memory/0`,
  `:erlang.system_info/1`, and `Application.started_applications/0`.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  @tab_ids ~w(overview processes memory)

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:*")
      Process.send_after(self(), :update_metrics, 1000)
    end

    socket =
      socket
      |> assign(:page_title, "System Mirror")
      |> assign(:subsystem_health, get_application_health())
      |> assign(:memory_usage, get_real_memory_usage())
      |> assign(:process_count, :erlang.system_info(:process_count))
      |> assign(:system_processes, [])
      |> assign(:active_tab, "overview")
      |> assign(:auto_refresh, true)
      |> assign(:uptime_seconds, get_uptime_seconds())
      |> assign(:scheduler_count, :erlang.system_info(:schedulers_online))
      |> assign(:atom_count, :erlang.system_info(:atom_count))

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), binary(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_params(params, _uri, socket) do
    tab = Map.get(params, "tab", "overview")
    tab = if tab in @tab_ids, do: tab, else: "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(binary(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab = if tab in @tab_ids, do: tab, else: "overview"

    {:noreply,
     socket
     |> assign(:active_tab, tab)
     |> push_patch(to: ~p"/hub/system/mirror?tab=#{tab}")}
  end

  def handle_event("toggle_auto_refresh", _params, socket) do
    {:noreply, assign(socket, :auto_refresh, !socket.assigns.auto_refresh)}
  end

  def handle_event("refresh_now", _params, socket) do
    socket = load_system_data(socket)
    {:noreply, put_flash(socket, :info, "System data refreshed")}
  end

  @impl true
  @spec handle_info(atom(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info(:update_metrics, socket) do
    if socket.assigns.auto_refresh do
      Process.send_after(self(), :update_metrics, 5000)
    end

    socket = load_system_data(socket)
    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/[0.03] shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-white">
                System Mirror
              </h1>
              <p class="mt-2 text-gray-300">
                Live BEAM/OTP system introspection
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <div class="text-center">
                <div class="text-2xl font-bold text-white">
                  {format_bytes(Map.get(@memory_usage, :total, 0))}
                </div>
                <div class="text-xs text-gray-400">
                  Total Memory
                </div>
              </div>

              <button
                phx-click="toggle_auto_refresh"
                class={[
                  "px-3 py-2 text-sm font-medium rounded-lg transition-colors",
                  if(@auto_refresh,
                    do: "bg-green-500/10 text-green-300",
                    else: "bg-white/5 text-gray-300"
                  )
                ]}
              >
                {if @auto_refresh, do: "Auto", else: "Manual"}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white/[0.03] border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8">
            <button
              phx-click="switch_tab"
              phx-value-tab="overview"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "overview", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"}"}
            >
              Overview
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="processes"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "processes", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"}"}
            >
              Processes ({@process_count})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="memory"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "memory", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10"}"}
            >
              Memory
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab assigns={assigns} />
          <% "processes" -> %>
            <.processes_tab assigns={assigns} />
          <% "memory" -> %>
            <.memory_tab assigns={assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <div class="text-sm font-medium text-gray-400">Processes</div>
        <div class="text-2xl font-bold text-white mt-1">{@assigns.process_count}</div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <div class="text-sm font-medium text-gray-400">Schedulers</div>
        <div class="text-2xl font-bold text-white mt-1">{@assigns.scheduler_count}</div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <div class="text-sm font-medium text-gray-400">Atoms Used</div>
        <div class="text-2xl font-bold text-white mt-1">
          {Number.Delimit.number_to_delimited(@assigns.atom_count, precision: 0)}
        </div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <div class="text-sm font-medium text-gray-400">VM Uptime</div>
        <div class="text-2xl font-bold text-white mt-1">
          {format_uptime(@assigns.uptime_seconds)}
        </div>
      </div>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
      <!-- Application Health -->
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold text-white mb-4">
          OTP Application Health
        </h2>
        <div class="space-y-3 max-h-96 overflow-y-auto">
          <%= for {app_name, status} <- @assigns.subsystem_health do %>
            <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
              <span class="font-medium text-white text-sm">
                {app_name}
              </span>
              <span class={[
                "text-xs font-medium px-2 py-1 rounded",
                if(status == :running, do: "text-green-400 bg-green-500/10", else: "text-yellow-400 bg-yellow-500/10")
              ]}>
                {status}
              </span>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Memory Overview -->
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold text-white mb-4">
          Memory Usage
        </h2>
        <div class="space-y-4">
          <%= for {category, bytes} <- @assigns.memory_usage do %>
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-400">{format_memory_label(category)}</span>
                <span class="text-white font-medium">{format_bytes(bytes)}</span>
              </div>
              <div class="w-full bg-white/5 rounded-full h-2">
                <div
                  class="bg-blue-500 h-2 rounded-full"
                  style={"width: #{memory_percentage(bytes, Map.get(@assigns.memory_usage, :total, 1))}%"}
                >
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp processes_tab(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-white mb-4">
        Top Processes by Memory
      </h2>
      <%= if @assigns.system_processes == [] do %>
        <div class="text-center text-gray-400 py-8">
          <p>Loading process data...</p>
        </div>
      <% else %>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-white/5">
            <thead>
              <tr>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase">PID</th>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                  Name / Initial Call
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase">
                  Memory
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase">
                  Message Queue
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase">
                  Reductions
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-white/5">
              <%= for proc <- @assigns.system_processes do %>
                <tr class="hover:bg-white/5">
                  <td class="px-4 py-3 text-sm text-gray-300 font-mono">{proc.pid}</td>
                  <td class="px-4 py-3 text-sm text-white">{proc.name}</td>
                  <td class="px-4 py-3 text-sm text-white text-right">
                    {format_bytes(proc.memory)}
                  </td>
                  <td class="px-4 py-3 text-sm text-white text-right">{proc.queue_len}</td>
                  <td class="px-4 py-3 text-sm text-white text-right">
                    {Number.Delimit.number_to_delimited(proc.reductions, precision: 0)}
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      <% end %>
    </div>
    """
  end

  defp memory_tab(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-white mb-4">
        Detailed Memory Breakdown
      </h2>
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for {category, bytes} <- @assigns.memory_usage do %>
          <div class="p-4 bg-white/[0.03] rounded-lg">
            <div class="text-sm font-medium text-gray-400">{format_memory_label(category)}</div>
            <div class="text-xl font-bold text-white mt-1">{format_bytes(bytes)}</div>
            <div class="text-xs text-gray-500 mt-1">
              {Number.Delimit.number_to_delimited(bytes, precision: 0)} bytes
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # --- Real data collection functions ---

  @spec load_system_data(Socket.t()) :: Socket.t()
  defp load_system_data(socket) do
    socket
    |> assign(:memory_usage, get_real_memory_usage())
    |> assign(:process_count, :erlang.system_info(:process_count))
    |> assign(:subsystem_health, get_application_health())
    |> assign(:system_processes, get_top_processes(25))
    |> assign(:uptime_seconds, get_uptime_seconds())
    |> assign(:atom_count, :erlang.system_info(:atom_count))
  end

  # Returns real memory usage from :erlang.memory/0.
  @spec get_real_memory_usage() :: %{atom() => non_neg_integer()}
  defp get_real_memory_usage do
    Map.new(:erlang.memory())
  end

  # Returns running OTP applications with their status.
  @spec get_application_health() :: [{binary(), :running}]
  defp get_application_health do
    Application.started_applications()
    |> Enum.map(fn {app, _desc, _vsn} -> {to_string(app), :running} end)
    |> Enum.sort_by(fn {name, _} -> name end)
  end

  # Returns the top N processes sorted by memory usage descending.
  @spec get_top_processes(pos_integer()) :: [map()]
  defp get_top_processes(n) do
    Process.list()
    |> Enum.map(fn pid ->
      info = Process.info(pid, [:registered_name, :memory, :message_queue_len, :reductions, :initial_call])

      case info do
        nil ->
          nil

        info_list ->
          name =
            case Keyword.get(info_list, :registered_name) do
              [] -> format_initial_call(Keyword.get(info_list, :initial_call))
              nil -> format_initial_call(Keyword.get(info_list, :initial_call))
              reg_name -> to_string(reg_name)
            end

          %{
            pid: inspect(pid),
            name: name,
            memory: Keyword.get(info_list, :memory, 0),
            queue_len: Keyword.get(info_list, :message_queue_len, 0),
            reductions: Keyword.get(info_list, :reductions, 0)
          }
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.memory, :desc)
    |> Enum.take(n)
  end

  @spec get_uptime_seconds() :: non_neg_integer()
  defp get_uptime_seconds do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  # --- Formatting helpers ---

  @spec format_initial_call(tuple() | nil) :: binary()
  defp format_initial_call(nil), do: "<unknown>"
  defp format_initial_call({m, f, a}), do: "#{m}.#{f}/#{a}"

  @spec format_bytes(non_neg_integer()) :: binary()
  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes) when bytes < 1_073_741_824, do: "#{Float.round(bytes / 1_048_576, 1)} MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 2)} GB"

  @spec format_uptime(non_neg_integer()) :: binary()
  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_uptime(seconds) when seconds < 3600, do: "#{div(seconds, 60)}m #{rem(seconds, 60)}s"

  defp format_uptime(seconds) do
    hours = div(seconds, 3600)
    mins = div(rem(seconds, 3600), 60)

    if hours >= 24 do
      days = div(hours, 24)
      rem_hours = rem(hours, 24)
      "#{days}d #{rem_hours}h #{mins}m"
    else
      "#{hours}h #{mins}m"
    end
  end

  @spec format_memory_label(atom()) :: binary()
  defp format_memory_label(:total), do: "Total"
  defp format_memory_label(:processes), do: "Processes"
  defp format_memory_label(:processes_used), do: "Processes (used)"
  defp format_memory_label(:system), do: "System"
  defp format_memory_label(:atom), do: "Atoms"
  defp format_memory_label(:atom_used), do: "Atoms (used)"
  defp format_memory_label(:binary), do: "Binaries"
  defp format_memory_label(:code), do: "Code"
  defp format_memory_label(:ets), do: "ETS"
  defp format_memory_label(other), do: other |> to_string() |> String.replace("_", " ") |> String.capitalize()

  @spec memory_percentage(non_neg_integer(), non_neg_integer()) :: float()
  defp memory_percentage(_bytes, 0), do: 0.0
  defp memory_percentage(bytes, total), do: Float.round(bytes / total * 100, 1)
end

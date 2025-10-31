defmodule PrismaticWeb.BiologicalSystemsLive do
  @moduledoc """
  🌱 Biological Systems Dashboard - Mycelial Organism Monitoring

  Real-time visualization of the organism's biological subsystems:
  - NutrientFlow: Data flow tracking and pattern analysis
  - Energy: ATP-based computational resource distribution
  - Symbiosis: Component relationship health and ecosystem status

  This dashboard provides a living view into the organism's metabolic state,
  showing how data nutrients flow through the mycelial network, how energy
  is distributed and consumed, and how components interact symbiotically.
  """

  use PrismaticWeb, :live_view

  alias PrismaticClaude.Energy
  alias PrismaticClaude.NutrientFlow
  alias PrismaticClaude.Symbiosis

  require Logger

  @refresh_interval 2_000

  # ===== LiveView Callbacks =====

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates (use PrismaticWeb.PubSub which is always available)
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "biological_systems")
      :timer.send_interval(@refresh_interval, self(), :refresh)
    end

    socket =
      socket
      |> assign(:page_title, "🌱 Biological Systems")
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> load_all_metrics()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/biological-systems?tab=#{tab}")}
  end

  @impl true
  def handle_event("refresh_metrics", _, socket) do
    {:noreply, load_all_metrics(socket)}
  end

  @impl true
  def handle_event("optimize_relationship", %{"pair" => pair_str}, socket) do
    [comp_a, comp_b] = String.split(pair_str, ":")
    comp_a_atom = String.to_existing_atom(comp_a)
    comp_b_atom = String.to_existing_atom(comp_b)

    case Symbiosis.optimize_mutualism({comp_a_atom, comp_b_atom}) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Optimized relationship: #{comp_a} ↔ #{comp_b}")
          |> load_symbiosis_metrics()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Cannot optimize: #{reason}")}
    end
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, load_all_metrics(socket)}
  end

  @impl true
  def handle_info({:biological_update, _data}, socket) do
    {:noreply, load_all_metrics(socket)}
  end

  # ===== Data Loading Functions =====

  defp load_all_metrics(socket) do
    socket
    |> load_nutrient_flow_metrics()
    |> load_energy_metrics()
    |> load_symbiosis_metrics()
    |> assign(:loading, false)
    |> assign(:last_update, DateTime.utc_now())
  end

  defp load_nutrient_flow_metrics(socket) do
    if Process.whereis(NutrientFlow) do
      # Use Task.async with timeout to prevent hanging
      stats_task = Task.async(fn -> NutrientFlow.get_stats() end)

      case Task.yield(stats_task, 1000) || Task.shutdown(stats_task) do
        {:ok, stats} ->
          metrics = %{
            total_flows: Map.get(stats, :active_flows, 0),
            completed_flows: Map.get(stats, :completed_flows, 0),
            avg_lifespan_ms: Map.get(stats, :avg_lifespan_ms, 0),
            common_pathways: Map.get(stats, :common_pathways, []),
            recent_flows: Map.get(stats, :recent_flows, [])
          }

          assign(socket, :nutrient_flow, metrics)

        _ ->
          assign(socket, :nutrient_flow, default_nutrient_flow_metrics())
      end
    else
      assign(socket, :nutrient_flow, default_nutrient_flow_metrics())
    end
  rescue
    _ ->
      assign(socket, :nutrient_flow, default_nutrient_flow_metrics())
  end

  defp default_nutrient_flow_metrics do
    %{
      total_flows: 0,
      completed_flows: 0,
      avg_lifespan_ms: 0,
      common_pathways: [],
      recent_flows: []
    }
  end

  defp load_energy_metrics(socket) do
    if Process.whereis(Energy) do
      state = Energy.get_state()

      # Use Task.async with timeout to prevent hanging
      efficiency_task = Task.async(fn -> Energy.measure_efficiency() end)

      ecosystem_efficiency =
        case Task.yield(efficiency_task, 1000) || Task.shutdown(efficiency_task) do
          {:ok, {:ok, eff}} -> eff
          _ -> %{efficiency_score: 0.0, utilization: 0.0}
        end

      metrics = %{
        total_energy: state.total_energy,
        reserves: state.reserves,
        allocated: state.allocated,
        consumed: state.consumed,
        production_rate: state.production_rate,
        consumption_rate: state.consumption_rate,
        energy_saving_mode: state.energy_saving_mode,
        efficiency_score: ecosystem_efficiency.efficiency_score,
        utilization: ecosystem_efficiency.utilization,
        component_allocation: state.component_allocation
      }

      assign(socket, :energy, metrics)
    else
      assign(socket, :energy, default_energy_metrics())
    end
  rescue
    _ ->
      assign(socket, :energy, default_energy_metrics())
  end

  defp default_energy_metrics do
    %{
      total_energy: 0,
      reserves: 0,
      allocated: 0,
      consumed: 0,
      production_rate: 0,
      consumption_rate: 0,
      energy_saving_mode: false,
      efficiency_score: 0.0,
      utilization: 0.0,
      component_allocation: %{}
    }
  end

  defp load_symbiosis_metrics(socket) do
    if Process.whereis(Symbiosis) do
      # Use Task.async with timeout to prevent hanging
      health_task = Task.async(fn -> Symbiosis.ecosystem_health() end)
      relationships_task = Task.async(fn -> Symbiosis.list_relationships() end)

      health_result = Task.yield(health_task, 1000) || Task.shutdown(health_task)
      relationships_result = Task.yield(relationships_task, 1000) || Task.shutdown(relationships_task)

      case {health_result, relationships_result} do
        {{:ok, {:ok, ecosystem}}, {:ok, {:ok, relationships}}} ->
          # Group relationships by type
          relationship_types =
            Enum.group_by(relationships, fn {_pair, rel} -> rel.type end)

          metrics = %{
            total_relationships: ecosystem.total_relationships,
            healthy: ecosystem.healthy,
            degraded: ecosystem.degraded,
            unhealthy: ecosystem.unhealthy,
            broken: ecosystem.broken,
            overall_health: ecosystem.overall_health,
            relationships: relationships,
            mutualism_count: length(Map.get(relationship_types, :mutualism, [])),
            commensalism_count: length(Map.get(relationship_types, :commensalism, [])),
            facilitation_count: length(Map.get(relationship_types, :facilitation, []))
          }

          assign(socket, :symbiosis, metrics)

        _ ->
          assign(socket, :symbiosis, default_symbiosis_metrics())
      end
    else
      assign(socket, :symbiosis, default_symbiosis_metrics())
    end
  rescue
    _ ->
      assign(socket, :symbiosis, default_symbiosis_metrics())
  end

  defp default_symbiosis_metrics do
    %{
      total_relationships: 0,
      healthy: 0,
      degraded: 0,
      unhealthy: 0,
      broken: 0,
      overall_health: :unknown,
      relationships: %{},
      mutualism_count: 0,
      commensalism_count: 0,
      facilitation_count: 0
    }
  end

  # ===== Helper Functions =====

  defp calculate_avg_lifespan([]), do: 0

  defp calculate_avg_lifespan(flows) do
    total =
      Enum.reduce(flows, 0, fn flow, acc ->
        acc + (flow.lifespan_ms || 0)
      end)

    div(total, length(flows))
  end

  defp identify_common_pathways(flows) do
    flows
    |> Enum.map(& &1.pathway)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_path, count} -> count end, :desc)
    |> Enum.take(5)
  end

  # TODO(PLAT-UI): Re-enable when needed for template rendering
  # defp health_color(:healthy), do: "text-green-600"
  # defp health_color(:degraded), do: "text-yellow-600"
  # defp health_color(:unhealthy), do: "text-orange-600"
  # defp health_color(:critical), do: "text-red-600"
  # defp health_color(_), do: "text-gray-600"

  defp health_badge(:healthy), do: "bg-green-100 text-green-800"
  defp health_badge(:degraded), do: "bg-yellow-100 text-yellow-800"
  defp health_badge(:unhealthy), do: "bg-orange-100 text-orange-800"
  defp health_badge(:critical), do: "bg-red-100 text-red-800"
  defp health_badge(_), do: "bg-gray-100 text-gray-800"

  defp relationship_icon(:mutualism), do: "🤝"
  defp relationship_icon(:commensalism), do: "➡️"
  defp relationship_icon(:facilitation), do: "🔗"
  defp relationship_icon(:parasitism), do: "🦠"
  defp relationship_icon(:competition), do: "⚔️"

  defp format_component_name(atom) when is_atom(atom) do
    atom
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  # ===== Render Function =====

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🌱 Biological Systems Dashboard
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Real-time monitoring of mycelial organism subsystems
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <button
                phx-click="refresh_metrics"
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                🔄 Refresh
              </button>
              <span class="text-xs text-gray-500 dark:text-gray-400">
                Last update: {if @last_update,
                  do: Calendar.strftime(@last_update, "%H:%M:%S"),
                  else: "Never"}
              </span>
            </div>
          </div>
          
    <!-- Tab Navigation -->
          <div class="mt-6 border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8">
              <button
                phx-click="switch_tab"
                phx-value-tab="overview"
                class={[
                  "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == "overview",
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                Overview
              </button>
              <button
                phx-click="switch_tab"
                phx-value-tab="nutrient_flow"
                class={[
                  "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == "nutrient_flow",
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                🌊 NutrientFlow
              </button>
              <button
                phx-click="switch_tab"
                phx-value-tab="energy"
                class={[
                  "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == "energy",
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                ⚡ Energy
              </button>
              <button
                phx-click="switch_tab"
                phx-value-tab="symbiosis"
                class={[
                  "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == "symbiosis",
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                🤝 Symbiosis
              </button>
            </nav>
          </div>
        </div>
      </div>
      
    <!-- Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <div class="flex items-center justify-center h-64">
            <div class="text-center">
              <div class="inline-block animate-spin rounded-full h-12 w-12 border-b-2 border-blue-500">
              </div>
              <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
                Loading biological systems...
              </p>
            </div>
          </div>
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              {render_overview(assigns)}
            <% "nutrient_flow" -> %>
              {render_nutrient_flow(assigns)}
            <% "energy" -> %>
              {render_energy(assigns)}
            <% "symbiosis" -> %>
              {render_symbiosis(assigns)}
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # ===== Tab Render Functions =====

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
      <!-- NutrientFlow Card -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">🌊 NutrientFlow</h3>
        </div>
        <dl class="space-y-3">
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Active Flows</dt>
            <dd class="text-2xl font-bold text-gray-900 dark:text-white">
              {@nutrient_flow.total_flows}
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Completed</dt>
            <dd class="text-xl text-gray-700 dark:text-gray-300">
              {@nutrient_flow.completed_flows}
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Avg Lifespan</dt>
            <dd class="text-xl text-gray-700 dark:text-gray-300">
              {@nutrient_flow.avg_lifespan_ms}ms
            </dd>
          </div>
        </dl>
      </div>
      
    <!-- Energy Card -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">⚡ Energy</h3>
          <%= if @energy.energy_saving_mode do %>
            <span class="px-2 py-1 text-xs font-medium rounded bg-yellow-100 text-yellow-800">
              Saving Mode
            </span>
          <% end %>
        </div>
        <dl class="space-y-3">
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Reserves</dt>
            <dd class="text-2xl font-bold text-gray-900 dark:text-white">
              {safe_round(@energy.reserves, 1)}
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Efficiency</dt>
            <dd class="text-xl text-gray-700 dark:text-gray-300">
              {safe_round(@energy.efficiency_score * 100, 1)}%
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Utilization</dt>
            <dd class="text-xl text-gray-700 dark:text-gray-300">
              {safe_round(@energy.utilization * 100, 1)}%
            </dd>
          </div>
        </dl>
      </div>
      
    <!-- Symbiosis Card -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">🤝 Symbiosis</h3>
          <span class={[
            "px-2 py-1 text-xs font-medium rounded",
            health_badge(@symbiosis.overall_health)
          ]}>
            {@symbiosis.overall_health |> Atom.to_string() |> String.upcase()}
          </span>
        </div>
        <dl class="space-y-3">
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Total Relationships</dt>
            <dd class="text-2xl font-bold text-gray-900 dark:text-white">
              {@symbiosis.total_relationships}
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Healthy</dt>
            <dd class="text-xl text-green-600">
              {@symbiosis.healthy}
            </dd>
          </div>
          <div>
            <dt class="text-sm text-gray-500 dark:text-gray-400">Degraded</dt>
            <dd class="text-xl text-yellow-600">
              {@symbiosis.degraded}
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp render_nutrient_flow(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Flow Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Active Flows</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@nutrient_flow.total_flows}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Completed</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@nutrient_flow.completed_flows}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Avg Lifespan</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@nutrient_flow.avg_lifespan_ms}<span class="text-sm">ms</span>
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Common Pathways</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {length(@nutrient_flow.common_pathways)}
          </dd>
        </div>
      </div>
      
    <!-- Recent Flows -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Recent Flows</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Flow ID
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Entry Point
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Pathway
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Lifespan
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for flow <- @nutrient_flow.recent_flows do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                    {String.slice(flow.flow_id, 0, 8)}...
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {flow.entry_point}
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                    {Enum.join(flow.pathway, " → ")}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {flow.lifespan_ms}ms
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  defp render_energy(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Energy Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Total Energy</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {safe_round(@energy.total_energy, 0)}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Reserves</dt>
          <dd class="mt-2 text-3xl font-bold text-green-600">
            {safe_round(@energy.reserves, 1)}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Allocated</dt>
          <dd class="mt-2 text-3xl font-bold text-blue-600">
            {safe_round(@energy.allocated, 1)}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Consumed</dt>
          <dd class="mt-2 text-3xl font-bold text-red-600">
            {safe_round(@energy.consumed, 1)}
          </dd>
        </div>
      </div>
      
    <!-- Component Allocation -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Component Allocation</h3>
        </div>
        <div class="px-6 py-4">
          <div class="space-y-4">
            <%= for {component, budget} <- @energy.component_allocation do %>
              <div>
                <div class="flex items-center justify-between mb-1">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                    {format_component_name(component)}
                  </span>
                  <span class="text-sm text-gray-500 dark:text-gray-400">
                    {safe_round(budget.allocated, 1)} / {safe_round(budget.consumed, 1)}
                  </span>
                </div>
                <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                  <div
                    class="bg-blue-600 h-2 rounded-full"
                    style={"width: #{min(100, (budget.consumed / max(budget.allocated, 1)) * 100)}%"}
                  >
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

  defp render_symbiosis(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Ecosystem Health -->
      <div class="grid grid-cols-1 md:grid-cols-5 gap-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Total</dt>
          <dd class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@symbiosis.total_relationships}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Healthy</dt>
          <dd class="mt-2 text-3xl font-bold text-green-600">
            {@symbiosis.healthy}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Degraded</dt>
          <dd class="mt-2 text-3xl font-bold text-yellow-600">
            {@symbiosis.degraded}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Unhealthy</dt>
          <dd class="mt-2 text-3xl font-bold text-orange-600">
            {@symbiosis.unhealthy}
          </dd>
        </div>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <dt class="text-sm text-gray-500 dark:text-gray-400">Broken</dt>
          <dd class="mt-2 text-3xl font-bold text-red-600">
            {@symbiosis.broken}
          </dd>
        </div>
      </div>
      
    <!-- Relationships -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Relationship Details</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Relationship
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Type
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Benefit Score
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Interactions
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {{comp_a, comp_b}, rel} <- @symbiosis.relationships do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                    {format_component_name(comp_a)} ↔ {format_component_name(comp_b)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {relationship_icon(rel.type)} {Atom.to_string(rel.type)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {safe_round(rel.benefit_score, 2)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {rel.interaction_frequency}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded",
                      health_badge(rel.status)
                    ]}>
                      {rel.status}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm">
                    <%= if rel.type == :mutualism do %>
                      <button
                        phx-click="optimize_relationship"
                        phx-value-pair={"#{comp_a}:#{comp_b}"}
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        Optimize
                      </button>
                    <% end %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Private helper to safely round numeric values (handles both integers and floats)
  defp safe_round(value, precision) when is_number(value) do
    Float.round(value * 1.0, precision)
  end

  defp safe_round(_value, _precision), do: 0.0
end

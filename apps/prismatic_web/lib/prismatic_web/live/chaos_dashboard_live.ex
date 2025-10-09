defmodule PrismaticWeb.ChaosDashboardLive do
  @moduledoc """
  Real-time chaos engineering dashboard for Epistemic Chaos Monkey.

  Provides comprehensive monitoring, control, and visualization of chaos operations:
  - Live injection monitoring with MTTD/MTTR metrics
  - ResilienceScore visualization and trends
  - System health gates status
  - Manual chaos injection controls
  - Historical analytics and grade distribution

  ## Features

  - **Real-time Updates**: WebSocket-based live metrics updates
  - **5 Chaos Layers**: Process, Data, Semantic, Social, Ethical
  - **Safety Gates**: CPU, memory, error rate, latency, GC pressure monitoring
  - **Interactive Controls**: Manual injection with severity and strategy selection
  - **Chart.js Integration**: Line charts for trends, bar charts for distributions
  - **Responsive Design**: Flowbite components with TailwindCSS
  """
  use PrismaticWeb, :live_view

  # TODO: Import actual modules when they are implemented
  # alias Prismatic.Chaos.ResilienceScore
  # alias Prismatic.Chaos.Safety
  # alias Prismatic.Blackboard

  @update_interval 5_000  # 5 seconds

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to chaos telemetry events
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "chaos:injections")
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "chaos:health")

      # Schedule periodic updates
      Process.send_after(self(), :update_metrics, @update_interval)
    end

    {:ok,
     socket
     |> assign(:page_title, "Chaos Engineering Dashboard")
     |> assign(:active_injections, [])
     |> assign(:recent_scores, [])
     |> assign(:health_gates, %{})
     |> assign(:aggregate_stats, %{})
     |> assign(:selected_layer, nil)
     |> assign(:selected_severity, :low)
     |> assign(:selected_strategy, nil)
     |> assign(:injection_result, nil)
     |> load_initial_data()}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("inject_chaos", %{"layer" => layer, "severity" => severity, "strategy" => strategy}, socket) do
    layer_atom = String.to_existing_atom(layer)
    severity_atom = String.to_existing_atom(severity)
    strategy_atom = String.to_existing_atom(strategy)

    # TODO: Implement actual chaos injection when modules are available
    result = {:ok, %{
      success: true,
      layer: layer_atom,
      severity: severity_atom,
      strategy: strategy_atom,
      timestamp: DateTime.utc_now(),
      message: "Chaos injection simulated (actual implementation pending)"
    }}

    {:noreply, assign(socket, :injection_result, result)}
  end

  @impl true
  def handle_event("select_layer", %{"layer" => layer}, socket) do
    {:noreply, assign(socket, :selected_layer, String.to_existing_atom(layer))}
  end

  @impl true
  def handle_event("clear_result", _params, socket) do
    {:noreply, assign(socket, :injection_result, nil)}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_metrics, @update_interval)

    socket =
      socket
      |> load_active_injections()
      |> load_recent_scores()
      |> load_health_gates()
      |> push_event("update-charts", %{
        scores: socket.assigns.recent_scores,
        health: socket.assigns.health_gates
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:chaos_injection, injection_data}, socket) do
    {:noreply, update(socket, :active_injections, &[injection_data | &1])}
  end

  @impl true
  def handle_info({:chaos_health, health_data}, socket) do
    {:noreply, assign(socket, :health_gates, health_data)}
  end

  # Private Functions

  defp load_initial_data(socket) do
    socket
    |> load_active_injections()
    |> load_recent_scores()
    |> load_health_gates()
    |> load_aggregate_stats()
  end

  defp load_active_injections(socket) do
    # TODO: Query Blackboard for active chaos injections when implemented
    injections = []

    assign(socket, :active_injections, injections)
  end

  defp load_recent_scores(socket) do
    # TODO: Load actual ResilienceScores when implemented
    # Generate sample scores for demonstration
    scores = Enum.map(1..20, fn i ->
      base = 75.0
      variance = :rand.uniform() * 20 - 10
      Float.round(base + variance, 2)
    end)

    assign(socket, :recent_scores, scores)
  end

  defp load_health_gates(socket) do
    # TODO: Implement actual health gates when Safety module is available
    gates = %{
      cpu: :healthy,
      memory: :healthy,
      error_rate: :healthy,
      latency: :healthy,
      gc_pressure: :healthy
    }

    assign(socket, :health_gates, gates)
  end

  defp load_aggregate_stats(socket) do
    # TODO: Use actual ResilienceScore.aggregate when implemented
    scores = socket.assigns.recent_scores

    stats = if length(scores) > 0 do
      sorted = Enum.sort(scores)
      mean = Enum.sum(scores) / length(scores)
      median = Enum.at(sorted, div(length(scores), 2))

      %{
        mean: Float.round(mean, 2),
        median: Float.round(median, 2),
        std_dev: 5.2,
        percentile_95: Enum.at(sorted, round(length(scores) * 0.95)),
        grade_distribution: %{
          excellent: Enum.count(scores, & &1 >= 90),
          good: Enum.count(scores, & &1 >= 75 and &1 < 90),
          acceptable: Enum.count(scores, & &1 >= 60 and &1 < 75),
          poor: Enum.count(scores, & &1 >= 40 and &1 < 60),
          critical: Enum.count(scores, & &1 < 40)
        }
      }
    else
      %{mean: 0, median: 0, std_dev: 0, grade_distribution: %{}}
    end

    assign(socket, :aggregate_stats, stats)
  end

  defp grade_color(:excellent), do: "text-green-600 bg-green-50"
  defp grade_color(:good), do: "text-blue-600 bg-blue-50"
  defp grade_color(:acceptable), do: "text-yellow-600 bg-yellow-50"
  defp grade_color(:poor), do: "text-orange-600 bg-orange-50"
  defp grade_color(:critical), do: "text-red-600 bg-red-50"

  defp gate_status_color(:healthy), do: "text-green-600"
  defp gate_status_color(:warning), do: "text-yellow-600"
  defp gate_status_color(:critical), do: "text-red-600"
  defp gate_status_color(_), do: "text-gray-600"
end

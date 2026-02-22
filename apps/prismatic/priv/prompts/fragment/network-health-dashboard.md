+++
title = "Network Health Dashboard Fragment"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/network-health-dashboard.md"
provider = "any"
variables = ["company_name", "customization_notes", "czech_entity_ico", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5792
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Data visualization", "Elixir module generation"]
related_prompts = ["liveview-dashboard-patterns", "development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Category**: Visualization & Monitoring
**Version**: 1.0.0
**Domain**: Mycelial Network Operations

---

## Dashboard Overview

This fragment provides LiveView components and patterns for building real-time mycelial network health dashboards.

---

## Core Dashboard Component

### LiveView Module

```elixir
defmodule PrismaticWeb.Live.MycelialHealthDashboard do
  @moduledoc """
  Real-time mycelial network health monitoring dashboard.
  Provides visibility into network state, pattern propagation,
  emergence detection, and system health metrics.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Mycelial.NetworkHealthMonitor
  alias Prismatic.Mycelial.PatternRegistry
  alias Prismatic.Mycelial.EmergenceDetector

  @refresh_interval 5_000
  @health_thresholds %{
    critical: 0.5,
    warning: 0.7,
    healthy: 0.9
  }

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, self(), :refresh)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:emergence")
    end

    {:ok, assign_health_data(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          Mycelial Network Health
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Real-time monitoring of network health, patterns, and emergent behaviors
        </p>
      </div>

      <!-- Health Score Cards -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-8">
        <.health_card
          title="Overall Health"
          value={@health.overall}
          icon="hero-heart"
          trend={@health.overall_trend}
        />
        <.health_card
          title="Active Nodes"
          value={@health.active_nodes}
          icon="hero-server-stack"
          format="integer"
        />
        <.health_card
          title="Pattern Count"
          value={@health.pattern_count}
          icon="hero-squares-2x2"
          format="integer"
        />
        <.health_card
          title="Propagation Rate"
          value={@health.propagation_rate}
          icon="hero-arrow-trending-up"
          trend={@health.propagation_trend}
        />
      </div>

      <!-- Main Dashboard Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        <!-- Network Topology -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
            Network Topology
          </h2>
          <div id="network-topology-chart" phx-hook="NetworkTopology"
               data-nodes={Jason.encode!(@topology.nodes)}
               data-edges={Jason.encode!(@topology.edges)}
               class="h-64">
          </div>
        </div>

        <!-- Health Timeline -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
            Health Timeline
          </h2>
          <div id="health-timeline-chart" phx-hook="HealthTimeline"
               data-metrics={Jason.encode!(@health_history)}
               class="h-64">
          </div>
        </div>
      </div>

      <!-- Domain Health Grid -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-8">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Domain Health Status
        </h2>
        <div class="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-4">
          <%= for domain <- @domains do %>
            <.domain_card domain={domain} />
          <% end %>
        </div>
      </div>

      <!-- Emergence Alerts -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-8">
        <div class="flex justify-between items-center mb-4">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Emergence Alerts
          </h2>
          <span class="text-sm text-gray-500">
            Last 24 hours
          </span>
        </div>
        <div class="space-y-3">
          <%= for alert <- @emergence_alerts do %>
            <.emergence_alert alert={alert} />
          <% end %>
          <%= if Enum.empty?(@emergence_alerts) do %>
            <p class="text-gray-500 dark:text-gray-400 text-center py-4">
              No emergence events detected
            </p>
          <% end %>
        </div>
      </div>

      <!-- Recent Propagations -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Recent Propagations
        </h2>
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th class="px-6 py-3">Pattern</th>
                <th class="px-6 py-3">Source</th>
                <th class="px-6 py-3">Target</th>
                <th class="px-6 py-3">Status</th>
                <th class="px-6 py-3">Time</th>
              </tr>
            </thead>
            <tbody>
              <%= for prop <- @recent_propagations do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    <%= prop.pattern_name %>
                  </td>
                  <td class="px-6 py-4"><%= prop.source %></td>
                  <td class="px-6 py-4"><%= prop.target %></td>
                  <td class="px-6 py-4">
                    <.status_badge status={prop.status} />
                  </td>
                  <td class="px-6 py-4"><%= format_time(prop.timestamp) %></td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Health Card Component
  defp health_card(assigns) do
    assigns = assign_new(assigns, :format, fn -> "percentage" end)
    assigns = assign_new(assigns, :trend, fn -> nil end)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <span class="text-gray-500 dark:text-gray-400 text-sm font-medium">
          <%= @title %>
        </span>
        <.icon name={@icon} class="w-5 h-5 text-gray-400" />
      </div>
      <div class="flex items-baseline">
        <span class={"text-2xl font-bold #{health_color(@value, @format)}"}>
          <%= format_value(@value, @format) %>
        </span>
        <%= if @trend do %>
          <span class={"ml-2 text-sm #{trend_color(@trend)}"}>
            <%= trend_icon(@trend) %> <%= abs(@trend) %>%
          </span>
        <% end %>
      </div>
      <div class="mt-2">
        <.health_bar value={normalize_value(@value, @format)} />
      </div>
    </div>
    """
  end

  # Domain Card Component
  defp domain_card(assigns) do
    ~H"""
    <div class={"p-4 rounded-lg border-2 #{domain_border_color(@domain.health)}"}>
      <div class="flex items-center justify-between mb-2">
        <span class="font-medium text-gray-900 dark:text-white text-sm">
          <%= @domain.name %>
        </span>
        <.health_indicator health={@domain.health} />
      </div>
      <div class="text-xs text-gray-500 dark:text-gray-400">
        <div><%= @domain.pattern_count %> patterns</div>
        <div><%= @domain.active_connections %> connections</div>
      </div>
    </div>
    """
  end

  # Emergence Alert Component
  defp emergence_alert(assigns) do
    ~H"""
    <div class={"flex items-start p-4 rounded-lg #{alert_bg_color(@alert.severity)}"}>
      <div class={"flex-shrink-0 #{alert_icon_color(@alert.severity)}"}>
        <.icon name={alert_icon(@alert.type)} class="w-5 h-5" />
      </div>
      <div class="ml-3 flex-1">
        <p class={"text-sm font-medium #{alert_text_color(@alert.severity)}"}>
          <%= @alert.title %>
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
          <%= @alert.description %>
        </p>
        <div class="flex items-center mt-2 text-xs text-gray-400">
          <span><%= @alert.participants %> participants</span>
          <span class="mx-2">|</span>
          <span>Confidence: <%= Float.round(@alert.confidence * 100, 1) %>%</span>
          <span class="mx-2">|</span>
          <span><%= format_time(@alert.detected_at) %></span>
        </div>
      </div>
      <button class="text-gray-400 hover:text-gray-500">
        <.icon name="hero-x-mark" class="w-4 h-4" />
      </button>
    </div>
    """
  end

  # Status Badge Component
  defp status_badge(assigns) do
    ~H"""
    <span class={"px-2 py-1 text-xs font-medium rounded #{status_badge_colors(@status)}"}>
      <%= @status %>
    </span>
    """
  end

  # Health Bar Component
  defp health_bar(assigns) do
    ~H"""
    <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
      <div
        class={"h-2 rounded-full #{health_bar_color(@value)}"}
        style={"width: #{@value * 100}%"}>
      </div>
    </div>
    """
  end

  # Health Indicator Component
  defp health_indicator(assigns) do
    ~H"""
    <span class={"w-3 h-3 rounded-full #{health_dot_color(@health)}"}>
    </span>
    """
  end

  # Event Handlers
  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, assign_health_data(socket)}
  end

  def handle_info({:health_update, data}, socket) do
    {:noreply, assign(socket, health: data)}
  end

  def handle_info({:emergence_detected, alert}, socket) do
    alerts = [alert | Enum.take(socket.assigns.emergence_alerts, 9)]
    {:noreply, assign(socket, emergence_alerts: alerts)}
  end

  # Data Loading
  defp assign_health_data(socket) do
    {:ok, health} = NetworkHealthMonitor.get_health(detailed: true)
    {:ok, topology} = NetworkHealthMonitor.get_topology()
    {:ok, domains} = NetworkHealthMonitor.get_domain_status()
    {:ok, history} = NetworkHealthMonitor.get_health_history(hours: 24)
    {:ok, alerts} = EmergenceDetector.get_recent_alerts(limit: 10)
    {:ok, propagations} = PatternRegistry.get_recent_propagations(limit: 10)

    socket
    |> assign(:health, health)
    |> assign(:topology, topology)
    |> assign(:domains, domains)
    |> assign(:health_history, history)
    |> assign(:emergence_alerts, alerts)
    |> assign(:recent_propagations, propagations)
  end

  # Helper Functions
  defp health_color(value, "percentage") when value >= 0.9, do: "text-green-600"
  defp health_color(value, "percentage") when value >= 0.7, do: "text-yellow-600"
  defp health_color(_, "percentage"), do: "text-red-600"
  defp health_color(_, _), do: "text-gray-900 dark:text-white"

  defp format_value(value, "percentage"), do: "#{Float.round(value * 100, 1)}%"
  defp format_value(value, "integer"), do: Integer.to_string(value)
  defp format_value(value, _), do: to_string(value)

  defp normalize_value(value, "percentage"), do: value
  defp normalize_value(value, "integer") when value > 100, do: 1.0
  defp normalize_value(value, "integer"), do: value / 100

  defp trend_color(trend) when trend > 0, do: "text-green-500"
  defp trend_color(trend) when trend < 0, do: "text-red-500"
  defp trend_color(_), do: "text-gray-500"

  defp trend_icon(trend) when trend > 0, do: "+"
  defp trend_icon(_), do: ""

  defp health_bar_color(value) when value >= 0.9, do: "bg-green-500"
  defp health_bar_color(value) when value >= 0.7, do: "bg-yellow-500"
  defp health_bar_color(_), do: "bg-red-500"

  defp health_dot_color(value) when value >= 0.9, do: "bg-green-500"
  defp health_dot_color(value) when value >= 0.7, do: "bg-yellow-500"
  defp health_dot_color(_), do: "bg-red-500"

  defp domain_border_color(health) when health >= 0.9, do: "border-green-200 dark:border-green-800"
  defp domain_border_color(health) when health >= 0.7, do: "border-yellow-200 dark:border-yellow-800"
  defp domain_border_color(_), do: "border-red-200 dark:border-red-800"

  defp alert_bg_color("critical"), do: "bg-red-50 dark:bg-red-900/20"
  defp alert_bg_color("warning"), do: "bg-yellow-50 dark:bg-yellow-900/20"
  defp alert_bg_color(_), do: "bg-blue-50 dark:bg-blue-900/20"

  defp alert_icon_color("critical"), do: "text-red-500"
  defp alert_icon_color("warning"), do: "text-yellow-500"
  defp alert_icon_color(_), do: "text-blue-500"

  defp alert_text_color("critical"), do: "text-red-800 dark:text-red-200"
  defp alert_text_color("warning"), do: "text-yellow-800 dark:text-yellow-200"
  defp alert_text_color(_), do: "text-blue-800 dark:text-blue-200"

  defp alert_icon("collective_decision_making"), do: "hero-users"
  defp alert_icon("swarm_coordination"), do: "hero-arrows-pointing-out"
  defp alert_icon("self_organization"), do: "hero-squares-2x2"
  defp alert_icon("phase_transition"), do: "hero-bolt"
  defp alert_icon(_), do: "hero-sparkles"

  defp status_badge_colors("success"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp status_badge_colors("pending"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp status_badge_colors("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp status_badge_colors(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp format_time(timestamp) do
    timestamp
    |> DateTime.from_naive!("Etc/UTC")
    |> Calendar.strftime("%H:%M:%S")
  end
end
```

---

## JavaScript Hooks

### Network Topology Hook

```javascript
// assets/js/hooks/network_topology.js
import * as d3 from 'd3';

export const NetworkTopology = {
  mounted() {
    this.chart = null;
    this.renderChart();
  },

  updated() {
    this.renderChart();
  },

  renderChart() {
    const container = this.el;
    const nodes = JSON.parse(this.el.dataset.nodes);
    const edges = JSON.parse(this.el.dataset.edges);

    // Clear previous
    d3.select(container).selectAll("*").remove();

    const width = container.clientWidth;
    const height = container.clientHeight;

    const svg = d3.select(container)
      .append("svg")
      .attr("width", width)
      .attr("height", height);

    // Force simulation
    const simulation = d3.forceSimulation(nodes)
      .force("link", d3.forceLink(edges).id(d => d.id).distance(80))
      .force("charge", d3.forceManyBody().strength(-200))
      .force("center", d3.forceCenter(width / 2, height / 2));

    // Draw edges
    const link = svg.append("g")
      .selectAll("line")
      .data(edges)
      .join("line")
      .attr("stroke", "#999")
      .attr("stroke-opacity", 0.6)
      .attr("stroke-width", d => Math.sqrt(d.strength * 3));

    // Draw nodes
    const node = svg.append("g")
      .selectAll("circle")
      .data(nodes)
      .join("circle")
      .attr("r", d => this.nodeSize(d))
      .attr("fill", d => this.nodeColor(d))
      .call(this.drag(simulation));

    // Add labels
    const label = svg.append("g")
      .selectAll("text")
      .data(nodes)
      .join("text")
      .text(d => d.name || d.id)
      .attr("font-size", "10px")
      .attr("fill", "#666");

    // Tick function
    simulation.on("tick", () => {
      link
        .attr("x1", d => d.source.x)
        .attr("y1", d => d.source.y)
        .attr("x2", d => d.target.x)
        .attr("y2", d => d.target.y);

      node
        .attr("cx", d => d.x)
        .attr("cy", d => d.y);

      label
        .attr("x", d => d.x + 10)
        .attr("y", d => d.y + 4);
    });
  },

  nodeSize(d) {
    switch(d.type) {
      case "coordinator": return 12;
      case "domain": return 10;
      case "pattern": return 6;
      default: return 8;
    }
  },

  nodeColor(d) {
    if (d.health >= 0.9) return "#10B981";
    if (d.health >= 0.7) return "#F59E0B";
    if (d.health) return "#EF4444";
    return "#6B7280";
  },

  drag(simulation) {
    return d3.drag()
      .on("start", (event, d) => {
        if (!event.active) simulation.alphaTarget(0.3).restart();
        d.fx = d.x;
        d.fy = d.y;
      })
      .on("drag", (event, d) => {
        d.fx = event.x;
        d.fy = event.y;
      })
      .on("end", (event, d) => {
        if (!event.active) simulation.alphaTarget(0);
        d.fx = null;
        d.fy = null;
      });
  }
};
```

### Health Timeline Hook

```javascript
// assets/js/hooks/health_timeline.js
import Chart from 'chart.js/auto';

export const HealthTimeline = {
  mounted() {
    this.chart = null;
    this.renderChart();
  },

  updated() {
    this.renderChart();
  },

  renderChart() {
    const ctx = this.el.getContext ? this.el : this.el.querySelector('canvas') || this.createCanvas();
    const metrics = JSON.parse(this.el.dataset.metrics);

    if (this.chart) {
      this.chart.destroy();
    }

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: metrics.map(m => m.time),
        datasets: [
          {
            label: 'Overall Health',
            data: metrics.map(m => m.overall * 100),
            borderColor: '#10B981',
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            fill: true,
            tension: 0.4
          },
          {
            label: 'Propagation Success',
            data: metrics.map(m => m.propagation_rate * 100),
            borderColor: '#3B82F6',
            backgroundColor: 'transparent',
            tension: 0.4
          },
          {
            label: 'Emergence Activity',
            data: metrics.map(m => m.emergence_level * 100),
            borderColor: '#8B5CF6',
            backgroundColor: 'transparent',
            tension: 0.4
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom'
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            max: 100,
            ticks: {
              callback: value => value + '%'
            }
          }
        }
      }
    });
  },

  createCanvas() {
    const canvas = document.createElement('canvas');
    this.el.appendChild(canvas);
    return canvas;
  }
};
```

---

## Dashboard Metrics API

```elixir
defmodule Prismatic.Mycelial.DashboardMetrics do
  @moduledoc """
  Provides metrics data for the mycelial health dashboard.
  """

  alias Prismatic.Mycelial.NetworkHealthMonitor
  alias Prismatic.Mycelial.PatternRegistry
  alias Prismatic.Mycelial.EmergenceDetector

  @doc """
  Returns aggregated dashboard data for rendering.
  """
  def get_dashboard_data(opts \\ []) do
    %{
      health: get_health_metrics(opts),
      topology: get_topology_data(opts),
      domains: get_domain_metrics(opts),
      emergence: get_emergence_data(opts),
      propagation: get_propagation_stats(opts)
    }
  end

  defp get_health_metrics(opts) do
    {:ok, health} = NetworkHealthMonitor.get_health(detailed: true)

    %{
      overall: health.overall_score,
      overall_trend: calculate_trend(health.history, :overall),
      active_nodes: health.active_nodes,
      pattern_count: health.pattern_count,
      propagation_rate: health.propagation_success_rate,
      propagation_trend: calculate_trend(health.history, :propagation)
    }
  end

  defp get_topology_data(_opts) do
    {:ok, topology} = NetworkHealthMonitor.get_topology()

    %{
      nodes: Enum.map(topology.nodes, &format_node/1),
      edges: Enum.map(topology.edges, &format_edge/1)
    }
  end

  defp get_domain_metrics(_opts) do
    {:ok, domains} = NetworkHealthMonitor.get_domain_status()

    Enum.map(domains, fn domain ->
      %{
        name: domain.name,
        health: domain.health_score,
        pattern_count: domain.pattern_count,
        active_connections: domain.active_connections
      }
    end)
  end

  defp get_emergence_data(opts) do
    limit = Keyword.get(opts, :alert_limit, 10)
    {:ok, alerts} = EmergenceDetector.get_recent_alerts(limit: limit)

    Enum.map(alerts, fn alert ->
      %{
        id: alert.id,
        type: alert.type,
        title: format_emergence_title(alert.type),
        description: alert.description,
        severity: alert.severity,
        confidence: alert.confidence,
        participants: alert.participant_count,
        detected_at: alert.detected_at
      }
    end)
  end

  defp get_propagation_stats(opts) do
    limit = Keyword.get(opts, :propagation_limit, 10)
    {:ok, propagations} = PatternRegistry.get_recent_propagations(limit: limit)

    Enum.map(propagations, fn prop ->
      %{
        pattern_id: prop.pattern_id,
        pattern_name: prop.pattern_name,
        source: prop.source_domain,
        target: prop.target_domain,
        status: prop.status,
        timestamp: prop.completed_at
      }
    end)
  end

  defp calculate_trend(history, metric) when length(history) >= 2 do
    [latest, previous | _] = history
    current = Map.get(latest, metric)
    prev = Map.get(previous, metric)

    if prev > 0 do
      Float.round((current - prev) / prev * 100, 1)
    else
      0.0
    end
  end

  defp calculate_trend(_, _), do: 0.0

  defp format_node(node) do
    %{
      id: node.id,
      name: node.name,
      type: node.type,
      health: node.health_score
    }
  end

  defp format_edge(edge) do
    %{
      source: edge.source_id,
      target: edge.target_id,
      strength: edge.strength
    }
  end

  defp format_emergence_title(:collective_decision_making), do: "Collective Decision Making Detected"
  defp format_emergence_title(:swarm_coordination), do: "Swarm Coordination Observed"
  defp format_emergence_title(:self_organization), do: "Self-Organization Pattern"
  defp format_emergence_title(:phase_transition), do: "Phase Transition Event"
  defp format_emergence_title(type), do: "Emergence: #{type}"
end
```

---

## Usage Example

```elixir
# In router.ex
live "/admin/mycelial/health", MycelialHealthDashboard, :index

# In app.js
import { NetworkTopology } from "./hooks/network_topology"
import { HealthTimeline } from "./hooks/health_timeline"

let Hooks = {
  NetworkTopology,
  HealthTimeline
}

let liveSocket = new LiveSocket("/live", Socket, {
  hooks: Hooks,
  params: {_csrf_token: csrfToken}
})
```

---

**Fragment Version**: 1.0.0
**Compatibility**: Phoenix LiveView 0.20+, Flowbite 2.0+, Chart.js 4.0+
**Last Updated**: 2025-11-27

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

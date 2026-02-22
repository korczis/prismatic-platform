+++
title = "Real-Time Dashboard Development Prompt"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "development"
prompt_type = "system"
tags = ["investigation", "elixir", "osint"]
source = ".claude/prompts"
source_file = ".claude/prompts/real-time-dashboard-development.md"
provider = "any"
variables = ["company_name", "compliance_standard", "czech_entity_ico", "include_tests", "ip_address", "language", "module_name", "namespace", "person_name", "risk_threshold"]
complexity = "advanced"
stability = "stable"
token_estimate = 3040
use_cases = ["Code generation", "Development scaffolding", "Compliance verification", "Data visualization", "Elixir module generation"]
related_prompts = ["development-workflow", "storage-adapter-development", "osint-intelligence-development", "prismatic-storage-analysis", "reactor-prompt"]
output_type = "object"
output_properties = {"code": "string", "documentation": "string", "dependencies": "array", "tests": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Context

You are developing real-time dashboards for the Prismatic Storage platform using Phoenix LiveView,
Chart.js, and Flowbite design system. This platform features sophisticated business intelligence
patterns with streaming analytics and comprehensive system monitoring.

## Technical Architecture

### Stack Components

- **Phoenix LiveView**: Real-time server-rendered UI with WebSocket communication
- **Chart.js 4.4.0**: Advanced charting with real-time data streaming
- **Flowbite 2.5.1**: Professional design system with TailwindCSS
- **JavaScript Hooks**: Custom integration between LiveView and Chart.js
- **Telemetry System**: Comprehensive metrics collection and streaming

### Real-Time Data Flow

```
Telemetry Events → ETS Storage → LiveView → PubSub → JavaScript Hooks → Chart.js
```

## Development Guidelines

### 1. LiveView Dashboard Patterns

#### Mount Pattern with Async Data

```elixir
def mount(_params, _session, socket) do
  # Subscribe to real-time metrics
  PubSub.subscribe(PrismaticStorage.PubSub, "analytics:metrics")
  PubSub.subscribe(PrismaticStorage.PubSub, "system:health")

  socket =
    socket
    |> assign(:page_title, "Analytics Dashboard")
    |> assign(:metrics, %{})
    |> assign_async(:historical_data, fn ->
      {:ok, load_historical_metrics(days: 7)}
    end)

  {:ok, socket}
end
```

#### Real-Time Event Handling

```elixir
def handle_info({:metrics_update, %{type: :operations, data: data}}, socket) do
  # Push real-time data to Chart.js
  {:noreply, push_event(socket, "update-operations-chart", data)}
end

def handle_info({:health_update, %{cpu: cpu, memory: memory}}, socket) do
  # Update system health metrics
  health_data = %{cpu: cpu, memory: memory, timestamp: System.system_time(:millisecond)}
  {:noreply, push_event(socket, "update-health-metrics", health_data)}
end
```

### 2. Chart.js Integration Patterns

#### JavaScript Hook Implementation

```javascript
export const ChartIntegration = {
  mounted() {
    this.initializeChart();
    this.setupRealTimeUpdates();
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Operations/sec',
          data: [],
          borderColor: 'rgb(79, 70, 229)',
          backgroundColor: 'rgba(79, 70, 229, 0.1)',
          tension: 0.4
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 0 // Disable animation for real-time updates
        },
        scales: {
          x: {
            type: 'time',
            time: {
              unit: 'minute'
            }
          },
          y: {
            beginAtZero: true
          }
        }
      }
    });
  },

  setupRealTimeUpdates() {
    this.handleEvent("update-operations-chart", (data) => {
      this.updateChart(data);
    });
  },

  updateChart(data) {
    const chart = this.chart;
    const now = new Date();

    // Add new data point
    chart.data.labels.push(now);
    chart.data.datasets[0].data.push(data.value);

    // Keep only last 50 points for performance
    if (chart.data.labels.length > 50) {
      chart.data.labels.shift();
      chart.data.datasets[0].data.shift();
    }

    chart.update('none'); // No animation for real-time
  }
};
```

### 3. Flowbite UI Integration

#### Dashboard Card Component

```elixir
def dashboard_card(assigns) do
  ~H"""
  <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
    <div class="p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          <%= @title %>
        </h3>
        <.icon name="hero-chart-bar" class="w-5 h-5 text-gray-500 dark:text-gray-400" />
      </div>

      <div class="relative h-64">
        <canvas
          id={"chart-#{@chart_id}"}
          phx-hook="ChartIntegration"
          phx-value-type={@chart_type}
          class="w-full h-full">
        </canvas>
      </div>

      <div class="mt-4 grid grid-cols-2 gap-4">
        <div class="text-center">
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            <%= @current_value %>
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">Current</p>
        </div>
        <div class="text-center">
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            <%= @average_value %>
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">Average</p>
        </div>
      </div>
    </div>
  </div>
  """
end
```

#### Responsive Grid Layout

```elixir
def dashboard_layout(assigns) do
  ~H"""
  <div class="p-4 sm:p-6 lg:p-8">
    <!-- Main Dashboard Grid -->
    <div class="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6 mb-8">
      <!-- System Health Card -->
      <.dashboard_card
        title="System Health"
        chart_id="system-health"
        chart_type="doughnut"
        current_value={@system_health.cpu}
        average_value={@system_health.memory} />

      <!-- Operations Analytics -->
      <.dashboard_card
        title="Operations/sec"
        chart_id="operations"
        chart_type="line"
        current_value={@metrics.current_ops}
        average_value={@metrics.avg_ops} />

      <!-- Latency Metrics -->
      <.dashboard_card
        title="Response Latency"
        chart_id="latency"
        chart_type="line"
        current_value={"#{@metrics.current_latency}ms"}
        average_value={"#{@metrics.avg_latency}ms"} />
    </div>

    <!-- Full-width Analytics -->
    <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6">
          Historical Analytics
        </h3>
        <div class="h-96">
          <canvas
            id="historical-chart"
            phx-hook="HistoricalChart"
            class="w-full h-full">
          </canvas>
        </div>
      </div>
    </div>
  </div>
  """
end
```

### 4. Telemetry Integration

#### Metrics Collection

```elixir
defmodule PrismaticStorage.MetricsCollector do
  @moduledoc """
  Collects and streams real-time metrics for dashboard display.
  """

  def start_collection do
    # Attach telemetry handlers
    :telemetry.attach_many(
      "dashboard-metrics",
      [
        [:prismatic_storage, :operation, :stop],
        [:phoenix, :router, :dispatch, :stop],
        [:vm, :memory],
        [:vm, :system_counts]
      ],
      &handle_metrics/4,
      %{}
    )
  end

  defp handle_metrics([:prismatic_storage, :operation, :stop], measurements, metadata, _config) do
    # Collect operation metrics
    operation_data = %{
      adapter: metadata.adapter,
      operation: metadata.operation,
      duration: measurements.duration,
      timestamp: System.system_time(:millisecond)
    }

    # Store in ETS for fast access
    Analytics.record_operation(operation_data)

    # Broadcast to dashboard
    PubSub.broadcast(
      PrismaticStorage.PubSub,
      "analytics:metrics",
      {:metrics_update, %{type: :operations, data: operation_data}}
    )
  end
end
```

### 5. Performance Optimization

#### Efficient Data Management

```elixir
defmodule DashboardOptimization do
  @doc """
  Optimizes real-time data for dashboard performance.
  """

  def optimize_chart_data(data_points) when length(data_points) > 100 do
    # Downsample for performance while maintaining trends
    data_points
    |> Enum.chunk_every(2)
    |> Enum.map(&average_data_points/1)
  end

  def optimize_chart_data(data_points), do: data_points

  defp average_data_points([point]), do: point
  defp average_data_points([point1, point2]) do
    %{
      timestamp: point2.timestamp,
      value: (point1.value + point2.value) / 2
    }
  end
end
```

#### Memory Management

```javascript
// Efficient chart updates with memory management
updateChart(data) {
  const chart = this.chart;
  const maxDataPoints = 50;

  // Add new data
  chart.data.labels.push(new Date(data.timestamp));
  chart.data.datasets[0].data.push(data.value);

  // Remove old data to prevent memory leaks
  while (chart.data.labels.length > maxDataPoints) {
    chart.data.labels.shift();
    chart.data.datasets[0].data.shift();
  }

  // Update without animation for performance
  chart.update('none');
}
```

## Business Intelligence Patterns

### 1. KPI Dashboard

- **Operations per second** with trend analysis
- **System health metrics** (CPU, Memory, Storage)
- **Adapter performance** comparison charts
- **Error rates** and incident tracking

### 2. Analytics Workflows

- **Historical data analysis** with date range selection
- **Comparative analytics** across different adapters
- **Performance trending** with predictive insights
- **Alert thresholds** with automated notifications

### 3. OSINT Integration

- **Intelligence gathering** activity monitoring
- **Source correlation** visualization
- **Investigation tracking** with timeline views
- **Threat level** indicators and alerts

## Testing Strategies

### LiveView Testing

```elixir
test "dashboard displays real-time metrics", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/dashboard")

  # Test initial load
  assert has_element?(view, "#chart-operations")
  assert has_element?(view, "#chart-system-health")

  # Test real-time updates
  metrics_data = %{type: :operations, value: 150, timestamp: System.system_time(:millisecond)}
  send(view.pid, {:metrics_update, metrics_data})

  # Verify chart update event
  assert_push_event(view, "update-operations-chart", ^metrics_data)
end
```

### Chart Integration Testing

```javascript
// Test chart updates in browser environment
describe('Chart Integration', () => {
  test('updates chart with new data', () => {
    const hook = new ChartIntegration();
    hook.el = document.createElement('canvas');
    hook.mounted();

    const testData = { value: 100, timestamp: Date.now() };
    hook.handleEvent('update-operations-chart', testData);

    expect(hook.chart.data.datasets[0].data).toContain(100);
  });
});
```

## Success Criteria

### Performance Benchmarks

- [ ] Chart updates complete within 16ms (60 FPS)
- [ ] Memory usage stable under continuous updates
- [ ] WebSocket latency under 100ms
- [ ] Dashboard load time under 2 seconds

### User Experience

- [ ] Responsive design on all screen sizes
- [ ] Smooth real-time animations
- [ ] Intuitive navigation and interactions
- [ ] Accessibility compliance (WCAG 2.1 AA)

### Technical Quality

- [ ] Comprehensive test coverage (>90%)
- [ ] Error handling for all failure scenarios
- [ ] Performance optimization for large datasets
- [ ] Consistent Flowbite design patterns

## Common Patterns to Follow

### ✅ Best Practices

- Use `assign_async` for heavy data loading
- Implement proper error boundaries in LiveView
- Optimize chart data for performance
- Follow Flowbite design system consistently
- Use semantic HTML and proper ARIA labels

### ❌ Anti-Patterns to Avoid

- Don't block LiveView mount with heavy operations
- Don't forget to unsubscribe from PubSub topics
- Don't animate charts during real-time updates
- Don't ignore mobile responsiveness
- Don't hardcode design tokens outside Flowbite system

This prompt provides comprehensive guidance for developing world-class real-time dashboards that
combine the power of Phoenix LiveView, Chart.js, and Flowbite design system while maintaining
excellent performance and user experience.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

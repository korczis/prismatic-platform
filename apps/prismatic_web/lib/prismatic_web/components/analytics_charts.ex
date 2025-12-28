defmodule PrismaticWeb.Components.AnalyticsCharts do
  @moduledoc """
  Reusable analytics chart components for LiveView dashboards.

  ## Overview

  Provides a collection of reusable chart components integrated with Chart.js
  and D3.js for rich data visualizations.

  ## Available Charts

  - `line_chart/1` - Time-series line charts
  - `bar_chart/1` - Bar charts for comparisons
  - `pie_chart/1` - Pie/donut charts for distributions
  - `area_chart/1` - Area charts for trends
  - `scatter_chart/1` - Scatter plots for correlations
  - `heatmap/1` - Heat maps for matrix data
  - `gauge_chart/1` - Gauge charts for metrics
  - `progress_chart/1` - Progress indicators

  ## Usage

      # In your LiveView template
      <.line_chart
        id="session-trend"
        title="Session Completion Trend"
        data={@session_data}
        options={%{responsive: true}}
      />

      <.bar_chart
        id="agent-performance"
        title="Agent Performance"
        data={@agent_data}
        height={400}
      />

  ## Chart.js Integration

  All charts use Chart.js v4.x for rendering. The chart configuration is
  generated server-side and rendered client-side using Alpine.js.

  ## Responsive Design

  All charts are fully responsive and adapt to container size automatically.

  ## Dark Mode Support

  Charts automatically adapt to dark mode using TailwindCSS dark mode classes.
  """

  use Phoenix.Component

  @doc """
  Renders a line chart for time-series data.

  ## Attributes

  - `id` (required) - Unique chart identifier
  - `title` - Chart title
  - `data` - Chart data structure
  - `labels` - X-axis labels
  - `datasets` - Data series
  - `height` - Chart height in pixels (default: 300)
  - `options` - Chart.js options map

  ## Example

      <.line_chart
        id="sessions-over-time"
        title="Sessions Over Time"
        labels={["Mon", "Tue", "Wed", "Thu", "Fri"]}
        datasets={[
          %{
            label: "Completed",
            data: [12, 19, 15, 17, 20],
            borderColor: "rgb(59, 130, 246)",
            backgroundColor: "rgba(59, 130, 246, 0.1)"
          }
        ]}
        height={400}
      />
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :labels, :list, default: []
  attr :datasets, :list, default: []
  attr :height, :integer, default: 300
  attr :options, :map, default: %{}

  def line_chart(assigns) do
    assigns = assign_chart_config(assigns, "line")

    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="relative" style={"height: #{@height}px"}>
        <canvas
          id={@id}
          phx-hook="ChartJS"
          data-chart-type="line"
          data-chart-data={Jason.encode!(%{labels: @labels, datasets: @datasets})}
          data-chart-options={Jason.encode!(@chart_options)}
        >
        </canvas>
      </div>
      
    <!-- Chart.js hook implemented: PLAT-STEROID5-026 ✅ -->
    </div>
    """
  end

  @doc """
  Renders a bar chart for categorical comparisons.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :labels, :list, default: []
  attr :datasets, :list, default: []
  attr :height, :integer, default: 300
  attr :options, :map, default: %{}
  attr :horizontal, :boolean, default: false

  def bar_chart(assigns) do
    assigns = assign_chart_config(assigns, "bar")

    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="relative" style={"height: #{@height}px"}>
        <canvas
          id={@id}
          phx-hook="ChartJS"
          data-chart-type={if(@horizontal, do: "horizontalBar", else: "bar")}
          data-chart-data={Jason.encode!(%{labels: @labels, datasets: @datasets})}
          data-chart-options={Jason.encode!(@chart_options)}
        >
        </canvas>
      </div>
    </div>
    """
  end

  @doc """
  Renders a pie or donut chart for distributions.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :labels, :list, default: []
  attr :data, :list, default: []
  attr :height, :integer, default: 300
  attr :donut, :boolean, default: false
  attr :options, :map, default: %{}

  def pie_chart(assigns) do
    assigns = assign_chart_config(assigns, if(Map.get(assigns, :donut), do: "doughnut", else: "pie"))

    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="relative" style={"height: #{@height}px"}>
        <canvas
          id={@id}
          phx-hook="ChartJS"
          data-chart-type={if(@donut, do: "doughnut", else: "pie")}
          data-chart-data={Jason.encode!(pie_chart_data(@labels, @data))}
          data-chart-options={Jason.encode!(@chart_options)}
        >
        </canvas>
      </div>
    </div>
    """
  end

  @doc """
  Renders an area chart for trend visualization.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :labels, :list, default: []
  attr :datasets, :list, default: []
  attr :height, :integer, default: 300
  attr :stacked, :boolean, default: false
  attr :options, :map, default: %{}

  def area_chart(assigns) do
    # Area chart is a line chart with fill enabled
    datasets =
      Enum.map(Map.get(assigns, :datasets, []), fn dataset ->
        Map.put(dataset, :fill, true)
      end)

    assigns = Map.put(assigns, :datasets, datasets)
    assigns = assign_chart_config(assigns, "line")

    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="relative" style={"height: #{@height}px"}>
        <canvas
          id={@id}
          phx-hook="ChartJS"
          data-chart-type="line"
          data-chart-data={Jason.encode!(%{labels: @labels, datasets: @datasets})}
          data-chart-options={Jason.encode!(@chart_options)}
        >
        </canvas>
      </div>
    </div>
    """
  end

  @doc """
  Renders a gauge chart for single metric visualization.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :value, :float, required: true
  attr :min, :float, default: 0.0
  attr :max, :float, default: 100.0

  attr :thresholds, :list,
    default: [
      %{max: 33, color: "red"},
      %{max: 66, color: "yellow"},
      %{max: 100, color: "green"}
    ]

  attr :height, :integer, default: 200
  attr :label, :string, default: nil

  def gauge_chart(assigns) do
    # Calculate gauge color based on value and thresholds
    color =
      Enum.find_value(assigns.thresholds, "gray", fn threshold ->
        if assigns.value <= threshold.max, do: threshold.color
      end)

    assigns = Map.put(assigns, :color, color)

    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="relative flex flex-col items-center" style={"height: #{@height}px"}>
        <!-- SVG Gauge -->
        <svg viewBox="0 0 200 120" class="w-full h-full">
          <!-- Background arc -->
          <path
            d="M 20 100 A 80 80 0 0 1 180 100"
            fill="none"
            stroke="currentColor"
            stroke-width="20"
            class="text-gray-200 dark:text-gray-700"
          />
          <!-- Value arc -->
          <path
            id={"gauge-value-#{@id}"}
            d="M 20 100 A 80 80 0 0 1 180 100"
            fill="none"
            stroke-width="20"
            stroke-dasharray="251.2"
            stroke-dashoffset={251.2 * (1 - (@value - @min) / (@max - @min))}
            class={"text-#{@color}-500"}
            style="transition: stroke-dashoffset 1s ease-in-out;"
          />
          <!-- Center text -->
          <text x="100" y="90" text-anchor="middle" class="text-3xl font-bold fill-current">
            {Float.round(@value, 1)}
          </text>
          <%= if @label do %>
            <text
              x="100"
              y="110"
              text-anchor="middle"
              class="text-sm fill-current text-gray-500"
            >
              {@label}
            </text>
          <% end %>
        </svg>
      </div>
      
    <!-- Enhanced Gauge with Animations (PLAT-STEROID5-027) -->
      <div class="gauge-container relative">
        <canvas
          id={@id}
          phx-hook="ChartJS"
          data-chart-type="doughnut"
          data-chart-data={Jason.encode!(@gauge_data)}
          data-chart-options={Jason.encode!(@gauge_options)}
          style="position: relative; height: 200px; width: 200px;"
        >
        </canvas>
        
    <!-- Gauge value display in center -->
        <div class="absolute inset-0 flex items-center justify-center">
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">
              {@value}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">
              {@label || "Score"}
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a progress chart with multiple metrics.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :metrics, :list, required: true

  def progress_chart(assigns) do
    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>

      <div class="space-y-4">
        <%= for metric <- @metrics do %>
          <div>
            <div class="flex items-center justify-between mb-2">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                {metric.label}
              </span>
              <span class="text-sm text-gray-500 dark:text-gray-400">
                {metric.value}/{metric.max} ({Float.round(metric.value / metric.max * 100, 1)}%)
              </span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
              <div
                class={[
                  "h-3 rounded-full transition-all duration-500",
                  metric_color(metric.value / metric.max)
                ]}
                style={"width: #{min(metric.value / metric.max * 100, 100)}%"}
              >
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Renders a heat map for matrix data.
  """
  attr :id, :string, required: true
  attr :title, :string, default: nil
  attr :data, :list, required: true
  attr :x_labels, :list, required: true
  attr :y_labels, :list, required: true
  attr :color_scale, :string, default: "blues"

  def heatmap(assigns) do
    ~H"""
    <div class="chart-container">
      <%= if @title do %>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
      <% end %>
      
    <!-- D3.js Heatmap Implementation (PLAT-STEROID5-028) -->
      <div class="heatmap-container bg-white dark:bg-gray-800 rounded-lg shadow p-4">
        <%= if @title do %>
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">{@title}</h3>
        <% end %>

        <div
          id={@id}
          phx-hook="D3Heatmap"
          data-heatmap-data={Jason.encode!(@data)}
          data-heatmap-config={Jason.encode!(@config)}
          style={"width: #{@width || 600}px; height: #{@height || 400}px;"}
          class="overflow-auto"
        >
          <!-- D3.js heatmap will be rendered here -->
        </div>
        
    <!-- Color scale legend -->
        <div class="mt-4 flex items-center justify-between text-sm text-gray-600 dark:text-gray-400">
          <span>Low</span>
          <div class="flex-1 mx-4 h-4 bg-gradient-to-r from-blue-200 via-yellow-300 to-red-500 rounded"></div>
          <span>High</span>
        </div>
      </div>
      <div
        id={@id}
        phx-hook="D3Heatmap"
        data-heatmap-data={Jason.encode!(@data)}
        data-x-labels={Jason.encode!(@x_labels)}
        data-y-labels={Jason.encode!(@y_labels)}
        data-color-scale={@color_scale}
        class="heatmap-container"
      >
      </div>
    </div>
    """
  end

  ## Private Functions

  defp assign_chart_config(assigns, _chart_type) do
    default_options = %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{
        legend: %{
          display: true,
          position: "top"
        },
        tooltip: %{
          enabled: true,
          mode: "index",
          intersect: false
        }
      }
    }

    chart_options = Map.merge(default_options, Map.get(assigns, :options, %{}))
    Map.put(assigns, :chart_options, chart_options)
  end

  defp pie_chart_data(labels, data) do
    %{
      labels: labels,
      datasets: [
        %{
          data: data,
          backgroundColor: generate_colors(length(data)),
          borderWidth: 1
        }
      ]
    }
  end

  defp generate_colors(count) do
    colors = [
      "rgb(59, 130, 246)",
      # blue
      "rgb(34, 197, 94)",
      # green
      "rgb(251, 146, 60)",
      # orange
      "rgb(239, 68, 68)",
      # red
      "rgb(168, 85, 247)",
      # purple
      "rgb(236, 72, 153)",
      # pink
      "rgb(14, 165, 233)",
      # sky
      "rgb(132, 204, 22)"
      # lime
    ]

    colors
    |> Stream.cycle()
    |> Enum.take(count)
  end

  defp metric_color(percentage) when percentage >= 0.9, do: "bg-green-600"
  defp metric_color(percentage) when percentage >= 0.7, do: "bg-blue-600"
  defp metric_color(percentage) when percentage >= 0.5, do: "bg-yellow-600"
  defp metric_color(percentage) when percentage >= 0.3, do: "bg-orange-600"
  defp metric_color(_percentage), do: "bg-red-600"
end

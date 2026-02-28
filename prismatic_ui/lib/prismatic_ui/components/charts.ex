defmodule PrismaticUI.Components.Charts do
  @moduledoc """
  Chart.js wrapper components for Phoenix LiveView with real-time data streaming.

  Features:
  - Real-time data updates via Phoenix LiveView
  - Multiple chart types (line, bar, pie, doughnut, radar)
  - Interactive charts with zoom/pan capabilities
  - Tooltip customization
  - Legend management
  - Export to PNG/SVG
  - Responsive sizing
  - Dark mode support
  - Loading states and error handling

  ## JavaScript Hook Integration

  Requires Chart.js hooks in your application. Add to `assets/js/hooks/`:

      // assets/js/hooks/chart_hook.js
      import Chart from 'chart.js/auto';

      const ChartHook = {
        mounted() {
          this.initChart();
          this.handleEvent("update_chart", ({data, labels}) => {
            this.updateChart(data, labels);
          });
        },

        initChart() {
          const canvas = this.el.querySelector('canvas');
          if (!canvas) return;
          const ctx = canvas.getContext('2d');
          const config = JSON.parse(this.el.dataset.chartConfig);
          this.chart = new Chart(ctx, config);
        },

        updateChart(data, labels) {
          if (!this.chart) return;
          if (labels) this.chart.data.labels = labels;
          if (data) this.chart.data.datasets[0].data = data;
          this.chart.update('active');
        },

        destroyed() {
          if (this.chart) {
            this.chart.destroy();
            this.chart = null;
          }
        }
      };

      export default ChartHook;

  ## Usage

      <.chart_container
        id="operations-chart"
        type="line"
        title="Operations per Second"
        data={@chart_data}
        labels={@chart_labels}
        height="h-96"
        realtime
      />

      <.line_chart
        id="metrics-chart"
        data={@metrics}
        datasets={[
          %{label: "CPU", data: @cpu_data, color: "#4F46E5"},
          %{label: "Memory", data: @memory_data, color: "#06B6D4"}
        ]}
      />

      <.pie_chart
        id="status-chart"
        data={@status_data}
        labels={["Active", "Inactive", "Pending"]}
        colors={["#10B981", "#EF4444", "#F59E0B"]}
      />
  """

  use Phoenix.Component

  @doc """
  Renders a flexible Chart.js container with Flowbite styling.

  ## Attributes

  - `id` (string, required) - Unique chart identifier
  - `type` (string, required) - Chart type: "line", "bar", "pie", "doughnut", "radar"
  - `title` (string, optional) - Chart title
  - `data` (list, required) - Chart data values
  - `labels` (list, optional) - Chart labels
  - `datasets` (list, optional) - Multiple datasets for comparison
  - `colors` (list, optional) - Custom colors for chart
  - `height` (string, default: "h-64") - Chart height class
  - `show_legend` (boolean, default: true) - Show chart legend
  - `show_grid` (boolean, default: true) - Show grid lines
  - `loading` (boolean, default: false) - Show loading state
  - `realtime` (boolean, default: false) - Enable real-time updates
  - `options` (map, default: %{}) - Additional Chart.js options
  - `class` (string, default: "") - Additional CSS classes

  ## Slots

  - `header` - Optional header content above chart
  - `footer` - Optional footer content below chart
  """
  attr :id, :string, required: true
  attr :type, :string, required: true
  attr :title, :string, default: nil
  attr :data, :list, required: true
  attr :labels, :list, default: []
  attr :datasets, :list, default: []
  attr :colors, :list, default: nil
  attr :height, :string, default: "h-64"
  attr :show_legend, :boolean, default: true
  attr :show_grid, :boolean, default: true
  attr :loading, :boolean, default: false
  attr :realtime, :boolean, default: false
  attr :options, :map, default: %{}
  attr :class, :string, default: ""

  slot :header, doc: "Optional header content"
  slot :footer, doc: "Optional footer content"

  def chart_container(assigns) do
    assigns = assign_chart_defaults(assigns)

    ~H"""
    <div class={["bg-gray-950 border border-white/5 rounded-lg shadow-lg", @class]}>
      <!-- Header -->
      <div :if={@title || @header != []} class="flex items-center justify-between p-6 border-b border-white/5">
        <div>
          <h3 :if={@title} class="text-lg font-semibold text-white">
            {@title}
          </h3>
          <%= if @header != [] do %>
            {render_slot(@header)}
          <% end %>
        </div>

        <!-- Chart Controls -->
        <div class="flex items-center space-x-2">
          <button
            :if={@realtime}
            type="button"
            phx-click="toggle_realtime"
            phx-value-id={@id}
            class="p-2 text-gray-400 hover:text-white rounded-lg hover:bg-white/10 transition-colors"
            title="Toggle real-time updates"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M14.828 14.828a4 4 0 01-5.656 0M9 10h1m4 0h1m-6 4h.01M19 10a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
          </button>

          <button
            type="button"
            phx-click="export_chart"
            phx-value-id={@id}
            class="p-2 text-gray-400 hover:text-white rounded-lg hover:bg-white/10 transition-colors"
            title="Export chart"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4" />
            </svg>
          </button>

          <button
            type="button"
            phx-click="refresh_chart"
            phx-value-id={@id}
            class="p-2 text-gray-400 hover:text-white rounded-lg hover:bg-white/10 transition-colors"
            title="Refresh chart"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15" />
            </svg>
          </button>
        </div>
      </div>

      <!-- Chart Canvas -->
      <div class="p-6">
        <%= if @loading do %>
          <div class={["flex items-center justify-center bg-gray-900 rounded-lg animate-pulse", @height]}>
            <div class="text-center">
              <svg class="animate-spin h-12 w-12 mx-auto text-blue-500" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
              </svg>
              <p class="mt-2 text-sm text-gray-400">Loading chart...</p>
            </div>
          </div>
        <% else %>
          <div
            id={"#{@id}-wrapper"}
            class={@height}
            phx-hook="Chart"
            data-chart-config={encode_chart_config(@type, @data, @labels, @datasets, @colors, @show_legend, @show_grid, @options)}
          >
            <canvas id={@id} class="w-full h-full"></canvas>
          </div>
        <% end %>
      </div>

      <!-- Footer/Legend -->
      <div :if={@footer != [] && !@loading} class="px-6 pb-6">
        {render_slot(@footer)}
      </div>
    </div>
    """
  end

  @doc """
  Renders a line chart optimized for time-series data.

  ## Attributes

  - `id` (string, required) - Unique chart identifier
  - `data` (list, required) - Y-axis data points
  - `labels` (list, optional) - X-axis labels (timestamps)
  - `datasets` (list, optional) - Multiple data series
  - `title` (string, optional) - Chart title
  - `realtime` (boolean, default: false) - Enable real-time streaming
  """
  attr :id, :string, required: true
  attr :data, :list, required: true
  attr :labels, :list, default: []
  attr :datasets, :list, default: []
  attr :title, :string, default: nil
  attr :realtime, :boolean, default: false
  attr :class, :string, default: ""

  def line_chart(assigns) do
    assigns = assign(assigns, :type, "line")
    ~H"""
    <.chart_container {assigns} />
    """
  end

  @doc """
  Renders a bar chart for categorical data comparison.

  ## Attributes

  - `id` (string, required) - Unique chart identifier
  - `data` (list, required) - Data values
  - `labels` (list, required) - Category labels
  - `horizontal` (boolean, default: false) - Horizontal bar orientation
  """
  attr :id, :string, required: true
  attr :data, :list, required: true
  attr :labels, :list, required: true
  attr :horizontal, :boolean, default: false
  attr :title, :string, default: nil
  attr :class, :string, default: ""

  def bar_chart(assigns) do
    type = if assigns.horizontal, do: "horizontalBar", else: "bar"
    assigns = assign(assigns, :type, type)
    ~H"""
    <.chart_container {assigns} />
    """
  end

  @doc """
  Renders a pie chart for proportion visualization.

  ## Attributes

  - `id` (string, required) - Unique chart identifier
  - `data` (list, required) - Data values
  - `labels` (list, required) - Segment labels
  - `colors` (list, optional) - Custom segment colors
  - `doughnut` (boolean, default: false) - Render as doughnut chart
  """
  attr :id, :string, required: true
  attr :data, :list, required: true
  attr :labels, :list, required: true
  attr :colors, :list, default: nil
  attr :doughnut, :boolean, default: false
  attr :title, :string, default: nil
  attr :class, :string, default: ""

  def pie_chart(assigns) do
    type = if assigns.doughnut, do: "doughnut", else: "pie"
    assigns = assign(assigns, :type, type)
    ~H"""
    <.chart_container {assigns} />
    """
  end

  # Private helper functions

  defp assign_chart_defaults(assigns) do
    datasets =
      if assigns.datasets == [] && assigns.data != [] do
        [
          %{
            label: assigns.title || "Data",
            data: assigns.data,
            borderColor: default_color(assigns.type, 0),
            backgroundColor: default_background_color(assigns.type, 0),
            tension: if(assigns.type == "line", do: 0.4, else: 0),
            fill: assigns.type == "line" && length(assigns.data) > 10
          }
        ]
      else
        assigns.datasets
      end

    assign(assigns, :datasets, datasets)
  end

  defp encode_chart_config(type, _data, labels, datasets, colors, show_legend, show_grid, custom_options) do
    config = %{
      type: type,
      data: %{
        labels: labels,
        datasets: build_datasets(datasets, colors, type)
      },
      options: build_chart_options(type, show_legend, show_grid, custom_options)
    }

    Jason.encode!(config)
  end

  defp build_datasets(datasets, colors, type) do
    datasets
    |> Enum.with_index()
    |> Enum.map(fn {dataset, index} ->
      color = get_dataset_color(colors, index)
      bg_color = get_background_color(color, type)

      dataset
      |> Map.put(:borderColor, color)
      |> Map.put(:backgroundColor, bg_color)
      |> maybe_add_line_options(type)
    end)
  end

  defp maybe_add_line_options(dataset, "line") do
    dataset
    |> Map.put_new(:tension, 0.4)
    |> Map.put_new(:fill, false)
    |> Map.put_new(:pointRadius, 3)
    |> Map.put_new(:pointHoverRadius, 5)
  end
  defp maybe_add_line_options(dataset, _type), do: dataset

  defp build_chart_options(type, show_legend, show_grid, custom_options) do
    base_options = %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{
        legend: %{
          display: show_legend,
          position: "bottom",
          labels: %{
            usePointStyle: true,
            padding: 15,
            color: "#D1D5DB",
            font: %{size: 12}
          }
        },
        tooltip: %{
          mode: "index",
          intersect: false,
          backgroundColor: "rgba(17, 24, 39, 0.9)",
          titleColor: "#F9FAFB",
          bodyColor: "#F9FAFB",
          borderColor: "#4F46E5",
          borderWidth: 1,
          padding: 12,
          displayColors: true
        }
      },
      scales: build_chart_scales(type, show_grid),
      interaction: %{
        mode: "nearest",
        axis: "x",
        intersect: false
      },
      animation: %{
        duration: 1000,
        easing: "easeInOutQuart"
      }
    }

    Map.merge(base_options, custom_options)
  end

  defp build_chart_scales(type, show_grid) when type in ["line", "bar"] do
    %{
      x: %{
        grid: %{
          display: show_grid,
          color: "rgba(255, 255, 255, 0.1)"
        },
        ticks: %{
          color: "#9CA3AF",
          font: %{size: 11}
        }
      },
      y: %{
        grid: %{
          display: show_grid,
          color: "rgba(255, 255, 255, 0.1)"
        },
        ticks: %{
          color: "#9CA3AF",
          font: %{size: 11}
        },
        beginAtZero: true
      }
    }
  end
  defp build_chart_scales(_type, _show_grid), do: %{}

  defp get_dataset_color(nil, index), do: default_color("line", index)
  defp get_dataset_color(colors, index) when is_list(colors) do
    Enum.at(colors, rem(index, length(colors))) || default_color("line", index)
  end

  defp get_background_color(color, type) when type in ["pie", "doughnut"] do
    color
  end
  defp get_background_color(color, _type) do
    # Add transparency for line/bar charts
    add_transparency(color, 0.2)
  end

  defp add_transparency("#" <> hex, alpha) when byte_size(hex) == 6 do
    r = hex |> String.slice(0, 2) |> String.to_integer(16)
    g = hex |> String.slice(2, 2) |> String.to_integer(16)
    b = hex |> String.slice(4, 2) |> String.to_integer(16)
    "rgba(#{r}, #{g}, #{b}, #{alpha})"
  end
  defp add_transparency(color, _alpha), do: color

  defp default_color(_type, index) do
    colors = [
      "#4F46E5", "#06B6D4", "#10B981", "#F59E0B",
      "#EF4444", "#8B5CF6", "#EC4899", "#14B8A6"
    ]
    Enum.at(colors, rem(index, length(colors)))
  end

  defp default_background_color(type, index) do
    color = default_color(type, index)
    if type in ["pie", "doughnut"] do
      color
    else
      add_transparency(color, 0.2)
    end
  end
end
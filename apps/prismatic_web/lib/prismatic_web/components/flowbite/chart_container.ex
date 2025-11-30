defmodule PrismaticWeb.Components.Flowbite.ChartContainer do
  @moduledoc """
  Chart.js wrapper component for Phoenix LiveView with Flowbite styling.

  Features:
  - Real-time data streaming via Phoenix LiveView
  - Multiple chart types (line, bar, pie, doughnut, radar)
  - Interactive charts with zoom/pan
  - Tooltip customization
  - Legend management
  - Export to PNG/SVG
  - Responsive sizing
  - Dark mode support
  - Loading states

  ## Example Usage

      # Line chart with real-time updates
      <.chart_container
        id="operations-chart"
        type="line"
        title="Operations per Second"
        data={@chart_data}
        labels={@chart_labels}
        options={%{responsive: true, maintainAspectRatio: false}}
      />

      # Bar chart with custom colors
      <.chart_container
        id="latency-chart"
        type="bar"
        title="Latency Distribution"
        data={@latency_data}
        colors={["#4F46E5", "#06B6D4", "#10B981"]}
      />

      # Pie chart with legend
      <.chart_container
        id="adapter-status-chart"
        type="pie"
        title="Adapter Status"
        data={@status_data}
        show_legend={true}
      />

  ## JavaScript Hook Integration

  Requires a Chart.js hook in app.js:

      import Chart from 'chart.js/auto';

      const ChartHook = {
        mounted() {
          this.initChart();
          this.handleEvent("update_chart", ({data, labels}) => {
            this.updateChart(data, labels);
          });
        },

        initChart() {
          const ctx = this.el.querySelector('canvas').getContext('2d');
          const config = JSON.parse(this.el.dataset.chartConfig);
          this.chart = new Chart(ctx, config);
        },

        updateChart(data, labels) {
          if (labels) this.chart.data.labels = labels;
          if (data) this.chart.data.datasets[0].data = data;
          this.chart.update();
        },

        destroyed() {
          if (this.chart) this.chart.destroy();
        }
      };

      export default ChartHook;
  """

  use Phoenix.Component

  @doc """
  Renders a Chart.js container with Flowbite styling.
  """
  attr :id, :string, required: true, doc: "Unique chart identifier"
  attr :type, :string, required: true, doc: "Chart type: line, bar, pie, doughnut, radar"
  attr :title, :string, default: nil, doc: "Chart title"
  attr :data, :list, required: true, doc: "Chart data values"
  attr :labels, :list, default: [], doc: "Chart labels"
  attr :datasets, :list, default: [], doc: "Multiple datasets for comparison"
  attr :colors, :list, default: nil, doc: "Custom colors for chart"
  attr :height, :string, default: "h-64", doc: "Chart height class"
  attr :show_legend, :boolean, default: true, doc: "Show chart legend"
  attr :show_grid, :boolean, default: true, doc: "Show grid lines"
  attr :loading, :boolean, default: false, doc: "Show loading state"
  attr :options, :map, default: %{}, doc: "Additional Chart.js options"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :header, doc: "Optional header content"
  slot :footer, doc: "Optional footer content"

  @spec chart_container(term()) :: term()
  def chart_container(assigns) do
    assigns = assign_defaults(assigns)

    ~H"""
    <div class={"bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 #{@class}"}>
      <!-- Header -->
      <div class="flex items-center justify-between p-6 border-b border-gray-200 dark:border-gray-700">
        <div>
          <h3 :if={@title} class="text-lg font-semibold text-gray-900 dark:text-white">
            {@title}
          </h3>
          <%= if @header != [] do %>
            {render_slot(@header)}
          <% end %>
        </div>
        
    <!-- Chart Controls -->
        <div class="flex items-center space-x-2">
          <!-- Export Button -->
          <button
            type="button"
            phx-click="export_chart"
            phx-value-id={@id}
            class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300 p-2 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700"
            title="Export chart"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
              />
            </svg>
          </button>
          
    <!-- Refresh Button -->
          <button
            type="button"
            phx-click="refresh_chart"
            phx-value-id={@id}
            class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300 p-2 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700"
            title="Refresh chart"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
          </button>
        </div>
      </div>
      
    <!-- Chart Canvas -->
      <div class="p-6">
        <%= if @loading do %>
          <!-- Loading Skeleton -->
          <div class={"#{@height} flex items-center justify-center bg-gray-50 dark:bg-gray-900 rounded-lg animate-pulse"}>
            <div class="text-center">
              <svg
                class="animate-spin h-12 w-12 mx-auto text-indigo-600"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle
                  class="opacity-25"
                  cx="12"
                  cy="12"
                  r="10"
                  stroke="currentColor"
                  stroke-width="4"
                >
                </circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">Loading chart...</p>
            </div>
          </div>
        <% else %>
          <div
            id={"#{@id}-wrapper"}
            class={@height}
            phx-hook="Chart"
            data-chart-config={
              chart_config(
                @type,
                @data,
                @labels,
                @datasets,
                @colors,
                @show_legend,
                @show_grid,
                @options
              )
            }
          >
            <canvas id={@id} class="w-full h-full"></canvas>
          </div>
        <% end %>
      </div>
      
    <!-- Footer/Legend -->
      <div :if={@footer != [] || (@show_legend && !@loading)} class="px-6 pb-6">
        <%= if @footer != [] do %>
          {render_slot(@footer)}
        <% else %>
          <!-- Default Legend -->
          <div class="flex items-center justify-center space-x-6">
            <%= for {dataset, index} <- Enum.with_index(@datasets) do %>
              <div class="flex items-center space-x-2">
                <div
                  class="w-4 h-4 rounded"
                  style={"background-color: #{dataset_color(@colors, index)}"}
                >
                </div>
                <span class="text-sm text-gray-600 dark:text-gray-400">
                  {Map.get(dataset, :label) || "Dataset #{index + 1}"}
                </span>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp assign_defaults(assigns) do
    datasets =
      if Enum.empty?(assigns.datasets) do
        [
          %{
            label: Map.get(assigns, :title) || "Data",
            data: assigns.data,
            borderColor: default_color(assigns.type, 0),
            backgroundColor: default_background_color(assigns.type, 0),
            tension: 0.4
          }
        ]
      else
        assigns.datasets
      end

    assign(assigns, :datasets, datasets)
  end

  defp chart_config(type, _data, labels, datasets, colors, show_legend, show_grid, custom_options) do
    config = %{
      type: type,
      data: %{
        labels: labels,
        datasets:
          datasets
          |> Enum.with_index()
          |> Enum.map(fn {dataset, index} ->
            Map.merge(dataset, %{
              borderColor: dataset_color(colors, index),
              backgroundColor: dataset_background_color(colors, index, type)
            })
          end)
      },
      options:
        Map.merge(
          %{
            responsive: true,
            maintainAspectRatio: false,
            plugins: %{
              legend: %{
                display: show_legend,
                position: "bottom",
                labels: %{
                  usePointStyle: true,
                  padding: 15,
                  font: %{
                    size: 12
                  }
                }
              },
              tooltip: %{
                mode: "index",
                intersect: false,
                backgroundColor: "rgba(0, 0, 0, 0.8)",
                titleColor: "#fff",
                bodyColor: "#fff",
                borderColor: "#4F46E5",
                borderWidth: 1,
                padding: 12,
                displayColors: true,
                callbacks: %{}
              }
            },
            scales: chart_scales(type, show_grid)
          },
          custom_options
        )
    }

    Jason.encode!(config)
  end

  defp chart_scales(type, show_grid) when type in ["line", "bar"] do
    %{
      x: %{
        grid: %{
          display: show_grid,
          color: "rgba(0, 0, 0, 0.05)"
        },
        ticks: %{
          font: %{size: 11},
          color: "#6B7280"
        }
      },
      y: %{
        grid: %{
          display: show_grid,
          color: "rgba(0, 0, 0, 0.05)"
        },
        ticks: %{
          font: %{size: 11},
          color: "#6B7280"
        },
        beginAtZero: true
      }
    }
  end

  defp chart_scales(_type, _show_grid), do: %{}

  defp dataset_color(nil, index), do: default_color("line", index)
  defp dataset_color(colors, index), do: Enum.at(colors, rem(index, length(colors)))

  defp dataset_background_color(nil, index, type), do: default_background_color(type, index)

  defp dataset_background_color(colors, index, type) do
    color = Enum.at(colors, rem(index, length(colors)))

    if type in ["pie", "doughnut"] do
      color
    else
      # Add transparency for line/bar charts
      color
      |> String.replace("#", "")
      |> then(fn hex ->
        r = hex |> String.slice(0, 2) |> String.to_integer(16)
        g = hex |> String.slice(2, 2) |> String.to_integer(16)
        b = hex |> String.slice(4, 2) |> String.to_integer(16)
        "rgba(#{r}, #{g}, #{b}, 0.2)"
      end)
    end
  end

  defp default_color(_type, index) do
    colors = [
      "#4F46E5",
      "#06B6D4",
      "#10B981",
      "#F59E0B",
      "#EF4444",
      "#8B5CF6",
      "#EC4899",
      "#14B8A6"
    ]

    Enum.at(colors, rem(index, length(colors)))
  end

  defp default_background_color(type, index) do
    if type in ["pie", "doughnut"] do
      default_color(type, index)
    else
      color = default_color(type, index)

      color
      |> String.replace("#", "")
      |> then(fn hex ->
        r = hex |> String.slice(0, 2) |> String.to_integer(16)
        g = hex |> String.slice(2, 2) |> String.to_integer(16)
        b = hex |> String.slice(4, 2) |> String.to_integer(16)
        "rgba(#{r}, #{g}, #{b}, 0.2)"
      end)
    end
  end
end

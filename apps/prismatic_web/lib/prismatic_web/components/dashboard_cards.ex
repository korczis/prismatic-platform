defmodule PrismaticWeb.Components.DashboardCards do
  @moduledoc """
  Enhanced dashboard card components with Chart.js integration and Flowbite styling.

  This module provides modern, responsive dashboard cards that seamlessly integrate
  with Chart.js for data visualization and follow Flowbite design patterns.

  Key features:
  - Real-time data visualization with Chart.js
  - Responsive design with mobile-first approach
  - Dark mode support
  - Interactive animations and hover effects
  - Comprehensive data display formats
  - Professional business intelligence patterns
  """

  use PrismaticWeb, :html

  @doc """
  Renders a metric card with Chart.js integration.

  This component provides a professional metric display with optional chart visualization,
  trend indicators, and responsive design.

  ## Examples

      <.metric_card
        title="System Performance"
        value="94.2%"
        change="+2.4%"
        trend="up"
        chart_id="performance-chart"
        chart_type="line"
        chart_data={%{labels: ["Mon", "Tue", "Wed"], datasets: [%{data: [85, 92, 94]}]}}
      />

  ## Attributes

    * `title` (string) - Card title
    * `value` (string) - Main metric value
    * `change` (string) - Change indicator (optional)
    * `trend` (string) - Trend direction: "up", "down", "neutral" (optional)
    * `chart_id` (string) - Unique ID for chart canvas (optional)
    * `chart_type` (string) - Chart type: "line", "bar", "doughnut" (optional)
    * `chart_data` (map) - Chart.js data structure (optional)
    * `description` (string) - Additional description (optional)
    * `icon` (string) - Heroicon name (optional)
    * `color` (string) - Color theme: "blue", "green", "red", "purple" (default: "blue")
  """
  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :change, :string, default: nil
  attr :trend, :string, default: "neutral"
  attr :chart_id, :string, default: nil
  attr :chart_type, :string, default: "line"
  attr :chart_data, :map, default: %{}
  attr :description, :string, default: nil
  attr :icon, :string, default: nil
  attr :color, :string, default: "blue"
  attr :class, :string, default: ""

  @spec metric_card(term()) :: term()
  def metric_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl hover:scale-[1.02] transform",
      @class
    ]}>
      <!-- Header with icon and title -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center space-x-3">
          <%= if @icon do %>
            <div class={[
              "p-2 rounded-lg",
              color_classes(@color)[:icon_bg]
            ]}>
              <.icon name={@icon} class={"w-6 h-6 #{color_classes(@color)[:icon_text]}"} />
            </div>
          <% end %>
          <div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{@title}</h3>
            <%= if @description do %>
              <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
            <% end %>
          </div>
        </div>
        <%= if @change do %>
          <.trend_indicator change={@change} trend={@trend} />
        <% end %>
      </div>
      
    <!-- Main value display -->
      <div class="mb-6">
        <div class={[
          "text-3xl font-bold mb-2",
          color_classes(@color)[:text]
        ]}>
          {@value}
        </div>
      </div>
      
    <!-- Chart integration -->
      <%= if @chart_id do %>
        <div class="h-40 mb-4">
          <canvas
            id={@chart_id}
            phx-hook="ChartJS"
            data-chart-type={@chart_type}
            data-chart-data={Jason.encode!(@chart_data)}
            data-chart-options={Jason.encode!(default_chart_options(@chart_type, @color))}
            class="w-full h-full"
          >
          </canvas>
        </div>
      <% end %>
      
    <!-- Footer with additional actions -->
      <div class="flex items-center justify-between pt-4 border-t border-gray-100 dark:border-gray-700">
        <span class="text-xs text-gray-500 dark:text-gray-400">Last updated: just now</span>
        <button class={[
          "text-xs font-medium px-3 py-1 rounded-full transition-colors duration-200",
          color_classes(@color)[:button_text],
          color_classes(@color)[:button_bg],
          "hover:" <> color_classes(@color)[:button_hover]
        ]}>
          View Details
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a statistics grid with multiple metrics.

  This component displays multiple statistics in a responsive grid layout
  with professional styling and animations.

  ## Examples

      <.stats_grid
        stats={[
          %{label: "Active Users", value: "1,234", change: "+12%", trend: "up"},
          %{label: "Revenue", value: "$45.2K", change: "+8.1%", trend: "up"},
          %{label: "Conversion", value: "3.24%", change: "-0.2%", trend: "down"}
        ]}
      />

  ## Attributes

    * `stats` (list) - List of statistics with label, value, change, and trend
    * `columns` (integer) - Number of columns (default: 3)
  """
  attr :stats, :list, required: true
  attr :columns, :integer, default: 3

  @spec stats_grid(term()) :: term()
  def stats_grid(assigns) do
    ~H"""
    <div class={[
      "grid gap-6",
      grid_columns_class(@columns)
    ]}>
      <%= for {stat, index} <- Enum.with_index(@stats) do %>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-lg">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-1">
                {stat.label}
              </p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">
                {stat.value}
              </p>
            </div>
            <%= if Map.has_key?(stat, :change) do %>
              <.trend_indicator change={stat.change} trend={stat.trend} />
            <% end %>
          </div>
          
    <!-- Optional mini chart -->
          <%= if Map.has_key?(stat, :chart_data) do %>
            <div class="mt-4 h-16">
              <canvas
                id={"mini-chart-#{index}"}
                phx-hook="ChartJS"
                data-chart-type="line"
                data-chart-data={Jason.encode!(stat.chart_data)}
                data-chart-options={Jason.encode!(mini_chart_options())}
                class="w-full h-full"
              >
              </canvas>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a real-time activity feed card.

  This component displays a live activity feed with timestamps and status indicators.
  """
  attr :title, :string, default: "Recent Activity"
  attr :activities, :list, required: true
  attr :max_items, :integer, default: 5

  @spec activity_feed(term()) :: term()
  def activity_feed(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{@title}</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
            <span class="text-xs text-gray-500 dark:text-gray-400">Live</span>
          </div>
        </div>
      </div>

      <div class="p-6">
        <div class="space-y-4">
          <%= for {activity, index} <- @activities |> Enum.take(@max_items) |> Enum.with_index() do %>
            <div class="flex items-start space-x-3 group">
              <div class={[
                "flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center text-xs font-semibold text-white",
                activity_type_color(activity.type)
              ]}>
                <.icon name={activity_icon(activity.type)} class="w-4 h-4" />
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm text-gray-900 dark:text-white group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors duration-200">
                  {activity.message}
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                  {activity.timestamp}
                </p>
              </div>
              <%= if Map.has_key?(activity, :status) do %>
                <.activity_status_badge status={activity.status} />
              <% end %>
            </div>
          <% end %>
        </div>

        <div class="mt-6 pt-4 border-t border-gray-100 dark:border-gray-700">
          <button class="w-full text-sm font-medium text-indigo-600 dark:text-indigo-400 hover:text-indigo-500 dark:hover:text-indigo-300 transition-colors duration-200">
            View All Activity
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a performance gauge chart.

  This component displays a circular gauge for performance metrics.
  """
  attr :title, :string, required: true
  attr :value, :float, required: true
  attr :max_value, :float, default: 100.0
  attr :unit, :string, default: "%"
  attr :chart_id, :string, required: true
  attr :color, :string, default: "blue"

  @spec performance_gauge(term()) :: term()
  def performance_gauge(assigns) do
    assigns = assign(assigns, :percentage, round(assigns.value / assigns.max_value * 100))

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6">{@title}</h3>

      <div class="relative h-48 flex items-center justify-center">
        <canvas
          id={@chart_id}
          phx-hook="ChartJS"
          data-chart-type="doughnut"
          data-chart-data={Jason.encode!(gauge_chart_data(@value, @max_value, @color))}
          data-chart-options={Jason.encode!(gauge_chart_options())}
          class="w-full h-full"
        >
        </canvas>
        
    <!-- Center value display -->
        <div class="absolute inset-0 flex flex-col items-center justify-center">
          <div class={[
            "text-3xl font-bold mb-1",
            color_classes(@color)[:text]
          ]}>
            {@value}<span class="text-lg"><%= @unit %></span>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">
            of {@max_value}{@unit}
          </div>
        </div>
      </div>
      
    <!-- Performance indicator -->
      <div class="mt-6 pt-4 border-t border-gray-100 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Performance</span>
          <.performance_label percentage={@percentage} />
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp trend_indicator(assigns) do
    ~H"""
    <div class={[
      "flex items-center space-x-1 px-2 py-1 rounded-full text-xs font-medium",
      case @trend do
        "up" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        "down" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
      end
    ]}>
      <%= case @trend do %>
        <% "up" -> %>
          <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3.293 9.707a1 1 0 010-1.414l6-6a1 1 0 011.414 0l6 6a1 1 0 01-1.414 1.414L11 5.414V17a1 1 0 11-2 0V5.414L4.707 9.707a1 1 0 01-1.414 0z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
        <% "down" -> %>
          <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M16.707 10.293a1 1 0 010 1.414l-6 6a1 1 0 01-1.414 0l-6-6a1 1 0 111.414-1.414L9 14.586V3a1 1 0 112 0v11.586l4.293-4.293a1 1 0 011.414 0z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
        <% _ -> %>
          <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
      <% end %>
      <span>{@change}</span>
    </div>
    """
  end

  defp activity_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex px-2 py-1 text-xs font-medium rounded-full",
      case @status do
        "success" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        "warning" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        "error" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        "info" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
      end
    ]}>
      {String.capitalize(@status)}
    </span>
    """
  end

  defp performance_label(assigns) do
    ~H"""
    <span class={[
      "px-2 py-1 text-xs font-medium rounded-full",
      cond do
        @percentage >= 90 -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        @percentage >= 70 -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        @percentage >= 50 -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
        true -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
      end
    ]}>
      <%= cond do %>
        <% @percentage >= 90 -> %>
          Excellent
        <% @percentage >= 70 -> %>
          Good
        <% @percentage >= 50 -> %>
          Fair
        <% true -> %>
          Poor
      <% end %>
    </span>
    """
  end

  defp color_classes(color) do
    case color do
      "blue" ->
        %{
          text: "text-blue-600 dark:text-blue-400",
          icon_bg: "bg-blue-100 dark:bg-blue-900",
          icon_text: "text-blue-600 dark:text-blue-400",
          button_text: "text-blue-700 dark:text-blue-300",
          button_bg: "bg-blue-50 dark:bg-blue-900/50",
          button_hover: "bg-blue-100 dark:bg-blue-900"
        }

      "green" ->
        %{
          text: "text-green-600 dark:text-green-400",
          icon_bg: "bg-green-100 dark:bg-green-900",
          icon_text: "text-green-600 dark:text-green-400",
          button_text: "text-green-700 dark:text-green-300",
          button_bg: "bg-green-50 dark:bg-green-900/50",
          button_hover: "bg-green-100 dark:bg-green-900"
        }

      "red" ->
        %{
          text: "text-red-600 dark:text-red-400",
          icon_bg: "bg-red-100 dark:bg-red-900",
          icon_text: "text-red-600 dark:text-red-400",
          button_text: "text-red-700 dark:text-red-300",
          button_bg: "bg-red-50 dark:bg-red-900/50",
          button_hover: "bg-red-100 dark:bg-red-900"
        }

      "purple" ->
        %{
          text: "text-purple-600 dark:text-purple-400",
          icon_bg: "bg-purple-100 dark:bg-purple-900",
          icon_text: "text-purple-600 dark:text-purple-400",
          button_text: "text-purple-700 dark:text-purple-300",
          button_bg: "bg-purple-50 dark:bg-purple-900/50",
          button_hover: "bg-purple-100 dark:bg-purple-900"
        }

      _ ->
        color_classes("blue")
    end
  end

  defp grid_columns_class(columns) do
    case columns do
      1 -> "grid-cols-1"
      2 -> "grid-cols-1 sm:grid-cols-2"
      3 -> "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3"
      4 -> "grid-cols-1 sm:grid-cols-2 lg:grid-cols-4"
      _ -> "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3"
    end
  end

  defp activity_type_color(type) do
    case type do
      "success" -> "bg-green-500"
      "warning" -> "bg-yellow-500"
      "error" -> "bg-red-500"
      "info" -> "bg-blue-500"
      _ -> "bg-gray-500"
    end
  end

  defp activity_icon(type) do
    case type do
      "success" -> "check"
      "warning" -> "exclamation-triangle"
      "error" -> "x-mark"
      "info" -> "information-circle"
      _ -> "bell"
    end
  end

  defp default_chart_options(chart_type, color) do
    base_color =
      case color do
        "blue" -> "rgba(59, 130, 246, 0.8)"
        "green" -> "rgba(34, 197, 94, 0.8)"
        "red" -> "rgba(239, 68, 68, 0.8)"
        "purple" -> "rgba(147, 51, 234, 0.8)"
        _ -> "rgba(59, 130, 246, 0.8)"
      end

    %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{
        legend: %{display: false}
      },
      scales:
        case chart_type do
          "line" ->
            %{
              x: %{display: false},
              y: %{display: false}
            }

          "bar" ->
            %{
              x: %{display: false},
              y: %{display: false}
            }

          _ ->
            %{}
        end,
      backgroundColor: base_color,
      borderColor: base_color
    }
  end

  defp mini_chart_options do
    %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{legend: %{display: false}},
      scales: %{
        x: %{display: false},
        y: %{display: false}
      },
      elements: %{
        point: %{radius: 0},
        line: %{tension: 0.4}
      }
    }
  end

  defp gauge_chart_data(value, max_value, color) do
    percentage = value / max_value * 100
    remaining = 100 - percentage

    color_map = %{
      "blue" => "rgba(59, 130, 246, 0.8)",
      "green" => "rgba(34, 197, 94, 0.8)",
      "red" => "rgba(239, 68, 68, 0.8)",
      "purple" => "rgba(147, 51, 234, 0.8)"
    }

    main_color = Map.get(color_map, color, color_map["blue"])

    %{
      datasets: [
        %{
          data: [percentage, remaining],
          backgroundColor: [main_color, "rgba(229, 231, 235, 0.3)"],
          borderWidth: 0,
          circumference: 180,
          rotation: 270
        }
      ]
    }
  end

  defp gauge_chart_options do
    %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{
        legend: %{display: false},
        tooltip: %{enabled: false}
      },
      cutout: "80%"
    }
  end
end

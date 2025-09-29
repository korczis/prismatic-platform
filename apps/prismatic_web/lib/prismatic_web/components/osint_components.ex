defmodule PrismaticWeb.Components.OsintComponents do
  @moduledoc """
  Reusable OSINT UI components with Flowbite integration.

  Provides consistent, accessible, and performance-optimized components
  for OSINT provider interfaces, including filtering, metrics display,
  health indicators, and interactive elements.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.JS

  @doc """
  Provider card component displaying key provider information.
  """
  attr :provider, :map, required: true
  attr :selected, :boolean, default: false
  attr :class, :string, default: ""

  def provider_card(assigns) do
    ~H"""
    <div
      class={[
        "bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700",
        "hover:shadow-md transition-shadow duration-200 cursor-pointer",
        @selected && "ring-2 ring-blue-500 border-blue-500",
        @class
      ]}
      phx-click="select_provider"
      phx-value-id={@provider.id}
      role="button"
      tabindex="0"
      aria-label={"Select provider #{@provider.name}"}
      onkeydown="if(event.key === 'Enter' || event.key === ' ') { event.preventDefault(); this.click(); }"
    >
      <div class="p-4">
        <!-- Header with country flag and tier -->
        <div class="flex items-center justify-between mb-3">
          <div class="flex items-center space-x-2">
            <span class="text-lg" title={@provider.country_name}>{@provider.country_flag}</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              {@provider.country_code}
            </span>
          </div>
          <.tier_badge tier={@provider.tier} color={@provider.tier_color} />
        </div>
        
    <!-- Provider name -->
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2 line-clamp-2">
          {@provider.name}
        </h3>
        
    <!-- Health status -->
        <div class="flex items-center space-x-2 mb-3">
          <.health_indicator status={@provider.health_status} />
          <span class="text-sm text-gray-600 dark:text-gray-400">
            Last seen {format_relative_time(@provider.last_seen)}
          </span>
        </div>
        
    <!-- Categories -->
        <div class="flex flex-wrap gap-1 mb-3">
          <.category_chip
            :for={category <- Enum.take(@provider.category_names, 3)}
            category={category}
          />
          <%= if length(@provider.category_names) > 3 do %>
            <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
              +{length(@provider.category_names) - 3}
            </span>
          <% end %>
        </div>
        
    <!-- Metrics -->
        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-500 dark:text-gray-400">Response Time</span>
            <p class="font-medium text-gray-900 dark:text-white">
              {@provider.response_time_ms}ms
            </p>
          </div>
          <div>
            <span class="text-gray-500 dark:text-gray-400">Success Rate</span>
            <p class="font-medium text-gray-900 dark:text-white">
              {Float.round(@provider.success_rate, 1)}%
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Provider filter bar with search, country, tier, and category filters.
  """
  attr :filters, :map, required: true
  attr :countries, :list, required: true
  attr :tiers, :list, required: true
  attr :categories, :list, required: true
  attr :health_statuses, :list, required: true

  def filter_bar(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 sticky top-0 z-10">
      <div class="px-6 py-4">
        <!-- Search and view toggle -->
        <div class="flex items-center justify-between mb-4">
          <div class="flex-1 max-w-lg">
            <label for="provider-search" class="sr-only">Search providers</label>
            <div class="relative">
              <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
                <.icon name="hero-magnifying-glass" class="h-5 w-5 text-gray-400" />
              </div>
              <input
                type="text"
                id="provider-search"
                name="search"
                value={@filters[:search] || ""}
                phx-change="filter_change"
                phx-debounce="300"
                class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md leading-5 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500"
                placeholder="Search providers..."
                accesskey="/"
              />
            </div>
          </div>

          <div class="flex items-center space-x-2 ml-4">
            <.view_toggle current_view="grid" />
            <.keyboard_shortcuts_button />
          </div>
        </div>
        
    <!-- Filter controls -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
          <!-- Country filter -->
          <div>
            <label
              for="country-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Country
            </label>
            <select
              id="country-filter"
              name="country"
              phx-change="filter_change"
              class="block w-full py-2 px-3 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
            >
              <option value="">All Countries</option>
              <%= for country <- @countries do %>
                <option value={country.code} selected={@filters[:country] == country.code}>
                  {country.flag} {country.name}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Tier filter -->
          <div>
            <label
              for="tier-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Tier
            </label>
            <select
              id="tier-filter"
              name="tier"
              phx-change="filter_change"
              class="block w-full py-2 px-3 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
            >
              <option value="">All Tiers</option>
              <%= for tier <- @tiers do %>
                <option value={tier.id} selected={@filters[:tier] == tier.id}>
                  {tier.name}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Category filter -->
          <div>
            <label
              for="category-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Category
            </label>
            <select
              id="category-filter"
              name="category"
              phx-change="filter_change"
              class="block w-full py-2 px-3 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
            >
              <option value="">All Categories</option>
              <%= for category <- @categories do %>
                <option value={category.id} selected={@filters[:category] == category.id}>
                  {category.name}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Health filter -->
          <div>
            <label
              for="health-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Health
            </label>
            <select
              id="health-filter"
              name="health_status"
              phx-change="filter_change"
              class="block w-full py-2 px-3 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
            >
              <option value="">All Status</option>
              <%= for status <- @health_statuses do %>
                <option value={status.id} selected={@filters[:health_status] == status.id}>
                  {status.name}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Clear filters -->
          <div class="flex items-end">
            <button
              type="button"
              phx-click="clear_filters"
              class="w-full inline-flex justify-center items-center px-4 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              <.icon name="hero-x-mark" class="w-4 h-4 mr-2" /> Clear
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Tier badge component with color coding.
  """
  attr :tier, :string, required: true
  attr :color, :string, required: true
  attr :size, :string, default: "sm"

  def tier_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      tier_color_classes(@color),
      @size == "lg" && "px-3 py-1 text-sm"
    ]}>
      {String.replace(@tier, "_", " ") |> String.upcase()}
    </span>
    """
  end

  @doc """
  Health status indicator with color and icon.
  """
  attr :status, :string, required: true
  attr :show_text, :boolean, default: false

  def health_indicator(assigns) do
    ~H"""
    <div class="flex items-center space-x-1">
      <div class={[
        "w-2 h-2 rounded-full",
        health_color_classes(@status)
      ]}>
      </div>
      <%= if @show_text do %>
        <span class={[
          "text-sm font-medium capitalize",
          health_text_color_classes(@status)
        ]}>
          {String.replace(@status, "_", " ")}
        </span>
      <% end %>
    </div>
    """
  end

  @doc """
  Category chip component.
  """
  attr :category, :string, required: true
  attr :removable, :boolean, default: false

  def category_chip(assigns) do
    ~H"""
    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
      {String.replace(@category, "_", " ") |> String.capitalize()}
      <%= if @removable do %>
        <button
          type="button"
          phx-click="remove_category"
          phx-value-category={@category}
          class="ml-1 inline-flex items-center justify-center w-4 h-4 text-blue-400 hover:text-blue-600 focus:outline-none"
        >
          <.icon name="hero-x-mark" class="w-3 h-3" />
        </button>
      <% end %>
    </span>
    """
  end

  @doc """
  Metrics summary component with sparklines.
  """
  attr :metrics, :map, required: true
  attr :id, :string, required: true

  def metrics_summary(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Performance Metrics</h3>

      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <div class="text-center">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Providers</dt>
          <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
            {format_number(@metrics.total_providers)}
          </dd>
        </div>

        <div class="text-center">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Healthy</dt>
          <dd class="mt-1 text-3xl font-semibold text-green-600 dark:text-green-400">
            {@metrics.healthy_count}
          </dd>
        </div>

        <div class="text-center">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Avg Response</dt>
          <dd class="mt-1 text-3xl font-semibold text-blue-600 dark:text-blue-400">
            {@metrics.avg_response_time}ms
          </dd>
        </div>

        <div class="text-center">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Success Rate</dt>
          <dd class="mt-1 text-3xl font-semibold text-purple-600 dark:text-purple-400">
            {@metrics.success_rate}%
          </dd>
        </div>
      </div>
      
    <!-- Mini chart placeholder -->
      <div class="mt-6">
        <canvas
          id={"metrics-chart-#{@id}"}
          phx-hook="MetricsChart"
          data-metrics={Jason.encode!(@metrics)}
          class="w-full h-24"
        >
        </canvas>
      </div>
    </div>
    """
  end

  @doc """
  Provider test panel with run button and results.
  """
  attr :provider, :map, required: true
  attr :test_running, :boolean, default: false
  attr :test_result, :map, default: nil

  def test_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">Provider Test</h3>
        <button
          type="button"
          phx-click="test_provider"
          phx-value-id={@provider.id}
          disabled={@test_running}
          class={[
            "inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white",
            (@test_running && "bg-gray-400 cursor-not-allowed") ||
              "bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          ]}
        >
          <%= if @test_running do %>
            <.icon name="hero-arrow-path" class="animate-spin -ml-1 mr-2 h-4 w-4" /> Testing...
          <% else %>
            <.icon name="hero-play" class="-ml-1 mr-2 h-4 w-4" /> Run Test
          <% end %>
        </button>
      </div>

      <%= if @test_running do %>
        <div class="mb-4">
          <div class="flex items-center">
            <div class="animate-spin rounded-full h-4 w-4 border-b-2 border-blue-600"></div>
            <span class="ml-2 text-sm text-gray-600 dark:text-gray-400">
              Running provider test...
            </span>
          </div>
        </div>
      <% end %>

      <%= if @test_result do %>
        <div class="space-y-4">
          <div class={[
            "p-4 rounded-md",
            (@test_result.status == :success &&
               "bg-green-50 border border-green-200 dark:bg-green-900 dark:border-green-700") ||
              "bg-red-50 border border-red-200 dark:bg-red-900 dark:border-red-700"
          ]}>
            <div class="flex items-center">
              <%= if @test_result.status == :success do %>
                <.icon name="hero-check-circle" class="h-5 w-5 text-green-400 mr-2" />
                <span class="text-sm font-medium text-green-800 dark:text-green-200">
                  Test Successful
                </span>
              <% else %>
                <.icon name="hero-x-circle" class="h-5 w-5 text-red-400 mr-2" />
                <span class="text-sm font-medium text-red-800 dark:text-red-200">Test Failed</span>
              <% end %>
            </div>

            <div class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Completed at {format_datetime(@test_result.timestamp)}
            </div>

            <%= if @test_result.status == :success do %>
              <div class="mt-3">
                <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Sample Data:</h4>
                <pre class="text-xs bg-gray-100 dark:bg-gray-800 p-2 rounded overflow-x-auto">
    <%= Jason.encode!(@test_result.data_sample, pretty: true) %>
                </pre>
              </div>
            <% else %>
              <div class="mt-2 text-sm text-red-700 dark:text-red-300">
                Error: {@test_result.error}
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  View toggle for grid/list display.
  """
  attr :current_view, :string, required: true

  def view_toggle(assigns) do
    ~H"""
    <div class="inline-flex rounded-md shadow-sm" role="group">
      <button
        type="button"
        phx-click="change_view"
        phx-value-view="grid"
        class={[
          "px-3 py-2 text-sm font-medium border border-gray-200 dark:border-gray-600 rounded-l-lg focus:z-10 focus:ring-2 focus:ring-blue-500",
          (@current_view == "grid" &&
             "bg-blue-50 text-blue-600 border-blue-200 dark:bg-blue-900 dark:text-blue-300") ||
            "bg-white text-gray-900 hover:bg-gray-50 dark:bg-gray-700 dark:text-white dark:hover:bg-gray-600"
        ]}
      >
        <.icon name="hero-squares-2x2" class="w-4 h-4" />
      </button>
      <button
        type="button"
        phx-click="change_view"
        phx-value-view="list"
        class={[
          "px-3 py-2 text-sm font-medium border-t border-b border-r border-gray-200 dark:border-gray-600 rounded-r-lg focus:z-10 focus:ring-2 focus:ring-blue-500",
          (@current_view == "list" &&
             "bg-blue-50 text-blue-600 border-blue-200 dark:bg-blue-900 dark:text-blue-300") ||
            "bg-white text-gray-900 hover:bg-gray-50 dark:bg-gray-700 dark:text-white dark:hover:bg-gray-600"
        ]}
      >
        <.icon name="hero-list-bullet" class="w-4 h-4" />
      </button>
    </div>
    """
  end

  @doc """
  Keyboard shortcuts help button.
  """
  def keyboard_shortcuts_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={JS.show(to: "#keyboard-shortcuts-modal")}
      class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
      title="Keyboard shortcuts"
    >
      <.icon name="hero-question-mark-circle" class="w-4 h-4" />
    </button>
    """
  end

  @doc """
  Pagination component with page numbers and navigation.
  """
  attr :current_page, :integer, required: true
  attr :total_pages, :integer, required: true
  attr :total_count, :integer, required: true
  attr :per_page, :integer, required: true

  def pagination(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 px-4 py-3 flex items-center justify-between border-t border-gray-200 dark:border-gray-700 sm:px-6">
      <div class="flex-1 flex justify-between sm:hidden">
        <%= if @current_page > 1 do %>
          <button
            phx-click="change_page"
            phx-value-page={@current_page - 1}
            class="relative inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            Previous
          </button>
        <% end %>
        <%= if @current_page < @total_pages do %>
          <button
            phx-click="change_page"
            phx-value-page={@current_page + 1}
            class="ml-3 relative inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            Next
          </button>
        <% end %>
      </div>

      <div class="hidden sm:flex-1 sm:flex sm:items-center sm:justify-between">
        <div>
          <p class="text-sm text-gray-700 dark:text-gray-300">
            Showing <span class="font-medium">{(@current_page - 1) * @per_page + 1}</span>
            to <span class="font-medium">{min(@current_page * @per_page, @total_count)}</span>
            of <span class="font-medium">{format_number(@total_count)}</span>
            results
          </p>
        </div>

        <div>
          <nav
            class="relative z-0 inline-flex rounded-md shadow-sm -space-x-px"
            aria-label="Pagination"
          >
            <%= if @current_page > 1 do %>
              <button
                phx-click="change_page"
                phx-value-page={@current_page - 1}
                class="relative inline-flex items-center px-2 py-2 rounded-l-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-500 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                <span class="sr-only">Previous</span>
                <.icon name="hero-chevron-left" class="h-5 w-5" />
              </button>
            <% end %>

            <%= for page <- pagination_range(@current_page, @total_pages) do %>
              <%= if page == :ellipsis do %>
                <span class="relative inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-700 dark:text-gray-300">
                  ...
                </span>
              <% else %>
                <button
                  phx-click="change_page"
                  phx-value-page={page}
                  class={[
                    "relative inline-flex items-center px-4 py-2 border text-sm font-medium",
                    (page == @current_page &&
                       "z-10 bg-blue-50 border-blue-500 text-blue-600 dark:bg-blue-900 dark:border-blue-600 dark:text-blue-300") ||
                      "border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-600"
                  ]}
                >
                  {page}
                </button>
              <% end %>
            <% end %>

            <%= if @current_page < @total_pages do %>
              <button
                phx-click="change_page"
                phx-value-page={@current_page + 1}
                class="relative inline-flex items-center px-2 py-2 rounded-r-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-500 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                <span class="sr-only">Next</span>
                <.icon name="hero-chevron-right" class="h-5 w-5" />
              </button>
            <% end %>
          </nav>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp tier_color_classes("emerald"), do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"

  defp tier_color_classes("blue"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp tier_color_classes("yellow"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp tier_color_classes("gray"), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp tier_color_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp health_color_classes("healthy"), do: "bg-green-400"
  defp health_color_classes("degraded"), do: "bg-yellow-400"
  defp health_color_classes("unhealthy"), do: "bg-red-400"
  defp health_color_classes("maintenance"), do: "bg-blue-400"
  defp health_color_classes(_), do: "bg-gray-400"

  defp health_text_color_classes("healthy"), do: "text-green-700 dark:text-green-300"
  defp health_text_color_classes("degraded"), do: "text-yellow-700 dark:text-yellow-300"
  defp health_text_color_classes("unhealthy"), do: "text-red-700 dark:text-red-300"
  defp health_text_color_classes("maintenance"), do: "text-blue-700 dark:text-blue-300"
  defp health_text_color_classes(_), do: "text-gray-700 dark:text-gray-300"

  defp format_relative_time(datetime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      diff < 604_800 -> "#{div(diff, 86_400)}d ago"
      true -> "#{div(diff, 604_800)}w ago"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_number(number) when number >= 1_000_000 do
    "#{Float.round(number / 1_000_000, 1)}M"
  end

  defp format_number(number) when number >= 1_000 do
    "#{Float.round(number / 1_000, 1)}K"
  end

  defp format_number(number), do: to_string(number)

  defp pagination_range(_current_page, total_pages) when total_pages <= 7 do
    Enum.to_list(1..total_pages)
  end

  defp pagination_range(current_page, total_pages) do
    cond do
      current_page <= 4 ->
        [1, 2, 3, 4, 5, :ellipsis, total_pages]

      current_page >= total_pages - 3 ->
        [
          1,
          :ellipsis,
          total_pages - 4,
          total_pages - 3,
          total_pages - 2,
          total_pages - 1,
          total_pages
        ]

      true ->
        [1, :ellipsis, current_page - 1, current_page, current_page + 1, :ellipsis, total_pages]
    end
  end
end

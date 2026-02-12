defmodule PrismaticWeb.Components.AppsComponents do
  @moduledoc """
  Reusable UI components for the Apps Registry.

  Provides Flowbite-styled components for:
  - App cards with capability badges and status indicators
  - Advanced filter sidebar with collapsible sections
  - Search bar with real-time filtering
  - Classification level indicators
  - Usage metrics visualization
  - Empty state handling for no results
  """
  use PrismaticWeb, :html

  @doc """
  Renders an app card with capabilities, status, and launch functionality.
  """
  attr :app, :map, required: true
  attr :current_user, :map, required: true
  attr :class, :string, default: ""

  @spec app_card(term()) :: term()
  def app_card(assigns) do
    ~H"""
    <div class={[
      "bg-white/[0.03] rounded-xl shadow-sm border border-white/5 hover:shadow-lg transition-all duration-300 group h-full flex flex-col",
      @class
    ]}>
      <!-- Card Header -->
      <div class="p-6 flex-shrink-0">
        <div class="flex items-start justify-between mb-4">
          <div class="flex items-start space-x-4 flex-1 min-w-0">
            <%= if @app.icon do %>
              <div class="w-14 h-14 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-xl flex items-center justify-center text-white text-xl font-bold shadow-lg flex-shrink-0">
                {@app.icon}
              </div>
            <% else %>
              <div class="w-14 h-14 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-xl flex items-center justify-center text-white shadow-lg flex-shrink-0">
                <.icon name="hero-squares-2x2" class="w-7 h-7" />
              </div>
            <% end %>
            <div class="flex-1 min-w-0">
              <h3 class="text-xl font-bold text-white mb-2 leading-tight">
                <.link
                  navigate={~p"/apps/#{@app.slug}"}
                  class="hover:text-indigo-600 hover:text-indigo-400 transition-colors"
                >
                  {@app.name}
                </.link>
              </h3>
              <%= if @app.summary do %>
                <p class="text-sm text-gray-400 leading-relaxed line-clamp-2">
                  {@app.summary}
                </p>
              <% end %>
            </div>
          </div>
          <div class="flex flex-col items-end space-y-2 flex-shrink-0 ml-4">
            <.app_status_badge status={@app.status} size="sm" />
            <.health_status_badge health_status={@app.health_status} size="sm" />
          </div>
        </div>
        
    <!-- Capabilities -->
        <div class="mb-4">
          <div class="flex flex-wrap gap-2">
            <%= for capability <- Enum.take(@app.capabilities, 3) do %>
              <.capability_badge capability={capability} size="sm" />
            <% end %>
            <%= if length(@app.capabilities) > 3 do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-300">
                +{length(@app.capabilities) - 3}
              </span>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Card Body - Flexible space -->
      <div class="px-6 flex-1 flex flex-col justify-between">
        <!-- Metrics -->
        <div class="grid grid-cols-2 gap-4 mb-4">
          <div class="text-center p-3 bg-white/[0.03]/50 rounded-lg">
            <div class="text-xl font-bold text-white">
              {@app.usage_count}
            </div>
            <div class="text-xs text-gray-400 mt-1">Uses</div>
          </div>
          <div class="text-center p-3 bg-white/[0.03]/50 rounded-lg">
            <%= if @app.user_rating do %>
              <div class="text-xl font-bold text-white">
                {Float.round(@app.user_rating, 1)}
              </div>
              <div class="text-xs text-gray-400 mt-1">Rating</div>
            <% else %>
              <div class="text-xl font-bold text-gray-500">
                —
              </div>
              <div class="text-xs text-gray-400 mt-1">No ratings</div>
            <% end %>
          </div>
        </div>
        
    <!-- Tags -->
        <%= if @app.tags && @app.tags != [] do %>
          <div class="mb-4">
            <div class="flex flex-wrap gap-1">
              <%= for tag <- Enum.take(@app.tags, 3) do %>
                <span class="inline-flex items-center px-2 py-1 rounded-md text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-300">
                  {tag}
                </span>
              <% end %>
              <%= if length(@app.tags) > 3 do %>
                <span class="inline-flex items-center px-2 py-1 rounded-md text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-300">
                  +{length(@app.tags) - 3}
                </span>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Classification and Features -->
        <div class="mb-4">
          <div class="flex flex-wrap items-center gap-2">
            <.classification_badge classification={@app.classification_level} size="sm" />
            <%= if @app.is_featured do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300">
                ⭐ Featured
              </span>
            <% end %>
            <%= if @app.is_beta do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800 bg-orange-500/10 text-orange-300">
                🚧 Beta
              </span>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Card Footer -->
      <div class="px-6 py-4 bg-white/[0.03]/50 rounded-b-xl border-t border-white/5 flex-shrink-0">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-3 text-xs text-gray-400">
            <span class="font-medium">v{@app.version}</span>
            <%= if @app.avg_response_time_ms do %>
              <span>{Float.round(@app.avg_response_time_ms, 1)}ms avg</span>
            <% end %>
          </div>
          <div class="flex items-center space-x-3">
            <.link
              navigate={~p"/apps/#{@app.slug}"}
              class="text-sm font-medium text-gray-600 hover:text-indigo-600 text-gray-400 hover:text-indigo-400 transition-colors"
            >
              Details
            </.link>
            <button
              phx-click="launch_app"
              phx-value-app_id={@app.id}
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200 shadow-sm hover:shadow-md"
            >
              <.icon name="hero-rocket-launch" class="w-4 h-4 mr-2" /> Launch
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders apps in a table layout.
  """
  attr :apps, :list, required: true
  attr :current_user, :map, required: true

  @spec apps_table(term()) :: term()
  def apps_table(assigns) do
    ~H"""
    <div class="bg-white/[0.03] shadow-sm rounded-lg border border-white/5 overflow-hidden">
      <table class="min-w-full divide-y divide-white/5">
        <thead class="bg-white/[0.03]">
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
              Application
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
              Capabilities
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
              Status
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
              Usage
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
              Rating
            </th>
            <th class="relative px-6 py-3">
              <span class="sr-only">Actions</span>
            </th>
          </tr>
        </thead>
        <tbody class="bg-white/[0.03] divide-y divide-white/5">
          <%= for app <- @apps do %>
            <tr class="hover:bg-white/5">
              <td class="px-6 py-4 whitespace-nowrap">
                <div class="flex items-center">
                  <%= if app.icon do %>
                    <div class="w-10 h-10 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-lg flex items-center justify-center text-white text-sm font-bold shadow-sm mr-4">
                      {app.icon}
                    </div>
                  <% else %>
                    <div class="w-10 h-10 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-lg flex items-center justify-center text-white shadow-sm mr-4">
                      <.icon name="hero-squares-2x2" class="w-5 h-5" />
                    </div>
                  <% end %>
                  <div>
                    <div class="text-sm font-medium text-white">
                      <.link
                        navigate={~p"/apps/#{app.slug}"}
                        class="hover:text-indigo-600 hover:text-indigo-400"
                      >
                        {app.name}
                      </.link>
                    </div>
                    <%= if app.summary do %>
                      <div class="text-sm text-gray-400 truncate max-w-xs">
                        {app.summary}
                      </div>
                    <% end %>
                  </div>
                </div>
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <div class="flex flex-wrap gap-1">
                  <%= for capability <- Enum.take(app.capabilities, 2) do %>
                    <.capability_badge capability={capability} size="sm" />
                  <% end %>
                  <%= if length(app.capabilities) > 2 do %>
                    <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-300">
                      +{length(app.capabilities) - 2}
                    </span>
                  <% end %>
                </div>
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <div class="flex flex-col space-y-1">
                  <.app_status_badge status={app.status} />
                  <.health_status_badge health_status={app.health_status} size="sm" />
                </div>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-white">
                {app.usage_count}
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <%= if app.user_rating do %>
                  <div class="flex items-center">
                    <span class="text-sm font-medium text-white">
                      {Float.round(app.user_rating, 1)}
                    </span>
                    <.icon name="hero-star" class="w-4 h-4 ml-1 text-yellow-400" />
                  </div>
                <% else %>
                  <span class="text-sm text-gray-500">No ratings</span>
                <% end %>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                <div class="flex items-center space-x-2">
                  <.link
                    navigate={~p"/apps/#{app.slug}"}
                    class="text-indigo-600 hover:text-indigo-900 text-indigo-400 hover:text-indigo-300"
                  >
                    View
                  </.link>
                  <button
                    phx-click="launch_app"
                    phx-value-app_id={app.id}
                    class="inline-flex items-center px-2 py-1 border border-transparent text-xs font-medium rounded text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                  >
                    Launch
                  </button>
                </div>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  @doc """
  Renders apps in a card grid layout.
  """
  attr :apps, :list, required: true
  attr :current_user, :map, required: true

  @spec apps_cards(term()) :: term()
  def apps_cards(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for app <- @apps do %>
        <.app_card app={app} current_user={@current_user} />
      <% end %>
    </div>
    """
  end

  @doc """
  Renders app statistics overview.
  """
  attr :stats, :map, required: true
  attr :class, :string, default: ""

  @spec apps_stats_overview(term()) :: term()
  def apps_stats_overview(assigns) do
    ~H"""
    <div class={[
      "grid grid-cols-2 md:grid-cols-4 gap-4 px-6 py-4",
      @class
    ]}>
      <.apps_stat_card
        label="Total Apps"
        value={@stats.total || 0}
        icon="hero-squares-2x2"
        color="gray"
      />
      <.apps_stat_card
        label="Active"
        value={@stats.active || 0}
        icon="hero-check-circle"
        color="green"
      />
      <.apps_stat_card
        label="Healthy"
        value={@stats.healthy || 0}
        icon="hero-heart"
        color="blue"
      />
      <.apps_stat_card
        label="Featured"
        value={@stats.featured || 0}
        icon="hero-star"
        color="yellow"
      />
    </div>
    """
  end

  @doc """
  Renders an individual app statistic card.
  """
  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true

  @spec apps_stat_card(term()) :: term()
  def apps_stat_card(assigns) do
    ~H"""
    <div class="text-center">
      <div class="flex items-center justify-center">
        <div class={[
          "flex-shrink-0 w-8 h-8 rounded-lg flex items-center justify-center",
          stat_icon_bg_classes(@color)
        ]}>
          <.icon name={@icon} class={stat_icon_classes(@color)} />
        </div>
      </div>
      <div class="mt-2">
        <p class="text-2xl font-bold text-white">
          {@value}
        </p>
        <p class="text-sm text-gray-400">
          {@label}
        </p>
      </div>
    </div>
    """
  end

  @doc """
  Renders a filters section for apps.
  """
  attr :search_query, :string, required: true
  attr :selected_capability, :atom, required: true
  attr :selected_status, :atom, required: true
  attr :selected_classification, :atom, required: true
  attr :selected_health, :atom, required: true
  attr :user_permissions, :map, required: true

  @spec apps_filters_section(term()) :: term()
  def apps_filters_section(assigns) do
    ~H"""
    <div class="space-y-4">
      <!-- Search Bar -->
      <div class="relative">
        <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
          <.icon name="hero-magnifying-glass" class="h-5 w-5 text-gray-400" />
        </div>
        <input
          type="text"
          phx-change="search"
          phx-value-query={@search_query}
          value={@search_query}
          placeholder="Search apps by name, summary, or tags..."
          class="block w-full pl-10 pr-3 py-2 border border-white/10 rounded-md leading-5 bg-white/[0.03] text-white placeholder-gray-500 focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
        />
      </div>
      
    <!-- Filter Controls -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <!-- Capability Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">
            Capability
          </label>
          <select
            phx-change="filter_capability"
            phx-value-capability={@selected_capability}
            class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm bg-white/[0.03] text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Capabilities</option>
            <%= for capability <- @user_permissions.accessible_capabilities do %>
              <!-- Security: Compare by converting atom to string (prevents atom exhaustion) -->
              <option value={capability} selected={to_string(@selected_capability) == capability}>
                {String.capitalize(capability)}
              </option>
            <% end %>
          </select>
        </div>
        
    <!-- Status Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">
            Status
          </label>
          <select
            phx-change="filter_status"
            phx-value-status={@selected_status}
            class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm bg-white/[0.03] text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Statuses</option>
            <option value="active" selected={@selected_status == :active}>Active</option>
            <option value="maintenance" selected={@selected_status == :maintenance}>
              Maintenance
            </option>
            <option value="deprecated" selected={@selected_status == :deprecated}>Deprecated</option>
            <option value="disabled" selected={@selected_status == :disabled}>Disabled</option>
          </select>
        </div>
        
    <!-- Classification Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">
            Classification
          </label>
          <select
            phx-change="filter_classification"
            phx-value-classification={@selected_classification}
            class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm bg-white/[0.03] text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Classifications</option>
            <%= for classification <- @user_permissions.accessible_classifications do %>
              <!-- Security: Compare by converting atom to string (prevents atom exhaustion) -->
              <option
                value={classification}
                selected={to_string(@selected_classification) == classification}
              >
                {String.capitalize(classification)}
              </option>
            <% end %>
          </select>
        </div>
        
    <!-- Health Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-300 mb-1">
            Health
          </label>
          <select
            phx-change="filter_health"
            phx-value-health={@selected_health}
            class="block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm bg-white/[0.03] text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Health States</option>
            <option value="healthy" selected={@selected_health == :healthy}>Healthy</option>
            <option value="degraded" selected={@selected_health == :degraded}>Degraded</option>
            <option value="unhealthy" selected={@selected_health == :unhealthy}>Unhealthy</option>
            <option value="unknown" selected={@selected_health == :unknown}>Unknown</option>
          </select>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders an empty state for apps.
  """
  attr :search_query, :string, required: true
  attr :has_filters, :boolean, required: true

  @spec apps_empty_state(term()) :: term()
  def apps_empty_state(assigns) do
    ~H"""
    <div class="text-center py-12">
      <.icon name="hero-squares-2x2" class="mx-auto h-12 w-12 text-gray-400" />
      <h3 class="mt-2 text-sm font-medium text-white">
        <%= if @search_query != "" or @has_filters do %>
          No apps found
        <% else %>
          No apps available
        <% end %>
      </h3>
      <p class="mt-1 text-sm text-gray-400">
        <%= if @search_query != "" or @has_filters do %>
          Try adjusting your search or filters to find apps.
        <% else %>
          Apps will appear here once they are registered in the system.
        <% end %>
      </p>
    </div>
    """
  end

  @doc """
  Renders a capability badge with appropriate styling.
  """
  attr :capability, :string, required: true
  attr :size, :string, default: "md"
  attr :class, :string, default: ""

  @spec capability_badge(term()) :: term()
  def capability_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full font-medium",
      capability_badge_classes(@capability),
      size_classes(@size),
      @class
    ]}>
      {capability_icon(@capability)} {String.capitalize(@capability)}
    </span>
    """
  end

  @doc """
  Renders an app status badge.
  """
  attr :status, :string, required: true
  attr :size, :string, default: "md"
  attr :class, :string, default: ""

  @spec app_status_badge(term()) :: term()
  def app_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full font-medium",
      app_status_badge_classes(@status),
      size_classes(@size),
      @class
    ]}>
      {app_status_icon(@status)} {String.capitalize(@status)}
    </span>
    """
  end

  @doc """
  Renders a health status badge.
  """
  attr :health_status, :string, required: true
  attr :size, :string, default: "md"
  attr :class, :string, default: ""

  @spec health_status_badge(term()) :: term()
  def health_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full font-medium",
      health_status_badge_classes(@health_status),
      size_classes(@size),
      @class
    ]}>
      {health_status_icon(@health_status)} {String.capitalize(@health_status)}
    </span>
    """
  end

  @doc """
  Renders a classification level badge.
  """
  attr :classification, :string, required: true
  attr :size, :string, default: "md"
  attr :class, :string, default: ""

  @spec classification_badge(term()) :: term()
  def classification_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full font-medium border",
      classification_badge_classes(@classification),
      size_classes(@size),
      @class
    ]}>
      {classification_icon(@classification)} {String.upcase(@classification)}
    </span>
    """
  end

  @doc """
  Renders app metrics display.
  """
  attr :app, :map, required: true

  @spec app_metrics_display(term()) :: term()
  def app_metrics_display(assigns) do
    ~H"""
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <div class="text-center">
        <div class="text-2xl font-bold text-white">
          {@app.usage_count}
        </div>
        <div class="text-sm text-gray-400">Total Uses</div>
      </div>

      <%= if @app.avg_response_time_ms do %>
        <div class="text-center">
          <div class="text-2xl font-bold text-white">
            {Float.round(@app.avg_response_time_ms, 1)}ms
          </div>
          <div class="text-sm text-gray-400">Avg Response</div>
        </div>
      <% end %>

      <div class="text-center">
        <div class="text-2xl font-bold text-white">
          {Float.round(@app.success_rate * 100, 1)}%
        </div>
        <div class="text-sm text-gray-400">Success Rate</div>
      </div>

      <%= if @app.user_rating do %>
        <div class="text-center">
          <div class="text-2xl font-bold text-white flex items-center justify-center">
            {Float.round(@app.user_rating, 1)}
            <.icon name="hero-star" class="w-5 h-5 ml-1 text-yellow-400" />
          </div>
          <div class="text-sm text-gray-400">
            Rating ({@app.total_ratings} reviews)
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders app configuration display.
  """
  attr :config, :map, required: true

  @spec app_config_display(term()) :: term()
  def app_config_display(assigns) do
    ~H"""
    <div class="space-y-3">
      <%= for {key, value} <- @config do %>
        <div>
          <dt class="text-sm font-medium text-gray-400">
            {String.capitalize(to_string(key))}
          </dt>
          <dd class="mt-1 text-sm text-white">
            <%= cond do %>
              <% is_binary(value) -> %>
                {value}
              <% is_boolean(value) -> %>
                <span class={[
                  "inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium",
                  if(value,
                    do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300",
                    else: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
                  )
                ]}>
                  {if value, do: "Enabled", else: "Disabled"}
                </span>
              <% true -> %>
                <code class="text-xs bg-white/5 px-2 py-1 rounded">
                  {inspect(value)}
                </code>
            <% end %>
          </dd>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp capability_badge_classes("ops"), do: "bg-purple-100 text-purple-800 bg-purple-500/10 text-purple-300"
  defp capability_badge_classes("osint"), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp capability_badge_classes("lean"), do: "bg-blue-100 text-blue-800 bg-blue-500/10 text-blue-300"
  defp capability_badge_classes("smalltalk"), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"

  defp capability_badge_classes("analytics"),
    do: "bg-indigo-100 text-indigo-800 bg-indigo-500/10 text-indigo-300"

  defp capability_badge_classes("monitoring"),
    do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

  defp capability_badge_classes("coordination"), do: "bg-cyan-100 text-cyan-800 bg-cyan-900 text-cyan-300"
  defp capability_badge_classes("intelligence"), do: "bg-pink-100 text-pink-800 bg-pink-500/10 text-pink-300"
  defp capability_badge_classes(_), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-300"

  defp app_status_badge_classes("active"), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"

  defp app_status_badge_classes("maintenance"),
    do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

  defp app_status_badge_classes("deprecated"),
    do: "bg-orange-100 text-orange-800 bg-orange-500/10 text-orange-300"

  defp app_status_badge_classes("disabled"), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp app_status_badge_classes(_), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-300"

  defp health_status_badge_classes("healthy"), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"

  defp health_status_badge_classes("degraded"),
    do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

  defp health_status_badge_classes("unhealthy"), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp health_status_badge_classes("unknown"), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-300"
  defp health_status_badge_classes(_), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-300"

  defp classification_badge_classes("public"),
    do: "bg-green-50 text-green-700 border-green-200 bg-green-500/10/20 text-green-300 border-green-500/20"

  defp classification_badge_classes("internal"),
    do: "bg-blue-50 text-blue-700 border-blue-200 bg-blue-500/10/20 text-blue-300 border-blue-500/20"

  defp classification_badge_classes("confidential"),
    do:
      "bg-yellow-50 text-yellow-700 border-yellow-200 bg-yellow-500/10/20 text-yellow-300 border-yellow-500/20"

  defp classification_badge_classes("secret"),
    do:
      "bg-orange-50 text-orange-700 border-orange-200 bg-orange-500/10/20 text-orange-300 border-orange-800"

  defp classification_badge_classes("top_secret"),
    do: "bg-red-50 text-red-700 border-red-200 bg-red-500/10/20 text-red-300 border-red-500/20"

  defp classification_badge_classes(_),
    do: "bg-gray-50 text-gray-300 border-white/5 bg-gray-950/20 text-gray-300 border-white/5"

  defp stat_icon_bg_classes("gray"), do: "bg-white/5"
  defp stat_icon_bg_classes("blue"), do: "bg-blue-100 bg-blue-700"
  defp stat_icon_bg_classes("green"), do: "bg-green-100 bg-green-700"
  defp stat_icon_bg_classes("yellow"), do: "bg-yellow-100 bg-yellow-700"
  defp stat_icon_bg_classes("red"), do: "bg-red-100 bg-red-700"

  defp stat_icon_classes("gray"), do: "w-5 h-5 text-gray-300"
  defp stat_icon_classes("blue"), do: "w-5 h-5 text-blue-600 text-blue-300"
  defp stat_icon_classes("green"), do: "w-5 h-5 text-green-600 text-green-300"
  defp stat_icon_classes("yellow"), do: "w-5 h-5 text-yellow-600 text-yellow-300"
  defp stat_icon_classes("red"), do: "w-5 h-5 text-red-600 text-red-300"

  defp size_classes("sm"), do: "px-2 py-0.5 text-xs"
  defp size_classes("md"), do: "px-2.5 py-0.5 text-xs"
  defp size_classes("lg"), do: "px-3 py-1 text-sm"

  # Icon functions
  defp capability_icon("ops"), do: "🛡️"
  defp capability_icon("osint"), do: "🔍"
  defp capability_icon("lean"), do: "📐"
  defp capability_icon("smalltalk"), do: "💬"
  defp capability_icon("analytics"), do: "📊"
  defp capability_icon("monitoring"), do: "📈"
  defp capability_icon("coordination"), do: "🤝"
  defp capability_icon("intelligence"), do: "🧠"
  defp capability_icon(_), do: "⚙️"

  defp app_status_icon("active"), do: "✅"
  defp app_status_icon("maintenance"), do: "🔧"
  defp app_status_icon("deprecated"), do: "⚠️"
  defp app_status_icon("disabled"), do: "❌"
  defp app_status_icon(_), do: "❓"

  defp health_status_icon("healthy"), do: "💚"
  defp health_status_icon("degraded"), do: "💛"
  defp health_status_icon("unhealthy"), do: "❤️"
  defp health_status_icon("unknown"), do: "❓"
  defp health_status_icon(_), do: "❓"

  defp classification_icon("public"), do: "🌐"
  defp classification_icon("internal"), do: "🏢"
  defp classification_icon("confidential"), do: "🔐"
  defp classification_icon("secret"), do: "🔒"
  defp classification_icon("top_secret"), do: "🚫"
  defp classification_icon(_), do: "❓"

  # Utility functions removed
end

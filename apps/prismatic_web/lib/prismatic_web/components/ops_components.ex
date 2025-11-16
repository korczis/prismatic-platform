defmodule PrismaticWeb.Components.OpsComponents do
  @moduledoc """
  Reusable UI components for the Ops Suite.

  Provides Flowbite-styled components for:
  - Operation cards with taxonomy badges
  - Playbook execution interface
  - Metrics visualization panels
  - Audit trail displays
  - Classification level indicators
  - Status and priority badges
  """
  use PrismaticWeb, :html

  @doc """
  Renders an operation card with taxonomy badges and status indicators.
  """
  attr :operation, :map, required: true
  attr :current_user, :map, required: true
  attr :class, :string, default: ""

  @spec operation_card(term()) :: term()
  def operation_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md transition-all duration-200",
      @class
    ]}>
      <!-- Card Header -->
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-start justify-between">
          <div class="flex-1">
            <div class="flex items-center space-x-2 mb-2">
              <.taxonomy_badge taxonomy={@operation.taxonomy} />
              <.classification_badge classification={@operation.classification_level} />
            </div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-1">
              <.link
                navigate={~p"/ops/#{@operation.id}"}
                class="hover:text-indigo-600 dark:hover:text-indigo-400 transition-colors"
              >
                {@operation.name}
              </.link>
            </h3>
            <%= if @operation.description do %>
              <p class="text-sm text-gray-600 dark:text-gray-400 line-clamp-2">
                {@operation.description}
              </p>
            <% end %>
          </div>
          <div class="flex flex-col items-end space-y-2">
            <.ops_status_badge status={@operation.status} />
            <.priority_badge priority={@operation.priority} />
          </div>
        </div>
      </div>
      
    <!-- Card Body -->
      <div class="p-4">
        <div class="flex items-center justify-between text-sm text-gray-500 dark:text-gray-400">
          <div class="flex items-center space-x-4">
            <span>Created: {format_date(@operation.inserted_at)}</span>
            <%= if @operation.assigned_to do %>
              <span>Assigned</span>
            <% else %>
              <span class="text-yellow-600 dark:text-yellow-400">Unassigned</span>
            <% end %>
          </div>
          <%= if @operation.estimated_duration_minutes do %>
            <span>{@operation.estimated_duration_minutes}min</span>
          <% end %>
        </div>
        
    <!-- Tags -->
        <%= if @operation.tags && length(@operation.tags) > 0 do %>
          <div class="flex flex-wrap gap-1 mt-3">
            <%= for tag <- Enum.take(@operation.tags, 3) do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                {tag}
              </span>
            <% end %>
            <%= if length(@operation.tags) > 3 do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                +{length(@operation.tags) - 3}
              </span>
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Card Footer -->
      <div class="px-4 py-3 bg-gray-50 dark:bg-gray-700/50 rounded-b-lg">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-3">
            <%= if @operation.status == :in_progress do %>
              <div class="flex items-center text-xs text-blue-600 dark:text-blue-400">
                <.icon name="hero-arrow-path" class="w-3 h-3 mr-1 animate-spin" /> In Progress
              </div>
            <% end %>
          </div>
          <.link
            navigate={~p"/ops/#{@operation.id}"}
            class="text-sm font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-400 dark:hover:text-indigo-300"
          >
            View Details →
          </.link>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a taxonomy badge with appropriate styling.
  """
  attr :taxonomy, :atom, required: true
  attr :class, :string, default: ""

  @spec taxonomy_badge(term()) :: term()
  def taxonomy_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      taxonomy_badge_classes(@taxonomy),
      @class
    ]}>
      {taxonomy_icon(@taxonomy)} {String.upcase(to_string(@taxonomy))}
    </span>
    """
  end

  @doc """
  Renders a classification level badge with security styling.
  """
  attr :classification, :atom, required: true
  attr :class, :string, default: ""

  @spec classification_badge(term()) :: term()
  def classification_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium border",
      classification_badge_classes(@classification),
      @class
    ]}>
      {classification_icon(@classification)} {String.upcase(to_string(@classification))}
    </span>
    """
  end

  @doc """
  Renders a status badge with appropriate colors.
  """
  attr :status, :atom, required: true
  attr :class, :string, default: ""

  @spec ops_status_badge(term()) :: term()
  def ops_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      status_badge_classes(@status),
      @class
    ]}>
      {status_icon(@status)} {String.upcase(to_string(@status))}
    </span>
    """
  end

  @doc """
  Renders a priority badge with urgency indicators.
  """
  attr :priority, :atom, required: true
  attr :class, :string, default: ""

  @spec priority_badge(term()) :: term()
  def priority_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      priority_badge_classes(@priority),
      @class
    ]}>
      {priority_icon(@priority)} {String.upcase(to_string(@priority))}
    </span>
    """
  end

  @doc """
  Renders operation statistics overview.
  """
  attr :stats, :map, required: true
  attr :class, :string, default: ""

  @spec ops_stats_overview(term()) :: term()
  def ops_stats_overview(assigns) do
    ~H"""
    <div class={[
      "grid grid-cols-2 md:grid-cols-4 gap-4",
      @class
    ]}>
      <.ops_stat_card
        label="Total"
        value={@stats.total || 0}
        icon="hero-squares-2x2"
        color="gray"
      />
      <.ops_stat_card
        label="Active"
        value={@stats.active || 0}
        icon="hero-arrow-path"
        color="blue"
      />
      <.ops_stat_card
        label="Completed"
        value={@stats.completed || 0}
        icon="hero-check-circle"
        color="green"
      />
      <.ops_stat_card
        label="Failed"
        value={@stats.failed || 0}
        icon="hero-x-circle"
        color="red"
      />
    </div>
    """
  end

  @doc """
  Renders an individual statistic card.
  """
  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true

  @spec ops_stat_card(term()) :: term()
  def ops_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-center">
        <div class={[
          "flex-shrink-0 w-8 h-8 rounded-lg flex items-center justify-center",
          stat_icon_bg_classes(@color)
        ]}>
          <.icon name={@icon} class={stat_icon_classes(@color)} />
        </div>
        <div class="ml-3">
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {@value}
          </p>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            {@label}
          </p>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a filters section for operations.
  """
  attr :search_query, :string, required: true
  attr :selected_taxonomy, :atom, required: true
  attr :selected_status, :atom, required: true
  attr :selected_priority, :atom, required: true
  attr :selected_classification, :atom, required: true
  attr :user_permissions, :map, required: true

  @spec ops_filters_section(term()) :: term()
  def ops_filters_section(assigns) do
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
          placeholder="Search operations..."
          class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md leading-5 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
        />
      </div>
      
    <!-- Filter Controls -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <!-- Taxonomy Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
            Taxonomy
          </label>
          <select
            phx-change="filter_taxonomy"
            phx-value-taxonomy={@selected_taxonomy}
            class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Categories</option>
            <%= for taxonomy <- @user_permissions.accessible_taxonomies do %>
              <option value={taxonomy} selected={@selected_taxonomy == taxonomy}>
                {String.capitalize(to_string(taxonomy))}
              </option>
            <% end %>
          </select>
        </div>
        
    <!-- Status Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
            Status
          </label>
          <select
            phx-change="filter_status"
            phx-value-status={@selected_status}
            class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Statuses</option>
            <option value="pending" selected={@selected_status == :pending}>Pending</option>
            <option value="in_progress" selected={@selected_status == :in_progress}>
              In Progress
            </option>
            <option value="completed" selected={@selected_status == :completed}>Completed</option>
            <option value="failed" selected={@selected_status == :failed}>Failed</option>
            <option value="cancelled" selected={@selected_status == :cancelled}>Cancelled</option>
            <option value="on_hold" selected={@selected_status == :on_hold}>On Hold</option>
          </select>
        </div>
        
    <!-- Priority Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
            Priority
          </label>
          <select
            phx-change="filter_priority"
            phx-value-priority={@selected_priority}
            class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Priorities</option>
            <option value="low" selected={@selected_priority == :low}>Low</option>
            <option value="medium" selected={@selected_priority == :medium}>Medium</option>
            <option value="high" selected={@selected_priority == :high}>High</option>
            <option value="critical" selected={@selected_priority == :critical}>Critical</option>
            <option value="emergency" selected={@selected_priority == :emergency}>Emergency</option>
          </select>
        </div>
        
    <!-- Classification Filter -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
            Classification
          </label>
          <select
            phx-change="filter_classification"
            phx-value-classification={@selected_classification}
            class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:outline-none focus:ring-1 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Classifications</option>
            <%= for classification <- @user_permissions.accessible_classifications do %>
              <option value={classification} selected={@selected_classification == classification}>
                {String.capitalize(to_string(classification))}
              </option>
            <% end %>
          </select>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders operations in a card grid layout.
  """
  attr :operations, :list, required: true
  attr :current_user, :map, required: true

  @spec operations_cards(term()) :: term()
  def operations_cards(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for operation <- @operations do %>
        <.operation_card operation={operation} current_user={@current_user} />
      <% end %>
    </div>
    """
  end

  @doc """
  Renders operations in a table layout.
  """
  attr :operations, :list, required: true
  attr :current_user, :map, required: true

  @spec operations_table(term()) :: term()
  def operations_table(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700 overflow-hidden">
      <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
        <thead class="bg-gray-50 dark:bg-gray-700">
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Operation
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Taxonomy
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Status
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Priority
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Created
            </th>
            <th class="relative px-6 py-3">
              <span class="sr-only">Actions</span>
            </th>
          </tr>
        </thead>
        <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
          <%= for operation <- @operations do %>
            <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
              <td class="px-6 py-4 whitespace-nowrap">
                <div class="flex items-center">
                  <div>
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      <.link
                        navigate={~p"/ops/#{operation.id}"}
                        class="hover:text-indigo-600 dark:hover:text-indigo-400"
                      >
                        {operation.name}
                      </.link>
                    </div>
                    <%= if operation.description do %>
                      <div class="text-sm text-gray-500 dark:text-gray-400 truncate max-w-xs">
                        {operation.description}
                      </div>
                    <% end %>
                  </div>
                </div>
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <.taxonomy_badge taxonomy={operation.taxonomy} />
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <.ops_status_badge status={operation.status} />
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <.priority_badge priority={operation.priority} />
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                {format_date(operation.inserted_at)}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                <.link
                  navigate={~p"/ops/#{operation.id}"}
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300"
                >
                  View
                </.link>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  @doc """
  Renders an empty state for operations.
  """
  attr :search_query, :string, required: true
  attr :has_filters, :boolean, required: true
  attr :can_create, :boolean, required: true

  @spec ops_empty_state(term()) :: term()
  def ops_empty_state(assigns) do
    ~H"""
    <div class="text-center py-12">
      <.icon name="hero-shield-exclamation" class="mx-auto h-12 w-12 text-gray-400" />
      <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
        <%= if @search_query != "" or @has_filters do %>
          No operations found
        <% else %>
          No operations yet
        <% end %>
      </h3>
      <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
        <%= if @search_query != "" or @has_filters do %>
          Try adjusting your search or filters to find operations.
        <% else %>
          Get started by creating your first operation.
        <% end %>
      </p>
      <%= if @can_create and not (@search_query != "" or @has_filters) do %>
        <div class="mt-6">
          <button
            phx-click="create_operation"
            class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Operation
          </button>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp taxonomy_badge_classes(:white), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp taxonomy_badge_classes(:gray), do: "bg-slate-100 text-slate-800 dark:bg-slate-700 dark:text-slate-300"
  defp taxonomy_badge_classes(:tactical), do: "bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300"
  defp taxonomy_badge_classes(:strategic), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"

  defp taxonomy_badge_classes(:psychological),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-700 dark:text-purple-300"

  defp taxonomy_badge_classes(:cognitive), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-700 dark:text-indigo-300"
  defp taxonomy_badge_classes(:black), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"

  defp classification_badge_classes(:public),
    do: "bg-green-50 text-green-700 border-green-200 dark:bg-green-900/20 dark:text-green-300 dark:border-green-800"

  defp classification_badge_classes(:internal),
    do: "bg-blue-50 text-blue-700 border-blue-200 dark:bg-blue-900/20 dark:text-blue-300 dark:border-blue-800"

  defp classification_badge_classes(:confidential),
    do:
      "bg-yellow-50 text-yellow-700 border-yellow-200 dark:bg-yellow-900/20 dark:text-yellow-300 dark:border-yellow-800"

  defp classification_badge_classes(:secret),
    do:
      "bg-orange-50 text-orange-700 border-orange-200 dark:bg-orange-900/20 dark:text-orange-300 dark:border-orange-800"

  defp classification_badge_classes(:top_secret),
    do: "bg-red-50 text-red-700 border-red-200 dark:bg-red-900/20 dark:text-red-300 dark:border-red-800"

  defp status_badge_classes(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_badge_classes(:in_progress), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"
  defp status_badge_classes(:completed), do: "bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300"
  defp status_badge_classes(:failed), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"
  defp status_badge_classes(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_badge_classes(:on_hold), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-700 dark:text-yellow-300"

  defp priority_badge_classes(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp priority_badge_classes(:medium), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"
  defp priority_badge_classes(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-700 dark:text-orange-300"
  defp priority_badge_classes(:critical), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"
  defp priority_badge_classes(:emergency), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"

  defp stat_icon_bg_classes("gray"), do: "bg-gray-100 dark:bg-gray-700"
  defp stat_icon_bg_classes("blue"), do: "bg-blue-100 dark:bg-blue-700"
  defp stat_icon_bg_classes("green"), do: "bg-green-100 dark:bg-green-700"
  defp stat_icon_bg_classes("red"), do: "bg-red-100 dark:bg-red-700"

  defp stat_icon_classes("gray"), do: "w-5 h-5 text-gray-600 dark:text-gray-300"
  defp stat_icon_classes("blue"), do: "w-5 h-5 text-blue-600 dark:text-blue-300"
  defp stat_icon_classes("green"), do: "w-5 h-5 text-green-600 dark:text-green-300"
  defp stat_icon_classes("red"), do: "w-5 h-5 text-red-600 dark:text-red-300"

  # Icon functions
  defp taxonomy_icon(:white), do: "⚪"
  defp taxonomy_icon(:gray), do: "⚫"
  defp taxonomy_icon(:tactical), do: "🎯"
  defp taxonomy_icon(:strategic), do: "🗺️"
  defp taxonomy_icon(:psychological), do: "🧠"
  defp taxonomy_icon(:cognitive), do: "🤖"
  defp taxonomy_icon(:black), do: "🔒"

  defp classification_icon(:public), do: "🌐"
  defp classification_icon(:internal), do: "🏢"
  defp classification_icon(:confidential), do: "🔐"
  defp classification_icon(:secret), do: "🔒"
  defp classification_icon(:top_secret), do: "🚫"

  defp status_icon(:pending), do: "⏳"
  defp status_icon(:in_progress), do: "🔄"
  defp status_icon(:completed), do: "✅"
  defp status_icon(:failed), do: "❌"
  defp status_icon(:cancelled), do: "🚫"
  defp status_icon(:on_hold), do: "⏸️"

  defp priority_icon(:low), do: "🔵"
  defp priority_icon(:medium), do: "🟡"
  defp priority_icon(:high), do: "🟠"
  defp priority_icon(:critical), do: "🔴"
  defp priority_icon(:emergency), do: "🚨"

  # Utility functions
  defp format_date(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d-%H-%M-%S")
  end
end

defmodule PrismaticWeb.Components.Enterprise do
  @moduledoc """
  Enterprise UI Components following Flowbite Design System.

  This module provides professional, consistent, enterprise-grade UI components
  specifically designed for business intelligence dashboards and complex data interfaces.
  All components follow Flowbite best practices and mandatory LLM consultation guidelines.

  Key Features:
  - Flowbite-compliant design patterns
  - Dark mode support throughout
  - Responsive mobile-first design
  - WCAG accessibility compliance
  - Professional enterprise aesthetics
  - Chart.js integration patterns
  """
  use PrismaticWeb, :html

  @doc """
  Renders an enterprise dashboard page layout.

  Provides consistent layout structure with header, navigation tabs,
  and content area following Flowbite design patterns.

  ## Examples

      <.enterprise_page_layout title="Financial Analytics" subtitle="Revenue Performance Dashboard">
        <:tab name="overview" active={@active_tab == "overview"}>Overview</:tab>
        <:tab name="metrics" active={@active_tab == "metrics"}>Metrics</:tab>

        <div class="enterprise-content">
          <!-- Your dashboard content -->
        </div>
      </.enterprise_page_layout>

  ## Attributes

    * `title` (string) - Main page title
    * `subtitle` (string) - Page subtitle/description
    * `status` (atom) - Current status (:active, :ready, :processing)
    * `refresh_event` (string) - Phoenix event name for refresh action
    * `export_event` (string) - Phoenix event name for export action
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :status, :atom, default: :ready
  attr :refresh_event, :string, default: "refresh_data"
  attr :export_event, :string, default: "export_data"
  attr :class, :string, default: ""

  slot :tab, required: false do
    attr :name, :string, required: true
    attr :active, :boolean
    attr :disabled, :boolean
    attr :patch_to, :string
  end

  slot :inner_block, required: true

  @spec enterprise_page_layout(term()) :: term()
  def enterprise_page_layout(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Page Header - Flowbite Style -->
      <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div class="flex items-center space-x-4">
              <div class="p-3 bg-indigo-100 dark:bg-indigo-900 rounded-lg">
                <svg
                  class="w-8 h-8 text-indigo-600 dark:text-indigo-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                  />
                </svg>
              </div>
              <div>
                <.heading level={1} class="mb-2">
                  {@title}
                </.heading>
                <.body_text :if={@subtitle} size={:small} color={:secondary} class="mt-0">
                  {@subtitle}
                </.body_text>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Status Indicator -->
              <div class="text-right">
                <div class="text-sm text-gray-500 dark:text-gray-400">Status</div>
                <div class="flex items-center space-x-2">
                  <div class={[
                    "w-2 h-2 rounded-full",
                    status_color(@status)
                  ]}>
                  </div>
                  <span class={[
                    "text-sm font-medium",
                    status_text_color(@status)
                  ]}>
                    {status_label(@status)}
                  </span>
                </div>
              </div>
              
    <!-- Action Buttons -->
              <div class="flex space-x-3">
                <button
                  phx-click={@refresh_event}
                  class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:ring-4 focus:ring-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700"
                >
                  <svg
                    class="-ml-1 mr-2 h-4 w-4"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                    />
                  </svg>
                  Refresh
                </button>
                <button
                  phx-click={@export_event}
                  class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-indigo-600 border border-transparent rounded-lg hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-100 dark:focus:ring-indigo-900"
                >
                  <svg
                    class="-ml-1 mr-2 h-4 w-4"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                  Export
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs - Flowbite Style -->
      <%= if @tab != [] do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs">
              <%= for tab <- @tab do %>
                <%= if Map.get(tab, :patch_to) do %>
                  <.link
                    patch={tab.patch_to}
                    class={[
                      "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm transition-colors duration-200 inline-block",
                      if(Map.get(tab, :active, false),
                        do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
                        else:
                          "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                      ),
                      if(Map.get(tab, :disabled, false),
                        do: "opacity-50 cursor-not-allowed",
                        else: "cursor-pointer"
                      )
                    ]}
                  >
                    {render_slot(tab)}
                  </.link>
                <% else %>
                  <button
                    phx-click="switch_tab"
                    phx-value-tab={tab.name}
                    class={[
                      "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
                      if(Map.get(tab, :active, false),
                        do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
                        else:
                          "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                      )
                    ]}
                    disabled={Map.get(tab, :disabled, false)}
                  >
                    {render_slot(tab)}
                  </button>
                <% end %>
              <% end %>
            </nav>
          </div>
        </div>
      <% end %>
      
    <!-- Content Area -->
      <div class={["max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8", @class]}>
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  Renders an enterprise dashboard card following Flowbite design patterns.

  ## Examples

      <.enterprise_card title="Revenue Analytics" subtitle="Last 30 days">
        <:metric value="$1.2M" label="Total Revenue" trend="up" change="+12%" />
        <:chart id="revenue-chart" />
        <:action>View Details</:action>
      </.enterprise_card>

  ## Attributes

    * `title` (string) - Card title
    * `subtitle` (string) - Card subtitle
    * `icon` (string) - Heroicon name for card icon
    * `class` (string) - Additional CSS classes
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :icon, :string, default: nil
  attr :class, :string, default: ""
  attr :loading, :boolean, default: false

  slot :metric, required: false do
    attr :value, :string, required: true
    attr :label, :string, required: true
    attr :trend, :string
    attr :change, :string
  end

  slot :chart, required: false do
    attr :id, :string, required: true
    attr :height, :string
  end

  slot :action, required: false
  slot :inner_block, required: false

  @spec enterprise_card(term()) :: term()
  def enterprise_card(assigns) do
    ~H"""
    <div class={[
      "bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 transition-all duration-200 hover:shadow-xl",
      @class
    ]}>
      <!-- Card Header -->
      <%= if @title do %>
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-3">
              <%= if @icon do %>
                <div class="p-2 bg-indigo-100 dark:bg-indigo-900 rounded-lg">
                  <.icon name={@icon} class="w-5 h-5 text-indigo-600 dark:text-indigo-400" />
                </div>
              <% end %>
              <div>
                <.heading level={3} class="mb-2">
                  {@title}
                </.heading>
                <.body_text :if={@subtitle} size={:small} color={:secondary} class="mt-0">
                  {@subtitle}
                </.body_text>
              </div>
            </div>

            <%= if @loading do %>
              <div class="animate-spin rounded-full h-6 w-6 border-b-2 border-indigo-600"></div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Card Content -->
      <div class="p-6">
        <!-- Metrics Section -->
        <%= if @metric != [] do %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4 mb-6">
            <%= for metric <- @metric do %>
              <.metric_display
                value={metric.value}
                label={metric.label}
                trend={Map.get(metric, :trend)}
                change={Map.get(metric, :change)}
                status={Map.get(metric, :status)}
                size={:regular}
              />
            <% end %>
          </div>
        <% end %>
        
    <!-- Chart Section -->
        <%= if @chart != [] do %>
          <%= for chart <- @chart do %>
            <div
              id={chart.id}
              phx-hook="EnterpriseChart"
              style={"height: #{Map.get(chart, :height, "300")}px"}
              class="mb-6"
            >
              <!-- Chart will be rendered here by JavaScript hook -->
            </div>
          <% end %>
        <% end %>
        
    <!-- Custom Content -->
        <%= if @inner_block do %>
          {render_slot(@inner_block)}
        <% end %>
      </div>
      
    <!-- Card Actions -->
      <%= if @action != [] do %>
        <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
          <div class="flex justify-end space-x-3">
            <%= for action <- @action do %>
              <button class="inline-flex items-center px-4 py-2 text-sm font-medium text-indigo-600 bg-indigo-50 border border-transparent rounded-lg hover:bg-indigo-100 focus:ring-4 focus:ring-indigo-100 dark:bg-indigo-900 dark:text-indigo-400 dark:hover:bg-indigo-800 dark:focus:ring-indigo-900">
                {render_slot(action)}
              </button>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders an enterprise dashboard grid layout.

  ## Examples

      <.enterprise_grid cols="3">
        <.enterprise_card title="Card 1">Content 1</.enterprise_card>
        <.enterprise_card title="Card 2">Content 2</.enterprise_card>
        <.enterprise_card title="Card 3">Content 3</.enterprise_card>
      </.enterprise_grid>
  """
  attr :cols, :string, default: "1"
  attr :gap, :string, default: "6"
  attr :class, :string, default: ""

  slot :inner_block, required: true

  @spec enterprise_grid(term()) :: term()
  def enterprise_grid(assigns) do
    ~H"""
    <div class={[
      "grid gap-#{@gap}",
      grid_cols_class(@cols),
      @class
    ]}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Renders an enterprise form following Flowbite design patterns.
  """
  attr :for, :any, required: true
  attr :class, :string, default: ""

  attr :rest, :global,
    include: ~w(phx-submit phx-change phx-target phx-disable-with phx-trigger-action phx-auto-recover phx-feedback-for)

  slot :inner_block, required: true

  @spec enterprise_form(term()) :: term()
  def enterprise_form(assigns) do
    ~H"""
    <.form for={@for} class={["space-y-6", @class]} {@rest}>
      {render_slot(@inner_block)}
    </.form>
    """
  end

  @doc """
  Renders an enterprise form input field.
  """
  attr :label, :string, required: true
  attr :field, :any, required: true
  attr :type, :string, default: "text"
  attr :placeholder, :string, default: nil
  attr :required, :boolean, default: false
  attr :help_text, :string, default: nil
  attr :class, :string, default: ""

  @spec enterprise_input(term()) :: term()
  def enterprise_input(assigns) do
    ~H"""
    <div class={@class}>
      <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
        {@label}
        <%= if @required do %>
          <span class="text-red-500">*</span>
        <% end %>
      </label>
      <input
        type={@type}
        name={@field.name}
        value={Phoenix.HTML.Form.normalize_value(@type, @field.value)}
        placeholder={@placeholder}
        class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
        required={@required}
      />
      <%= if @help_text do %>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          {@help_text}
        </p>
      <% end %>
      <%= if @field.errors != [] do %>
        <p class="mt-2 text-sm text-red-600 dark:text-red-400">
          {translate_error(hd(@field.errors))}
        </p>
      <% end %>
    </div>
    """
  end

  # Private helper functions
  defp status_color(:active), do: "bg-green-500"
  defp status_color(:ready), do: "bg-blue-500"
  defp status_color(:processing), do: "bg-yellow-500"
  defp status_color(:error), do: "bg-red-500"
  defp status_color(_), do: "bg-gray-500"

  defp status_text_color(:active), do: "text-green-600 dark:text-green-400"
  defp status_text_color(:ready), do: "text-blue-600 dark:text-blue-400"
  defp status_text_color(:processing), do: "text-yellow-600 dark:text-yellow-400"
  defp status_text_color(:error), do: "text-red-600 dark:text-red-400"
  defp status_text_color(_), do: "text-gray-600 dark:text-gray-400"

  defp status_label(:active), do: "ACTIVE"
  defp status_label(:ready), do: "READY"
  defp status_label(:processing), do: "PROCESSING"
  defp status_label(:error), do: "ERROR"
  defp status_label(_), do: "UNKNOWN"

  defp grid_cols_class("1"), do: "grid-cols-1"
  defp grid_cols_class("2"), do: "grid-cols-1 md:grid-cols-2"
  defp grid_cols_class("3"), do: "grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
  defp grid_cols_class("4"), do: "grid-cols-1 md:grid-cols-2 lg:grid-cols-4"
  defp grid_cols_class("6"), do: "grid-cols-1 md:grid-cols-3 lg:grid-cols-6"
  defp grid_cols_class(_), do: "grid-cols-1"
end

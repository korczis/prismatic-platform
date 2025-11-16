defmodule PrismaticWeb.Components.Flowbite.LoadingSkeleton do
  @moduledoc """
  Flowbite loading skeleton components for Phoenix LiveView.

  Provides professional loading states while data fetches:
  - Table skeletons (rows and columns)
  - Card skeletons (dashboard cards)
  - Chart skeletons (placeholder for charts)
  - List skeletons (vertical lists)
  - Shimmer effects (animated loading)
  - Connection status badges

  ## Example Usage

      # Table skeleton
      <.table_skeleton rows={5} columns={4} />

      # Card skeleton
      <.card_skeleton count={3} />

      # Chart skeleton
      <.chart_skeleton type="line" />

      # Connection status
      <.connection_status status={@connection_status} />
  """

  use Phoenix.Component

  @doc """
  Renders a table loading skeleton.
  """
  attr :rows, :integer, default: 5, doc: "Number of skeleton rows"
  attr :columns, :integer, default: 4, doc: "Number of skeleton columns"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec table_skeleton(term()) :: term()
  def table_skeleton(assigns) do
    ~H"""
    <div class={"animate-pulse #{@class}"}>
      <!-- Header -->
      <div class="flex space-x-4 mb-4 p-4 bg-gray-100 dark:bg-gray-700 rounded-t-lg">
        <%= for _ <- 1..@columns do %>
          <div class="flex-1 h-4 bg-gray-300 dark:bg-gray-600 rounded"></div>
        <% end %>
      </div>
      
    <!-- Rows -->
      <%= for _ <- 1..@rows do %>
        <div class="flex space-x-4 mb-3 p-4 bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
          <%= for _ <- 1..@columns do %>
            <div class="flex-1 h-4 bg-gray-200 dark:bg-gray-700 rounded"></div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a card loading skeleton.
  """
  attr :count, :integer, default: 1, doc: "Number of skeleton cards"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec card_skeleton(term()) :: term()
  def card_skeleton(assigns) do
    ~H"""
    <div class={"grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 #{@class}"}>
      <%= for _ <- 1..@count do %>
        <div class="animate-pulse bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6">
          <!-- Header -->
          <div class="flex items-center justify-between mb-4">
            <div class="h-6 bg-gray-300 dark:bg-gray-600 rounded w-1/3"></div>
            <div class="h-8 w-8 bg-gray-300 dark:bg-gray-600 rounded-full"></div>
          </div>
          
    <!-- Content -->
          <div class="space-y-3">
            <div class="h-8 bg-gray-200 dark:bg-gray-700 rounded w-2/3"></div>
            <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-full"></div>
            <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-5/6"></div>
          </div>
          
    <!-- Footer -->
          <div class="mt-6 flex items-center justify-between">
            <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-1/4"></div>
            <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-1/4"></div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a chart loading skeleton.
  """
  attr :type, :string, default: "line", doc: "Chart type: line, bar, pie"
  attr :height, :string, default: "h-64", doc: "Chart height class"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec chart_skeleton(term()) :: term()
  def chart_skeleton(assigns) do
    ~H"""
    <div class={"animate-pulse bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 #{@class}"}>
      <!-- Chart Title -->
      <div class="flex items-center justify-between mb-6">
        <div class="h-6 bg-gray-300 dark:bg-gray-600 rounded w-1/3"></div>
        <div class="flex space-x-2">
          <div class="h-8 w-20 bg-gray-200 dark:bg-gray-700 rounded"></div>
          <div class="h-8 w-20 bg-gray-200 dark:bg-gray-700 rounded"></div>
        </div>
      </div>
      
    <!-- Chart Area -->
      <div class={"#{@height} bg-gray-100 dark:bg-gray-700 rounded relative overflow-hidden"}>
        <%= case @type do %>
          <% "line" -> %>
            <!-- Line chart skeleton -->
            <svg class="w-full h-full" viewBox="0 0 400 200">
              <polyline
                points="0,150 50,120 100,140 150,80 200,100 250,60 300,90 350,50 400,70"
                fill="none"
                stroke="currentColor"
                stroke-width="2"
                class="text-gray-300 dark:text-gray-600"
              />
            </svg>
          <% "bar" -> %>
            <!-- Bar chart skeleton -->
            <div class="flex items-end justify-around h-full p-4 space-x-2">
              <%= for height <- [60, 80, 45, 90, 70, 55, 85] do %>
                <div
                  class="w-full bg-gray-300 dark:bg-gray-600 rounded-t"
                  style={"height: #{height}%"}
                >
                </div>
              <% end %>
            </div>
          <% "pie" -> %>
            <!-- Pie chart skeleton -->
            <div class="flex items-center justify-center h-full">
              <div class="w-32 h-32 rounded-full border-8 border-gray-300 dark:border-gray-600"></div>
            </div>
          <% _ -> %>
            <!-- Default chart skeleton -->
            <div class="flex items-center justify-center h-full">
              <div class="text-gray-400 dark:text-gray-500">
                <svg class="w-16 h-16" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z"></path>
                  <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z"></path>
                </svg>
              </div>
            </div>
        <% end %>
      </div>
      
    <!-- Chart Legend -->
      <div class="mt-6 flex items-center justify-center space-x-6">
        <%= for _ <- 1..3 do %>
          <div class="flex items-center space-x-2">
            <div class="w-4 h-4 bg-gray-300 dark:bg-gray-600 rounded"></div>
            <div class="h-4 w-16 bg-gray-200 dark:bg-gray-700 rounded"></div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Renders a list loading skeleton.
  """
  attr :items, :integer, default: 5, doc: "Number of skeleton list items"
  attr :avatar, :boolean, default: false, doc: "Include avatar skeleton"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec list_skeleton(term()) :: list()
  def list_skeleton(assigns) do
    ~H"""
    <div class={"space-y-3 #{@class}"}>
      <%= for _ <- 1..@items do %>
        <div class="animate-pulse flex items-center space-x-4 p-4 bg-white dark:bg-gray-800 rounded-lg shadow">
          <!-- Avatar -->
          <div :if={@avatar} class="rounded-full bg-gray-300 dark:bg-gray-600 h-12 w-12"></div>
          
    <!-- Content -->
          <div class="flex-1 space-y-2">
            <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-3/4"></div>
            <div class="h-3 bg-gray-200 dark:bg-gray-700 rounded w-1/2"></div>
          </div>
          
    <!-- Action -->
          <div class="h-8 w-20 bg-gray-200 dark:bg-gray-700 rounded"></div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a connection status badge.
  """
  attr :status, :atom, required: true, doc: "Connection status: connected, connecting, disconnected, error"
  attr :label, :string, default: nil, doc: "Optional status label text"
  attr :show_label, :boolean, default: true, doc: "Show status label"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec connection_status(term()) :: term()
  def connection_status(assigns) do
    ~H"""
    <div class={"flex items-center space-x-2 #{@class}"}>
      <!-- Status Indicator -->
      <span class="relative flex h-3 w-3">
        <%= if @status == :connecting do %>
          <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-amber-400 opacity-75"></span>
        <% end %>
        <span class={"relative inline-flex rounded-full h-3 w-3 #{status_color(@status)}"}></span>
      </span>
      
    <!-- Status Label -->
      <span :if={@show_label} class="text-sm font-medium text-gray-700 dark:text-gray-300">
        {@label || status_label(@status)}
      </span>
    </div>
    """
  end

  @doc """
  Renders a spinner overlay.
  """
  attr :size, :string, default: "medium", doc: "Spinner size: small, medium, large"
  attr :color, :string, default: "indigo", doc: "Spinner color: indigo, blue, emerald, etc."
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec spinner(term()) :: term()
  def spinner(assigns) do
    ~H"""
    <svg
      class={"animate-spin #{spinner_size_class(@size)} text-#{@color}-600 #{@class}"}
      fill="none"
      viewBox="0 0 24 24"
    >
      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
      <path
        class="opacity-75"
        fill="currentColor"
        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
      >
      </path>
    </svg>
    """
  end

  @doc """
  Renders a shimmer effect container.
  """
  attr :class, :string, default: "", doc: "Additional CSS classes"
  slot :inner_block, required: true

  @spec shimmer(term()) :: term()
  def shimmer(assigns) do
    ~H"""
    <div class={"relative overflow-hidden #{@class}"}>
      <div class="absolute inset-0 bg-gradient-to-r from-transparent via-white to-transparent animate-shimmer"></div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  # Helper Functions

  defp status_color(status) do
    case status do
      :connected -> "bg-emerald-500"
      :connecting -> "bg-amber-500"
      :disconnected -> "bg-gray-400"
      :error -> "bg-red-500"
      _ -> "bg-gray-400"
    end
  end

  defp status_label(status) do
    case status do
      :connected -> "Connected"
      :connecting -> "Connecting..."
      :disconnected -> "Disconnected"
      :error -> "Error"
      _ -> "Unknown"
    end
  end

  defp spinner_size_class(size) do
    case size do
      "small" -> "h-4 w-4"
      "medium" -> "h-8 w-8"
      "large" -> "h-12 w-12"
      _ -> "h-8 w-8"
    end
  end
end

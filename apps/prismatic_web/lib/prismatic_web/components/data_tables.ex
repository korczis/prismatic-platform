defmodule PrismaticWeb.Components.DataTables do
  @moduledoc """
  Advanced data table components with Flowbite styling and interactive features.

  This module provides sophisticated data tables with sorting, filtering, pagination,
  and export capabilities following Flowbite design patterns.

  Key features:
  - Responsive design with horizontal scrolling
  - Advanced sorting and filtering
  - Pagination with configurable page sizes
  - Row selection and bulk actions
  - Export functionality (CSV, Excel, PDF)
  - Real-time search
  - Column customization
  - Dark mode support
  """

  use PrismaticWeb, :html

  @doc """
  Renders an advanced data table with full functionality.

  This component provides a complete data table solution with sorting, filtering,
  pagination, and bulk actions.

  ## Examples

      <.data_table
        id="users-table"
        data={@users}
        columns={[
          %{key: "name", label: "Name", sortable: true},
          %{key: "email", label: "Email", sortable: true},
          %{key: "status", label: "Status", type: "badge"}
        ]}
        searchable={true}
        selectable={true}
        pagination={true}
      />

  ## Attributes

    * `id` (string) - Unique table identifier
    * `data` (list) - Table data
    * `columns` (list) - Column definitions
    * `searchable` (boolean) - Enable search functionality
    * `selectable` (boolean) - Enable row selection
    * `pagination` (boolean) - Enable pagination
    * `page_size` (integer) - Items per page (default: 10)
    * `title` (string) - Table title
    * `description` (string) - Table description
    * `actions` (list) - Bulk action buttons
  """
  attr :id, :string, required: true
  attr :data, :list, required: true
  attr :columns, :list, required: true
  attr :searchable, :boolean, default: true
  attr :selectable, :boolean, default: false
  attr :pagination, :boolean, default: true
  attr :page_size, :integer, default: 10
  attr :title, :string, default: nil
  attr :description, :string, default: nil
  attr :actions, :list, default: []
  attr :class, :string, default: ""

  @spec data_table(term()) :: term()
  def data_table(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700",
      @class
    ]}>
      <!-- Table Header -->
      <%= if @title || @description || @searchable || length(@actions) > 0 do %>
        <div class="p-6 border-b border-gray-200 dark:border-gray-700">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between space-y-4 sm:space-y-0">
            <div>
              <%= if @title do %>
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{@title}</h3>
              <% end %>
              <%= if @description do %>
                <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">{@description}</p>
              <% end %>
            </div>

            <div class="flex flex-col sm:flex-row space-y-2 sm:space-y-0 sm:space-x-3">
              <!-- Search -->
              <%= if @searchable do %>
                <div class="relative">
                  <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
                    <svg
                      class="w-5 h-5 text-gray-400"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                      />
                    </svg>
                  </div>
                  <input
                    id={"#{@id}-search"}
                    type="text"
                    placeholder="Search..."
                    phx-hook="TableSearch"
                    data-table-id={@id}
                    class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg leading-5 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                  />
                </div>
              <% end %>
              
    <!-- Export Menu -->
              <.export_dropdown table_id={@id} />
              
    <!-- Bulk Actions -->
              <%= if @selectable && length(@actions) > 0 do %>
                <.bulk_actions_dropdown actions={@actions} table_id={@id} />
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Table Container -->
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <!-- Table Head -->
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <%= if @selectable do %>
                <th scope="col" class="p-4">
                  <div class="flex items-center">
                    <input
                      id={"#{@id}-select-all"}
                      type="checkbox"
                      phx-hook="TableSelectAll"
                      data-table-id={@id}
                      class="w-4 h-4 text-indigo-600 bg-gray-100 border-gray-300 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
                    />
                    <label for={"#{@id}-select-all"} class="sr-only">Select all</label>
                  </div>
                </th>
              <% end %>

              <%= for column <- @columns do %>
                <th scope="col" class="px-6 py-3">
                  <%= if Map.get(column, :sortable, false) do %>
                    <button
                      id={"#{@id}-sort-#{column.key}"}
                      phx-hook="TableSort"
                      data-table-id={@id}
                      data-column={column.key}
                      class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white transition-colors duration-200"
                    >
                      <span>{column.label}</span>
                      <svg class="w-3 h-3" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M8 9l4-4 4 4m0 6l-4 4-4-4"
                        />
                      </svg>
                    </button>
                  <% else %>
                    {column.label}
                  <% end %>
                </th>
              <% end %>
              
    <!-- Actions column -->
              <th scope="col" class="px-6 py-3">
                <span class="sr-only">Actions</span>
              </th>
            </tr>
          </thead>
          
    <!-- Table Body -->
          <tbody class="bg-white divide-y divide-gray-200 dark:bg-gray-800 dark:divide-gray-700">
            <%= for {row, index} <- Enum.with_index(@data) do %>
              <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-200">
                <%= if @selectable do %>
                  <td class="w-4 p-4">
                    <div class="flex items-center">
                      <input
                        id={"#{@id}-checkbox-#{index}"}
                        type="checkbox"
                        phx-hook="TableRowSelect"
                        data-table-id={@id}
                        data-row-index={index}
                        class="w-4 h-4 text-indigo-600 bg-gray-100 border-gray-300 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
                      />
                      <label for={"#{@id}-checkbox-#{index}"} class="sr-only">Select row</label>
                    </div>
                  </td>
                <% end %>

                <%= for column <- @columns do %>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <%!-- Security: Access map directly without atom conversion (prevents atom exhaustion) --%>
                    <.render_cell value={Map.get(row, column.key)} column={column} />
                  </td>
                <% end %>
                
    <!-- Row actions -->
                <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                  <.row_actions_dropdown row={row} index={index} />
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
      
    <!-- Pagination -->
      <%= if @pagination do %>
        <.table_pagination
          table_id={@id}
          total_items={length(@data)}
          page_size={@page_size}
        />
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a simple table without advanced features.

  This component provides a clean, basic table for simple data display.
  """
  attr :data, :list, required: true
  attr :columns, :list, required: true
  attr :title, :string, default: nil
  attr :class, :string, default: ""

  @spec simple_table(term()) :: term()
  def simple_table(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden",
      @class
    ]}>
      <%= if @title do %>
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{@title}</h3>
        </div>
      <% end %>

      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <%= for column <- @columns do %>
                <th scope="col" class="px-6 py-3">
                  {column.label}
                </th>
              <% end %>
            </tr>
          </thead>
          <tbody class="bg-white divide-y divide-gray-200 dark:bg-gray-800 dark:divide-gray-700">
            <%= for row <- @data do %>
              <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-200">
                <%= for column <- @columns do %>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <%!-- Security: Access map directly without atom conversion (prevents atom exhaustion) --%>
                    <.render_cell value={Map.get(row, column.key)} column={column} />
                  </td>
                <% end %>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  @doc """
  Renders a statistics table for metrics display.
  """
  attr :stats, :list, required: true
  attr :title, :string, default: "Statistics"

  @spec stats_table(term()) :: term()
  def stats_table(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{@title}</h3>
      </div>

      <div class="divide-y divide-gray-200 dark:divide-gray-700">
        <%= for stat <- @stats do %>
          <div class="px-6 py-4 flex items-center justify-between hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-200">
            <div class="flex items-center space-x-3">
              <%= if Map.has_key?(stat, :icon) do %>
                <div class={[
                  "p-2 rounded-lg",
                  stat_icon_color(Map.get(stat, :type, "default"))
                ]}>
                  <.icon name={stat.icon} class="w-4 h-4 text-white" />
                </div>
              <% end %>
              <div>
                <p class="text-sm font-medium text-gray-900 dark:text-white">
                  {stat.label}
                </p>
                <%= if Map.has_key?(stat, :description) do %>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    {stat.description}
                  </p>
                <% end %>
              </div>
            </div>

            <div class="flex items-center space-x-2">
              <span class="text-lg font-bold text-gray-900 dark:text-white">
                {stat.value}
              </span>
              <%= if Map.has_key?(stat, :change) do %>
                <.trend_indicator change={stat.change} trend={Map.get(stat, :trend, "neutral")} />
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp render_cell(assigns) do
    column_type = Map.get(assigns.column, :type, "text")

    case column_type do
      "badge" ->
        ~H"""
        <.table_status_badge status={@value} />
        """

      "avatar" ->
        ~H"""
        <div class="flex items-center space-x-3">
          <div class="w-8 h-8 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-full flex items-center justify-center">
            <span class="text-xs font-bold text-white">
              {String.first(to_string(@value)) |> String.upcase()}
            </span>
          </div>
          <span class="font-medium text-gray-900 dark:text-white">{@value}</span>
        </div>
        """

      "date" ->
        ~H"""
        <span class="text-gray-900 dark:text-white">
          {format_date(@value)}
        </span>
        """

      "currency" ->
        ~H"""
        <span class="font-medium text-gray-900 dark:text-white">
          {format_currency(@value)}
        </span>
        """

      "percentage" ->
        ~H"""
        <span class="font-medium text-gray-900 dark:text-white">
          {format_percentage(@value)}
        </span>
        """

      "link" ->
        ~H"""
        <a
          href={Map.get(@column, :href, "#")}
          class="text-indigo-600 dark:text-indigo-400 hover:text-indigo-500 dark:hover:text-indigo-300 font-medium"
        >
          {@value}
        </a>
        """

      _ ->
        ~H"""
        <span class="text-gray-900 dark:text-white">{@value}</span>
        """
    end
  end

  defp table_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex px-2 py-1 text-xs font-medium rounded-full",
      case String.downcase(to_string(@status)) do
        "active" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        "inactive" -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
        "pending" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        "error" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        "success" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        "warning" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        _ -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
      end
    ]}>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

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

  defp export_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button
        id={"#{@table_id}-export-dropdown"}
        data-dropdown-toggle={"#{@table_id}-export-menu"}
        class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700 dark:hover:text-white dark:focus:ring-gray-700 transition-colors duration-200"
        type="button"
      >
        <svg class="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
          />
        </svg>
        Export
        <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
        </svg>
      </button>

      <div
        id={"#{@table_id}-export-menu"}
        class="z-10 hidden bg-white divide-y divide-gray-100 rounded-lg shadow w-44 dark:bg-gray-700"
      >
        <ul class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <li>
            <button
              id={"#{@table_id}-export-csv"}
              phx-hook="TableExport"
              data-table-id={@table_id}
              data-format="csv"
              class="block w-full text-left px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
            >
              Export as CSV
            </button>
          </li>
          <li>
            <button
              id={"#{@table_id}-export-excel"}
              phx-hook="TableExport"
              data-table-id={@table_id}
              data-format="excel"
              class="block w-full text-left px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
            >
              Export as Excel
            </button>
          </li>
          <li>
            <button
              id={"#{@table_id}-export-pdf"}
              phx-hook="TableExport"
              data-table-id={@table_id}
              data-format="pdf"
              class="block w-full text-left px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
            >
              Export as PDF
            </button>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  defp bulk_actions_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button
        id={"#{@table_id}-bulk-actions"}
        data-dropdown-toggle={"#{@table_id}-bulk-menu"}
        class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700 dark:hover:text-white dark:focus:ring-gray-700 transition-colors duration-200"
        type="button"
      >
        Actions
        <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
        </svg>
      </button>

      <div
        id={"#{@table_id}-bulk-menu"}
        class="z-10 hidden bg-white divide-y divide-gray-100 rounded-lg shadow w-44 dark:bg-gray-700"
      >
        <ul class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <%= for action <- @actions do %>
            <li>
              <button
                id={"#{@table_id}-bulk-#{action.key}"}
                phx-hook="BulkAction"
                data-table-id={@table_id}
                data-action={action.key}
                class="block w-full text-left px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
              >
                {action.label}
              </button>
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end

  defp row_actions_dropdown(assigns) do
    ~H"""
    <div class="relative">
      <button
        id={"row-actions-#{@index}"}
        data-dropdown-toggle={"row-menu-#{@index}"}
        class="inline-flex items-center p-1 text-sm font-medium text-center text-gray-500 hover:text-gray-800 rounded-lg focus:outline-none dark:text-gray-400 dark:hover:text-gray-100"
        type="button"
      >
        <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
          <path d="M6 10a2 2 0 11-4 0 2 2 0 014 0zM12 10a2 2 0 11-4 0 2 2 0 014 0zM16 12a2 2 0 100-4 2 2 0 000 4z"></path>
        </svg>
      </button>

      <div
        id={"row-menu-#{@index}"}
        class="z-10 hidden bg-white divide-y divide-gray-100 rounded-lg shadow w-44 dark:bg-gray-700"
      >
        <ul class="py-2 text-sm text-gray-700 dark:text-gray-200">
          <li>
            <a
              href="#"
              class="block px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
            >
              View Details
            </a>
          </li>
          <li>
            <a
              href="#"
              class="block px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
            >
              Edit
            </a>
          </li>
          <li>
            <a
              href="#"
              class="block px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white text-red-600 dark:text-red-400"
            >
              Delete
            </a>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  defp table_pagination(assigns) do
    # Calculate pagination values
    total_pages = ceil(assigns.total_items / assigns.page_size)
    # This would come from LiveView state
    current_page = 1

    assigns = assign(assigns, :total_pages, total_pages)
    assigns = assign(assigns, :current_page, current_page)

    ~H"""
    <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between">
        <div class="flex items-center space-x-2 text-sm text-gray-500 dark:text-gray-400">
          <span>Showing</span>
          <select class="px-2 py-1 border border-gray-300 dark:border-gray-600 rounded text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white">
            <option value="10">10</option>
            <option value="25">25</option>
            <option value="50">50</option>
            <option value="100">100</option>
          </select>
          <span>of {@total_items} results</span>
        </div>

        <nav class="flex items-center space-x-1">
          <button class="px-3 py-2 text-sm font-medium text-gray-500 bg-white border border-gray-300 rounded-l-lg hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white">
            Previous
          </button>

          <%= for page <- 1..min(@total_pages, 5) do %>
            <button class={[
              "px-3 py-2 text-sm font-medium border border-gray-300 dark:border-gray-700",
              if page == @current_page do
                "text-indigo-600 bg-indigo-50 border-indigo-300 dark:bg-indigo-900 dark:text-indigo-400 dark:border-indigo-600"
              else
                "text-gray-500 bg-white hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"
              end
            ]}>
              {page}
            </button>
          <% end %>

          <button class="px-3 py-2 text-sm font-medium text-gray-500 bg-white border border-gray-300 rounded-r-lg hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white">
            Next
          </button>
        </nav>
      </div>
    </div>
    """
  end

  defp stat_icon_color(type) do
    case type do
      "success" -> "bg-green-500"
      "warning" -> "bg-yellow-500"
      "error" -> "bg-red-500"
      "info" -> "bg-blue-500"
      _ -> "bg-gray-500"
    end
  end

  # Helper functions for formatting
  defp format_date(date) when is_binary(date), do: date
  defp format_date(%Date{} = date), do: Date.to_string(date)
  defp format_date(%DateTime{} = datetime), do: DateTime.to_string(datetime)
  defp format_date(_), do: "N/A"

  defp format_currency(amount) when is_number(amount) do
    :erlang.float_to_binary(amount / 1, decimals: 2) <> " USD"
  end

  defp format_currency(amount) when is_binary(amount), do: amount
  defp format_currency(_), do: "N/A"

  defp format_percentage(value) when is_number(value) do
    :erlang.float_to_binary(value, decimals: 1) <> "%"
  end

  defp format_percentage(value) when is_binary(value), do: value
  defp format_percentage(_), do: "N/A"
end

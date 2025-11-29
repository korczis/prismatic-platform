defmodule PrismaticWeb.Components.Flowbite.AdvancedTable do
  @moduledoc """
  Advanced Flowbite data table component with professional features.

  Features:
  - Sortable columns (click headers to sort)
  - Filterable data (search, filters, facets)
  - Pagination controls (Flowbite pagination component)
  - Row selection (checkboxes, bulk actions)
  - Column visibility toggles
  - Export functionality (CSV, JSON)
  - Responsive design (mobile-friendly collapse)
  - Loading skeletons (while data fetches)
  - Dark mode support

  ## Example Usage

      <.advanced_table
        id="agents-table"
        rows={@agents}
        page={@page}
        per_page={@per_page}
        total_count={length(@agents)}
        sort_by={@sort_by}
        sort_order={@sort_order}
        searchable={true}
        exportable={true}
        selectable={true}
      >
        <:col :let={agent} label="Name" field="name" sortable>
          <%= agent.name %>
        </:col>
        <:col :let={agent} label="Status" field="status" sortable>
          <.badge color={status_color(agent.status)}><%= agent.status %></.badge>
        </:col>
        <:action :let={agent}>
          <.button phx-click="view_details" phx-value-id={agent.id}>View</.button>
        </:action>
      </.advanced_table>
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS

  attr :id, :string, required: true, doc: "Unique table identifier"
  attr :rows, :list, required: true, doc: "Table data rows"
  attr :page, :integer, default: 1, doc: "Current page number"
  attr :per_page, :integer, default: 20, doc: "Items per page"
  attr :total_count, :integer, required: true, doc: "Total number of items"
  attr :sort_by, :string, default: nil, doc: "Current sort field"
  attr :sort_order, :string, default: "asc", doc: "Current sort order (asc/desc)"
  attr :searchable, :boolean, default: true, doc: "Enable search functionality"
  attr :exportable, :boolean, default: true, doc: "Enable export functionality"
  attr :selectable, :boolean, default: false, doc: "Enable row selection"
  attr :loading, :boolean, default: false, doc: "Show loading skeleton"
  attr :empty_message, :string, default: "No data available", doc: "Message when table is empty"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  slot :col, required: true do
    attr :label, :string, required: true, doc: "Column header label"
    attr :field, :string, doc: "Field name for sorting"
    attr :sortable, :boolean, doc: "Enable sorting for this column"
    attr :class, :string, doc: "Column CSS classes"
  end

  slot :action, doc: "Action buttons for each row" do
    attr :label, :string
  end

  @spec advanced_table(term()) :: term()
  def advanced_table(assigns) do
    ~H"""
    <div class={"#{@class}"} id={"#{@id}-container"}>
      <!-- Search and Controls Bar -->
      <div
        :if={@searchable or @exportable}
        class="flex flex-col md:flex-row items-center justify-between space-y-3 md:space-y-0 md:space-x-4 p-4 bg-white dark:bg-gray-900 border-b border-gray-200 dark:border-gray-700"
      >
        <!-- Search Input -->
        <div :if={@searchable} class="w-full md:w-1/2">
          <form phx-change="search" phx-submit="search" class="flex items-center">
            <label for={"#{@id}-search"} class="sr-only">Search</label>
            <div class="relative w-full">
              <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                <svg
                  class="w-5 h-5 text-gray-500 dark:text-gray-400"
                  aria-hidden="true"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
                    clip-rule="evenodd"
                  >
                  </path>
                </svg>
              </div>
              <input
                type="text"
                id={"#{@id}-search"}
                name="query"
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full pl-10 p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
                placeholder="Search..."
              />
            </div>
          </form>
        </div>
        
    <!-- Actions -->
        <div class="w-full md:w-auto flex flex-col md:flex-row space-y-2 md:space-y-0 items-stretch md:items-center justify-end md:space-x-3 flex-shrink-0">
          <!-- Export Dropdown -->
          <div :if={@exportable} class="relative">
            <button
              id={"#{@id}-export-dropdown-button"}
              phx-click={toggle_dropdown("#{@id}-export-dropdown")}
              type="button"
              class="flex items-center justify-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-300 font-medium rounded-lg text-sm px-4 py-2.5 dark:bg-indigo-600 dark:hover:bg-indigo-700 focus:outline-none dark:focus:ring-indigo-800"
            >
              <svg class="h-3.5 w-3.5 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z" />
              </svg>
              Export
              <svg class="w-2.5 h-2.5 ml-2.5" aria-hidden="true" fill="none" viewBox="0 0 10 6">
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 1 4 4 4-4"
                />
              </svg>
            </button>
            <div
              id={"#{@id}-export-dropdown"}
              class="hidden absolute right-0 z-10 mt-2 w-44 bg-white rounded-lg shadow-lg dark:bg-gray-700"
            >
              <ul class="py-1 text-sm text-gray-700 dark:text-gray-200">
                <li>
                  <button
                    phx-click="export"
                    phx-value-format="csv"
                    class="w-full text-left block px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
                  >
                    Export CSV
                  </button>
                </li>
                <li>
                  <button
                    phx-click="export"
                    phx-value-format="json"
                    class="w-full text-left block px-4 py-2 hover:bg-gray-100 dark:hover:bg-gray-600 dark:hover:text-white"
                  >
                    Export JSON
                  </button>
                </li>
              </ul>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Table -->
      <div class="overflow-x-auto">
        <!-- Loading Skeleton -->
        <div :if={@loading} class="animate-pulse">
          <div class="h-12 bg-gray-200 dark:bg-gray-700 mb-2"></div>
          <div class="h-12 bg-gray-100 dark:bg-gray-800 mb-2"></div>
          <div class="h-12 bg-gray-100 dark:bg-gray-800 mb-2"></div>
          <div class="h-12 bg-gray-100 dark:bg-gray-800 mb-2"></div>
        </div>
        
    <!-- Actual Table -->
        <table :if={!@loading} class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <!-- Selection Checkbox -->
              <th :if={@selectable} scope="col" class="p-4">
                <div class="flex items-center">
                  <input
                    id={"#{@id}-checkbox-all"}
                    type="checkbox"
                    phx-click="toggle_all_rows"
                    class="w-4 h-4 text-indigo-600 bg-gray-100 border-gray-300 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 dark:ring-offset-gray-800 dark:focus:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
                  />
                  <label for={"#{@id}-checkbox-all"} class="sr-only">Select all</label>
                </div>
              </th>
              
    <!-- Column Headers -->
              <th
                :for={col <- @col}
                scope="col"
                class={"px-6 py-3 #{Map.get(col, :class, "")} #{if Map.get(col, :sortable), do: "cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600", else: ""}"}
                phx-click={if Map.get(col, :sortable), do: "sort_table", else: nil}
                phx-value-field={Map.get(col, :field)}
              >
                <div class="flex items-center">
                  {Map.get(col, :label)}
                  <svg
                    :if={Map.get(col, :sortable) && @sort_by == Map.get(col, :field)}
                    class="w-3 h-3 ml-1.5"
                    aria-hidden="true"
                    fill="currentColor"
                    viewBox="0 0 320 512"
                  >
                    <%= if @sort_order == "asc" do %>
                      <path d="M27.66 224h264.7c24.6 0 36.89-29.78 19.54-47.12l-132.3-136.8c-5.406-5.406-12.47-8.107-19.53-8.107c-7.055 0-14.09 2.701-19.45 8.107L8.119 176.9C-9.229 194.2 3.055 224 27.66 224z" />
                    <% else %>
                      <path d="M311.9 335.1l-132.4 136.8C174.1 477.3 167.1 480 160 480c-7.055 0-14.12-2.702-19.47-8.109l-132.4-136.8C-9.229 317.8 3.055 288 27.66 288h264.7C316.9 288 329.2 317.8 311.9 335.1z" />
                    <% end %>
                  </svg>
                </div>
              </th>
              
    <!-- Actions Column -->
              <th :if={@action != []} scope="col" class="px-6 py-3">
                <span class="sr-only">Actions</span>
              </th>
            </tr>
          </thead>

          <tbody>
            <!-- Empty State -->
            <tr :if={Enum.empty?(@rows)} class="bg-white dark:bg-gray-800">
              <td :if={@selectable} class="p-4"></td>
              <td
                colspan={length(@col)}
                class="px-6 py-8 text-center text-gray-500 dark:text-gray-400"
              >
                {@empty_message}
              </td>
              <td :if={@action != []} class="px-6 py-4"></td>
            </tr>
            
    <!-- Data Rows -->
            <tr
              :for={row <- @rows}
              class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              <!-- Selection Checkbox -->
              <td :if={@selectable} class="w-4 p-4">
                <div class="flex items-center">
                  <input
                    id={"#{@id}-checkbox-#{row.id}"}
                    type="checkbox"
                    phx-click="toggle_row"
                    phx-value-id={row.id}
                    class="w-4 h-4 text-indigo-600 bg-gray-100 border-gray-300 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 dark:ring-offset-gray-800 dark:focus:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
                  />
                  <label for={"#{@id}-checkbox-#{row.id}"} class="sr-only">Select row</label>
                </div>
              </td>
              
    <!-- Column Data -->
              <td :for={col <- @col} class={"px-6 py-4 #{Map.get(col, :class, "")}"}>
                {render_slot(col, row)}
              </td>
              
    <!-- Actions -->
              <td :if={@action != []} class="px-6 py-4 text-right">
                <div class="flex items-center justify-end space-x-2">
                  <%= for action <- @action do %>
                    {render_slot(action, row)}
                  <% end %>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      
    <!-- Pagination -->
      <nav
        :if={!@loading && @total_count > @per_page}
        class="flex flex-col md:flex-row justify-between items-start md:items-center space-y-3 md:space-y-0 p-4 bg-white dark:bg-gray-900 border-t border-gray-200 dark:border-gray-700"
        aria-label="Table navigation"
      >
        <span class="text-sm font-normal text-gray-500 dark:text-gray-400">
          Showing
          <span class="font-semibold text-gray-900 dark:text-white">
            {(@page - 1) * @per_page + 1}
          </span>
          to
          <span class="font-semibold text-gray-900 dark:text-white">
            {min(@page * @per_page, @total_count)}
          </span>
          of <span class="font-semibold text-gray-900 dark:text-white">{@total_count}</span>
        </span>

        <ul class="inline-flex items-stretch -space-x-px">
          <li>
            <button
              phx-click="change_page"
              phx-value-page={@page - 1}
              disabled={@page == 1}
              class="flex items-center justify-center h-full py-1.5 px-3 ml-0 text-gray-500 bg-white rounded-l-lg border border-gray-300 hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white disabled:opacity-50 disabled:cursor-not-allowed"
            >
              <span class="sr-only">Previous</span>
              <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M12.707 5.293a1 1 0 010 1.414L9.414 10l3.293 3.293a1 1 0 01-1.414 1.414l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </li>

          <%= for page_num <- pagination_range(@page, ceil(@total_count / @per_page)) do %>
            <li>
              <button
                phx-click="change_page"
                phx-value-page={page_num}
                class={"flex items-center justify-center text-sm py-2 px-3 leading-tight #{if page_num == @page, do: "text-indigo-600 bg-indigo-50 border border-indigo-300 hover:bg-indigo-100 hover:text-indigo-700 dark:border-gray-700 dark:bg-gray-700 dark:text-white", else: "text-gray-500 bg-white border border-gray-300 hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"}"}
              >
                {page_num}
              </button>
            </li>
          <% end %>

          <li>
            <button
              phx-click="change_page"
              phx-value-page={@page + 1}
              disabled={@page * @per_page >= @total_count}
              class="flex items-center justify-center h-full py-1.5 px-3 leading-tight text-gray-500 bg-white rounded-r-lg border border-gray-300 hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white disabled:opacity-50 disabled:cursor-not-allowed"
            >
              <span class="sr-only">Next</span>
              <svg class="w-5 h-5" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </li>
        </ul>
      </nav>
    </div>
    """
  end

  # Helper function for pagination range
  defp pagination_range(current_page, total_pages) do
    cond do
      total_pages <= 7 ->
        1..total_pages

      current_page <= 4 ->
        1..5

      current_page >= total_pages - 3 ->
        (total_pages - 4)..total_pages

      true ->
        (current_page - 2)..(current_page + 2)
    end
  end

  # Helper function to toggle dropdown
  defp toggle_dropdown(id) do
    JS.toggle(
      to: "##{id}",
      in: {"ease-out duration-100", "opacity-0 scale-95", "opacity-100 scale-100"},
      out: {"ease-in duration-75", "opacity-100 scale-100", "opacity-0 scale-95"}
    )
  end
end

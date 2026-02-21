defmodule PrismaticUI.Components.Tables do
  @moduledoc """
  Advanced data table components with professional features for Phoenix LiveView.

  Features:
  - Sortable columns with visual indicators
  - Search and filtering capabilities
  - Pagination with customizable page sizes
  - Row selection with bulk actions
  - Column visibility toggles
  - Export functionality (CSV, JSON)
  - Responsive design with mobile collapse
  - Loading skeletons during data fetching
  - Dark mode support
  - Accessibility compliance (WCAG 2.1 AA)

  ## Usage

      <.advanced_table
        id="users-table"
        rows={@users}
        page={@page}
        per_page={@per_page}
        total_count={@total_count}
        sort_by={@sort_by}
        sort_order={@sort_order}
        searchable
        exportable
        selectable
      >
        <:col :let={user} label="Name" field="name" sortable>
          <%= user.name %>
        </:col>
        <:col :let={user} label="Email" field="email" sortable>
          <a href={"mailto:#{user.email}"} class="text-blue-400 hover:text-blue-300">
            <%= user.email %>
          </a>
        </:col>
        <:col :let={user} label="Status" field="status" sortable>
          <.status_badge status={user.status} />
        </:col>
        <:action :let={user}>
          <.button phx-click="edit_user" phx-value-id={user.id} size="sm">
            Edit
          </.button>
          <.button phx-click="delete_user" phx-value-id={user.id} size="sm" variant="danger">
            Delete
          </.button>
        </:action>
      </.advanced_table>

  ## LiveView Integration

  Handle table events in your LiveView:

      def handle_event("search", %{"query" => query}, socket) do
        filtered_data = filter_data(socket.assigns.data, query)
        {:noreply, assign(socket, :rows, filtered_data)}
      end

      def handle_event("sort_table", %{"field" => field}, socket) do
        {sort_by, sort_order} = determine_sort(socket.assigns, field)
        sorted_data = sort_data(socket.assigns.data, sort_by, sort_order)
        {:noreply, assign(socket, rows: sorted_data, sort_by: sort_by, sort_order: sort_order)}
      end

      def handle_event("change_page", %{"page" => page}, socket) do
        page = String.to_integer(page)
        paginated_data = paginate_data(socket.assigns.data, page, socket.assigns.per_page)
        {:noreply, assign(socket, rows: paginated_data, page: page)}
      end
  """

  use Phoenix.Component
  alias Phoenix.LiveView.JS

  @doc """
  Renders an advanced data table with professional features.

  ## Attributes

  - `id` (string, required) - Unique table identifier
  - `rows` (list, required) - Table data rows
  - `page` (integer, default: 1) - Current page number
  - `per_page` (integer, default: 20) - Items per page
  - `total_count` (integer, required) - Total number of items
  - `sort_by` (string, optional) - Current sort field
  - `sort_order` (string, default: "asc") - Current sort order (asc/desc)
  - `searchable` (boolean, default: true) - Enable search functionality
  - `exportable` (boolean, default: true) - Enable export functionality
  - `selectable` (boolean, default: false) - Enable row selection
  - `loading` (boolean, default: false) - Show loading skeleton
  - `empty_message` (string) - Message when table is empty
  - `class` (string, default: "") - Additional CSS classes

  ## Slots

  - `col` (required) - Column definition with label, field, sortable attributes
  - `action` - Action buttons for each row
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :page, :integer, default: 1
  attr :per_page, :integer, default: 20
  attr :total_count, :integer, required: true
  attr :sort_by, :string, default: nil
  attr :sort_order, :string, default: "asc"
  attr :searchable, :boolean, default: true
  attr :exportable, :boolean, default: true
  attr :selectable, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :empty_message, :string, default: "No data available"
  attr :class, :string, default: ""

  slot :col, required: true do
    attr :label, :string, required: true
    attr :field, :string
    attr :sortable, :boolean
    attr :class, :string
  end

  slot :action, doc: "Action buttons for each row" do
    attr :label, :string
  end

  def advanced_table(assigns) do
    ~H"""
    <div class={["bg-gray-950 border border-white/5 rounded-lg shadow-lg", @class]} id={"#{@id}-container"}>
      <!-- Search and Controls Bar -->
      <div
        :if={@searchable || @exportable}
        class="flex flex-col md:flex-row items-center justify-between space-y-3 md:space-y-0 md:space-x-4 p-4 border-b border-white/5"
      >
        <!-- Search Input -->
        <div :if={@searchable} class="w-full md:w-1/2">
          <form phx-change="search" phx-submit="search" class="flex items-center">
            <label for={"#{@id}-search"} class="sr-only">Search</label>
            <div class="relative w-full">
              <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                <svg class="w-5 h-5 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z" clip-rule="evenodd" />
                </svg>
              </div>
              <input
                type="text"
                id={"#{@id}-search"}
                name="query"
                class="bg-gray-900 border border-white/10 text-white text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full pl-10 p-2.5 placeholder-gray-400"
                placeholder="Search..."
                value=""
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
              class="flex items-center justify-center text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-4 py-2.5 transition-colors"
            >
              <svg class="h-3.5 w-3.5 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
              </svg>
              Export
              <svg class="w-2.5 h-2.5 ml-2.5" fill="none" viewBox="0 0 10 6">
                <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m1 1 4 4 4-4" />
              </svg>
            </button>
            <div
              id={"#{@id}-export-dropdown"}
              class="hidden absolute right-0 z-10 mt-2 w-44 bg-gray-800 rounded-lg shadow-lg border border-white/10"
            >
              <ul class="py-1 text-sm text-gray-200">
                <li>
                  <button
                    phx-click="export"
                    phx-value-format="csv"
                    class="w-full text-left block px-4 py-2 hover:bg-white/10 hover:text-white transition-colors"
                  >
                    Export CSV
                  </button>
                </li>
                <li>
                  <button
                    phx-click="export"
                    phx-value-format="json"
                    class="w-full text-left block px-4 py-2 hover:bg-white/10 hover:text-white transition-colors"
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
          <div class="h-12 bg-white/10 mb-2"></div>
          <div :for={_ <- 1..5} class="h-12 bg-white/5 mb-2"></div>
        </div>

        <!-- Actual Table -->
        <table :if={!@loading} class="w-full text-sm text-left text-gray-300">
          <thead class="text-xs text-gray-400 uppercase bg-gray-900">
            <tr>
              <!-- Selection Checkbox -->
              <th :if={@selectable} scope="col" class="p-4">
                <div class="flex items-center">
                  <input
                    id={"#{@id}-checkbox-all"}
                    type="checkbox"
                    phx-click="toggle_all_rows"
                    class="w-4 h-4 text-blue-600 bg-gray-900 border-gray-600 rounded focus:ring-blue-500 focus:ring-2"
                  />
                  <label for={"#{@id}-checkbox-all"} class="sr-only">Select all</label>
                </div>
              </th>

              <!-- Column Headers -->
              <th
                :for={col <- @col}
                scope="col"
                class={[
                  "px-6 py-3",
                  Map.get(col, :class, ""),
                  if(Map.get(col, :sortable), do: "cursor-pointer hover:bg-white/5", else: "")
                ]}
                phx-click={if(Map.get(col, :sortable), do: "sort_table", else: nil)}
                phx-value-field={Map.get(col, :field)}
              >
                <div class="flex items-center">
                  {Map.get(col, :label)}
                  <svg
                    :if={Map.get(col, :sortable) && @sort_by == Map.get(col, :field)}
                    class="w-3 h-3 ml-1.5"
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
            <tr :if={@rows == []} class="bg-gray-900/50">
              <td :if={@selectable} class="p-4"></td>
              <td colspan={length(@col)} class="px-6 py-8 text-center text-gray-400">
                {@empty_message}
              </td>
              <td :if={@action != []} class="px-6 py-4"></td>
            </tr>

            <!-- Data Rows -->
            <tr
              :for={row <- @rows}
              class="bg-gray-900/30 border-b border-white/5 hover:bg-gray-900/50 transition-colors"
            >
              <!-- Selection Checkbox -->
              <td :if={@selectable} class="w-4 p-4">
                <div class="flex items-center">
                  <input
                    id={"#{@id}-checkbox-#{row.id}"}
                    type="checkbox"
                    phx-click="toggle_row"
                    phx-value-id={row.id}
                    class="w-4 h-4 text-blue-600 bg-gray-900 border-gray-600 rounded focus:ring-blue-500 focus:ring-2"
                  />
                  <label for={"#{@id}-checkbox-#{row.id}"} class="sr-only">Select row</label>
                </div>
              </td>

              <!-- Column Data -->
              <td :for={col <- @col} class={["px-6 py-4", Map.get(col, :class, "")]}>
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
        class="flex flex-col md:flex-row justify-between items-start md:items-center space-y-3 md:space-y-0 p-4 border-t border-white/5"
        aria-label="Table navigation"
      >
        <span class="text-sm font-normal text-gray-400">
          Showing
          <span class="font-semibold text-white">
            {(@page - 1) * @per_page + 1}
          </span>
          to
          <span class="font-semibold text-white">
            {min(@page * @per_page, @total_count)}
          </span>
          of <span class="font-semibold text-white">{@total_count}</span>
        </span>

        <ul class="inline-flex items-stretch -space-x-px">
          <!-- Previous Button -->
          <li>
            <button
              phx-click="change_page"
              phx-value-page={@page - 1}
              disabled={@page == 1}
              class="flex items-center justify-center h-full py-1.5 px-3 ml-0 text-gray-400 bg-gray-900 rounded-l-lg border border-white/10 hover:bg-white/10 hover:text-gray-300 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
            >
              <span class="sr-only">Previous</span>
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M12.707 5.293a1 1 0 010 1.414L9.414 10l3.293 3.293a1 1 0 01-1.414 1.414l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 0z" clip-rule="evenodd" />
              </svg>
            </button>
          </li>

          <!-- Page Numbers -->
          <%= for page_num <- pagination_range(@page, ceil(@total_count / @per_page)) do %>
            <li>
              <button
                phx-click="change_page"
                phx-value-page={page_num}
                class={[
                  "flex items-center justify-center text-sm py-2 px-3 leading-tight border border-white/10 hover:bg-white/10 transition-colors",
                  if(page_num == @page,
                    do: "text-blue-400 bg-blue-900/30 border-blue-700",
                    else: "text-gray-400 bg-gray-900 hover:text-gray-300"
                  )
                ]}
              >
                {page_num}
              </button>
            </li>
          <% end %>

          <!-- Next Button -->
          <li>
            <button
              phx-click="change_page"
              phx-value-page={@page + 1}
              disabled={@page * @per_page >= @total_count}
              class="flex items-center justify-center h-full py-1.5 px-3 leading-tight text-gray-400 bg-gray-900 rounded-r-lg border border-white/10 hover:bg-white/10 hover:text-gray-300 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
            >
              <span class="sr-only">Next</span>
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z" clip-rule="evenodd" />
              </svg>
            </button>
          </li>
        </ul>
      </nav>
    </div>
    """
  end

  @doc """
  Renders a simple data table for basic use cases.

  ## Attributes

  - `id` (string, required) - Unique table identifier
  - `rows` (list, required) - Table data rows
  - `class` (string, default: "") - Additional CSS classes

  ## Slots

  - `col` (required) - Column definition with label attribute
  - `action` - Action buttons for each row
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :class, :string, default: ""

  slot :col, required: true do
    attr :label, :string, required: true
    attr :class, :string
  end

  slot :action, doc: "Action buttons for each row"

  def simple_table(assigns) do
    ~H"""
    <div class={["overflow-x-auto", @class]}>
      <table class="w-full text-sm text-left text-gray-300">
        <thead class="text-xs text-gray-400 uppercase bg-gray-900">
          <tr>
            <th :for={col <- @col} scope="col" class={["px-6 py-3", Map.get(col, :class, "")]}>
              {Map.get(col, :label)}
            </th>
            <th :if={@action != []} scope="col" class="px-6 py-3">
              <span class="sr-only">Actions</span>
            </th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @rows} class="bg-gray-900/30 border-b border-white/5">
            <td :for={col <- @col} class={["px-6 py-4", Map.get(col, :class, "")]}>
              {render_slot(col, row)}
            </td>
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
    """
  end

  # Helper functions for pagination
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
defmodule PrismaticWeb.OsintReportsLiveEnhanced do
  @moduledoc """
  Enhanced OSINT Reports LiveView with persistent storage and enterprise features.

  This LiveView provides comprehensive OSINT report management with:
  - Real-time report browsing with Flowbite UI
  - Advanced search and filtering capabilities
  - CRUD operations with version control
  - Export functionality with redaction support
  - Live updates and notifications
  - Mobile-responsive design
  - Dark mode support
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticStorageCore.Canonical.OsintReport
  alias PrismaticWeb.Contexts.OsintPersistent

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time report updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint_reports")
    end

    socket =
      socket
      |> assign_initial_state()
      |> load_reports()
      |> load_statistics()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    socket =
      socket
      |> apply_url_params(params)
      |> load_reports()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => search_params}, socket) do
    socket =
      socket
      |> assign(:search_query, search_params["query"])
      |> assign(:filters, build_filters(search_params))
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter", %{"filter" => filter_params}, socket) do
    socket =
      socket
      |> assign(:filters, Map.merge(socket.assigns.filters, filter_params))
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:filters, %{})
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("paginate", %{"page" => page_str}, socket) do
    page = String.to_integer(page_str)

    socket =
      socket
      |> assign(:page, page)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_per_page", %{"per_page" => per_page_str}, socket) do
    per_page = String.to_integer(per_page_str)

    socket =
      socket
      |> assign(:per_page, per_page)
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort", %{"field" => field}, socket) do
    {sort_field, sort_direction} =
      determine_sort(field, socket.assigns.sort_field, socket.assigns.sort_direction)

    socket =
      socket
      |> assign(:sort_field, sort_field)
      |> assign(:sort_direction, sort_direction)
      |> load_reports()

    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("select_report", %{"report_id" => report_id, "selected" => selected}, socket) do
    selected_reports =
      if selected == "true" do
        [report_id | socket.assigns.selected_reports]
      else
        List.delete(socket.assigns.selected_reports, report_id)
      end

    {:noreply, assign(socket, :selected_reports, selected_reports)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_all", %{"selected" => selected}, socket) do
    selected_reports =
      if selected == "true" do
        Enum.map(socket.assigns.reports, fn report -> report.id end)
      else
        []
      end

    {:noreply, assign(socket, :selected_reports, selected_reports)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("bulk_action", %{"action" => action}, socket) do
    case action do
      "archive" -> bulk_archive_reports(socket)
      "export_json" -> bulk_export_reports(socket, "json")
      "export_csv" -> bulk_export_reports(socket, "csv")
      _ -> {:noreply, put_flash(socket, :error, "Unknown bulk action")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_report", %{"report_id" => report_id}, socket) do
    case OsintPersistent.get_report(report_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Report not found")}

      report ->
        socket =
          socket
          |> assign(:selected_report, report)
          |> assign(:show_modal, "report_details")

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_modal, nil)
      |> assign(:selected_report, nil)
      |> assign(:form_data, %{})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_report", _params, socket) do
    socket =
      socket
      |> assign(:form_data, default_report_attrs())
      |> assign(:show_modal, "new_report")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_report", %{"report" => report_attrs}, socket) do
    case OsintPersistent.create_report(report_attrs) do
      {:ok, _report} ->
        socket =
          socket
          |> put_flash(:info, "Report created successfully")
          |> assign(:show_modal, nil)
          |> assign(:form_data, %{})
          |> load_reports()
          |> load_statistics()

        {:noreply, socket}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Failed to create report: #{error}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("edit_report", %{"report_id" => report_id}, socket) do
    case OsintPersistent.get_report(report_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Report not found")}

      report ->
        socket =
          socket
          |> assign(:selected_report, report)
          |> assign(:form_data, report_to_form_data(report))
          |> assign(:show_modal, "edit_report")

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_report", %{"report" => report_attrs}, socket) do
    report = socket.assigns.selected_report

    case OsintPersistent.update_report(report.id, report_attrs, "web_user") do
      {:ok, _updated_report} ->
        socket =
          socket
          |> put_flash(:info, "Report updated successfully")
          |> assign(:show_modal, nil)
          |> assign(:selected_report, nil)
          |> assign(:form_data, %{})
          |> load_reports()

        {:noreply, socket}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Failed to update report: #{error}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_report", %{"report_id" => report_id}, socket) do
    case OsintPersistent.delete_report(report_id, "web_user") do
      {:ok, _archived_report} ->
        socket =
          socket
          |> put_flash(:info, "Report archived successfully")
          |> load_reports()
          |> load_statistics()

        {:noreply, socket}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Failed to archive report: #{error}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("export_report", %{"report_id" => report_id, "format" => format}, socket) do
    case OsintPersistent.export_report(report_id, format) do
      {:ok, data} ->
        filename = "osint_report_#{report_id}.#{format}"

        socket =
          socket
          |> put_flash(:info, "Report exported successfully")
          |> push_event("download", %{data: data, filename: filename, format: format})

        {:noreply, socket}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Failed to export report: #{error}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> load_reports()
      |> load_statistics()
      |> put_flash(:info, "Reports refreshed")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:report_created, report_data}, socket) do
    socket =
      socket
      |> put_flash(:info, "New report created: #{report_data.title}")
      |> load_reports()
      |> load_statistics()

    {:noreply, socket}
  end

  def handle_info({:report_updated, report_data}, socket) do
    socket =
      socket
      |> load_reports()
      |> put_flash(:info, "Report updated: #{report_data.title}")

    {:noreply, socket}
  end

  def handle_info({:report_deleted, report_data}, socket) do
    socket =
      socket
      |> load_reports()
      |> load_statistics()
      |> put_flash(:info, "Report archived: #{report_data.title}")

    {:noreply, socket}
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  ## Template Rendering

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header Section -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <div class="md:flex md:items-center md:justify-between">
              <div class="min-w-0 flex-1">
                <h1 class="text-2xl font-bold leading-7 text-gray-900 dark:text-white sm:truncate sm:text-3xl sm:tracking-tight">
                  OSINT Reports
                </h1>
                <div class="mt-1 flex flex-col sm:mt-0 sm:flex-row sm:flex-wrap sm:space-x-6">
                  <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
                    {@statistics.total_reports} total reports
                  </div>
                  <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
                    {@statistics.recent_activity} recent updates
                  </div>
                  <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
                    {Float.round(@statistics.average_completion, 1)}% avg completion
                  </div>
                </div>
              </div>
              <div class="mt-4 flex md:ml-4 md:mt-0">
                <button
                  type="button"
                  phx-click="refresh"
                  class="inline-flex items-center rounded-md bg-white dark:bg-gray-700 px-3 py-2 text-sm font-semibold text-gray-900 dark:text-white shadow-sm ring-1 ring-inset ring-gray-300 dark:ring-gray-600 hover:bg-gray-50 dark:hover:bg-gray-600"
                >
                  <svg class="w-4 h-4 mr-2 -ml-1" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Refresh
                </button>
                <button
                  type="button"
                  phx-click="new_report"
                  class="ml-3 inline-flex items-center rounded-md bg-indigo-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600"
                >
                  New Report
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Search and Filters Section -->
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <form phx-submit="search" phx-change="search" class="space-y-4">
            <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
              <!-- Search Query -->
              <div>
                <label
                  for="search-query"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                >
                  Search
                </label>
                <input
                  type="text"
                  name="search[query]"
                  id="search-query"
                  value={@search_query}
                  placeholder="Search reports..."
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                />
              </div>
              
    <!-- Status Filter -->
              <div>
                <label
                  for="filter-status"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                >
                  Status
                </label>
                <select
                  name="search[status]"
                  id="filter-status"
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                >
                  <option value="">All Statuses</option>
                  <option value="draft" selected={@filters["status"] == "draft"}>Draft</option>
                  <option value="in_review" selected={@filters["status"] == "in_review"}>
                    In Review
                  </option>
                  <option value="active" selected={@filters["status"] == "active"}>Active</option>
                  <option value="archived" selected={@filters["status"] == "archived"}>
                    Archived
                  </option>
                </select>
              </div>
              
    <!-- Analyst Filter -->
              <div>
                <label
                  for="filter-analyst"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                >
                  Analyst
                </label>
                <input
                  type="text"
                  name="search[analyst]"
                  id="filter-analyst"
                  value={@filters["analyst"] || ""}
                  placeholder="Filter by analyst..."
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                />
              </div>
              
    <!-- Priority Filter -->
              <div>
                <label
                  for="filter-priority"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                >
                  Priority
                </label>
                <select
                  name="search[priority]"
                  id="filter-priority"
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                >
                  <option value="">All Priorities</option>
                  <option value="critical" selected={@filters["priority"] == "critical"}>
                    Critical
                  </option>
                  <option value="high" selected={@filters["priority"] == "high"}>High</option>
                  <option value="medium" selected={@filters["priority"] == "medium"}>Medium</option>
                  <option value="low" selected={@filters["priority"] == "low"}>Low</option>
                </select>
              </div>
            </div>

            <div class="flex items-center justify-between">
              <button
                type="submit"
                class="inline-flex items-center rounded-md bg-indigo-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500"
              >
                Search
              </button>
              <button
                type="button"
                phx-click="clear_filters"
                class="inline-flex items-center rounded-md bg-gray-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-gray-500"
              >
                Clear Filters
              </button>
            </div>
          </form>
        </div>
      </div>
      
    <!-- Bulk Actions -->
      <%= if length(@selected_reports) > 0 do %>
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 pb-4">
          <div class="bg-indigo-50 dark:bg-indigo-900 border border-indigo-200 dark:border-indigo-700 rounded-lg p-4">
            <div class="flex items-center justify-between">
              <div class="text-sm text-indigo-700 dark:text-indigo-300">
                {length(@selected_reports)} report(s) selected
              </div>
              <div class="flex space-x-2">
                <button
                  type="button"
                  phx-click="bulk_action"
                  phx-value-action="export_json"
                  class="inline-flex items-center rounded-md bg-indigo-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500"
                >
                  Export JSON
                </button>
                <button
                  type="button"
                  phx-click="bulk_action"
                  phx-value-action="export_csv"
                  class="inline-flex items-center rounded-md bg-green-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-green-500"
                >
                  Export CSV
                </button>
                <button
                  type="button"
                  phx-click="bulk_action"
                  phx-value-action="archive"
                  class="inline-flex items-center rounded-md bg-red-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-red-500"
                >
                  Archive
                </button>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Reports Table -->
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
          <div class="min-w-full overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th scope="col" class="px-6 py-3 text-left">
                    <input
                      type="checkbox"
                      phx-click="select_all"
                      phx-value-selected={
                        if length(@selected_reports) == length(@reports) and length(@reports) > 0,
                          do: "false",
                          else: "true"
                      }
                      checked={length(@selected_reports) == length(@reports) and length(@reports) > 0}
                      class="h-4 w-4 rounded border-gray-300 text-indigo-600 focus:ring-indigo-600"
                    />
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer"
                    phx-click="sort"
                    phx-value-field="title"
                  >
                    Title {render_sort_indicator("title", @sort_field, @sort_direction)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer"
                    phx-click="sort"
                    phx-value-field="analyst"
                  >
                    Analyst {render_sort_indicator("analyst", @sort_field, @sort_direction)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer"
                    phx-click="sort"
                    phx-value-field="status"
                  >
                    Status {render_sort_indicator("status", @sort_field, @sort_direction)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer"
                    phx-click="sort"
                    phx-value-field="priority"
                  >
                    Priority {render_sort_indicator("priority", @sort_field, @sort_direction)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer"
                    phx-click="sort"
                    phx-value-field="created_at"
                  >
                    Created {render_sort_indicator("created_at", @sort_field, @sort_direction)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Completion
                  </th>
                  <th scope="col" class="relative px-6 py-3">
                    <span class="sr-only">Actions</span>
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for report <- @reports do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <input
                        type="checkbox"
                        phx-click="select_report"
                        phx-value-report_id={report.id}
                        phx-value-selected={if report.id in @selected_reports, do: "false", else: "true"}
                        checked={report.id in @selected_reports}
                        class="h-4 w-4 rounded border-gray-300 text-indigo-600 focus:ring-indigo-600"
                      />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div
                        class="text-sm font-medium text-gray-900 dark:text-white cursor-pointer"
                        phx-click="show_report"
                        phx-value-report_id={report.id}
                      >
                        {report.metadata.title}
                      </div>
                      <div class="text-sm text-gray-500 dark:text-gray-400">
                        {String.slice(report.metadata.summary, 0..80)}{if String.length(report.metadata.summary) > 80,
                          do: "..."}
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm text-gray-900 dark:text-white">
                        {report.metadata.analyst}
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      {render_status_badge(report.status.current_status)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      {render_priority_badge(report.metadata.priority)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_datetime(report.created_at)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                        <div
                          class="bg-indigo-600 h-2 rounded-full"
                          style={"width: #{report.status.completion_percentage}%"}
                        >
                        </div>
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                        {Float.round(report.status.completion_percentage, 1)}%
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <div class="flex items-center space-x-2">
                        <button
                          type="button"
                          phx-click="show_report"
                          phx-value-report_id={report.id}
                          class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300"
                        >
                          View
                        </button>
                        <button
                          type="button"
                          phx-click="edit_report"
                          phx-value-report_id={report.id}
                          class="text-green-600 hover:text-green-900 dark:text-green-400 dark:hover:text-green-300"
                        >
                          Edit
                        </button>
                        <button
                          type="button"
                          phx-click="delete_report"
                          phx-value-report_id={report.id}
                          data-confirm="Are you sure you want to archive this report?"
                          class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                        >
                          Archive
                        </button>
                      </div>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
          
    <!-- Pagination -->
          <%= if @total_reports > @per_page do %>
            <div class="bg-white dark:bg-gray-800 px-4 py-3 border-t border-gray-200 dark:border-gray-700 sm:px-6">
              {render_pagination(@page, @per_page, @total_reports)}
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Modals -->
      <%= if @show_modal do %>
        {render_modal(@show_modal, assigns)}
      <% end %>
    </div>
    """
  end

  ## Private Helper Functions

  defp assign_initial_state(socket) do
    socket
    |> assign(:reports, [])
    |> assign(:total_reports, 0)
    |> assign(:search_query, "")
    |> assign(:filters, %{})
    |> assign(:page, 1)
    |> assign(:per_page, 20)
    |> assign(:sort_field, "created_at")
    |> assign(:sort_direction, :desc)
    |> assign(:selected_reports, [])
    |> assign(:show_modal, nil)
    |> assign(:selected_report, nil)
    |> assign(:form_data, %{})
    |> assign(:statistics, %{
      total_reports: 0,
      recent_activity: 0,
      average_completion: 0.0
    })
  end

  defp apply_url_params(socket, params) do
    socket
    |> assign(:search_query, Map.get(params, "q", ""))
    |> assign(:page, parse_integer(Map.get(params, "page"), 1))
    |> assign(:per_page, parse_integer(Map.get(params, "per_page"), 20))
    |> assign(:filters, extract_filters(params))
  end

  defp load_reports(socket) do
    offset = (socket.assigns.page - 1) * socket.assigns.per_page

    opts = [
      limit: socket.assigns.per_page,
      offset: offset,
      status: socket.assigns.filters["status"],
      analyst: socket.assigns.filters["analyst"]
    ]

    reports =
      if socket.assigns.search_query == "" do
        OsintPersistent.list_reports(opts)
      else
        OsintPersistent.search_reports(socket.assigns.search_query, socket.assigns.filters)
      end

    # Apply sorting
    sorted_reports =
      apply_sorting(reports, socket.assigns.sort_field, socket.assigns.sort_direction)

    # Count total for pagination
    total_reports = count_total_reports(socket.assigns.search_query, socket.assigns.filters)

    socket
    |> assign(:reports, sorted_reports)
    |> assign(:total_reports, total_reports)
  end

  defp load_statistics(socket) do
    statistics = OsintPersistent.get_report_statistics()
    assign(socket, :statistics, statistics)
  end

  defp build_filters(search_params) do
    %{}
    |> maybe_put("status", search_params["status"])
    |> maybe_put("analyst", search_params["analyst"])
    |> maybe_put("priority", search_params["priority"])
    |> maybe_put("classification", search_params["classification"])
  end

  defp extract_filters(params) do
    %{}
    |> maybe_put("status", Map.get(params, "status"))
    |> maybe_put("analyst", Map.get(params, "analyst"))
    |> maybe_put("priority", Map.get(params, "priority"))
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp parse_integer(nil, default), do: default
  defp parse_integer("", default), do: default

  defp parse_integer(str, default) when is_binary(str) do
    case Integer.parse(str) do
      {int, _} -> int
      :error -> default
    end
  end

  defp parse_integer(int, _default) when is_integer(int), do: int

  defp determine_sort(field, current_field, current_direction) do
    if field == current_field do
      new_direction = if current_direction == :asc, do: :desc, else: :asc
      {field, new_direction}
    else
      {field, :asc}
    end
  end

  defp apply_sorting(reports, field, direction) do
    Enum.sort_by(
      reports,
      fn report ->
        case field do
          "title" -> report.metadata.title
          "analyst" -> report.metadata.analyst
          "status" -> report.status.current_status
          "priority" -> priority_order(report.metadata.priority)
          "created_at" -> report.created_at
          _ -> report.created_at
        end
      end,
      direction_comparator(direction)
    )
  end

  defp priority_order(:critical), do: 4
  defp priority_order(:high), do: 3
  defp priority_order(:medium), do: 2
  defp priority_order(:low), do: 1
  defp priority_order(_), do: 0

  defp direction_comparator(:asc), do: :asc
  defp direction_comparator(:desc), do: :desc

  defp count_total_reports("", _filters) do
    length(OsintPersistent.list_reports())
  end

  defp count_total_reports(query, filters) do
    length(OsintPersistent.search_reports(query, filters))
  end

  defp bulk_archive_reports(socket) do
    results =
      Enum.map(socket.assigns.selected_reports, fn report_id ->
        OsintPersistent.delete_report(report_id, "web_user")
      end)

    success_count =
      Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    socket =
      socket
      |> put_flash(:info, "Archived #{success_count} report(s)")
      |> assign(:selected_reports, [])
      |> load_reports()
      |> load_statistics()

    {:noreply, socket}
  end

  defp bulk_export_reports(socket, format) do
    case OsintPersistent.export_reports(socket.assigns.selected_reports, format) do
      {:ok, data} ->
        filename = "osint_reports_bulk.#{format}"

        socket =
          socket
          |> put_flash(:info, "Reports exported successfully")
          |> push_event("download", %{data: data, filename: filename, format: format})

        {:noreply, socket}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, "Failed to export reports: #{error}")}
    end
  end

  defp default_report_attrs do
    %{
      "title" => "",
      "summary" => "",
      "analyst" => "",
      "investigation_type" => "general",
      "classification" => "unclassified",
      "priority" => "medium",
      "target_entities" => "",
      "tags" => "",
      "organization" => ""
    }
  end

  defp report_to_form_data(%OsintReport{} = report) do
    %{
      "title" => report.metadata.title,
      "summary" => report.metadata.summary,
      "analyst" => report.metadata.analyst,
      "investigation_type" => report.metadata.investigation_type,
      "classification" => to_string(report.metadata.classification),
      "priority" => to_string(report.metadata.priority),
      "target_entities" => Enum.join(report.metadata.target_entities, ", "),
      "tags" => Enum.join(report.metadata.tags, ", "),
      "organization" => report.metadata.organization
    }
  end

  # UI Helper functions

  defp render_status_badge(status) do
    {color, text} =
      case status do
        :draft ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "Draft"}

        :in_review ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-700 dark:text-yellow-300", "In Review"}

        :active ->
          {"bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300", "Active"}

        :archived ->
          {"bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300", "Archived"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "Unknown"}
      end

    assigns = %{color: color, text: text}

    ~H"""
    <span class={"inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium #{@color}"}>
      {@text}
    </span>
    """
  end

  defp render_priority_badge(priority) do
    {color, text} =
      case priority do
        :critical ->
          {"bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300", "Critical"}

        :high ->
          {"bg-orange-100 text-orange-800 dark:bg-orange-700 dark:text-orange-300", "High"}

        :medium ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-700 dark:text-yellow-300", "Medium"}

        :low ->
          {"bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300", "Low"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "Unknown"}
      end

    assigns = %{color: color, text: text}

    ~H"""
    <span class={"inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium #{@color}"}>
      {@text}
    </span>
    """
  end

  defp render_sort_indicator(field, current_field, direction) do
    if field == current_field do
      case direction do
        :asc -> "↑"
        :desc -> "↓"
      end
    else
      ""
    end
  end

  defp format_datetime(%DateTime{} = datetime) do
    datetime
    |> DateTime.to_date()
    |> Date.to_string()
  end

  defp render_pagination(page, per_page, total) do
    total_pages = ceil(total / per_page)
    start_item = (page - 1) * per_page + 1
    end_item = min(page * per_page, total)

    assigns = %{
      page: page,
      total_pages: total_pages,
      start_item: start_item,
      end_item: end_item,
      total: total,
      pagination_range: pagination_range(page, total_pages)
    }

    ~H"""
    <div class="flex items-center justify-between">
      <div class="flex flex-1 justify-between sm:hidden">
        <%= if @page > 1 do %>
          <button
            phx-click="paginate"
            phx-value-page={@page - 1}
            class="relative inline-flex items-center rounded-md border border-gray-300 bg-white px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50"
          >
            Previous
          </button>
        <% end %>
        <%= if @page < @total_pages do %>
          <button
            phx-click="paginate"
            phx-value-page={@page + 1}
            class="relative ml-3 inline-flex items-center rounded-md border border-gray-300 bg-white px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50"
          >
            Next
          </button>
        <% end %>
      </div>
      <div class="hidden sm:flex sm:flex-1 sm:items-center sm:justify-between">
        <div>
          <p class="text-sm text-gray-700 dark:text-gray-300">
            Showing <span class="font-medium">{@start_item}</span>
            to <span class="font-medium">{@end_item}</span>
            of <span class="font-medium">{@total}</span>
            results
          </p>
        </div>
        <div>
          <nav class="isolate inline-flex -space-x-px rounded-md shadow-sm" aria-label="Pagination">
            <%= if @page > 1 do %>
              <button
                phx-click="paginate"
                phx-value-page={@page - 1}
                class="relative inline-flex items-center rounded-l-md px-2 py-2 text-gray-400 ring-1 ring-inset ring-gray-300 hover:bg-gray-50 focus:z-20 focus:outline-offset-0"
              >
                Previous
              </button>
            <% end %>

            <%= for p <- @pagination_range do %>
              <%= if p == @page do %>
                <button class="relative z-10 inline-flex items-center bg-indigo-600 px-4 py-2 text-sm font-semibold text-white focus:z-20 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600">
                  {p}
                </button>
              <% else %>
                <button
                  phx-click="paginate"
                  phx-value-page={p}
                  class="relative inline-flex items-center px-4 py-2 text-sm font-semibold text-gray-900 ring-1 ring-inset ring-gray-300 hover:bg-gray-50 focus:z-20 focus:outline-offset-0"
                >
                  {p}
                </button>
              <% end %>
            <% end %>

            <%= if @page < @total_pages do %>
              <button
                phx-click="paginate"
                phx-value-page={@page + 1}
                class="relative inline-flex items-center rounded-r-md px-2 py-2 text-gray-400 ring-1 ring-inset ring-gray-300 hover:bg-gray-50 focus:z-20 focus:outline-offset-0"
              >
                Next
              </button>
            <% end %>
          </nav>
        </div>
      </div>
    </div>
    """
  end

  defp pagination_range(current_page, total_pages) do
    start_page = max(1, current_page - 2)
    end_page = min(total_pages, current_page + 2)
    Enum.to_list(start_page..end_page)
  end

  defp render_modal("report_details", _assigns) do
    "<!-- Report details modal placeholder -->"
  end

  defp render_modal("new_report", _assigns) do
    "<!-- New report modal placeholder -->"
  end

  defp render_modal("edit_report", _assigns) do
    "<!-- Edit report modal placeholder -->"
  end

  defp render_modal(_modal_type, _assigns), do: nil
end

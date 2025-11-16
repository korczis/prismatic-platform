defmodule PrismaticWeb.LegalComplianceLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Legal Compliance")
     |> assign(:compliance_items, get_compliance_items())
     |> assign(:filters, %{status: "all", category: "all"})}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Legal Compliance")
    |> assign(:page_subtitle, "Monitor compliance status and requirements")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <div class="p-6">
      <!-- Compliance Overview Cards -->
      <div class="grid gap-6 mb-8 md:grid-cols-2 xl:grid-cols-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Total Requirements
              </p>
              <p class="text-lg font-semibold text-gray-700 dark:text-gray-200">
                {length(@compliance_items)}
              </p>
            </div>
            <div class="p-3 mr-4 text-blue-500 bg-blue-100 rounded-full dark:text-blue-400 dark:bg-blue-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Compliant
              </p>
              <p class="text-lg font-semibold text-green-700 dark:text-green-400">
                {@compliance_items |> Enum.count(&(&1.status == "compliant"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-green-500 bg-green-100 rounded-full dark:text-green-400 dark:bg-green-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Requires Action
              </p>
              <p class="text-lg font-semibold text-yellow-700 dark:text-yellow-400">
                {@compliance_items |> Enum.count(&(&1.status == "action_required"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-yellow-500 bg-yellow-100 rounded-full dark:text-yellow-400 dark:bg-yellow-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Non-Compliant
              </p>
              <p class="text-lg font-semibold text-red-700 dark:text-red-400">
                {@compliance_items |> Enum.count(&(&1.status == "non_compliant"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-red-500 bg-red-100 rounded-full dark:text-red-400 dark:bg-red-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Filters Section -->
      <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-4">
        <div class="flex flex-wrap gap-4">
          <div>
            <label
              for="status-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Status
            </label>
            <select
              id="status-filter"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              phx-change="filter_by_status"
            >
              <option value="all">All Status</option>
              <option value="compliant">Compliant</option>
              <option value="action_required">Action Required</option>
              <option value="non_compliant">Non-Compliant</option>
            </select>
          </div>
          <div>
            <label
              for="category-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Category
            </label>
            <select
              id="category-filter"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              phx-change="filter_by_category"
            >
              <option value="all">All Categories</option>
              <option value="data_privacy">Data Privacy</option>
              <option value="financial">Financial</option>
              <option value="employment">Employment</option>
              <option value="environmental">Environmental</option>
              <option value="safety">Safety</option>
            </select>
          </div>
        </div>
      </div>
      
    <!-- Compliance Items Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Requirement</th>
                <th scope="col" class="px-6 py-3">Category</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Due Date</th>
                <th scope="col" class="px-6 py-3">Responsible</th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for item <- @compliance_items do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    {item.title}
                  </td>
                  <td class="px-6 py-4">
                    <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300">
                      {format_category(item.category)}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(item.status)}"}>
                      {format_status(item.status)}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    {item.due_date}
                  </td>
                  <td class="px-6 py-4">
                    {item.responsible}
                  </td>
                  <td class="px-6 py-4">
                    <button
                      type="button"
                      class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300 font-medium text-sm"
                      phx-click="view_details"
                      phx-value-id={item.id}
                    >
                      View Details
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_status", %{"value" => status}, socket) do
    filters = Map.put(socket.assigns.filters, :status, status)
    items = filter_items(get_compliance_items(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:compliance_items, items)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_category", %{"value" => category}, socket) do
    filters = Map.put(socket.assigns.filters, :category, category)
    items = filter_items(get_compliance_items(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:compliance_items, items)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_details", %{"id" => item_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/legal/compliance/#{item_id}")}
  end

  defp get_compliance_items do
    [
      %{
        id: "gdpr-001",
        title: "GDPR Data Processing Agreement",
        category: "data_privacy",
        status: "compliant",
        due_date: "2024-05-25",
        responsible: "Legal Team"
      },
      %{
        id: "fin-001",
        title: "SOX Financial Controls Review",
        category: "financial",
        status: "action_required",
        due_date: "2024-03-31",
        responsible: "Finance Team"
      },
      %{
        id: "emp-001",
        title: "Equal Employment Opportunity Policy",
        category: "employment",
        status: "compliant",
        due_date: "2024-12-31",
        responsible: "HR Team"
      },
      %{
        id: "env-001",
        title: "Environmental Impact Assessment",
        category: "environmental",
        status: "non_compliant",
        due_date: "2024-02-15",
        responsible: "Operations Team"
      },
      %{
        id: "saf-001",
        title: "Workplace Safety Training",
        category: "safety",
        status: "action_required",
        due_date: "2024-04-01",
        responsible: "Safety Officer"
      }
    ]
  end

  defp filter_items(items, %{status: "all", category: "all"}), do: items

  defp filter_items(items, %{status: status, category: "all"}) when status != "all" do
    Enum.filter(items, &(&1.status == status))
  end

  defp filter_items(items, %{status: "all", category: category}) when category != "all" do
    Enum.filter(items, &(&1.category == category))
  end

  defp filter_items(items, %{status: status, category: category}) when status != "all" and category != "all" do
    Enum.filter(items, &(&1.status == status and &1.category == category))
  end

  defp status_color("compliant"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_color("action_required"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_color("non_compliant"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_status("compliant"), do: "Compliant"
  defp format_status("action_required"), do: "Action Required"
  defp format_status("non_compliant"), do: "Non-Compliant"
  defp format_status(status), do: status

  defp format_category("data_privacy"), do: "Data Privacy"
  defp format_category("financial"), do: "Financial"
  defp format_category("employment"), do: "Employment"
  defp format_category("environmental"), do: "Environmental"
  defp format_category("safety"), do: "Safety"
  defp format_category(category), do: category
end

defmodule PrismaticWeb.LegalCasesLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Legal Cases")
     |> assign(:cases, get_legal_cases())
     |> assign(:filters, %{status: "all", type: "all"})}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Legal Cases")
    |> assign(:page_subtitle, "Manage and track legal cases")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <div class="p-6">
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
              <option value="active">Active</option>
              <option value="pending">Pending</option>
              <option value="closed">Closed</option>
            </select>
          </div>
          <div>
            <label
              for="type-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Case Type
            </label>
            <select
              id="type-filter"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              phx-change="filter_by_type"
            >
              <option value="all">All Types</option>
              <option value="contract">Contract Dispute</option>
              <option value="intellectual_property">Intellectual Property</option>
              <option value="employment">Employment</option>
              <option value="compliance">Compliance</option>
            </select>
          </div>
        </div>
      </div>
      
    <!-- Cases Grid -->
      <div class="grid gap-6 mb-8 md:grid-cols-2 xl:grid-cols-3">
        <%= for case <- @cases do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md hover:shadow-lg transition-shadow duration-200">
            <div class="p-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                  {case.title}
                </h3>
                <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(case.status)}"}>
                  {case.status}
                </span>
              </div>

              <div class="space-y-2 text-sm text-gray-600 dark:text-gray-400">
                <div class="flex items-center">
                  <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M6 2a1 1 0 00-1 1v1H4a2 2 0 00-2 2v10a2 2 0 002 2h12a2 2 0 002-2V6a2 2 0 00-2-2h-1V3a1 1 0 10-2 0v1H7V3a1 1 0 00-1-1zm0 5a1 1 0 000 2h8a1 1 0 100-2H6z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Created: {case.created_date}
                </div>
                <div class="flex items-center">
                  <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Attorney: {case.attorney}
                </div>
                <div class="flex items-center">
                  <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Type: {case.type}
                </div>
              </div>

              <div class="mt-4 flex justify-between items-center">
                <div class="text-sm text-gray-500 dark:text-gray-400">
                  Next Action: {case.next_action_date}
                </div>
                <button
                  type="button"
                  class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-3 py-2 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
                  phx-click="view_case"
                  phx-value-id={case.id}
                >
                  View Details
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Add New Case Button -->
      <div class="flex justify-center">
        <button
          type="button"
          class="text-white bg-green-700 hover:bg-green-800 focus:ring-4 focus:ring-green-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-green-600 dark:hover:bg-green-700 focus:outline-none dark:focus:ring-green-800"
          phx-click="new_case"
        >
          <svg class="w-4 h-4 mr-2 inline" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
              clip-rule="evenodd"
            />
          </svg>
          Add New Case
        </button>
      </div>
    </div>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_status", %{"value" => status}, socket) do
    filters = Map.put(socket.assigns.filters, :status, status)
    cases = filter_cases(get_legal_cases(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:cases, cases)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_type", %{"value" => type}, socket) do
    filters = Map.put(socket.assigns.filters, :type, type)
    cases = filter_cases(get_legal_cases(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:cases, cases)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_case", %{"id" => case_id}, socket) do
    # Navigate to case details or show modal
    {:noreply, push_navigate(socket, to: ~p"/legal/cases/#{case_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_case", _params, socket) do
    # Navigate to new case form
    {:noreply, push_navigate(socket, to: ~p"/legal/cases/new")}
  end

  defp get_legal_cases do
    [
      %{
        id: "case-001",
        title: "Contract Dispute Resolution",
        status: "active",
        type: "contract",
        attorney: "Sarah Johnson",
        created_date: "2024-01-15",
        next_action_date: "2024-02-01"
      },
      %{
        id: "case-002",
        title: "Intellectual Property Protection",
        status: "pending",
        type: "intellectual_property",
        attorney: "Michael Chen",
        created_date: "2024-01-20",
        next_action_date: "2024-01-30"
      },
      %{
        id: "case-003",
        title: "Employment Dispute",
        status: "closed",
        type: "employment",
        attorney: "Emma Wilson",
        created_date: "2024-01-10",
        next_action_date: "Completed"
      }
    ]
  end

  defp filter_cases(cases, %{status: "all", type: "all"}), do: cases

  defp filter_cases(cases, %{status: status, type: "all"}) when status != "all" do
    Enum.filter(cases, &(&1.status == status))
  end

  defp filter_cases(cases, %{status: "all", type: type}) when type != "all" do
    Enum.filter(cases, &(&1.type == type))
  end

  defp filter_cases(cases, %{status: status, type: type}) when status != "all" and type != "all" do
    Enum.filter(cases, &(&1.status == status and &1.type == type))
  end

  defp status_color("active"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_color("pending"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_color("closed"), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_color(_), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
end

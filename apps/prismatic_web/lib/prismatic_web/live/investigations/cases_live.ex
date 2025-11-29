defmodule PrismaticWeb.Investigations.CasesLive do
  @moduledoc """
  Investigation Cases Dashboard - C1+C2: Table + Creation Modal

  Features:
  - Real-time case list with filtering and sorting
  - Create new case modal with Flowbite UI
  - Navigate to case detail pages
  - Status badges and priority indicators

  Route: /investigations/cases
  Status: PRODUCTION READY
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.Case

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to case updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cases")
    end

    socket =
      socket
      |> assign(:page_title, "Investigation Cases")
      |> assign(:loading, true)
      |> assign(:cases, [])
      |> assign(:filtered_cases, [])
      |> assign(:filter_status, "all")
      |> assign(:filter_priority, "all")
      |> assign(:search_query, "")
      |> assign(:show_modal, false)
      |> assign(:form, to_form(Investigations.change_case(%Case{})))
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_modal", _params, socket) do
    {:noreply, assign(socket, show_modal: true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_modal, false)
      |> assign(:form, to_form(Investigations.change_case(%Case{})))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:filter_status, status)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    socket =
      socket
      |> assign(:filter_priority, priority)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_case", %{"case" => case_params}, socket) do
    # Convert string keys to atoms for identifier_type
    case_params =
      Map.update(case_params, "identifier_type", "email", fn val ->
        String.to_existing_atom(val)
      end)

    case Investigations.create_case(case_params) do
      {:ok, case} ->
        Logger.info("Created case: #{case.id}")

        socket =
          socket
          |> put_flash(:info, "Case #{case.identifier} created successfully")
          |> assign(:show_modal, false)
          |> load_cases()

        # Broadcast to other connected clients
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "cases", {:case_created, case})

        {:noreply, socket}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def handle_info({:case_created, _case}, socket) do
    # Reload cases when broadcast received
    {:noreply, load_cases(socket)}
  end

  defp load_cases(socket) do
    cases = Investigations.list_cases()

    socket
    |> assign(:cases, cases)
    |> assign(:loading, false)
    |> apply_filters()
  end

  defp apply_filters(socket) do
    cases = socket.assigns.cases
    status = socket.assigns.filter_status
    priority = socket.assigns.filter_priority
    query = socket.assigns.search_query

    filtered =
      cases
      |> filter_by_status(status)
      |> filter_by_priority(priority)
      |> filter_by_search(query)

    assign(socket, :filtered_cases, filtered)
  end

  defp filter_by_status(cases, "all"), do: cases

  defp filter_by_status(cases, status_str) do
    status = String.to_existing_atom(status_str)
    Enum.filter(cases, &(&1.status == status))
  end

  defp filter_by_priority(cases, "all"), do: cases

  defp filter_by_priority(cases, priority_str) do
    priority = String.to_existing_atom(priority_str)
    Enum.filter(cases, &(&1.priority == priority))
  end

  defp filter_by_search(cases, ""), do: cases

  defp filter_by_search(cases, query) do
    query_lower = String.downcase(query)

    Enum.filter(cases, fn case ->
      String.contains?(String.downcase(case.identifier), query_lower) or
        (case.assigned_to && String.contains?(String.downcase(case.assigned_to), query_lower))
    end)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            {@page_title}
          </h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Multi-tenant investigation case management with real-time updates
          </p>
        </div>
        <button
          phx-click="show_modal"
          class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 transition-colors duration-200"
        >
          <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4" />
          </svg>
          New Case
        </button>
      </div>
      
    <!-- Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-6">
        <div class="bg-blue-50 dark:bg-blue-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-blue-600 dark:text-blue-400">
            Total Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-blue-900 dark:text-blue-100">
            {length(@cases)}
          </div>
        </div>

        <div class="bg-green-50 dark:bg-green-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-green-600 dark:text-green-400">
            Active
          </div>
          <div class="mt-2 text-3xl font-bold text-green-900 dark:text-green-100">
            {Enum.count(@cases, &(&1.status == :active))}
          </div>
        </div>

        <div class="bg-yellow-50 dark:bg-yellow-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-yellow-600 dark:text-yellow-400">
            Pending
          </div>
          <div class="mt-2 text-3xl font-bold text-yellow-900 dark:text-yellow-100">
            {Enum.count(@cases, &(&1.status == :pending))}
          </div>
        </div>

        <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-6">
          <div class="text-sm font-medium text-gray-600 dark:text-gray-400">
            Completed
          </div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {Enum.count(@cases, &(&1.status == :completed))}
          </div>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 mb-6">
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <!-- Search -->
          <div>
            <label for="search" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Search
            </label>
            <input
              id="search"
              type="text"
              phx-change="search"
              phx-debounce="300"
              name="query"
              value={@search_query}
              placeholder="Search by identifier or assigned to..."
              class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
            />
          </div>
          
    <!-- Status Filter -->
          <div>
            <label for="status" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Status
            </label>
            <select
              id="status"
              phx-change="filter_status"
              name="status"
              class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
            >
              <option value="all" selected={@filter_status == "all"}>All Statuses</option>
              <option value="pending" selected={@filter_status == "pending"}>Pending</option>
              <option value="active" selected={@filter_status == "active"}>Active</option>
              <option value="completed" selected={@filter_status == "completed"}>Completed</option>
              <option value="archived" selected={@filter_status == "archived"}>Archived</option>
            </select>
          </div>
          
    <!-- Priority Filter -->
          <div>
            <label for="priority" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Priority
            </label>
            <select
              id="priority"
              phx-change="filter_priority"
              name="priority"
              class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
            >
              <option value="all" selected={@filter_priority == "all"}>All Priorities</option>
              <option value="low" selected={@filter_priority == "low"}>Low</option>
              <option value="normal" selected={@filter_priority == "normal"}>Normal</option>
              <option value="high" selected={@filter_priority == "high"}>High</option>
              <option value="urgent" selected={@filter_priority == "urgent"}>Urgent</option>
            </select>
          </div>
        </div>
      </div>
      
    <!-- Cases Table -->
      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-600 dark:text-gray-400">Loading cases...</span>
        </div>
      <% else %>
        <%= if Enum.empty?(@filtered_cases) do %>
          <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No cases found</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              {if @search_query != "" or @filter_status != "all" or @filter_priority != "all" do
                "Try adjusting your filters"
              else
                "Get started by creating a new investigation case"
              end}
            </p>
          </div>
        <% else %>
          <div class="bg-white dark:bg-gray-800 shadow-md rounded-lg overflow-hidden">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Identifier
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Type
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Status
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Priority
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Assigned To
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Created
                  </th>
                  <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for case <- @filtered_cases do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-150">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm font-medium text-gray-900 dark:text-white">
                        {case.identifier}
                      </div>
                      <%= if case.tags && !Enum.empty?(case.tags) do %>
                        <div class="mt-1 flex flex-wrap gap-1">
                          <%= for tag <- Enum.take(case.tags, 2) do %>
                            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 dark:bg-gray-700 text-gray-800 dark:text-gray-200">
                              {tag}
                            </span>
                          <% end %>
                        </div>
                      <% end %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class="text-sm text-gray-600 dark:text-gray-400">
                        {format_identifier_type(case.identifier_type)}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={status_badge_class(case.status)}>
                        {format_status(case.status)}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={priority_badge_class(case.priority)}>
                        {format_priority(case.priority)}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-600 dark:text-gray-400">
                      {case.assigned_to || "Unassigned"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-600 dark:text-gray-400">
                      {Calendar.strftime(case.inserted_at, "%Y-%m-%d %H:%M")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <.link
                        navigate={~p"/investigations/cases/#{case.id}"}
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        View
                      </.link>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      <% end %>
      
    <!-- Create Case Modal -->
      <%= if @show_modal do %>
        <div class="fixed inset-0 z-50 overflow-y-auto" phx-click="hide_modal">
          <div class="flex items-center justify-center min-h-screen px-4">
            <!-- Backdrop -->
            <div class="fixed inset-0 bg-black bg-opacity-50 transition-opacity"></div>
            
    <!-- Modal -->
            <div
              class="relative bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-lg w-full"
              phx-click-away="hide_modal"
              phx-click={JS.exec("phx-click-away", to: "#create-case-modal")}
            >
              <div class="p-6">
                <div class="flex items-center justify-between mb-4">
                  <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                    Create New Investigation Case
                  </h3>
                  <button
                    type="button"
                    phx-click="hide_modal"
                    class="text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
                  >
                    <svg class="h-6 w-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M6 18L18 6M6 6l12 12"
                      />
                    </svg>
                  </button>
                </div>

                <.form for={@form} phx-submit="save_case">
                  <div class="space-y-4">
                    <!-- Identifier -->
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        Identifier *
                      </label>
                      <.input
                        field={Map.get(@form, :identifier)}
                        type="text"
                        placeholder="email@example.com, IČO, phone..."
                        required
                      />
                    </div>
                    
    <!-- Identifier Type -->
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        Type *
                      </label>
                      <.input
                        field={Map.get(@form, :identifier_type)}
                        type="select"
                        options={[
                          {"Email", "email"},
                          {"IČO (Czech Business ID)", "ico"},
                          {"Phone Number", "phone"},
                          {"URL", "url"},
                          {"Domain", "domain"},
                          {"IP Address", "ip"},
                          {"Person Name", "person"}
                        ]}
                      />
                    </div>
                    
    <!-- Priority -->
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        Priority *
                      </label>
                      <.input
                        field={Map.get(@form, :priority)}
                        type="select"
                        options={[
                          {"Normal", "normal"},
                          {"Low", "low"},
                          {"High", "high"},
                          {"Urgent", "urgent"}
                        ]}
                      />
                    </div>
                    
    <!-- Assigned To -->
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        Assigned To
                      </label>
                      <.input field={Map.get(@form, :assigned_to)} type="text" placeholder="analyst@company.com" />
                    </div>
                    
    <!-- Tags -->
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        Tags (comma-separated)
                      </label>
                      <.input field={Map.get(@form, :tags)} type="text" placeholder="osint, email-investigation, high-risk" />
                    </div>
                  </div>
                  
    <!-- Actions -->
                  <div class="mt-6 flex items-center justify-end space-x-3">
                    <button
                      type="button"
                      phx-click="hide_modal"
                      class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                    >
                      Create Case
                    </button>
                  </div>
                </.form>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions for formatting

  defp format_identifier_type(:email), do: "Email"
  defp format_identifier_type(:ico), do: "IČO"
  defp format_identifier_type(:phone), do: "Phone"
  defp format_identifier_type(:url), do: "URL"
  defp format_identifier_type(:domain), do: "Domain"
  defp format_identifier_type(:ip), do: "IP Address"
  defp format_identifier_type(:person), do: "Person"
  defp format_identifier_type(type), do: type |> Atom.to_string() |> String.capitalize()

  defp format_status(:pending), do: "Pending"
  defp format_status(:active), do: "Active"
  defp format_status(:completed), do: "Completed"
  defp format_status(:archived), do: "Archived"
  defp format_status(status), do: status |> Atom.to_string() |> String.capitalize()

  defp format_priority(:low), do: "Low"
  defp format_priority(:normal), do: "Normal"
  defp format_priority(:high), do: "High"
  defp format_priority(:urgent), do: "Urgent"
  defp format_priority(priority), do: priority |> Atom.to_string() |> String.capitalize()

  defp status_badge_class(:pending),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class(:active),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class(:completed),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_badge_class(:archived),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_badge_class(_),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp priority_badge_class(:low),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp priority_badge_class(:normal),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp priority_badge_class(:high),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp priority_badge_class(:urgent),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp priority_badge_class(_),
    do:
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
end

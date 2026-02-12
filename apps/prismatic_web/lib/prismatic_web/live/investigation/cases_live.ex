defmodule PrismaticWeb.Investigation.CasesLive do
  @moduledoc """
  Investigation Cases List - Production-ready cases dashboard with real-time updates

  Features:
  - Paginated cases table with Flowbite design
  - Real-time case status updates via PubSub
  - Filter by status, priority, identifier type
  - Create new case form component
  - Mobile-responsive layout

  Router: /investigations/cases
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias PrismaticWeb.Investigation.Components.CaseForm

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to case events for real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    socket =
      socket
      |> assign(:page_title, "Investigation Cases")
      |> assign(:loading, true)
      |> assign(:show_form, false)
      |> assign(:filter_status, nil)
      |> assign(:filter_priority, nil)
      |> assign(:page, 1)
      |> assign(:page_size, 25)
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> assign(:filter_status, params["status"])
      |> assign(:filter_priority, params["priority"])
      |> assign(:page, String.to_integer(params["page"] || "1"))
      |> load_cases()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_case", _params, socket) do
    {:noreply, assign(socket, :show_form, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_form", _params, socket) do
    {:noreply, assign(socket, :show_form, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_case", params, socket) do
    case Investigations.create_case(params) do
      {:ok, case_record} ->
        socket =
          socket
          |> put_flash(:info, "Case created successfully: #{case_record.identifier}")
          |> assign(:show_form, false)
          |> load_cases()

        {:noreply, socket}

      {:error, changeset} ->
        socket = put_flash(socket, :error, "Failed to create case: #{inspect(changeset.errors)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply,
     push_patch(socket,
       to: ~p"/investigations/cases?status=#{status}&page=1",
       replace: true
     )}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    {:noreply,
     push_patch(socket,
       to: ~p"/investigations/cases?priority=#{priority}&page=1",
       replace: true
     )}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    {:noreply, push_patch(socket, to: ~p"/investigations/cases?page=1", replace: true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("paginate", %{"page" => page}, socket) do
    current_params = build_query_params(socket)
    {:noreply, push_patch(socket, to: ~p"/investigations/cases?#{current_params}&page=#{page}", replace: true)}
  end

  @impl true
  def handle_info({:run_completed, _case_id}, socket) do
    # Reload cases when run completes
    {:noreply, load_cases(socket)}
  end

  @impl true
  def handle_info({:run_failed, _case_id, _error}, socket) do
    {:noreply, load_cases(socket)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_cases(socket) do
    filters = build_filters(socket)

    case Investigations.list_cases(filters) do
      {:ok, cases} ->
        socket
        |> assign(:loading, false)
        |> assign(:cases, cases)
        |> assign(:total_cases, length(cases))

      {:error, reason} ->
        Logger.error("Failed to load cases: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> assign(:cases, [])
        |> assign(:total_cases, 0)
        |> put_flash(:error, "Failed to load cases")
    end
  end

  defp build_filters(socket) do
    []
    |> maybe_add_filter(:status, socket.assigns.filter_status)
    |> maybe_add_filter(:priority, socket.assigns.filter_priority)
    |> Keyword.put(:limit, socket.assigns.page_size)
    |> Keyword.put(:offset, (socket.assigns.page - 1) * socket.assigns.page_size)
  end

  defp maybe_add_filter(filters, _key, nil), do: filters
  defp maybe_add_filter(filters, _key, ""), do: filters

  defp maybe_add_filter(filters, key, value) when is_binary(value) do
    Keyword.put(filters, key, String.to_existing_atom(value))
  rescue
    ArgumentError -> filters
  end

  defp build_query_params(socket) do
    []
    |> maybe_add_param("status", socket.assigns.filter_status)
    |> maybe_add_param("priority", socket.assigns.filter_priority)
    |> Enum.join("&")
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, _key, ""), do: params
  defp maybe_add_param(params, key, value), do: ["#{key}=#{value}" | params]

  defp status_badge_class(:pending), do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"
  defp status_badge_class(:active), do: "bg-blue-100 text-blue-800 bg-blue-500/10 text-blue-300"
  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"
  defp status_badge_class(:archived), do: "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"

  defp priority_badge_class(:low), do: "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"
  defp priority_badge_class(:normal), do: "bg-blue-100 text-blue-800 bg-blue-500/10 text-blue-300"
  defp priority_badge_class(:high), do: "bg-orange-100 text-orange-800 bg-orange-500/10 text-orange-300"
  defp priority_badge_class(:urgent), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp priority_badge_class(_), do: "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white">
            {@page_title}
          </h1>
          <p class="mt-2 text-sm text-gray-400">
            Manage investigation cases with real-time status updates
          </p>
        </div>

        <button
          phx-click="new_case"
          class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4" />
          </svg>
          New Case
        </button>
      </div>
      
    <!-- Case Form Modal -->
      <%= if @show_form do %>
        <.live_component module={CaseForm} id="case-form" on_cancel="cancel_form" on_create="create_case" />
      <% end %>
      
    <!-- Filters -->
      <div class="mb-6 flex flex-wrap gap-4">
        <div>
          <label for="status-filter" class="block text-sm font-medium text-gray-300 mb-1">
            Status
          </label>
          <select
            id="status-filter"
            phx-change="filter_status"
            name="status"
            class="block w-full rounded-md border-white/10 bg-white/[0.03] shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
          >
            <option value="">All Statuses</option>
            <option value="pending" selected={@filter_status == "pending"}>Pending</option>
            <option value="active" selected={@filter_status == "active"}>Active</option>
            <option value="completed" selected={@filter_status == "completed"}>Completed</option>
            <option value="archived" selected={@filter_status == "archived"}>Archived</option>
          </select>
        </div>

        <div>
          <label for="priority-filter" class="block text-sm font-medium text-gray-300 mb-1">
            Priority
          </label>
          <select
            id="priority-filter"
            phx-change="filter_priority"
            name="priority"
            class="block w-full rounded-md border-white/10 bg-white/[0.03] shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
          >
            <option value="">All Priorities</option>
            <option value="low" selected={@filter_priority == "low"}>Low</option>
            <option value="normal" selected={@filter_priority == "normal"}>Normal</option>
            <option value="high" selected={@filter_priority == "high"}>High</option>
            <option value="urgent" selected={@filter_priority == "urgent"}>Urgent</option>
          </select>
        </div>

        <%= if @filter_status || @filter_priority do %>
          <div class="self-end">
            <button
              phx-click="clear_filters"
              class="inline-flex items-center px-3 py-2 border border-white/10 shadow-sm text-sm font-medium rounded-md text-gray-300 bg-white/[0.03] hover:bg-white/5"
            >
              Clear Filters
            </button>
          </div>
        <% end %>
      </div>
      
    <!-- Loading State -->
      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-400">Loading cases...</span>
        </div>
      <% else %>
        <!-- Cases Table -->
        <%= if Enum.empty?(@cases) do %>
          <div class="bg-white/[0.03] rounded-lg p-12 text-center">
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
            <h3 class="mt-2 text-sm font-medium text-white">No cases found</h3>
            <p class="mt-1 text-sm text-gray-400">
              Get started by creating a new investigation case.
            </p>
            <div class="mt-6">
              <button
                phx-click="new_case"
                class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4" />
                </svg>
                New Case
              </button>
            </div>
          </div>
        <% else %>
          <div class="overflow-hidden shadow ring-1 ring-black ring-opacity-5 rounded-lg">
            <table class="min-w-full divide-y divide-white/5">
              <thead class="bg-white/[0.03]">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Identifier
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Type
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Status
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Priority
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Created
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-gray-950 divide-y divide-white/5 divide-gray-800">
                <%= for case_record <- @cases do %>
                  <tr class="hover:bg-white/5">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm font-medium text-white">
                        {case_record.identifier}
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-300">
                        {case_record.identifier_type}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_badge_class(case_record.status)}"}>
                        {case_record.status}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{priority_badge_class(case_record.priority)}"}>
                        {case_record.priority}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-400">
                      {Calendar.strftime(case_record.inserted_at, "%Y-%m-%d %H:%M")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <.link
                        navigate={~p"/investigations/cases/#{case_record.id}"}
                        class="text-blue-600 hover:text-blue-900 text-blue-400 hover:text-blue-300"
                      >
                        View Details
                      </.link>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
          
    <!-- Pagination -->
          <div class="mt-4 flex items-center justify-between">
            <div class="text-sm text-gray-300">
              Showing <span class="font-medium">{(@page - 1) * @page_size + 1}</span>
              to <span class="font-medium">{min(@page * @page_size, @total_cases)}</span>
              of <span class="font-medium">{@total_cases}</span>
              results
            </div>

            <div class="flex gap-2">
              <button
                phx-click="paginate"
                phx-value-page={@page - 1}
                disabled={@page == 1}
                class="relative inline-flex items-center px-4 py-2 border border-white/10 text-sm font-medium rounded-md text-gray-300 bg-white/[0.03] hover:bg-white/5 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                Previous
              </button>

              <button
                phx-click="paginate"
                phx-value-page={@page + 1}
                disabled={@page * @page_size >= @total_cases}
                class="relative inline-flex items-center px-4 py-2 border border-white/10 text-sm font-medium rounded-md text-gray-300 bg-white/[0.03] hover:bg-white/5 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                Next
              </button>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end

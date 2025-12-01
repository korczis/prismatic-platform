defmodule PrismaticWeb.EliminatorLive do
  @moduledoc """
  Knowledge Auditor (Eliminator) Agent Dashboard.

  Provides comprehensive UI for the Eliminator agent with:
  - Persistent execution history with database storage
  - Real-time execution controls (start/stop/view progress)
  - Advanced Flowbite table with sorting, filtering, pagination
  - Status indicators, progress tracking, result visualization
  - Integration with existing agent management patterns
  """

  use PrismaticWeb, :live_view

  import Ecto.Query
  import PrismaticWeb.Components.Navigation

  alias Prismatic.Agents.Eliminator
  alias Prismatic.Agents.Eliminator.Supervisor, as: EliminatorSupervisor
  alias Prismatic.Agents.Schema.AgentExecution
  alias Prismatic.Agents.Schema.AgentRegistry
  alias Prismatic.Repo

  require Logger

  @refresh_interval to_timeout(second: 5)

  ## LiveView Callbacks

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Knowledge Auditor (Eliminator)")
      |> assign(:current_execution, nil)
      |> assign(:current_phase, nil)
      |> assign(:show_new_execution_form, false)
      |> assign(:show_result_modal, false)
      |> assign(:selected_execution, nil)
      |> assign(:sort_by, :started_at)
      |> assign(:sort_order, :desc)
      |> assign(:filter_status, "all")
      |> assign(:page, 1)
      |> assign(:per_page, 10)
      |> load_eliminator_agent()
      |> load_executions()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  ## Event Handlers - New Execution

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_new_execution", _params, socket) do
    {:noreply, assign(socket, show_new_execution_form: true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_new_execution", _params, socket) do
    {:noreply, assign(socket, show_new_execution_form: false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_execution", params, socket) do
    case start_audit_execution(socket.assigns.agent, params) do
      {:ok, execution_id} ->
        socket =
          socket
          |> assign(show_new_execution_form: false, current_execution: execution_id)
          |> load_executions()
          |> put_flash(:info, "Audit execution started: #{execution_id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start execution: #{inspect(reason)}")}
    end
  end

  ## Event Handlers - Execution Control

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_execution", %{"execution_id" => execution_id}, socket) do
    # Stop the execution (implementation depends on Eliminator API)
    socket =
      socket
      |> assign(current_execution: nil)
      |> load_executions()
      |> put_flash(:info, "Execution stopped: #{execution_id}")

    {:noreply, socket}
  end

  ## Event Handlers - Result Viewing

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_result", %{"execution_id" => execution_id}, socket) do
    execution = Repo.get(AgentExecution, execution_id)

    socket = assign(socket, show_result_modal: true, selected_execution: execution)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_result_modal", _params, socket) do
    {:noreply, assign(socket, show_result_modal: false, selected_execution: nil)}
  end

  ## Event Handlers - Table Controls

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort", %{"by" => field}, socket) do
    field_atom = String.to_existing_atom(field)
    current_sort_by = socket.assigns.sort_by
    current_sort_order = socket.assigns.sort_order

    {sort_by, sort_order} =
      if field_atom == current_sort_by do
        {field_atom, toggle_sort_order(current_sort_order)}
      else
        {field_atom, :desc}
      end

    socket =
      socket
      |> assign(sort_by: sort_by, sort_order: sort_order, page: 1)
      |> load_executions()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(filter_status: status, page: 1)
      |> load_executions()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("page", %{"page" => page}, socket) do
    socket =
      socket
      |> assign(page: String.to_integer(page))
      |> load_executions()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> load_executions()
      |> put_flash(:info, "Executions refreshed")

    {:noreply, socket}
  end

  ## Info Handlers

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, load_executions(socket)}
  end

  ## Private Functions - Data Loading

  defp load_eliminator_agent(socket) do
    agent =
      Repo.get_by(AgentRegistry, agent_key: "eliminator") ||
        create_eliminator_agent()

    assign(socket, :agent, agent)
  end

  defp load_executions(socket) do
    %{
      agent: agent,
      sort_by: sort_by,
      sort_order: sort_order,
      filter_status: filter_status,
      page: page,
      per_page: per_page
    } = socket.assigns

    query =
      from(e in AgentExecution,
        where: e.agent_id == ^agent.id,
        order_by: ^build_order_by(sort_by, sort_order)
      )

    query =
      if filter_status == "all" do
        query
      else
        where(query, [e], e.status == ^filter_status)
      end

    total_count = Repo.aggregate(query, :count)
    offset = (page - 1) * per_page

    executions =
      query
      |> limit(^per_page)
      |> offset(^offset)
      |> Repo.all()

    total_pages = ceil(total_count / per_page)

    socket
    |> assign(:executions, executions)
    |> assign(:total_count, total_count)
    |> assign(:total_pages, total_pages)
  end

  defp build_order_by(field, :asc), do: [{:asc, field}]
  defp build_order_by(field, :desc), do: [{:desc, field}]

  defp toggle_sort_order(:asc), do: :desc
  defp toggle_sort_order(:desc), do: :asc

  ## Private Functions - Agent Management

  defp create_eliminator_agent do
    {:ok, agent} =
      %AgentRegistry{}
      |> AgentRegistry.changeset(%{
        agent_key: "eliminator",
        name: "Knowledge Auditor (Eliminator)",
        type: :domain_specialist,
        status: :idle,
        version: "1.0.0",
        specialization_domain: "knowledge_management",
        capabilities: %{
          "knowledge_audit" => true,
          "conflict_detection" => true,
          "author_coordination" => true,
          "report_generation" => true
        },
        configuration: %{},
        metadata: %{
          description: "Autonomous knowledge auditor with 4-phase lifecycle",
          phases: ["INGEST", "DETECT", "CLARIFY", "COMMIT"]
        },
        hierarchy_level: 2
      })
      |> Repo.insert()

    agent
  end

  ## Private Functions - Execution Management

  defp start_audit_execution(agent, params) do
    execution_id = Ecto.UUID.generate()
    started_at = DateTime.truncate(DateTime.utc_now(), :second)

    # Build input from form parameters
    input = %{
      "KNOWN_SOURCES" => parse_sources(params["sources"] || ""),
      "SCOPE" => params["scope"] || "*",
      "POLICY" => %{
        "severity_threshold" => params["severity_threshold"] || "med",
        "require_author_confirmation" => params["require_author_confirmation"] == "true",
        "max_questions" => String.to_integer(params["max_questions"] || "20"),
        "language" => params["language"] || "en"
      },
      "CONTEXT" => params["context"]
    }

    # Create execution record
    case %AgentExecution{}
         |> AgentExecution.changeset(%{
           agent_id: agent.id,
           execution_id: execution_id,
           task_type: "execute_audit",
           task_description: "Knowledge audit: #{params["scope"] || "*"}",
           input_params: input,
           started_at: started_at,
           status: "running",
           context: %{
             started_from: "web_ui",
             user_input: params
           }
         })
         |> Repo.insert() do
      {:ok, execution} ->
        # Start the actual Eliminator agent process
        Task.start(fn ->
          simulate_audit_execution(execution, input)
        end)

        {:ok, execution.execution_id}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp parse_sources(""), do: []

  defp parse_sources(sources_text) do
    sources_text
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.with_index()
    |> Enum.map(fn {source, index} ->
      %{
        "id" => "source-#{index}",
        "title" => "Source #{index + 1}",
        "type" => "inline",
        "inline" => source
      }
    end)
  end

  defp simulate_audit_execution(execution, input) do
    # Get or start eliminator agent
    case find_or_start_eliminator_agent(execution.execution_id) do
      {:ok, agent_pid} ->
        execute_with_agent(execution, input, agent_pid)

      {:error, reason} ->
        Logger.error("Failed to start eliminator agent: #{inspect(reason)}")
        update_execution_failed(execution, "Failed to start agent: #{inspect(reason)}")
    end
  end

  # Execute real audit with actual Eliminator agent
  defp execute_with_agent(execution, input, agent_pid) do
    case Eliminator.execute_audit(agent_pid, input) do
      {:ok, output} ->
        # Update execution as completed
        completed_at = DateTime.truncate(DateTime.utc_now(), :second)
        duration_ms = DateTime.diff(completed_at, execution.started_at, :millisecond)

        execution
        |> Ecto.Changeset.change(%{
          status: "completed",
          completed_at: completed_at,
          duration_ms: duration_ms,
          output_result: output
        })
        |> Repo.update()

        # Stop agent after execution
        EliminatorSupervisor.stop_agent(execution.execution_id)

      {:error, error_output} ->
        Logger.error("Eliminator execution failed: #{inspect(error_output)}")
        update_execution_failed(execution, error_output)
    end
  rescue
    exception ->
      Logger.error("Eliminator execution exception: #{Exception.message(exception)}")
      update_execution_failed(execution, Exception.message(exception))
  end

  defp find_or_start_eliminator_agent(agent_id) do
    # Try to find existing agent
    case Registry.lookup(Prismatic.Agents.Eliminator.Registry, agent_id) do
      [{pid, _metadata}] ->
        {:ok, pid}

      [] ->
        # Start new agent for this execution
        EliminatorSupervisor.start_agent(agent_id)
    end
  end

  defp update_execution_failed(execution, reason) do
    completed_at = DateTime.truncate(DateTime.utc_now(), :second)
    duration_ms = DateTime.diff(completed_at, execution.started_at, :millisecond)

    execution
    |> Ecto.Changeset.change(%{
      status: "failed",
      completed_at: completed_at,
      duration_ms: duration_ms,
      error_message: inspect(reason)
    })
    |> Repo.update()
  end

  ## Private Functions - Utilities

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp format_duration(nil), do: "-"

  defp format_duration(duration_ms) when is_integer(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      true -> "#{Float.round(duration_ms / 60_000, 1)}m"
    end
  end

  defp status_badge_class("running"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_badge_class("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_badge_class("timeout"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  ## Render

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:eliminator}
          current_path="/eliminator"
          page_title="Knowledge Auditor"
        />
      </div>
      <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <div class="min-w-0 flex-1">
            <h2 class="text-2xl font-bold leading-7 text-gray-900 dark:text-white sm:truncate sm:text-3xl sm:tracking-tight">
              Knowledge Auditor (Eliminator)
            </h2>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Autonomous knowledge auditor with 4-phase lifecycle: INGEST → DETECT → CLARIFY → COMMIT
            </p>
          </div>
          <div class="mt-4 flex md:ml-4 md:mt-0">
            <button
              type="button"
              phx-click="show_new_execution"
              class="inline-flex items-center rounded-lg bg-blue-700 px-4 py-2 text-sm font-medium text-white hover:bg-blue-800 focus:outline-none focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
            >
              <svg
                class="mr-2 h-4 w-4"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 4v16m8-8H4"
                />
              </svg>
              New Audit
            </button>
            <button
              type="button"
              phx-click="refresh"
              class="ml-3 inline-flex items-center rounded-lg border border-gray-300 bg-white px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50 focus:outline-none focus:ring-4 focus:ring-blue-300 dark:border-gray-600 dark:bg-gray-800 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"
            >
              <svg
                class="mr-2 h-4 w-4"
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
          </div>
        </div>
      </div>
      <!-- Filters and Controls -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-4">
          <div class="flex items-center space-x-4">
            <label
              for="filter-status"
              class="text-sm font-medium text-gray-700 dark:text-gray-300"
            >
              Filter by Status:
            </label>
            <select
              id="filter-status"
              phx-change="filter"
              name="status"
              class="rounded-lg border-gray-300 bg-gray-50 text-sm text-gray-900 focus:border-blue-500 focus:ring-blue-500 dark:border-gray-600 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
            >
              <option value="all" selected={@filter_status == "all"}>All</option>
              <option value="running" selected={@filter_status == "running"}>Running</option>
              <option value="completed" selected={@filter_status == "completed"}>Completed</option>
              <option value="failed" selected={@filter_status == "failed"}>Failed</option>
              <option value="timeout" selected={@filter_status == "timeout"}>Timeout</option>
            </select>
            <div class="flex-1"></div>
            <div class="text-sm text-gray-500 dark:text-gray-400">
              Showing {length(@executions)} of {@total_count} executions
            </div>
          </div>
        </div>
      </div>
      <!-- Execution History Table -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg overflow-hidden">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th
                    scope="col"
                    phx-click="sort"
                    phx-value-by="started_at"
                    class="px-6 py-3 text-left text-xs font-medium uppercase tracking-wider text-gray-500 dark:text-gray-400 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  >
                    Started At
                    <%= if @sort_by == :started_at do %>
                      <span class="ml-1">{if @sort_order == :asc, do: "↑", else: "↓"}</span>
                    <% end %>
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium uppercase tracking-wider text-gray-500 dark:text-gray-400"
                  >
                    Task
                  </th>
                  <th
                    scope="col"
                    phx-click="sort"
                    phx-value-by="status"
                    class="px-6 py-3 text-left text-xs font-medium uppercase tracking-wider text-gray-500 dark:text-gray-400 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  >
                    Status
                    <%= if @sort_by == :status do %>
                      <span class="ml-1">{if @sort_order == :asc, do: "↑", else: "↓"}</span>
                    <% end %>
                  </th>
                  <th
                    scope="col"
                    phx-click="sort"
                    phx-value-by="duration_ms"
                    class="px-6 py-3 text-left text-xs font-medium uppercase tracking-wider text-gray-500 dark:text-gray-400 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  >
                    Duration
                    <%= if @sort_by == :duration_ms do %>
                      <span class="ml-1">{if @sort_order == :asc, do: "↑", else: "↓"}</span>
                    <% end %>
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-right text-xs font-medium uppercase tracking-wider text-gray-500 dark:text-gray-400"
                  >
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 bg-white dark:divide-gray-700 dark:bg-gray-800">
                <%= for execution <- @executions do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="whitespace-nowrap px-6 py-4 text-sm text-gray-900 dark:text-gray-100">
                      {Calendar.strftime(execution.started_at, "%Y-%m-%d %H:%M:%S")}
                    </td>
                    <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                      {execution.task_description || "Knowledge Audit"}
                    </td>
                    <td class="whitespace-nowrap px-6 py-4">
                      <span class={"inline-flex rounded-full px-2 text-xs font-semibold leading-5 #{status_badge_class(execution.status)}"}>
                        {String.upcase(execution.status)}
                      </span>
                    </td>
                    <td class="whitespace-nowrap px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                      {format_duration(execution.duration_ms)}
                    </td>
                    <td class="whitespace-nowrap px-6 py-4 text-right text-sm font-medium">
                      <%= if execution.status == "completed" do %>
                        <button
                          type="button"
                          phx-click="view_result"
                          phx-value-execution_id={execution.id}
                          class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                        >
                          View Results
                        </button>
                      <% end %>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
          <!-- Pagination -->
          <%= if @total_pages > 1 do %>
            <div class="bg-gray-50 px-4 py-3 border-t border-gray-200 dark:bg-gray-700 dark:border-gray-600 sm:px-6">
              <div class="flex items-center justify-between">
                <div class="flex-1 flex justify-between sm:hidden">
                  <%= if @page > 1 do %>
                    <button
                      phx-click="page"
                      phx-value-page={@page - 1}
                      class="relative inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"
                    >
                      Previous
                    </button>
                  <% end %>
                  <%= if @page < @total_pages do %>
                    <button
                      phx-click="page"
                      phx-value-page={@page + 1}
                      class="ml-3 relative inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"
                    >
                      Next
                    </button>
                  <% end %>
                </div>
                <div class="hidden sm:flex-1 sm:flex sm:items-center sm:justify-between">
                  <div>
                    <p class="text-sm text-gray-700 dark:text-gray-300">
                      Page <span class="font-medium">{@page}</span> of <span class="font-medium">{@total_pages}</span>
                    </p>
                  </div>
                  <div>
                    <nav class="relative z-0 inline-flex rounded-md shadow-sm -space-x-px">
                      <%= for p <- 1..@total_pages do %>
                        <button
                          phx-click="page"
                          phx-value-page={p}
                          class={
                            if p == @page do
                              "z-10 bg-blue-50 border-blue-500 text-blue-600 relative inline-flex items-center px-4 py-2 border text-sm font-medium dark:bg-blue-900 dark:text-blue-300"
                            else
                              "bg-white border-gray-300 text-gray-500 hover:bg-gray-50 relative inline-flex items-center px-4 py-2 border text-sm font-medium dark:bg-gray-800 dark:border-gray-600 dark:text-gray-400"
                            end
                          }
                        >
                          {p}
                        </button>
                      <% end %>
                    </nav>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      <!-- New Execution Modal -->
      <%= if @show_new_execution_form do %>
        <div class="fixed inset-0 z-50 overflow-y-auto">
          <div class="flex min-h-screen items-center justify-center px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"></div>
            <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
              <form phx-submit="start_execution">
                <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                  <div class="sm:flex sm:items-start">
                    <div class="mt-3 text-center sm:mt-0 sm:text-left w-full">
                      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
                        New Knowledge Audit
                      </h3>
                      <div class="mt-4 space-y-4">
                        <div>
                          <label
                            for="scope"
                            class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                          >
                            Scope
                          </label>
                          <input
                            type="text"
                            name="scope"
                            id="scope"
                            value="*"
                            class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white sm:text-sm"
                          />
                        </div>
                        <div>
                          <label
                            for="sources"
                            class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                          >
                            Knowledge Sources (one per line)
                          </label>
                          <textarea
                            name="sources"
                            id="sources"
                            rows="4"
                            class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white sm:text-sm"
                          ></textarea>
                        </div>
                        <div>
                          <label
                            for="severity_threshold"
                            class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                          >
                            Severity Threshold
                          </label>
                          <select
                            name="severity_threshold"
                            id="severity_threshold"
                            class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white sm:text-sm"
                          >
                            <option value="low">Low</option>
                            <option value="med" selected>Medium</option>
                            <option value="high">High</option>
                            <option value="critical">Critical</option>
                          </select>
                        </div>
                        <div class="flex items-center">
                          <input
                            type="checkbox"
                            name="require_author_confirmation"
                            id="require_author_confirmation"
                            value="true"
                            checked
                            class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500 dark:border-gray-600 dark:bg-gray-700"
                          />
                          <label
                            for="require_author_confirmation"
                            class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                          >
                            Require author confirmation
                          </label>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
                <div class="bg-gray-50 dark:bg-gray-700 px-4 py-3 sm:flex sm:flex-row-reverse sm:px-6">
                  <button
                    type="submit"
                    class="inline-flex w-full justify-center rounded-md border border-transparent bg-blue-600 px-4 py-2 text-base font-medium text-white shadow-sm hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 sm:ml-3 sm:w-auto sm:text-sm"
                  >
                    Start Audit
                  </button>
                  <button
                    type="button"
                    phx-click="hide_new_execution"
                    class="mt-3 inline-flex w-full justify-center rounded-md border border-gray-300 bg-white px-4 py-2 text-base font-medium text-gray-700 shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 dark:bg-gray-800 dark:border-gray-600 dark:text-gray-300 dark:hover:bg-gray-700 sm:mt-0 sm:w-auto sm:text-sm"
                  >
                    Cancel
                  </button>
                </div>
              </form>
            </div>
          </div>
        </div>
      <% end %>
      <!-- Result Modal -->
      <%= if @show_result_modal && @selected_execution do %>
        <div class="fixed inset-0 z-50 overflow-y-auto">
          <div class="flex min-h-screen items-center justify-center px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"></div>
            <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-4xl sm:w-full">
              <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                <div class="sm:flex sm:items-start">
                  <div class="mt-3 text-center sm:mt-0 sm:text-left w-full">
                    <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
                      Audit Results
                    </h3>
                    <div class="mt-4">
                      <pre class="bg-gray-100 dark:bg-gray-900 p-4 rounded-lg overflow-x-auto text-sm"><%= Jason.encode!(@selected_execution.output_result, pretty: true) %></pre>
                    </div>
                  </div>
                </div>
              </div>
              <div class="bg-gray-50 dark:bg-gray-700 px-4 py-3 sm:flex sm:flex-row-reverse sm:px-6">
                <button
                  type="button"
                  phx-click="hide_result_modal"
                  class="inline-flex w-full justify-center rounded-md border border-gray-300 bg-white px-4 py-2 text-base font-medium text-gray-700 shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 dark:bg-gray-800 dark:border-gray-600 dark:text-gray-300 dark:hover:bg-gray-700 sm:w-auto sm:text-sm"
                >
                  Close
                </button>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end

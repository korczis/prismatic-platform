defmodule PrismaticWeb.Investigation.CaseDetailLive do
  @moduledoc """
  Case Detail Page - Comprehensive case view with run timeline and actions.

  Features:
  - Case metadata display (identifier, type, status, priority)
  - Epistemic runs timeline with status indicators
  - Start new run button
  - Export case data
  - Real-time run status updates via PubSub
  - Mobile-responsive design with Flowbite

  Router: /investigations/cases/:id
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => case_id}, _session, socket) do
    # Subscribe to run updates for this case
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation_case:#{case_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    socket =
      socket
      |> assign(:case_id, case_id)
      |> assign(:loading, true)
      |> assign(:starting_run, false)
      |> load_case()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_run", _params, socket) do
    case_record = socket.assigns.case

    socket =
      socket
      |> assign(:starting_run, true)
      |> put_flash(:info, "Starting new epistemic run...")

    Task.start(fn ->
      case Investigations.start_epistemic_run(case_record) do
        {:ok, run} ->
          # Start run coordinator
          case RunCoordinator.start_run(run) do
            {:ok, _coordinator_state} ->
              Phoenix.PubSub.broadcast(
                Prismatic.PubSub,
                "investigation_case:#{case_record.id}",
                {:run_started, run}
              )

            {:error, reason} ->
              Logger.error("Failed to start run coordinator: #{inspect(reason)}")

              Phoenix.PubSub.broadcast(
                Prismatic.PubSub,
                "investigation_case:#{case_record.id}",
                {:run_failed, run.id, reason}
              )
          end

        {:error, reason} ->
          Logger.error("Failed to create epistemic run: #{inspect(reason)}")

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "investigation_case:#{case_record.id}",
            {:run_creation_failed, reason}
          )
      end
    end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_case", %{"format" => format}, socket) do
    case_record = socket.assigns.case

    {:noreply,
     socket
     |> put_flash(:info, "Exporting case as #{format}...")
     |> push_navigate(to: ~p"/investigations/export/case/#{case_record.id}?format=#{format}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("archive_case", _params, socket) do
    case_record = socket.assigns.case

    case Investigations.update_case(case_record, %{status: :archived}) do
      {:ok, _updated_case} ->
        {:noreply,
         socket
         |> put_flash(:info, "Case archived successfully")
         |> push_navigate(to: ~p"/investigations/cases")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to archive case")}
    end
  end

  # PubSub event handlers
  @impl true
  def handle_info({:run_started, _run}, socket) do
    {:noreply,
     socket
     |> assign(:starting_run, false)
     |> put_flash(:info, "Epistemic run started successfully")
     |> load_case()}
  end

  @impl true
  def handle_info({:run_failed, _run_id, _error}, socket) do
    {:noreply,
     socket
     |> assign(:starting_run, false)
     |> put_flash(:error, "Failed to start epistemic run")
     |> load_case()}
  end

  @impl true
  def handle_info({:run_creation_failed, _reason}, socket) do
    {:noreply,
     socket
     |> assign(:starting_run, false)
     |> put_flash(:error, "Failed to create epistemic run")}
  end

  @impl true
  def handle_info({:run_progress, _run_id, _progress}, socket) do
    # Real-time run progress update
    {:noreply, load_case(socket)}
  end

  @impl true
  def handle_info({:run_completed, _run_id}, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "Epistemic run completed")
     |> load_case()}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_case(socket) do
    case_id = socket.assigns.case_id

    case Investigations.get_case_with_runs(case_id) do
      {:ok, case_record} ->
        runs = Investigations.list_runs_for_case(case_id)

        socket
        |> assign(:loading, false)
        |> assign(:case, case_record)
        |> assign(:runs, runs)
        |> assign(:page_title, "Case: #{case_record.identifier}")

      {:error, :not_found} ->
        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Case not found")
        |> push_navigate(to: ~p"/investigations/cases")
    end
  end

  defp status_badge_class(:pending), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp status_badge_class(:active), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_badge_class(:archived), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp priority_badge_class(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp priority_badge_class(:normal), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp priority_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp priority_badge_class(:urgent), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp priority_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp run_status_badge_class(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp run_status_badge_class(:initializing), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp run_status_badge_class(:collecting), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp run_status_badge_class(:analyzing), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
  defp run_status_badge_class(:validating), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp run_status_badge_class(:synthesizing), do: "bg-pink-100 text-pink-800 dark:bg-pink-900 dark:text-pink-300"
  defp run_status_badge_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp run_status_badge_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp run_status_badge_class(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp run_status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <!-- Breadcrumb -->
      <nav class="mb-6 flex" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/investigations/cases"}
              class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-400 dark:hover:text-white"
            >
              <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              Cases
            </.link>
          </li>
          <li>
            <div class="flex items-center">
              <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                {@page_title}
              </span>
            </div>
          </li>
        </ol>
      </nav>

      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-600 dark:text-gray-400">Loading case details...</span>
        </div>
      <% else %>
        <!-- Case Header -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between">
            <div class="flex-1">
              <div class="flex items-center gap-3 mb-2">
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  {@case.identifier}
                </h1>
                <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_badge_class(@case.status)}"}>
                  {@case.status}
                </span>
                <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{priority_badge_class(@case.priority)}"}>
                  {@case.priority}
                </span>
              </div>

              <dl class="grid grid-cols-1 md:grid-cols-3 gap-4 mt-4">
                <div>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                    Identifier Type
                  </dt>
                  <dd class="mt-1 text-sm text-gray-900 dark:text-white capitalize">
                    {@case.identifier_type}
                  </dd>
                </div>

                <div>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                    Created
                  </dt>
                  <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                    {Calendar.strftime(@case.inserted_at, "%Y-%m-%d %H:%M:%S")}
                  </dd>
                </div>

                <div>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                    Last Updated
                  </dt>
                  <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                    {Calendar.strftime(@case.updated_at, "%Y-%m-%d %H:%M:%S")}
                  </dd>
                </div>
              </dl>

              <%= if @case.tags && length(@case.tags) > 0 do %>
                <div class="mt-4">
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">
                    Tags
                  </dt>
                  <div class="flex flex-wrap gap-2">
                    <%= for tag <- @case.tags do %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                        {tag}
                      </span>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>

            <div class="mt-4 md:mt-0 md:ml-6 flex flex-col gap-2">
              <button
                phx-click="start_run"
                disabled={@starting_run || @case.status == :archived}
                class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                <%= if @starting_run do %>
                  <svg class="animate-spin -ml-1 mr-2 h-4 w-4" fill="none" viewBox="0 0 24 24">
                    <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4" />
                    <path
                      class="opacity-75"
                      fill="currentColor"
                      d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                    />
                  </svg>
                  Starting...
                <% else %>
                  <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                    />
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  Start New Run
                <% end %>
              </button>

              <div class="relative">
                <button
                  id="export-menu-button"
                  type="button"
                  class="inline-flex items-center justify-center w-full px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md shadow-sm hover:bg-gray-50 focus:outline-none dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
                >
                  <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M9 19l3 3m0 0l3-3m-3 3V10"
                    />
                  </svg>
                  Export
                </button>
              </div>

              <button
                phx-click="archive_case"
                data-confirm="Are you sure you want to archive this case?"
                class="inline-flex items-center justify-center px-4 py-2 border border-red-300 text-sm font-medium rounded-md text-red-700 bg-white hover:bg-red-50 focus:outline-none dark:bg-gray-800 dark:text-red-400 dark:border-red-600 dark:hover:bg-red-900"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 8h14M5 8a2 2 0 110-4h14a2 2 0 110 4M5 8v10a2 2 0 002 2h10a2 2 0 002-2V8m-9 4h4"
                  />
                </svg>
                Archive Case
              </button>
            </div>
          </div>
        </div>
        
    <!-- Runs Timeline -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
            Epistemic Runs Timeline
          </h2>

          <%= if Enum.empty?(@runs) do %>
            <div class="text-center py-12">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                />
              </svg>
              <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
                No runs yet
              </h3>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Start your first epistemic OSINT run to begin investigation.
              </p>
            </div>
          <% else %>
            <div class="flow-root">
              <ul role="list" class="-mb-8">
                <%= for {run, idx} <- Enum.with_index(@runs) do %>
                  <li>
                    <div class="relative pb-8">
                      <%= if idx < length(@runs) - 1 do %>
                        <span
                          class="absolute top-4 left-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700"
                          aria-hidden="true"
                        />
                      <% end %>

                      <div class="relative flex space-x-3">
                        <div>
                          <span class={"h-8 w-8 rounded-full flex items-center justify-center ring-8 ring-white dark:ring-gray-800 #{run_status_badge_class(run.status)}"}>
                            <%= if run.status == :completed do %>
                              <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                                <path
                                  fill-rule="evenodd"
                                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                                  clip-rule="evenodd"
                                />
                              </svg>
                            <% else %>
                              <%= if run.status == :failed do %>
                                <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                                  <path
                                    fill-rule="evenodd"
                                    d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                                    clip-rule="evenodd"
                                  />
                                </svg>
                              <% else %>
                                <div class="h-2 w-2 rounded-full bg-current" />
                              <% end %>
                            <% end %>
                          </span>
                        </div>

                        <div class="flex min-w-0 flex-1 justify-between space-x-4 pt-1.5">
                          <div>
                            <p class="text-sm text-gray-500 dark:text-gray-400">
                              <.link
                                navigate={~p"/investigations/runs/#{run.id}"}
                                class="font-medium text-gray-900 dark:text-white hover:text-blue-600 dark:hover:text-blue-400"
                              >
                                Run #{String.slice(run.id, 0, 8)}
                              </.link>
                              <span class="ml-2">
                                <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{run_status_badge_class(run.status)}"}>
                                  {run.status}
                                </span>
                              </span>
                            </p>

                            <%= if run.progress do %>
                              <div class="mt-2 flex items-center gap-2">
                                <div class="w-48 bg-gray-200 rounded-full h-2 dark:bg-gray-700">
                                  <div
                                    class="bg-blue-600 h-2 rounded-full"
                                    style={"width: #{Map.get(run.progress, "completion_pct", 0)}%"}
                                  />
                                </div>
                                <span class="text-xs text-gray-500 dark:text-gray-400">
                                  {Map.get(run.progress, "completion_pct", 0)}%
                                </span>
                              </div>
                            <% end %>
                          </div>

                          <div class="whitespace-nowrap text-right text-sm text-gray-500 dark:text-gray-400">
                            <time datetime={run.inserted_at}>
                              {Calendar.strftime(run.inserted_at, "%Y-%m-%d %H:%M")}
                            </time>

                            <%= if run.duration_ms do %>
                              <p class="mt-1 text-xs">
                                Duration: {format_duration(run.duration_ms)}
                              </p>
                            <% end %>
                          </div>
                        </div>
                      </div>
                    </div>
                  </li>
                <% end %>
              </ul>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp format_duration(ms) when is_integer(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)

    cond do
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end

  defp format_duration(_), do: "—"
end

defmodule PrismaticWeb.OsintInvestigateLive do
  @moduledoc """
  OSINT Investigation Dashboard - Enterprise-grade investigation management.

  Provides comprehensive investigation tracking, analysis, and reporting with
  real-time updates, triple-verification workflows, and enterprise compliance.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticWeb.Components.Density
  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.Contexts.OsintPersistent

  require Logger

  # Enterprise configuration
  @default_page_size 25

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to investigation updates
      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigations")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint_updates")
      rescue
        e in [ArgumentError, RuntimeError] ->
          Logger.warning("PubSub subscribe failed: #{inspect(e)}")
      end
    end

    socket =
      socket
      |> assign_defaults()
      |> load_investigations()
      |> assign_metrics()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_investigations", %{"filter" => filter}, socket) do
    socket =
      socket
      |> assign(:filter, filter)
      |> load_investigations()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort_investigations", %{"sort_by" => sort_by}, socket) do
    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> load_investigations()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_investigations", _params, socket) do
    socket =
      socket
      |> load_investigations()
      |> assign_metrics()
      |> put_flash(:info, "Investigations refreshed")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("archive_investigation", %{"id" => id}, socket) do
    case archive_investigation(id) do
      {:ok, _investigation} ->
        socket =
          socket
          |> load_investigations()
          |> put_flash(:info, "Investigation archived successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to archive: #{reason}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_investigation", %{"id" => id}, socket) do
    case delete_investigation(id) do
      {:ok, _investigation} ->
        socket =
          socket
          |> load_investigations()
          |> put_flash(:info, "Investigation deleted successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete: #{reason}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_investigation", %{"query" => query}, socket) do
    case Prismatic.OSINT.PersonInvestigationOrchestrator.start_investigation(query,
           operation_profile: :comprehensive
         ) do
      {:ok, profile} ->
        socket =
          socket
          |> push_navigate(to: ~p"/osint/person/profile/#{profile.id}")
          |> put_flash(:info, "Investigation started for #{profile.full_name}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start investigation: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info({:investigation_updated, investigation}, socket) do
    socket =
      socket
      |> update_investigation_in_list(investigation)
      |> assign_metrics()

    {:noreply, socket}
  end

  def handle_info({:investigation_completed, investigation}, socket) do
    socket =
      socket
      |> update_investigation_in_list(investigation)
      |> assign_metrics()
      |> put_flash(:info, "Investigation #{investigation.id} completed")

    {:noreply, socket}
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  # Private functions

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(
      UnifiedTable.unified_seo(
        page_title: "OSINT Investigations — Enterprise Intelligence",
        description:
          "Investigation management hub: real-time updates, triple-verification, compliance reporting, 552 specialized agents.",
        image: "/images/og/osint.png",
        type: "website",
        current_url: PrismaticWeb.Endpoint.url() <> "/osint"
      )
    )
    |> assign(:current_page, :osint)
    |> assign(:investigation, nil)
  end

  defp apply_action(socket, :show, %{"id" => id}) do
    case get_investigation(id) do
      {:ok, investigation} ->
        socket
        |> assign(:page_title, "Investigation: #{investigation.target}")
        |> assign(:investigation, investigation)
        |> load_investigation_details(investigation)

      {:error, :not_found} ->
        socket
        |> put_flash(:error, "Investigation not found")
        |> push_navigate(to: ~p"/osint/investigate")

      {:error, reason} ->
        socket
        |> put_flash(:error, "Error loading investigation: #{reason}")
        |> push_navigate(to: ~p"/osint/investigate")
    end
  end

  defp assign_defaults(socket) do
    socket
    |> assign(:density, Density.classes(:default))
    |> assign(:investigations, [])
    |> assign(:investigation, nil)
    |> assign(:filter, %{status: "all", type: "all", date_range: "all"})
    |> assign(:sort_by, "created_at_desc")
    |> assign(:page, 1)
    |> assign(:page_size, @default_page_size)
    |> assign(:total_count, 0)
    |> assign(:loading, false)
    |> assign(:metrics, %{})
  end

  defp load_investigations(socket) do
    %{filter: filter, sort_by: sort_by, page: page, page_size: page_size} = socket.assigns

    socket = assign(socket, :loading, true)

    case OsintPersistent.list_investigations(
           filter: filter,
           sort_by: sort_by,
           page: page,
           page_size: page_size
         ) do
      {:ok, %{investigations: investigations, total_count: total_count}} ->
        socket
        |> assign(:investigations, investigations)
        |> assign(:total_count, total_count)
        |> assign(:loading, false)

      {:error, reason} ->
        socket
        |> assign(:investigations, [])
        |> assign(:total_count, 0)
        |> assign(:loading, false)
        |> put_flash(:error, "Failed to load investigations: #{reason}")
    end
  end

  defp load_investigation_details(socket, investigation) do
    case OsintPersistent.get_investigation_details(investigation.id) do
      {:ok, details} ->
        assign(socket, :investigation_details, details)

      {:error, reason} ->
        require Logger

        Logger.warning("Failed to load investigation details for #{investigation.id}: #{inspect(reason)}")
        assign(socket, :investigation_details, %{})
    end
  end

  defp assign_metrics(socket) do
    case OsintPersistent.get_investigation_metrics() do
      {:ok, metrics} ->
        assign(socket, :metrics, metrics)

      {:error, _reason} ->
        assign(socket, :metrics, %{
          total: 0,
          active: 0,
          completed: 0,
          failed: 0,
          success_rate: 0.0
        })
    end
  end

  defp get_investigation(id) do
    OsintPersistent.get_investigation(id)
  end

  defp archive_investigation(id) do
    OsintPersistent.archive_investigation(id)
  end

  defp delete_investigation(id) do
    OsintPersistent.delete_investigation(id)
  end

  defp update_investigation_in_list(socket, updated_investigation) do
    investigations =
      Enum.map(socket.assigns.investigations, fn inv ->
        if inv.id == updated_investigation.id do
          updated_investigation
        else
          inv
        end
      end)

    assign(socket, :investigations, investigations)
  end

  # View helpers

  defp _format_status(:active), do: "Active"
  defp _format_status(:completed), do: "Completed"
  defp _format_status(:failed), do: "Failed"
  defp _format_status(:archived), do: "Archived"
  defp _format_status(status), do: status |> to_string() |> String.capitalize()

  defp _status_color(:active), do: "bg-blue-500/10 text-blue-300"
  defp _status_color(:completed), do: "bg-green-500/10 text-green-300"
  defp _status_color(:failed), do: "bg-red-500/10 text-red-300"
  defp _status_color(:archived), do: "bg-white/5 text-gray-300"
  defp _status_color(_), do: "bg-white/5 text-gray-300"

  defp _verification_status_icon(:verified), do: "✅"
  defp _verification_status_icon(:pending), do: "⚠️"
  defp _verification_status_icon(:failed), do: "❌"
  defp _verification_status_icon(_), do: "⏳"

  defp _format_date(date) when is_nil(date), do: "N/A"

  defp _format_date(%DateTime{} = date) do
    Calendar.strftime(date, "%Y-%m-%d %H:%M")
  end

  defp _format_date(date), do: to_string(date)

  # Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/5 shadow-sm border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <div class="md:flex md:items-center md:justify-between">
              <div class="flex-1 min-w-0">
                <h1 class="text-2xl font-bold leading-7 text-white sm:text-3xl sm:truncate">
                  {@page_title}
                </h1>
                <p class="mt-1 text-sm text-gray-400">
                  Enterprise-grade OSINT investigation management and analysis
                </p>
              </div>

              <div class="mt-4 flex md:mt-0 md:ml-4">
                <button
                  type="button"
                  phx-click="refresh_investigations"
                  class="inline-flex items-center px-4 py-2 border border-white/10 rounded-md shadow-sm text-sm font-medium text-gray-300 bg-white/5 hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
                >
                  <svg class="mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                    />
                  </svg>
                  Refresh
                </button>

                <.link
                  navigate={~p"/osint"}
                  class="ml-3 inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
                >
                  <svg class="mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 6v6m0 0v6m0-6h6m-6 0H6"
                    />
                  </svg>
                  New Investigation
                </.link>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <.inner_container variant={:app} class="py-8">
        <%= if @live_action == :index do %>
          {_render_investigation_list(assigns)}
        <% else %>
          {_render_investigation_detail(assigns)}
        <% end %>
      </.inner_container>
    </div>
    """
  end

  # Pattern-matches :density at function head to fail fast if caller forgets
  # to forward the assign (defensive — addresses Iter 14 P2 finding from
  # commit c8fbc4c709). All current callers pass full assigns map from
  # render/1 which assigns :density via mount/3, but explicit guard documents
  # the requirement and prevents future regressions if helper is exported.
  defp _render_investigation_list(%{density: _density} = assigns) do
    ~H"""
    <!-- Metrics Cards -->
    <div class={["grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 mb-8", @density.grid_gap]}>
      <div class="bg-white/5 overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-blue-500/10 rounded-md flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-blue-400"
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
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-400 truncate">
                  Total Investigations
                </dt>
                <dd class="text-lg font-medium text-white">
                  {Map.get(@metrics, :total) || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white/5 overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-yellow-500/10 rounded-md flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-yellow-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-400 truncate">Active</dt>
                <dd class="text-lg font-medium text-white">
                  {Map.get(@metrics, :active) || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white/5 overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-green-500/10 rounded-md flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-green-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-400 truncate">
                  Completed
                </dt>
                <dd class="text-lg font-medium text-white">
                  {Map.get(@metrics, :completed) || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white/5 overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-blue-500/10 rounded-md flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-blue-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-400 truncate">
                  Success Rate
                </dt>
                <dd class="text-lg font-medium text-white">
                  {Float.round(Map.get(@metrics, :success_rate) || 0.0, 1)}%
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Investigations Table -->
    <div class="bg-white/5 shadow overflow-hidden sm:rounded-md">
      <div class="px-4 py-5 sm:px-6 border-b border-white/5">
        <h3 class="text-lg leading-6 font-medium text-white">
          Recent Investigations
        </h3>
        <p class="mt-1 max-w-2xl text-sm text-gray-400">
          Comprehensive investigation tracking and analysis
        </p>
      </div>

      <%= if @loading do %>
        <div class="p-8 text-center">
          <div class="inline-flex items-center">
            <svg
              class="animate-spin -ml-1 mr-3 h-5 w-5 text-blue-500"
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
            >
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Loading investigations...
          </div>
        </div>
      <% else %>
        <%= if Enum.empty?(@investigations) do %>
          <div class="p-8 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              stroke="currentColor"
              fill="none"
              viewBox="0 0 48 48"
            >
              <path
                d="M34 40h10v-4a6 6 0 00-10.712-3.714M34 40H14m20 0v-4a9.971 9.971 0 00-.712-3.714M14 40H4v-4a6 6 0 0110.713-3.714M14 40v-4c0-1.313.253-2.566.713-3.714m0 0A10.003 10.003 0 0124 26c4.21 0 7.813 2.602 9.288 6.286M30 14a6 6 0 11-12 0 6 6 0 0112 0zm12 6a4 4 0 11-8 0 4 4 0 018 0zm-28 0a4 4 0 11-8 0 4 4 0 018 0z"
                stroke-width="2"
                stroke-linecap="round"
                stroke-linejoin="round"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-white">No investigations</h3>
            <p class="mt-1 text-sm text-gray-400">
              Get started by creating a new investigation.
            </p>
            <div class="mt-6">
              <.link
                navigate={~p"/osint"}
                class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg
                  class="-ml-1 mr-2 h-5 w-5"
                  xmlns="http://www.w3.org/2000/svg"
                  viewBox="0 0 20 20"
                  fill="currentColor"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                New Investigation
              </.link>
            </div>
          </div>
        <% else %>
          <ul class="divide-y divide-white/5">
            <%= for investigation <- @investigations do %>
              <li class="hover:bg-white/5">
                <.link
                  navigate={~p"/osint/investigate/#{investigation.id}"}
                  class="block px-4 py-4 sm:px-6"
                >
                  <div class="flex items-center justify-between">
                    <div class="flex items-center">
                      <div class="flex-shrink-0">
                        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{_status_color(investigation.status)}"}>
                          {_verification_status_icon(investigation.verification_status)} {_format_status(
                            investigation.status
                          )}
                        </span>
                      </div>
                      <div class="ml-4">
                        <div class="text-sm font-medium text-white">
                          {investigation.target}
                        </div>
                        <div class="text-sm text-gray-400">
                          {investigation.type} • Created {_format_date(investigation.created_at)}
                        </div>
                      </div>
                    </div>
                    <div class="flex items-center">
                      <div class="text-sm text-gray-400">
                        <%= if investigation.completed_at do %>
                          Completed {_format_date(investigation.completed_at)}
                        <% else %>
                          In progress
                        <% end %>
                      </div>
                      <svg
                        class="ml-2 h-5 w-5 text-gray-400"
                        xmlns="http://www.w3.org/2000/svg"
                        viewBox="0 0 20 20"
                        fill="currentColor"
                      >
                        <path
                          fill-rule="evenodd"
                          d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </div>
                  </div>
                </.link>
              </li>
            <% end %>
          </ul>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp _render_investigation_detail(assigns) do
    ~H"""
    <div class="bg-white/5 shadow overflow-hidden sm:rounded-lg">
      <div class="px-4 py-5 sm:px-6">
        <h3 class="text-lg leading-6 font-medium text-white">
          Investigation Details
        </h3>
        <p class="mt-1 max-w-2xl text-sm text-gray-400">
          Comprehensive analysis and verification results
        </p>
      </div>

      <div class="border-t border-white/5 px-4 py-5 sm:p-0">
        <%= if @investigation do %>
          <dl class="sm:divide-y sm:divide-white/5 sm:divide-gray-700">
            <div class="py-4 sm:py-5 sm:grid lg:grid-cols-3 sm:gap-4 sm:px-6">
              <dt class="text-sm font-medium text-gray-400">Target</dt>
              <dd class="mt-1 text-sm text-white sm:mt-0 sm:col-span-2">
                {@investigation.target}
              </dd>
            </div>

            <div class="py-4 sm:py-5 sm:grid lg:grid-cols-3 sm:gap-4 sm:px-6">
              <dt class="text-sm font-medium text-gray-400">Type</dt>
              <dd class="mt-1 text-sm text-white sm:mt-0 sm:col-span-2">
                {@investigation.type}
              </dd>
            </div>

            <div class="py-4 sm:py-5 sm:grid lg:grid-cols-3 sm:gap-4 sm:px-6">
              <dt class="text-sm font-medium text-gray-400">Status</dt>
              <dd class="mt-1 text-sm text-white sm:mt-0 sm:col-span-2">
                <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{_status_color(@investigation.status)}"}>
                  {_verification_status_icon(@investigation.verification_status)} {_format_status(@investigation.status)}
                </span>
              </dd>
            </div>

            <div class="py-4 sm:py-5 sm:grid lg:grid-cols-3 sm:gap-4 sm:px-6">
              <dt class="text-sm font-medium text-gray-400">Created</dt>
              <dd class="mt-1 text-sm text-white sm:mt-0 sm:col-span-2">
                {_format_date(@investigation.created_at)}
              </dd>
            </div>

            <%= if @investigation.completed_at do %>
              <div class="py-4 sm:py-5 sm:grid lg:grid-cols-3 sm:gap-4 sm:px-6">
                <dt class="text-sm font-medium text-gray-400">Completed</dt>
                <dd class="mt-1 text-sm text-white sm:mt-0 sm:col-span-2">
                  {_format_date(@investigation.completed_at)}
                </dd>
              </div>
            <% end %>
          </dl>
        <% else %>
          <div class="p-8 text-center">
            <p class="text-sm text-gray-400">Investigation not found</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end

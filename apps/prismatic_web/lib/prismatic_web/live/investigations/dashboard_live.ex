# TACH:PROPERTY_OK - LiveView module, not a pure function module
defmodule PrismaticWeb.Investigations.DashboardLive do
  @moduledoc """
  Real-time investigation dashboard showing status, progress, and results.

  Features:
  - Live progress updates via PubSub
  - Real-time data source status
  - Interactive findings exploration
  - Report generation controls
  """

  use PrismaticWeb, :live_view

  require Logger

  alias Prismatic.Investigations.Investigation
  alias Prismatic.Reports.Builder

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{id}")
    end

    # ZERO:RESCUE_OK - Defensive mount for Repo lookups
    try do
      case Prismatic.Repo.get(Investigation, id) do
        nil ->
          {:ok, push_navigate(socket, to: ~p"/investigations")}

        investigation ->
          investigation = Prismatic.Repo.preload(investigation, [:template, :data_source_results])

          {:ok,
           socket
           |> assign(:investigation, investigation)
           |> assign(:page_title, "Investigation: #{investigation.template.name}")
           |> load_dashboard_data()}
      end
    rescue
      e ->
        Logger.warning("[InvestigationsDashboard] Mount failed: #{Exception.message(e)}")
        {:ok, push_navigate(socket, to: ~p"/investigations")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("generate_report", _params, socket) do
    investigation = socket.assigns.investigation

    case Builder.generate(investigation) do
      {:ok, path} ->
        {:noreply,
         socket
         |> put_flash(:info, "Report generated: #{path}")
         |> reload_investigation()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Report generation failed: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_workflow", _params, socket) do
    investigation = socket.assigns.investigation

    # PLAT-2034 IMPLEMENTED: Investigation workflow execution with async processing
    case Prismatic.Investigations.execute_workflow(investigation) do
      {:ok, running_investigation} ->
        {:noreply,
         socket
         |> put_flash(:info, "Investigation workflow started successfully")
         |> assign(:investigation, running_investigation)
         |> assign(:executing, true)}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to start investigation workflow: #{inspect(reason)}")
         |> assign(:executing, false)}
    end
  end

  @impl true
  def handle_info({:investigation_updated, investigation}, socket) do
    {:noreply, assign(socket, :investigation, investigation)}
  end

  @impl true
  def handle_info({:task_result, {:ok, investigation}}, socket) do
    {:noreply,
     socket
     |> assign(:investigation, investigation)
     |> assign(:executing, false)
     |> put_flash(:info, "Investigation completed!")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-bold text-white">{@investigation.template.name}</h1>
            <p class="text-sm text-gray-500">
              Investigation ID: {String.slice(@investigation.id, 0..7)}
            </p>
          </div>

          <div class="flex gap-2">
            <%= if @investigation.status == "pending" do %>
              <button
                phx-click="execute_workflow"
                class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
              >
                Start Investigation
              </button>
            <% end %>

            <%= if @investigation.status == "completed" && !@investigation.report_generated_at do %>
              <button
                phx-click="generate_report"
                class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700"
              >
                Generate Report
              </button>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Status Cards -->
      <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-500">Status</div>
          <div class="text-2xl font-bold">
            <span class={status_color(@investigation.status)}>
              {String.upcase(@investigation.status)}
            </span>
          </div>
        </div>

        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-500">Progress</div>
          <div class="text-2xl font-bold">{@investigation.progress_percentage}%</div>
          <div class="w-full bg-white/10 rounded-full h-2 mt-2">
            <div
              class="bg-blue-600 h-2 rounded-full"
              style={"width: #{@investigation.progress_percentage}%"}
            >
            </div>
          </div>
        </div>

        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-500">Current Stage</div>
          <div class="text-lg font-semibold">{@investigation.current_stage || "Pending"}</div>
        </div>

        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-500">Due Date</div>
          <div class="text-lg font-semibold">
            <%= if @investigation.due_at do %>
              {Calendar.strftime(@investigation.due_at, "%Y-%m-%d %H:%M")}
            <% else %>
              N/A
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Target Information -->
      <div class="bg-white/[0.03] rounded-lg shadow p-6 mb-6">
        <h2 class="text-lg font-semibold mb-4">Target Information</h2>
        <dl class="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <%= for {key, value} <- @investigation.target_data do %>
            <div>
              <dt class="text-sm text-gray-500">{humanize_key(key)}</dt>
              <dd class="text-sm font-medium text-white">{value}</dd>
            </div>
          <% end %>
        </dl>
      </div>
      
    <!-- Data Sources Status -->
      <div class="bg-white/[0.03] rounded-lg shadow p-6 mb-6">
        <h2 class="text-lg font-semibold mb-4">Data Sources</h2>
        <div class="space-y-3">
          <%= for source <- @data_sources do %>
            <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
              <div class="flex items-center gap-3">
                <div class={[
                  "w-3 h-3 rounded-full",
                  source_status_color(source.status)
                ]}>
                </div>
                <div>
                  <div class="font-medium">{source.connector_name}</div>
                  <div class="text-xs text-gray-500">
                    {source.status} {if source.fetched_at,
                      do: "at #{Calendar.strftime(source.fetched_at, "%H:%M")}"}
                  </div>
                </div>
              </div>

              <%= if source.status == "completed" do %>
                <span class="text-xs bg-green-500/10 text-green-300 px-2 py-1 rounded">
                  ✓ Complete
                </span>
              <% end %>

              <%= if source.status == "failed" do %>
                <span class="text-xs bg-red-500/10 text-red-300 px-2 py-1 rounded">
                  ✗ Failed
                </span>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Findings Summary -->
      <%= if map_size(@investigation.findings) > 0 do %>
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold mb-4">Key Findings</h2>
          <div class="space-y-4">
            <%= for {section_id, findings} <- @investigation.findings do %>
              <div>
                <h3 class="font-medium text-white mb-2">{humanize_key(section_id)}</h3>
                <ul class="list-disc list-inside space-y-1 text-sm text-gray-600">
                  <%= for finding <- findings do %>
                    <li>{inspect(finding)}</li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Report Status -->
      <%= if @investigation.report_generated_at do %>
        <div class="bg-green-50 border border-green-200 rounded-lg p-6 mt-6">
          <h2 class="text-lg font-semibold text-green-900 mb-2">Report Generated</h2>
          <p class="text-sm text-green-700 mb-4">
            Report was generated at {Calendar.strftime(
              @investigation.report_generated_at,
              "%Y-%m-%d %H:%M:%S"
            )}
          </p>
          <a
            href={~p"/investigations/#{@investigation.id}/report"}
            class="inline-block px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700"
          >
            View Report
          </a>
        </div>
      <% end %>
    </div>
    """
  end

  ## Private Functions

  defp load_dashboard_data(socket) do
    investigation = socket.assigns.investigation
    data_sources = investigation.data_source_results || []

    socket
    |> assign(:data_sources, data_sources)
    |> assign(:executing, false)
  end

  defp reload_investigation(socket) do
    investigation = Prismatic.Repo.reload!(socket.assigns.investigation)
    investigation = Prismatic.Repo.preload(investigation, [:template, :data_source_results])
    assign(socket, :investigation, investigation)
  end

  defp status_color("pending"), do: "text-gray-600"
  defp status_color("in_progress"), do: "text-blue-600"
  defp status_color("completed"), do: "text-green-600"
  defp status_color("failed"), do: "text-red-600"
  defp status_color(_), do: "text-gray-600"

  defp source_status_color("completed"), do: "bg-green-500"
  defp source_status_color("fetching"), do: "bg-blue-500 animate-pulse"
  defp source_status_color("failed"), do: "bg-red-500"
  defp source_status_color(_), do: "bg-gray-400"

  defp humanize_key(key) when is_atom(key), do: humanize_key(Atom.to_string(key))

  defp humanize_key(key) when is_binary(key) do
    key
    |> String.replace("_", " ")
    |> String.capitalize()
  end
end

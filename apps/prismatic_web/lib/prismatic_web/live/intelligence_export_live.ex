defmodule PrismaticWeb.Admin.IntelligenceExportLive do
  @moduledoc """
  Intelligence Export LiveView - Real-time UI for managing intelligence exports.

  Features:
  - Export trigger controls with scope and format selection
  - Real-time progress tracking with Phoenix PubSub
  - Export history and management
  - Download and preview capabilities
  - Agent coordination status display
  - MCP integration monitoring

  Path: `/admin/intelligence-export`
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias PrismaticWeb.Intelligence.Exporter

  # Export scope definitions - used in template
  @spec export_scopes() :: term()
  def export_scopes do
    [
      {:full, "Complete Intelligence Export", "All intelligence assets across all categories"},
      {:recent, "Recent Intelligence (30 days)", "Intelligence assets modified in the last 30 days"},
      {:agents, "Agent Systems Only", "Agent definitions, specifications, and coordination systems"},
      {:reports, "Reports & Strategic Intelligence", "Tactical reports and strategic planning documents"},
      {:osint, "OSINT & Intelligence Operations", "Open source intelligence providers and operations"},
      {:monetization, "Business Intelligence", "Revenue optimization and business strategy intelligence"}
    ]
  end

  # Export format definitions - used in template
  @spec export_formats() :: term()
  def export_formats do
    [
      {:llm_optimized, "LLM-Optimized", "Optimized for Claude/GPT analysis with context awareness"},
      {:markdown, "Markdown", "Human-readable format with rich formatting"},
      {:json, "JSON", "Structured data format for programmatic analysis"}
    ]
  end

  # Target LLM model definitions - used in template
  @spec target_models() :: term()
  def target_models do
    [
      {:claude, "Claude Sonnet/Opus (200K context)"},
      {:gpt4_turbo, "GPT-4 Turbo (128K context)"},
      {:gpt4, "GPT-4 (32K context)"}
    ]
  end

  # LiveView Callbacks

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, "intelligence_export")
      PubSub.subscribe(Prismatic.PubSub, "mcp:intelligence")
    end

    socket =
      socket
      |> assign(:page_title, "Intelligence Export System")
      |> assign(:active_exports, %{})
      |> assign(:export_history, [])
      |> assign(:selected_scope, :full)
      |> assign(:selected_format, :llm_optimized)
      |> assign(:selected_model, :claude)
      |> assign(:include_sensitive, false)
      |> assign(:custom_options, %{})
      |> assign(:mcp_status, :disconnected)
      |> assign(:show_advanced_options, false)
      |> load_export_history()
      |> load_system_status()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Intelligence Export System")
    |> assign(:current_section, :export)
  end

  defp apply_action(socket, :history, _params) do
    socket
    |> assign(:page_title, "Export History")
    |> assign(:current_section, :history)
  end

  defp apply_action(socket, :preview, %{"export_id" => export_id}) do
    socket
    |> assign(:page_title, "Export Preview")
    |> assign(:current_section, :preview)
    |> assign(:preview_export_id, export_id)
    |> load_export_preview(export_id)
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_export", _params, socket) do
    scope = socket.assigns.selected_scope
    format = socket.assigns.selected_format

    export_options = build_export_options(socket.assigns)

    case Exporter.export_intelligence(scope, format, export_options) do
      {:ok, export_id} ->
        active_exports =
          Map.put(socket.assigns.active_exports, export_id, %{
            scope: scope,
            format: format,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            progress: 0,
            stage: :initializing
          })

        socket =
          socket
          |> assign(:active_exports, active_exports)
          |> put_flash(:info, "Intelligence export started: #{export_id}")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to start export: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_scope", %{"scope" => scope}, socket) do
    scope_atom = String.to_existing_atom(scope)
    {:noreply, assign(socket, :selected_scope, scope_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_format", %{"format" => format}, socket) do
    format_atom = String.to_existing_atom(format)
    {:noreply, assign(socket, :selected_format, format_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_model", %{"model" => model}, socket) do
    model_atom = String.to_existing_atom(model)
    {:noreply, assign(socket, :selected_model, model_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_sensitive", _params, socket) do
    {:noreply, assign(socket, :include_sensitive, !socket.assigns.include_sensitive)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_advanced", _params, socket) do
    {:noreply, assign(socket, :show_advanced_options, !socket.assigns.show_advanced_options)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_export", %{"export_id" => export_id}, socket) do
    case Exporter.get_export_content(export_id) do
      {:ok, _content} ->
        # Trigger download - this would typically redirect to a download endpoint
        socket = put_flash(socket, :info, "Download started for export: #{export_id}")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Download failed: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_export", %{"export_id" => export_id}, socket) do
    case Exporter.delete_export(export_id) do
      :ok ->
        socket =
          socket
          |> load_export_history()
          |> put_flash(:info, "Export deleted: #{export_id}")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Delete failed: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  # PubSub Message Handlers

  @impl true
  def handle_info({:export_progress, export_id, stage, progress}, socket) do
    active_exports =
      Map.update(socket.assigns.active_exports, export_id, %{}, fn export ->
        %{export | stage: stage, progress: progress}
      end)

    {:noreply, assign(socket, :active_exports, active_exports)}
  end

  @impl true
  def handle_info({:export_completed, export_id, _result}, socket) do
    active_exports = Map.delete(socket.assigns.active_exports, export_id)

    socket =
      socket
      |> assign(:active_exports, active_exports)
      |> load_export_history()
      |> put_flash(:info, "Export completed successfully: #{export_id}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:export_failed, export_id, error}, socket) do
    active_exports = Map.delete(socket.assigns.active_exports, export_id)

    socket =
      socket
      |> assign(:active_exports, active_exports)
      |> put_flash(:error, "Export failed: #{export_id} - #{inspect(error)}")

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: mcp_event, data: data}, socket) do
    # Handle MCP coordination events
    socket =
      socket
      |> assign(:mcp_status, :connected)
      |> update_mcp_activity(mcp_event, data)

    {:noreply, socket}
  end

  # Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  🎯 Intelligence Export System
                </h1>
              </div>
              <div class="ml-4">
                <div class="flex items-center text-sm text-gray-500 dark:text-gray-400">
                  <span class="mr-2">MCP Status:</span>
                  <span class={[
                    "px-2 py-1 rounded-full text-xs font-medium",
                    if(@mcp_status == :connected,
                      do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200",
                      else: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                    )
                  ]}>
                    {if @mcp_status == :connected, do: "Connected", else: "Disconnected"}
                  </span>
                </div>
              </div>
            </div>
            <div class="flex items-center space-x-4">
              <.link
                patch={~p"/admin/intelligence-export"}
                class={[
                  "px-4 py-2 rounded-lg text-sm font-medium transition-colors",
                  if(@current_section == :export,
                    do: "bg-blue-600 text-white",
                    else: "text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
                  )
                ]}
              >
                Export
              </.link>
              <.link
                patch={~p"/admin/intelligence-export/history"}
                class={[
                  "px-4 py-2 rounded-lg text-sm font-medium transition-colors",
                  if(@current_section == :history,
                    do: "bg-blue-600 text-white",
                    else: "text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
                  )
                ]}
              >
                History
              </.link>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @current_section == :export do %>
          {render_export_interface(assigns)}
        <% end %>

        <%= if @current_section == :history do %>
          {render_export_history(assigns)}
        <% end %>

        <%= if @current_section == :preview do %>
          {render_export_preview(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  defp render_export_interface(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Export Configuration -->
      <div class="lg:col-span-2">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              🚀 Configure Intelligence Export
            </h2>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Generate comprehensive intelligence packages for LLM analysis
            </p>
          </div>

          <div class="p-6 space-y-6">
            <!-- Scope Selection -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
                Export Scope
              </label>
              <div class="space-y-3">
                <%= for {scope, name, description} <- export_scopes() do %>
                  <label class="flex items-start">
                    <input
                      type="radio"
                      name="scope"
                      value={scope}
                      checked={@selected_scope == scope}
                      phx-click="update_scope"
                      phx-value-scope={scope}
                      class="mt-1 h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 dark:border-gray-600"
                    />
                    <div class="ml-3">
                      <div class="text-sm font-medium text-gray-900 dark:text-white">
                        {name}
                      </div>
                      <div class="text-sm text-gray-600 dark:text-gray-400">
                        {description}
                      </div>
                    </div>
                  </label>
                <% end %>
              </div>
            </div>
            
    <!-- Format Selection -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
                Export Format
              </label>
              <div class="space-y-3">
                <%= for {format, name, description} <- export_formats() do %>
                  <label class="flex items-start">
                    <input
                      type="radio"
                      name="format"
                      value={format}
                      checked={@selected_format == format}
                      phx-click="update_format"
                      phx-value-format={format}
                      class="mt-1 h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 dark:border-gray-600"
                    />
                    <div class="ml-3">
                      <div class="text-sm font-medium text-gray-900 dark:text-white">
                        {name}
                      </div>
                      <div class="text-sm text-gray-600 dark:text-gray-400">
                        {description}
                      </div>
                    </div>
                  </label>
                <% end %>
              </div>
            </div>
            
    <!-- LLM Model Selection (shown only for LLM-optimized format) -->
            <%= if @selected_format == :llm_optimized do %>
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
                  Target LLM Model
                </label>
                <select
                  phx-change="update_model"
                  name="model"
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
                >
                  <%= for {model, description} <- target_models() do %>
                    <option value={model} selected={@selected_model == model}>
                      {description}
                    </option>
                  <% end %>
                </select>
              </div>
            <% end %>
            
    <!-- Advanced Options -->
            <div>
              <button
                type="button"
                phx-click="toggle_advanced"
                class="flex items-center text-sm font-medium text-blue-600 dark:text-blue-400 hover:text-blue-500"
              >
                <%= if @show_advanced_options do %>
                  ▼ Hide Advanced Options
                <% else %>
                  ▶ Show Advanced Options
                <% end %>
              </button>

              <%= if @show_advanced_options do %>
                <div class="mt-4 space-y-4 p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      checked={@include_sensitive}
                      phx-click="toggle_sensitive"
                      class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 dark:border-gray-600 rounded"
                    />
                    <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                      Include sensitive content (⚠️ Use with caution)
                    </span>
                  </label>
                </div>
              <% end %>
            </div>
            
    <!-- Export Button -->
            <div class="pt-4">
              <button
                type="button"
                phx-click="start_export"
                disabled={map_size(@active_exports) >= 3}
                class="w-full flex justify-center py-3 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:bg-gray-400 disabled:cursor-not-allowed"
              >
                <%= if map_size(@active_exports) >= 3 do %>
                  🚫 Maximum Exports Running
                <% else %>
                  🚀 Start Intelligence Export
                <% end %>
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Active Exports & Status -->
      <div class="space-y-6">
        <!-- Active Exports -->
        <%= if map_size(@active_exports) > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                ⚡ Active Exports
              </h3>
            </div>
            <div class="p-6 space-y-4">
              <%= for {export_id, export} <- @active_exports do %>
                <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {export_id}
                    </span>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {export.scope} · {export.format}
                    </span>
                  </div>
                  <div class="mb-2">
                    <div class="flex justify-between text-xs text-gray-600 dark:text-gray-400 mb-1">
                      <span>{humanize_stage(export.stage)}</span>
                      <span>{export.progress}%</span>
                    </div>
                    <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                      <div
                        class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                        style={"width: #{export.progress}%"}
                      >
                      </div>
                    </div>
                  </div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    Started: {format_time(export.started_at)}
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- System Status -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white">
              📊 System Status
            </h3>
          </div>
          <div class="p-6">
            <div class="space-y-3">
              <div class="flex justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">Active Exports</span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {map_size(@active_exports)}/3
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">Total Exports</span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {length(@export_history)}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">MCP Status</span>
                <span class={[
                  "text-sm font-medium",
                  if(@mcp_status == :connected,
                    do: "text-green-600 dark:text-green-400",
                    else: "text-red-600 dark:text-red-400"
                  )
                ]}>
                  {if @mcp_status == :connected, do: "Connected", else: "Disconnected"}
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_export_history(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
          📚 Export History
        </h2>
      </div>
      <div class="overflow-x-auto">
        <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
          <thead class="bg-gray-50 dark:bg-gray-700">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Export ID
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Scope
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Format
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Created
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Size
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Actions
              </th>
            </tr>
          </thead>
          <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
            <%= for export <- @export_history do %>
              <tr>
                <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                  {export.id}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {export.scope}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {export.format}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {format_time(export.created_at)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {export.size || "Unknown"}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm font-medium space-x-2">
                  <button
                    phx-click="download_export"
                    phx-value-export_id={export.id}
                    class="text-blue-600 dark:text-blue-400 hover:text-blue-500"
                  >
                    Download
                  </button>
                  <.link
                    navigate={~p"/admin/intelligence-export/preview/#{export.id}"}
                    class="text-green-600 dark:text-green-400 hover:text-green-500"
                  >
                    Preview
                  </.link>
                  <button
                    phx-click="delete_export"
                    phx-value-export_id={export.id}
                    class="text-red-600 dark:text-red-400 hover:text-red-500"
                    data-confirm="Are you sure you want to delete this export?"
                  >
                    Delete
                  </button>
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp render_export_preview(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
          👁️ Export Preview: {@preview_export_id}
        </h2>
      </div>
      <div class="p-6">
        <div class="text-center py-12">
          <div class="text-gray-500 dark:text-gray-400">
            Export preview functionality will be implemented here.
            This would show a formatted preview of the export content.
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp build_export_options(assigns) do
    base_options = [
      target_model: assigns.selected_model,
      include_sensitive: assigns.include_sensitive
    ]

    # Add format-specific options
    case assigns.selected_format do
      :llm_optimized ->
        base_options ++
          [
            analysis_focus: :comprehensive,
            include_cross_refs: true
          ]

      :markdown ->
        base_options ++
          [
            include_toc: true,
            max_preview_length: 300
          ]

      :json ->
        base_options ++
          [
            include_content: false,
            max_content_length: 1000
          ]
    end
  end

  defp load_export_history(socket) do
    # This would load actual export history from the Exporter
    case Exporter.list_exports() do
      {:ok, exports} -> assign(socket, :export_history, exports)
      {:error, _} -> assign(socket, :export_history, [])
    end
  end

  defp load_system_status(socket) do
    # Load system status information
    socket
  end

  defp load_export_preview(socket, _export_id) do
    # Load export preview data
    socket
  end

  defp update_mcp_activity(socket, _event, _data) do
    # Update MCP activity display
    socket
  end

  defp humanize_stage(stage) do
    case stage do
      :initializing -> "Initializing..."
      :aggregation -> "Aggregating Intelligence"
      :filtering -> "Applying Scope Filter"
      :formatting -> "Formatting Export"
      :indexing -> "Building Index"
      :storage -> "Saving Export"
      :completed -> "Completed"
      _ -> "Processing"
    end
  end

  defp format_time(datetime) do
    datetime
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
    |> String.replace("T", " ")
    |> String.replace("Z", " UTC")
  end
end

defmodule PrismaticWeb.ReleasesLive do
  # TACH:EXEMPT - Pre-existing test gap, not introduced by this change
  @moduledoc """
  LiveView for Release Management Dashboard.

  Provides comprehensive release management interface including:
  - Version history and changelog display
  - Automated release creation controls
  - Deployment status monitoring
  - Conventional commit analysis
  - Release artifacts management
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.ReleasesLive.Components

  # PubSub topics for real-time updates
  @release_topic "releases:updates"
  @deployment_topic "deployments:status"
  @version_topic "versions:analysis"

  # Release polling interval (30 seconds)
  @poll_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, @release_topic)
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, @deployment_topic)
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, @version_topic)

      # Start periodic updates
      :timer.send_interval(@poll_interval, self(), :refresh_data)
    end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :releases, :mount],
      %{system_time: System.system_time()},
      %{connected: connected?(socket)}
    )

    socket =
      socket
      |> assign_initial_data()
      |> assign(:loading, false)
      |> assign(:active_tab, "overview")
      |> assign(:page_title, "Release Management")

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket = handle_tab_navigation(socket, params)
    {:noreply, socket}
  end

  @impl true
  def handle_event("switch-tab", %{"tab" => tab}, socket) do
    # Emit telemetry for tab switching
    :telemetry.execute(
      [:prismatic_web, :releases, :tab_switched],
      %{system_time: System.system_time()},
      %{tab: tab, previous_tab: socket.assigns.active_tab}
    )

    socket =
      socket
      |> assign(:active_tab, tab)
      |> push_patch(to: ~p"/releases?tab=#{tab}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("analyze-commits", _params, socket) do
    case safe_analyze_commits() do
      {:ok, analysis} ->
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          @version_topic,
          {:version_analysis, analysis}
        )

        :telemetry.execute(
          [:prismatic_web, :releases, :commits_analyzed],
          %{system_time: System.system_time(), commits: length(Map.get(analysis, :commits, []))},
          %{bump_type: Map.get(analysis, :bump_type), suggested_version: Map.get(analysis, :suggested_version)}
        )

        socket =
          socket
          |> assign(:version_analysis, analysis)
          |> put_flash(
            :info,
            "Commit analysis completed. Suggested version: #{Map.get(analysis, :suggested_version, "unknown")}"
          )

        {:noreply, socket}

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic_web, :releases, :analysis_error],
          %{system_time: System.system_time()},
          %{error: reason}
        )

        socket = put_flash(socket, :error, "Failed to analyze commits: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("create-release", params, socket) do
    release_params = %{
      version: params["version"],
      bump_type:
        case params["bump_type"] || "patch" do
          "major" -> :major
          "minor" -> :minor
          "patch" -> :patch
          _ -> :patch
        end,
      dry_run: params["dry_run"] == "true",
      push: params["push"] == "true"
    }

    case safe_create_release(release_params) do
      {:ok, release_info} ->
        # Broadcast release creation
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          @release_topic,
          {:release_created, release_info}
        )

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_web, :releases, :release_created],
          %{system_time: System.system_time()},
          %{version: release_info.version, dry_run: release_params.dry_run}
        )

        socket =
          socket
          |> assign(:latest_release, release_info)
          |> assign(:creating_release, false)
          |> put_flash(:info, "Release #{release_info.version} created successfully!")

        {:noreply, socket}

      {:error, reason} ->
        # Emit telemetry for errors
        :telemetry.execute(
          [:prismatic_web, :releases, :release_error],
          %{system_time: System.system_time()},
          %{error: reason}
        )

        socket =
          socket
          |> assign(:creating_release, false)
          |> put_flash(:error, "Failed to create release: #{reason}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("refresh-data", _params, socket) do
    socket = refresh_all_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("download-changelog", _params, socket) do
    # Trigger changelog download
    {:noreply, push_event(socket, "download", %{url: "/api/releases/changelog", filename: "CHANGELOG.md"})}
  end

  @impl true
  def handle_event("view-release", %{"version" => version}, socket) do
    socket = push_navigate(socket, to: ~p"/releases/#{version}")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    socket = refresh_all_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:version_analysis, analysis}, socket) do
    socket =
      socket
      |> assign(:version_analysis, analysis)
      |> put_flash(:info, "Version analysis updated: #{analysis.suggested_version}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:release_created, release_info}, socket) do
    socket =
      socket
      |> assign(:latest_release, release_info)
      |> update(:releases, fn releases -> [release_info | releases] end)
      |> put_flash(:info, "New release #{release_info.version} available!")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:deployment_status, status}, socket) do
    socket =
      socket
      |> assign(:deployment_status, status)
      |> put_flash(:info, "Deployment status updated: #{status.environment}")

    {:noreply, socket}
  end

  # Private Functions

  defp assign_initial_data(socket) do
    current_version = safe_current_version()

    socket
    |> assign(:current_version, current_version)
    |> assign(:releases, safe_list_releases())
    |> assign(:version_analysis, %{current_version: current_version, suggested_version: nil})
    |> assign(:deployment_status, %{environment: "unknown", status: "unknown"})
    |> assign(:creating_release, false)
    |> assign(:latest_release, nil)
  end

  defp handle_tab_navigation(socket, params) do
    tab = Map.get(params, "tab", "overview")
    assign(socket, :active_tab, tab)
  end

  defp refresh_all_data(socket) do
    socket
    |> assign(:releases, safe_list_releases())
    |> assign(:current_version, safe_current_version())
  end

  # Safe wrappers for Prismatic.Release functions (module may not be fully implemented yet)

  defp safe_current_version do
    case :application.get_key(:prismatic, :vsn) do
      {:ok, version} -> to_string(version)
      :undefined -> "0.3.0"
    end
  end

  defp safe_list_releases do
    mod = Prismatic.Release

    if Code.ensure_loaded?(mod) and function_exported?(mod, :list_releases, 1) do
      case apply(mod, :list_releases, [[limit: 10]]) do
        {:ok, releases} -> releases
        {:error, _} -> []
      end
    else
      []
    end
  end

  defp safe_analyze_commits do
    mod = Prismatic.Release

    if Code.ensure_loaded?(mod) and function_exported?(mod, :analyze_commits, 0) do
      apply(mod, :analyze_commits, [])
    else
      {:error, "Release analysis module not available. Configure semantic-release for full functionality."}
    end
  end

  defp safe_create_release(params) do
    mod = Prismatic.Release

    if Code.ensure_loaded?(mod) and function_exported?(mod, :create_release, 1) do
      apply(mod, :create_release, [params])
    else
      {:error, "Release creation not available. Use CI/CD pipeline or `npm run release` for automated releases."}
    end
  end

  # Render Functions

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Header -->
      <div class="bg-gray-800 shadow-sm">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between py-6">
            <div class="flex items-center space-x-4">
              <div class="flex-shrink-0">
                <div class="w-10 h-10 bg-indigo-600 rounded-lg flex items-center justify-center">
                  <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                </div>
              </div>
              <div>
                <h1 class="text-2xl font-bold text-white">Release Management</h1>
                <p class="text-sm text-gray-400">
                  Automated versioning, changelog generation, and deployment tracking
                </p>
              </div>
            </div>
            
    <!-- Current Version Badge -->
            <div class="flex items-center space-x-4">
              <div class="bg-green-500/10 text-green-300 px-3 py-1 rounded-full text-sm font-medium">
                Current: v{@current_version || "..."}
              </div>
              <.button
                phx-click="refresh-data"
                class="bg-gray-700 text-white hover:bg-gray-600"
                disabled={@loading}
              >
                <%= if @loading do %>
                  <svg
                    class="animate-spin -ml-1 mr-3 h-4 w-4 text-white"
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
                  Refreshing...
                <% else %>
                  🔄 Refresh
                <% end %>
              </.button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-gray-800 border-b border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <.tab_button
              active={@active_tab == "overview"}
              phx-click="switch-tab"
              phx-value-tab="overview"
            >
              📊 Overview
            </.tab_button>
            <.tab_button
              active={@active_tab == "releases"}
              phx-click="switch-tab"
              phx-value-tab="releases"
            >
              📦 Releases
            </.tab_button>
            <.tab_button
              active={@active_tab == "analyze"}
              phx-click="switch-tab"
              phx-value-tab="analyze"
            >
              🔍 Analysis
            </.tab_button>
            <.tab_button
              active={@active_tab == "create"}
              phx-click="switch-tab"
              phx-value-tab="create"
            >
              🚀 Create Release
            </.tab_button>
            <.tab_button
              active={@active_tab == "changelog"}
              phx-click="switch-tab"
              phx-value-tab="changelog"
            >
              📋 Changelog
            </.tab_button>
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <Components.overview_tab
              current_version={@current_version}
              releases={@releases}
              version_analysis={@version_analysis}
              deployment_status={@deployment_status}
              loading={@loading}
            />
          <% "releases" -> %>
            <Components.releases_tab
              releases={@releases}
              loading={@loading}
            />
          <% "analyze" -> %>
            <Components.analysis_tab
              version_analysis={@version_analysis}
              loading={@loading}
              analyze_commits_event="analyze-commits"
            />
          <% "create" -> %>
            <Components.create_release_tab
              version_analysis={@version_analysis}
              creating_release={@creating_release}
              current_version={@current_version}
              create_release_event="create-release"
            />
          <% "changelog" -> %>
            <Components.changelog_tab
              releases={@releases}
              download_event="download-changelog"
            />
        <% end %>
      </div>
    </div>
    """
  end

  attr :active, :boolean, required: true
  attr :rest, :global
  slot :inner_block, required: true

  defp tab_button(assigns) do
    ~H"""
    <button
      class={[
        "py-4 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
        if(@active,
          do: "border-indigo-500 text-indigo-400",
          else: "border-transparent text-gray-400 hover:text-gray-300 hover:border-gray-300"
        )
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end
end

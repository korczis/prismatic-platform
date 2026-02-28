defmodule PrismaticReleaseWeb.ReleaseLive.Index do
  @moduledoc """
  LiveView dashboard for release management.

  Displays current version, recent releases, quality gate status,
  and provides release creation controls.
  """

  use Phoenix.LiveView

  alias PrismaticReleaseManagement.VersionManager
  alias PrismaticReleaseManagement.ReleaseCoordinator

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      send(self(), :load_release_data)
    end

    {:ok,
     assign(socket,
       page_title: "Release Management",
       current_version: nil,
       recent_releases: [],
       quality_status: nil,
       system_status: nil,
       loading: true
     )}
  end

  @impl true
  def handle_info(:load_release_data, socket) do
    current_version = VersionManager.current_version()
    system_status = ReleaseCoordinator.system_status()
    recent_releases = ReleaseCoordinator.recent_releases(10)

    {:noreply,
     assign(socket,
       current_version: format_version(current_version),
       system_status: format_status(system_status),
       recent_releases: format_releases(recent_releases),
       loading: false
     )}
  end

  @impl true
  def handle_event("create_release", %{"type" => type}, socket) do
    bump_type = String.to_existing_atom(type)

    case ReleaseCoordinator.create_release(bump_type, %{dry_run: false}) do
      {:ok, release} ->
        {:noreply,
         socket
         |> put_flash(:info, "Release #{release.version} created successfully")
         |> push_navigate(to: "/releases")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Release failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <div class="flex items-center justify-between mb-8">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Release Management</h1>
          <p class="mt-1 text-gray-500 dark:text-gray-400">
            Version management, quality gates, and changelog generation
          </p>
        </div>
        <div class="flex gap-3">
          <button
            phx-click="create_release"
            phx-value-type="patch"
            class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
          >
            Patch Release
          </button>
          <button
            phx-click="create_release"
            phx-value-type="minor"
            class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
          >
            Minor Release
          </button>
          <button
            phx-click="create_release"
            phx-value-type="major"
            class="px-4 py-2 bg-orange-600 text-white rounded-lg hover:bg-orange-700 transition-colors"
          >
            Major Release
          </button>
        </div>
      </div>

      <%= if @loading do %>
        <div class="flex items-center justify-center py-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-500">Loading release data...</span>
        </div>
      <% else %>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
          <.stat_card title="Current Version" value={@current_version} icon="tag" />
          <.stat_card title="System Status" value={@system_status} icon="check-circle" />
          <.stat_card title="Recent Releases" value={length(@recent_releases)} icon="archive" />
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Release History</h2>
          </div>
          <div class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= if Enum.empty?(@recent_releases) do %>
              <div class="px-6 py-8 text-center text-gray-500">
                No releases found. Create your first release above.
              </div>
            <% else %>
              <%= for release <- @recent_releases do %>
                <div class="px-6 py-4 flex items-center justify-between">
                  <div>
                    <span class="font-mono font-semibold text-gray-900 dark:text-white">
                      <%= release.version %>
                    </span>
                    <span class="ml-3 text-sm text-gray-500"><%= release.date %></span>
                  </div>
                  <span class={"px-2 py-1 text-xs rounded-full #{release_badge_class(release.type)}"}>
                    <%= release.type %>
                  </span>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400"><%= @title %></p>
          <p class="mt-1 text-2xl font-semibold text-gray-900 dark:text-white"><%= @value %></p>
        </div>
        <div class="p-3 bg-blue-100 dark:bg-blue-900 rounded-full">
          <span class="text-blue-600 dark:text-blue-400"><%= @icon %></span>
        </div>
      </div>
    </div>
    """
  end

  @spec format_version({:ok, Version.t()} | {:error, term()}) :: String.t()
  defp format_version({:ok, version}), do: to_string(version)
  defp format_version(_), do: "unknown"

  @spec format_status({:ok, map()} | {:error, term()}) :: String.t()
  defp format_status({:ok, %{overall: status}}), do: to_string(status)
  defp format_status(_), do: "unknown"

  @spec format_releases({:ok, [map()]} | {:error, term()}) :: [map()]
  defp format_releases({:ok, releases}), do: releases
  defp format_releases(_), do: []

  @spec release_badge_class(atom()) :: String.t()
  defp release_badge_class(:major), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
  defp release_badge_class(:minor), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp release_badge_class(_), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
end

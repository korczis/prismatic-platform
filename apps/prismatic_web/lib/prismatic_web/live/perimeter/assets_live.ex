defmodule PrismaticWeb.Perimeter.AssetsLive do
  @moduledoc """
  Prismatic Perimeter Assets Page - Asset Discovery and Inventory.

  Displays discovered external attack surface assets:
  - Domains and subdomains
  - IP addresses
  - SSL certificates
  - Cloud resources
  - Exposed services

  Supports filtering, sorting, and detailed asset views.
  """
  use PrismaticWeb, :live_view

  @update_interval 30_000

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :refresh_assets)
    end

    tenant_id = Map.get(session, "tenant_id", "tenant_default")

    socket =
      socket
      |> assign(:page_title, "Perimeter Assets")
      |> assign(:tenant_id, tenant_id)
      |> assign(:loading, true)
      |> assign(:filter, :all)
      |> assign(:sort_by, :discovered_at)
      |> assign(:sort_dir, :desc)
      |> load_assets()

    {:ok, socket}
  end

  @impl true
  def handle_event("filter", %{"type" => type}, socket) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    filter = PrismaticSafety.AtomSafety.safe_to_atom!(type, :asset_types, :all)
    {:noreply, socket |> assign(:filter, filter) |> load_assets()}
  end

  @impl true
  def handle_event("sort", %{"field" => field}, socket) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    field_atom = PrismaticSafety.AtomSafety.safe_to_atom!(field, :sort_fields, :name)
    new_dir = if socket.assigns.sort_by == field_atom && socket.assigns.sort_dir == :asc, do: :desc, else: :asc

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_dir, new_dir)
      |> load_assets()

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, socket |> assign(:loading, true) |> load_assets()}
  end

  @impl true
  def handle_info(:refresh_assets, socket) do
    {:noreply, load_assets(socket)}
  end

  defp load_assets(socket) do
    assets = fetch_assets(socket.assigns.tenant_id, socket.assigns.filter)

    sorted_assets =
      case socket.assigns.sort_dir do
        :asc -> Enum.sort_by(assets, &Map.get(&1, socket.assigns.sort_by))
        :desc -> Enum.sort_by(assets, &Map.get(&1, socket.assigns.sort_by), :desc)
      end

    socket
    |> assign(:assets, sorted_assets)
    |> assign(:asset_counts, count_assets_by_type(assets))
    |> assign(:loading, false)
    |> assign(:last_update, DateTime.utc_now())
  end

  defp fetch_assets(_tenant_id, filter) do
    # Mock assets for MVP
    all_assets = [
      %{
        id: "a-001",
        type: :domain,
        value: "example.com",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -86_400, :second),
        status: :monitored
      },
      %{
        id: "a-002",
        type: :domain,
        value: "api.example.com",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -72_000, :second),
        status: :monitored
      },
      %{
        id: "a-003",
        type: :subdomain,
        value: "staging.example.com",
        risk_level: :medium,
        discovered_at: DateTime.add(DateTime.utc_now(), -36_000, :second),
        status: :monitored
      },
      %{
        id: "a-004",
        type: :subdomain,
        value: "dev.example.com",
        risk_level: :high,
        discovered_at: DateTime.add(DateTime.utc_now(), -18_000, :second),
        status: :new
      },
      %{
        id: "a-005",
        type: :ip_address,
        value: "192.168.1.100",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -43_200, :second),
        status: :monitored
      },
      %{
        id: "a-006",
        type: :ip_address,
        value: "10.0.0.50",
        risk_level: :medium,
        discovered_at: DateTime.add(DateTime.utc_now(), -21_600, :second),
        status: :monitored
      },
      %{
        id: "a-007",
        type: :certificate,
        value: "*.example.com (expires in 30d)",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        status: :monitored
      },
      %{
        id: "a-008",
        type: :certificate,
        value: "api.example.com (expires in 7d)",
        risk_level: :high,
        discovered_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        status: :alert
      },
      %{
        id: "a-009",
        type: :service,
        value: "HTTPS on 443 - example.com",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -14_400, :second),
        status: :monitored
      },
      %{
        id: "a-010",
        type: :service,
        value: "SSH on 22 - staging.example.com",
        risk_level: :high,
        discovered_at: DateTime.add(DateTime.utc_now(), -10_800, :second),
        status: :alert
      },
      %{
        id: "a-011",
        type: :cloud_resource,
        value: "s3://example-bucket",
        risk_level: :medium,
        discovered_at: DateTime.add(DateTime.utc_now(), -28_800, :second),
        status: :monitored
      },
      %{
        id: "a-012",
        type: :cloud_resource,
        value: "Azure Blob - storage-prod",
        risk_level: :low,
        discovered_at: DateTime.add(DateTime.utc_now(), -50_400, :second),
        status: :monitored
      }
    ]

    case filter do
      :all -> all_assets
      type -> Enum.filter(all_assets, &(&1.type == type))
    end
  end

  defp count_assets_by_type(assets) do
    Enum.reduce(assets, %{}, fn asset, acc ->
      Map.update(acc, asset.type, 1, &(&1 + 1))
    end)
  end

  defp time_ago(datetime) do
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp risk_badge_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp risk_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp risk_badge_class(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp risk_badge_class(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp risk_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp status_badge_class(:monitored), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp status_badge_class(:alert), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_badge_class(:new), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Header -->
      <div class="bg-gray-800 border-b border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <div class="flex items-center space-x-4">
                <.link navigate={~p"/perimeter"} class="text-gray-400 hover:text-white">
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
                  </svg>
                </.link>
                <h1 class="text-2xl font-bold text-white">Asset Inventory</h1>
              </div>
              <p class="mt-1 text-sm text-gray-400">Discovered external attack surface assets</p>
            </div>

            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-gray-600 rounded-lg text-sm font-medium text-gray-300 bg-gray-700 hover:bg-gray-600"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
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

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Filter Tabs -->
        <div class="mb-6 flex flex-wrap gap-2">
          <button
            phx-click="filter"
            phx-value-type="all"
            class={"px-4 py-2 rounded-lg text-sm font-medium #{if @filter == :all, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
          >
            All ({length(@assets)})
          </button>
          <%= for {type, count} <- @asset_counts do %>
            <button
              phx-click="filter"
              phx-value-type={type}
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @filter == type, do: "bg-blue-600 text-white", else: "bg-gray-700 text-gray-300 hover:bg-gray-600"}"}
            >
              {type |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()} ({count})
            </button>
          <% end %>
        </div>
        
    <!-- Assets Table -->
        <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 overflow-hidden">
          <table class="min-w-full divide-y divide-gray-700">
            <thead class="bg-gray-900">
              <tr>
                <th
                  scope="col"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider cursor-pointer hover:text-white"
                  phx-click="sort"
                  phx-value-field="type"
                >
                  Type
                </th>
                <th
                  scope="col"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider cursor-pointer hover:text-white"
                  phx-click="sort"
                  phx-value-field="value"
                >
                  Asset
                </th>
                <th
                  scope="col"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider cursor-pointer hover:text-white"
                  phx-click="sort"
                  phx-value-field="risk_level"
                >
                  Risk
                </th>
                <th
                  scope="col"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider cursor-pointer hover:text-white"
                  phx-click="sort"
                  phx-value-field="status"
                >
                  Status
                </th>
                <th
                  scope="col"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider cursor-pointer hover:text-white"
                  phx-click="sort"
                  phx-value-field="discovered_at"
                >
                  Discovered
                </th>
              </tr>
            </thead>
            <tbody class="bg-gray-800 divide-y divide-gray-700">
              <%= for asset <- @assets do %>
                <tr class="hover:bg-gray-700/50">
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class="text-gray-300 capitalize">
                      {asset.type |> Atom.to_string() |> String.replace("_", " ")}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <span class="text-white font-medium">{asset.value}</span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{risk_badge_class(asset.risk_level)}"}>
                      {asset.risk_level}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_badge_class(asset.status)}"}>
                      {asset.status}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-gray-400 text-sm">
                    {time_ago(asset.discovered_at)}
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end
end

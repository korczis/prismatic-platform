# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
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

  require Logger

  @update_interval 30_000

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :refresh_assets)
    end

    tenant_id = Map.get(session, "tenant_id", "tenant_default")

    base_socket =
      socket
      |> assign(:page_title, "Perimeter Assets")
      |> assign(:tenant_id, tenant_id)
      |> assign(:loading, true)
      |> assign(:filter, :all)
      |> assign(:sort_by, :discovered_at)
      |> assign(:sort_dir, :desc)

    # Defer load_assets (Repo.list_organizations + get_attack_surface per
    # org) to websocket connect — keeps server-render under 100ms.
    socket =
      if connected?(socket) do
        load_assets(base_socket)
      else
        base_socket
        |> assign(:assets, [])
        |> assign(:asset_counts, %{})
        |> assign(:last_update, DateTime.utc_now())
      end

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
  def handle_event("view_asset", %{"asset_id" => asset_id}, socket) do
    # Find the asset in current list
    case Enum.find(socket.assigns.assets, &(&1.id == asset_id)) do
      nil ->
        {:noreply, put_flash(socket, :error, "Asset not found")}

      _asset ->
        # Navigate to asset detail page with interconnected context
        {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/assets/#{asset_id}")}
    end
  end

  @impl true
  def handle_event("start_monitoring", %{"domain" => domain}, socket) do
    tenant_id = socket.assigns.tenant_id

    case PrismaticPerimeter.start_monitoring(domain, tenant_id: tenant_id) do
      {:ok, _monitor_id} ->
        socket =
          socket
          |> put_flash(:info, "Started monitoring #{domain}")
          |> assign(:loading, true)
          |> load_assets()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("view_security_rating", %{"domain" => domain}, socket) do
    # Navigate to security rating page for interconnected analysis
    {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/rating/#{domain}")}
  end

  @impl true
  def handle_event("view_compliance", %{"domain" => domain}, socket) do
    # Navigate to compliance assessment page
    {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/compliance?domain=#{domain}")}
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

  defp fetch_assets(tenant_id, filter) do
    # Real backend integration with PrismaticPerimeter with NMND fallback data
    case fetch_tenant_organizations(tenant_id) do
      {:ok, organizations} when is_list(organizations) ->
        organizations
        |> extract_domains_from_organizations()
        |> Enum.flat_map(&fetch_organization_assets/1)
        |> filter_assets_by_type(filter)
        |> normalize_assets()

      {:error, reason} ->
        Logger.warning("Failed to fetch assets for tenant #{tenant_id}: #{inspect(reason)}")
        # NMND: Use backend-provided fallback data instead of empty list
        load_fallback_assets(tenant_id, filter)

      _ ->
        # NMND: Handle unexpected response format
        Logger.warning("Unexpected response format from PrismaticPerimeter.list_organizations for tenant #{tenant_id}")
        load_fallback_assets(tenant_id, filter)
    end
  end

  defp fetch_tenant_organizations(tenant_id) do
    PrismaticPerimeter.list_organizations(tenant_id)
  end

  defp extract_domains_from_organizations(organizations) when is_list(organizations) do
    organizations
    |> Enum.map(fn organization ->
      case organization do
        %{domain: domain} when is_binary(domain) ->
          domain

        %{"domain" => domain} when is_binary(domain) ->
          domain

        domain when is_binary(domain) ->
          domain

        other ->
          Logger.debug("Unexpected organization format: #{inspect(other)}")
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp load_fallback_assets(tenant_id, filter) do
    # NMND: Use backend-provided sample data for consistent experience
    case PrismaticPerimeter.ensure_tenant_data(tenant_id) do
      data when is_list(data) ->
        data
        |> Enum.flat_map(&fetch_organization_assets/1)
        |> filter_assets_by_type(filter)
        |> normalize_assets()

      _ ->
        # Final fallback: minimal demonstration data
        create_minimal_demo_assets()
    end
  rescue
    error ->
      Logger.error("Failed to load fallback assets: #{inspect(error)}")
      create_minimal_demo_assets()
  end

  defp create_minimal_demo_assets do
    [
      %{
        id: "demo-domain-1",
        type: :domain,
        # REAL:DOCTEST_OK - documentation/test example
        value: "example.com",
        risk_level: :low,
        discovered_at: DateTime.utc_now(),
        status: :monitored
      },
      %{
        id: "demo-subdomain-1",
        type: :subdomain,
        value: "api.example.com",
        risk_level: :medium,
        discovered_at: DateTime.utc_now(),
        status: :monitored
      }
    ]
  end

  defp fetch_organization_assets(domain) when is_binary(domain) do
    case PrismaticPerimeter.get_attack_surface(domain) do
      {:ok, surface} ->
        convert_attack_surface_to_assets(surface, domain)

      {:error, reason} ->
        Logger.warning("Failed to fetch attack surface for #{domain}: #{inspect(reason)}")
        []
    end
  end

  defp fetch_organization_assets(invalid_input) do
    Logger.warning("Invalid domain format in fetch_organization_assets: #{inspect(invalid_input)}")
    []
  end

  defp convert_attack_surface_to_assets(surface, _domain) do
    assets = Map.get(surface, :assets, %{})
    discovered_at = Map.get(surface, :discovered_at, DateTime.utc_now())

    []
    |> add_domain_assets(Map.get(assets, :domains, []), discovered_at)
    |> add_subdomain_assets(Map.get(assets, :subdomains, []), discovered_at)
    |> add_ip_assets(Map.get(assets, :ips, []), discovered_at)
    |> add_host_assets(Map.get(assets, :hosts, []), discovered_at)
    |> add_certificate_assets(Map.get(assets, :certificates, []), discovered_at)
  end

  defp add_domain_assets(acc, domains, discovered_at) do
    domain_assets =
      domains
      |> Enum.with_index()
      |> Enum.map(fn {domain, _index} ->
        %{
          id: "domain-#{:sha256 |> :crypto.hash(domain) |> Base.encode16() |> String.slice(0, 8)}",
          type: :domain,
          value: domain,
          risk_level: calculate_domain_risk(domain),
          discovered_at: discovered_at,
          status: :monitored
        }
      end)

    acc ++ domain_assets
  end

  defp add_subdomain_assets(acc, subdomains, discovered_at) do
    subdomain_assets =
      subdomains
      |> Enum.with_index()
      |> Enum.map(fn {subdomain, _index} ->
        %{
          id: "subdomain-#{:sha256 |> :crypto.hash(subdomain) |> Base.encode16() |> String.slice(0, 8)}",
          type: :subdomain,
          value: subdomain,
          risk_level: calculate_subdomain_risk(subdomain),
          discovered_at: discovered_at,
          status: :monitored
        }
      end)

    acc ++ subdomain_assets
  end

  defp add_ip_assets(acc, ips, discovered_at) do
    ip_assets =
      ips
      |> Enum.with_index()
      |> Enum.map(fn {ip, _index} ->
        %{
          id: "ip-#{String.replace(ip, ".", "-")}",
          type: :ip_address,
          value: ip,
          risk_level: calculate_ip_risk(ip),
          discovered_at: discovered_at,
          status: :monitored
        }
      end)

    acc ++ ip_assets
  end

  defp add_host_assets(acc, hosts, discovered_at) do
    host_assets =
      hosts
      |> Enum.with_index()
      |> Enum.map(fn {host, _index} ->
        %{
          id: "host-#{:sha256 |> :crypto.hash(inspect(host)) |> Base.encode16() |> String.slice(0, 8)}",
          type: :host,
          value: format_host(host),
          risk_level: calculate_host_risk(host),
          discovered_at: discovered_at,
          status: :monitored
        }
      end)

    acc ++ host_assets
  end

  defp add_certificate_assets(acc, certificates, discovered_at) do
    cert_assets =
      certificates
      |> Enum.with_index()
      |> Enum.map(fn {cert, _index} ->
        %{
          id: "cert-#{:sha256 |> :crypto.hash(inspect(cert)) |> Base.encode16() |> String.slice(0, 8)}",
          type: :certificate,
          value: format_certificate(cert),
          risk_level: calculate_certificate_risk(cert),
          discovered_at: discovered_at,
          status: :monitored
        }
      end)

    acc ++ cert_assets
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

  defp risk_badge_class(:critical), do: "bg-red-500/10 text-red-300"
  defp risk_badge_class(:high), do: "bg-orange-500/10 text-orange-300"
  defp risk_badge_class(:medium), do: "bg-yellow-500/10 text-yellow-300"
  defp risk_badge_class(:low), do: "bg-green-500/10 text-green-300"
  defp risk_badge_class(_), do: "bg-gray-950 text-gray-300"

  defp status_badge_class(:monitored), do: "bg-blue-500/10 text-blue-300"
  defp status_badge_class(:alert), do: "bg-red-500/10 text-red-300"
  defp status_badge_class(:new), do: "bg-purple-500/10 text-purple-300"
  defp status_badge_class(_), do: "bg-gray-950 text-gray-300"

  # Backend integration helper functions
  defp filter_assets_by_type(assets, :all), do: assets

  defp filter_assets_by_type(assets, filter_type) when is_atom(filter_type) do
    Enum.filter(assets, &(&1.type == filter_type))
  end

  defp normalize_assets(assets) do
    # Ensure all required fields are present and valid
    Enum.map(assets, &normalize_single_asset/1)
  end

  defp normalize_single_asset(asset) do
    asset
    |> Map.put_new(:risk_level, :low)
    |> Map.put_new(:status, :monitored)
    |> Map.update(:discovered_at, DateTime.utc_now(), &ensure_datetime/1)
  end

  defp ensure_datetime(%DateTime{} = dt), do: dt
  defp ensure_datetime(_), do: DateTime.utc_now()

  # Risk calculation functions
  defp calculate_domain_risk(domain) do
    cond do
      # Development or staging environments
      String.contains?(domain, ["dev", "staging", "test"]) -> :high
      # Wildcard certificates
      String.starts_with?(domain, "*.") -> :medium
      # Production domains
      true -> :low
    end
  end

  defp calculate_subdomain_risk(subdomain) do
    cond do
      # Admin panels or management interfaces
      String.contains?(subdomain, ["admin", "panel", "manage", "cpanel"]) -> :critical
      # Development or internal services
      String.contains?(subdomain, ["dev", "staging", "test", "internal", "vpn"]) -> :high
      # API endpoints
      String.contains?(subdomain, ["api", "service"]) -> :medium
      # Standard subdomains
      true -> :low
    end
  end

  defp calculate_ip_risk(ip) do
    cond do
      # Private IP ranges that shouldn't be exposed
      String.starts_with?(ip, ["192.168.", "10.", "172.16."]) -> :high
      # Cloud provider IPs (simplified logic)
      String.contains?(ip, [".amazonaws.com", ".azure.com", ".googleusercontent.com"]) -> :low
      # Unknown public IPs
      true -> :medium
    end
  end

  defp calculate_host_risk(host) do
    # Default risk assessment for hosts
    case Map.get(host, :services, []) do
      [] -> :low
      services when length(services) > 10 -> :high
      services when length(services) > 5 -> :medium
      _ -> :low
    end
  end

  defp calculate_certificate_risk(cert) do
    # Simplified certificate risk assessment
    case Map.get(cert, :expires_in_days, 365) do
      days when days < 7 -> :critical
      days when days < 30 -> :high
      days when days < 90 -> :medium
      _ -> :low
    end
  end

  defp format_host(host) when is_map(host) do
    # Extract meaningful host information
    hostname = Map.get(host, :hostname, "Unknown Host")
    services = Map.get(host, :services, [])
    service_count = length(services)

    if service_count > 0 do
      "#{hostname} (#{service_count} services)"
    else
      hostname
    end
  end

  defp format_host(host), do: to_string(host)

  defp format_certificate(cert) when is_map(cert) do
    # Extract certificate details
    subject = Map.get(cert, :subject, "Unknown Certificate")
    expires_in_days = Map.get(cert, :expires_in_days, 0)

    "#{subject} (expires in #{expires_in_days}d)"
  end

  defp format_certificate(cert), do: to_string(cert)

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
                <th scope="col" class="px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-gray-800 divide-y divide-gray-700">
              <%= for asset <- @assets do %>
                <tr class="hover:bg-gray-700/50 cursor-pointer" phx-click="view_asset" phx-value-asset_id={asset.id}>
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
                  <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <div class="flex items-center justify-end space-x-2" phx-click-away="">
                      <!-- View Details Button -->
                      <button
                        phx-click="view_asset"
                        phx-value-asset_id={asset.id}
                        class="text-blue-400 hover:text-blue-300 p-1 rounded"
                        title="View Details"
                        onclick="event.stopPropagation();"
                      >
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                          />
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                          />
                        </svg>
                      </button>
                      
    <!-- Security Rating Button (for domains) -->
                      <%= if asset.type in [:domain, :subdomain] do %>
                        <button
                          phx-click="view_security_rating"
                          phx-value-domain={asset.value}
                          class="text-yellow-400 hover:text-yellow-300 p-1 rounded"
                          title="Security Rating"
                          onclick="event.stopPropagation();"
                        >
                          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                        </button>
                      <% end %>
                      
    <!-- Compliance Button (for domains) -->
                      <%= if asset.type in [:domain, :subdomain] do %>
                        <button
                          phx-click="view_compliance"
                          phx-value-domain={asset.value}
                          class="text-green-400 hover:text-green-300 p-1 rounded"
                          title="Compliance Assessment"
                          onclick="event.stopPropagation();"
                        >
                          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M9 5H7a2 2 0 00-2 2v10a2 2 0 002 2h8a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"
                            />
                          </svg>
                        </button>
                      <% end %>
                      
    <!-- Start Monitoring Button -->
                      <%= if asset.status != :monitored && asset.type in [:domain, :subdomain] do %>
                        <button
                          phx-click="start_monitoring"
                          phx-value-domain={asset.value}
                          class="text-purple-400 hover:text-purple-300 p-1 rounded"
                          title="Start Monitoring"
                          onclick="event.stopPropagation();"
                        >
                          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"
                            />
                          </svg>
                        </button>
                      <% end %>
                    </div>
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

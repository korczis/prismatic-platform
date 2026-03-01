defmodule PrismaticWeb.Perimeter.AssetDetailLive do
  @moduledoc """
  Asset Detail Page - Comprehensive asset analysis and management.

  Provides detailed view of individual perimeter assets with:
  - Asset information and metadata
  - Risk assessment details
  - Historical monitoring data
  - Related assets and dependencies
  - Remediation recommendations
  - Interconnected navigation to security ratings, compliance, etc.
  """
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  def mount(%{"asset_id" => asset_id}, session, socket) do
    tenant_id = Map.get(session, "tenant_id", "tenant_default")

    socket =
      socket
      |> assign(:page_title, "Asset Details")
      |> assign(:asset_id, asset_id)
      |> assign(:tenant_id, tenant_id)
      |> assign(:asset, nil)
      |> assign(:loading, true)
      |> assign(:related_assets, [])
      |> assign(:risk_details, %{})
      |> assign(:monitoring_status, nil)
      |> assign(:recommendations, [])
      |> load_asset_details()

    {:ok, socket}
  end

  @impl true
  def handle_event("start_monitoring", %{"domain" => domain}, socket) do
    case PrismaticPerimeter.start_monitoring(domain, tenant_id: socket.assigns.tenant_id) do
      {:ok, _monitor_id} ->
        socket =
          socket
          |> put_flash(:info, "Started monitoring for #{domain}")
          |> load_asset_details()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("view_security_rating", %{"domain" => domain}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/rating/#{domain}")}
  end

  @impl true
  def handle_event("view_compliance", %{"domain" => domain}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/compliance?domain=#{domain}")}
  end

  @impl true
  def handle_event("view_related_asset", %{"asset_id" => asset_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/perimeter/assets/#{asset_id}")}
  end

  defp load_asset_details(socket) do
    asset_id = socket.assigns.asset_id
    tenant_id = socket.assigns.tenant_id

    # Load asset details from attack surface data
    case find_asset_by_id(tenant_id, asset_id) do
      {:ok, asset} ->
        socket
        |> assign(:asset, asset)
        |> assign(:loading, false)
        |> load_related_data(asset)

      {:error, reason} ->
        Logger.warning("Failed to load asset #{asset_id}: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Asset not found")
    end
  end

  defp find_asset_by_id(tenant_id, asset_id) do
    # Get all organizations and search for the asset
    case PrismaticPerimeter.list_organizations(tenant_id) do
      {:ok, organizations} ->
        organizations
        |> Enum.find_value(fn domain ->
          case PrismaticPerimeter.get_attack_surface(domain) do
            {:ok, surface} ->
              assets = convert_attack_surface_to_assets(surface, domain)
              Enum.find(assets, &(&1.id == asset_id))

            {:error, _} ->
              nil
          end
        end)
        |> case do
          nil -> {:error, :not_found}
          asset -> {:ok, asset}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp convert_attack_surface_to_assets(surface, _domain) do
    # Same logic as AssetsLive but focused on single asset lookup
    assets = Map.get(surface, :assets, %{})
    discovered_at = Map.get(surface, :discovered_at, DateTime.utc_now())

    []
    |> add_domain_assets(Map.get(assets, :domains, []), discovered_at)
    |> add_subdomain_assets(Map.get(assets, :subdomains, []), discovered_at)
    |> add_ip_assets(Map.get(assets, :ips, []), discovered_at)
    |> add_host_assets(Map.get(assets, :hosts, []), discovered_at)
    |> add_certificate_assets(Map.get(assets, :certificates, []), discovered_at)
  end

  # Include the same asset conversion functions as AssetsLive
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

  defp load_related_data(socket, asset) do
    # Load monitoring status if applicable
    monitoring_status =
      if asset.type in [:domain, :subdomain] do
        get_monitoring_status(asset.value)
      end

    # Generate risk details and recommendations
    risk_details = generate_risk_details(asset)
    recommendations = generate_recommendations(asset)
    related_assets = find_related_assets(socket.assigns.tenant_id, asset)

    socket
    |> assign(:monitoring_status, monitoring_status)
    |> assign(:risk_details, risk_details)
    |> assign(:recommendations, recommendations)
    |> assign(:related_assets, related_assets)
  end

  defp get_monitoring_status(domain) do
    # Check if domain is being monitored
    case PrismaticPerimeter.get_monitoring_status(domain) do
      {:ok, status} -> status
      {:error, _} -> nil
    end
  end

  defp generate_risk_details(asset) do
    %{
      level: asset.risk_level,
      factors: get_risk_factors(asset),
      score: calculate_risk_score(asset),
      trend: get_risk_trend(asset)
    }
  end

  defp get_risk_factors(asset) do
    case asset.type do
      :domain ->
        [
          "External exposure assessment",
          "SSL/TLS configuration",
          "DNS security headers",
          "Content security policy"
        ]

      :subdomain ->
        [
          "Administrative interface detection",
          "Development environment exposure",
          "Authentication requirements",
          "Service enumeration results"
        ]

      :ip_address ->
        [
          "Public IP exposure",
          "Open port analysis",
          "Geolocation assessment",
          "Threat intelligence correlation"
        ]

      :certificate ->
        [
          "Certificate validity period",
          "Certificate chain validation",
          "Cryptographic strength",
          "Certificate transparency logs"
        ]

      _ ->
        ["General security assessment"]
    end
  end

  defp calculate_risk_score(asset) do
    # Convert risk level to numeric score
    case asset.risk_level do
      :critical -> 90
      :high -> 75
      :medium -> 50
      :low -> 25
      _ -> 10
    end
  end

  defp get_risk_trend(_asset) do
    # For now return stable - in production this would track historical data
    :stable
  end

  defp generate_recommendations(asset) do
    case asset.risk_level do
      :critical ->
        [
          "Immediate investigation required",
          "Consider removing from public exposure",
          "Implement additional security controls",
          "Enable continuous monitoring"
        ]

      :high ->
        [
          "Review security configuration",
          "Update authentication mechanisms",
          "Restrict public access if possible",
          "Monitor for suspicious activity"
        ]

      :medium ->
        [
          "Regular security assessment",
          "Keep software updated",
          "Review access permissions",
          "Monitor for changes"
        ]

      :low ->
        [
          "Maintain current security posture",
          "Periodic security reviews",
          "Continue monitoring"
        ]

      _ ->
        ["No specific recommendations"]
    end
  end

  defp find_related_assets(_tenant_id, _asset) do
    # In production, this would find assets related by domain, IP range, etc.
    []
  end

  # Include the same risk calculation functions as AssetsLive
  defp calculate_domain_risk(domain) do
    cond do
      String.contains?(domain, ["dev", "staging", "test"]) -> :high
      String.starts_with?(domain, "*.") -> :medium
      true -> :low
    end
  end

  defp calculate_subdomain_risk(subdomain) do
    cond do
      String.contains?(subdomain, ["admin", "panel", "manage", "cpanel"]) -> :critical
      String.contains?(subdomain, ["dev", "staging", "test", "internal", "vpn"]) -> :high
      String.contains?(subdomain, ["api", "service"]) -> :medium
      true -> :low
    end
  end

  defp calculate_ip_risk(ip) do
    cond do
      String.starts_with?(ip, ["192.168.", "10.", "172.16."]) -> :high
      String.contains?(ip, [".amazonaws.com", ".azure.com", ".googleusercontent.com"]) -> :low
      true -> :medium
    end
  end

  defp calculate_host_risk(host) do
    case Map.get(host, :services, []) do
      [] -> :low
      services when length(services) > 10 -> :high
      services when length(services) > 5 -> :medium
      _ -> :low
    end
  end

  defp calculate_certificate_risk(cert) do
    case Map.get(cert, :expires_in_days, 365) do
      days when days < 7 -> :critical
      days when days < 30 -> :high
      days when days < 90 -> :medium
      _ -> :low
    end
  end

  defp format_host(host) when is_map(host) do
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
    subject = Map.get(cert, :subject, "Unknown Certificate")
    expires_in_days = Map.get(cert, :expires_in_days, 0)

    "#{subject} (expires in #{expires_in_days}d)"
  end

  defp format_certificate(cert), do: to_string(cert)

  defp risk_badge_class(:critical), do: "bg-red-500/10 text-red-300"
  defp risk_badge_class(:high), do: "bg-orange-500/10 text-orange-300"
  defp risk_badge_class(:medium), do: "bg-yellow-500/10 text-yellow-300"
  defp risk_badge_class(:low), do: "bg-green-500/10 text-green-300"
  defp risk_badge_class(_), do: "bg-gray-950 text-gray-300"

  defp status_badge_class(:monitored), do: "bg-blue-500/10 text-blue-300"
  defp status_badge_class(:alert), do: "bg-red-500/10 text-red-300"
  defp status_badge_class(:new), do: "bg-purple-500/10 text-purple-300"
  defp status_badge_class(_), do: "bg-gray-950 text-gray-300"

  defp trend_icon(:improving), do: "↗️"
  defp trend_icon(:degrading), do: "↘️"
  defp trend_icon(:stable), do: "→"
  defp trend_icon(_), do: "→"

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
                <.link navigate={~p"/hub/perimeter/assets"} class="text-gray-400 hover:text-white">
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
                  </svg>
                </.link>
                <h1 class="text-2xl font-bold text-white">Asset Details</h1>
              </div>
              <%= if @asset do %>
                <p class="mt-1 text-sm text-gray-400">
                  {@asset.type |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()} • {@asset.value}
                </p>
              <% end %>
            </div>
            
    <!-- Quick Actions -->
            <%= if @asset && @asset.type in [:domain, :subdomain] do %>
              <div class="flex items-center space-x-3">
                <button
                  phx-click="view_security_rating"
                  phx-value-domain={@asset.value}
                  class="inline-flex items-center px-4 py-2 border border-yellow-600 rounded-lg text-sm font-medium text-yellow-300 bg-yellow-500/10 hover:bg-yellow-500/20"
                >
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  Security Rating
                </button>

                <button
                  phx-click="view_compliance"
                  phx-value-domain={@asset.value}
                  class="inline-flex items-center px-4 py-2 border border-green-600 rounded-lg text-sm font-medium text-green-300 bg-green-500/10 hover:bg-green-500/20"
                >
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 5H7a2 2 0 00-2 2v10a2 2 0 002 2h8a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"
                    />
                  </svg>
                  Compliance
                </button>

                <%= if @monitoring_status == nil do %>
                  <button
                    phx-click="start_monitoring"
                    phx-value-domain={@asset.value}
                    class="inline-flex items-center px-4 py-2 border border-purple-600 rounded-lg text-sm font-medium text-purple-300 bg-purple-500/10 hover:bg-purple-500/20"
                  >
                    <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"
                      />
                    </svg>
                    Start Monitoring
                  </button>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <div class="text-center py-12">
            <div class="inline-block animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
            <p class="mt-4 text-gray-400">Loading asset details...</p>
          </div>
        <% else %>
          <%= if @asset do %>
            <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
              <!-- Main Asset Information -->
              <div class="lg:col-span-2 space-y-8">
                <!-- Asset Overview -->
                <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 p-6">
                  <h2 class="text-xl font-bold text-white mb-4">Asset Overview</h2>

                  <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Asset Value</h3>
                      <p class="text-lg font-medium text-white">{@asset.value}</p>
                    </div>

                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Asset Type</h3>
                      <p class="text-lg font-medium text-white capitalize">
                        {@asset.type |> Atom.to_string() |> String.replace("_", " ")}
                      </p>
                    </div>

                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Risk Level</h3>
                      <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{risk_badge_class(@asset.risk_level)}"}>
                        {@asset.risk_level}
                      </span>
                    </div>

                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Status</h3>
                      <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_badge_class(@asset.status)}"}>
                        {@asset.status}
                      </span>
                    </div>

                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Discovered</h3>
                      <p class="text-white">{Calendar.strftime(@asset.discovered_at, "%Y-%m-%d %H:%M")}</p>
                    </div>

                    <div>
                      <h3 class="text-sm font-medium text-gray-400 mb-2">Asset ID</h3>
                      <p class="text-sm font-mono text-gray-300">{@asset.id}</p>
                    </div>
                  </div>
                </div>
                
    <!-- Risk Analysis -->
                <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 p-6">
                  <h2 class="text-xl font-bold text-white mb-4">Risk Analysis</h2>

                  <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
                    <div class="text-center">
                      <div class="text-3xl font-bold text-white mb-1">{@risk_details.score}</div>
                      <div class="text-sm text-gray-400">Risk Score</div>
                    </div>

                    <div class="text-center">
                      <div class="text-2xl mb-1">{trend_icon(@risk_details.trend)}</div>
                      <div class="text-sm text-gray-400 capitalize">{@risk_details.trend}</div>
                    </div>

                    <div class="text-center">
                      <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{risk_badge_class(@risk_details.level)}"}>
                        {@risk_details.level}
                      </span>
                    </div>
                  </div>

                  <div>
                    <h3 class="text-lg font-medium text-white mb-3">Risk Factors</h3>
                    <ul class="space-y-2">
                      <%= for factor <- @risk_details.factors do %>
                        <li class="flex items-center text-gray-300">
                          <svg class="w-4 h-4 text-blue-400 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                          {factor}
                        </li>
                      <% end %>
                    </ul>
                  </div>
                </div>
                
    <!-- Monitoring Status -->
                <%= if @monitoring_status do %>
                  <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 p-6">
                    <h2 class="text-xl font-bold text-white mb-4">Monitoring Status</h2>
                    <div class="bg-green-500/10 border border-green-500/20 rounded-lg p-4">
                      <div class="flex items-center">
                        <svg class="w-5 h-5 text-green-400 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                          />
                        </svg>
                        <span class="text-green-300 font-medium">Active Monitoring</span>
                      </div>
                      <p class="text-green-200 mt-2">This asset is being continuously monitored for changes and threats.</p>
                    </div>
                  </div>
                <% end %>
              </div>
              
    <!-- Sidebar -->
              <div class="space-y-6">
                <!-- Recommendations -->
                <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 p-6">
                  <h2 class="text-lg font-bold text-white mb-4">Recommendations</h2>
                  <div class="space-y-3">
                    <%= for {recommendation, index} <- Enum.with_index(@recommendations) do %>
                      <div class="flex items-start space-x-3">
                        <div class="flex-shrink-0 w-6 h-6 bg-blue-600 text-white rounded-full flex items-center justify-center text-xs font-medium">
                          {index + 1}
                        </div>
                        <p class="text-sm text-gray-300">{recommendation}</p>
                      </div>
                    <% end %>
                  </div>
                </div>
                
    <!-- Related Assets -->
                <%= if length(@related_assets) > 0 do %>
                  <div class="bg-gray-800 rounded-lg shadow-lg border border-gray-700 p-6">
                    <h2 class="text-lg font-bold text-white mb-4">Related Assets</h2>
                    <div class="space-y-3">
                      <%= for asset <- @related_assets do %>
                        <button
                          phx-click="view_related_asset"
                          phx-value-asset_id={asset.id}
                          class="w-full text-left p-3 rounded-lg bg-gray-700 hover:bg-gray-600 transition-colors"
                        >
                          <div class="flex items-center justify-between">
                            <div>
                              <p class="text-sm font-medium text-white">{asset.value}</p>
                              <p class="text-xs text-gray-400 capitalize">
                                {asset.type |> Atom.to_string() |> String.replace("_", " ")}
                              </p>
                            </div>
                            <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{risk_badge_class(asset.risk_level)}"}>
                              {asset.risk_level}
                            </span>
                          </div>
                        </button>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="text-center py-12">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.172 16.172a4 4 0 015.656 0M9 12h6m-6-4h6m2 5.291A7.962 7.962 0 0112 15c-2.34 0-4.29-1.016-5.709-2.581"
                />
              </svg>
              <h3 class="mt-2 text-sm font-medium text-white">Asset not found</h3>
              <p class="mt-1 text-sm text-gray-400">The asset you're looking for doesn't exist or has been removed.</p>
              <div class="mt-6">
                <.link
                  navigate={~p"/hub/perimeter/assets"}
                  class="inline-flex items-center px-4 py-2 border border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-300 bg-gray-700 hover:bg-gray-600"
                >
                  Back to Assets
                </.link>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end
end

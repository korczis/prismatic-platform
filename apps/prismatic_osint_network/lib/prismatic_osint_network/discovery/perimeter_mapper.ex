# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Discovery.PerimeterMapper do
  @moduledoc """
  Comprehensive perimeter mapping and attack surface visualization.

  Correlates data from passive and active reconnaissance to build
  a complete map of an organization's external attack surface.

  ## Mapping Components

  1. **Asset Inventory** - Complete list of discovered assets
  2. **Network Topology** - Relationships between assets
  3. **Service Matrix** - Services by host and port
  4. **Risk Heatmap** - Visual risk representation
  5. **Change Tracking** - Historical perimeter changes
  """

  use GenServer

  alias PrismaticOsintNetwork.Discovery.{
    CloudDetector,
    Methodology,
    PassiveDNS
  }

  require Logger

  @type perimeter_map :: %{
          organization: String.t(),
          discovery_date: DateTime.t(),
          assets: asset_inventory(),
          topology: network_topology(),
          services: service_matrix(),
          risk_map: risk_heatmap(),
          statistics: map_statistics()
        }

  @type asset_inventory :: %{
          domains: [domain_asset()],
          hosts: [host_asset()],
          cloud_resources: [cloud_asset()],
          certificates: [certificate_asset()],
          total_count: non_neg_integer()
        }

  @type domain_asset :: %{
          domain: String.t(),
          subdomains: [String.t()],
          dns_records: [map()],
          registrar: String.t() | nil,
          expiration: Date.t() | nil
        }

  @type host_asset :: %{
          hostname: String.t(),
          ip_address: String.t() | nil,
          open_ports: [non_neg_integer()],
          services: [map()],
          os: String.t() | nil,
          location: map() | nil
        }

  @type cloud_asset :: %{
          provider: atom(),
          service: String.t(),
          region: String.t() | nil,
          public: boolean(),
          resource_id: String.t() | nil
        }

  @type certificate_asset :: %{
          subject: String.t(),
          issuer: String.t(),
          san: [String.t()],
          expiration: Date.t(),
          is_wildcard: boolean()
        }

  @type network_topology :: %{
          nodes: [topology_node()],
          edges: [topology_edge()],
          clusters: [cluster()],
          central_nodes: [String.t()]
        }

  @type topology_node :: %{
          id: String.t(),
          type: :domain | :host | :cloud | :service,
          label: String.t(),
          metadata: map()
        }

  @type topology_edge :: %{
          source: String.t(),
          target: String.t(),
          relationship: atom(),
          weight: float()
        }

  @type cluster :: %{
          id: String.t(),
          nodes: [String.t()],
          type: atom(),
          risk_level: atom()
        }

  @type service_matrix :: %{
          by_service: map(),
          by_host: map(),
          by_port: map(),
          critical_services: [map()]
        }

  @type risk_heatmap :: %{
          zones: [risk_zone()],
          overall_score: float(),
          critical_findings: [map()],
          recommendations: [String.t()]
        }

  @type risk_zone :: %{
          zone_id: String.t(),
          assets: [String.t()],
          risk_score: float(),
          vulnerabilities: [map()],
          exposure_level: atom()
        }

  @type map_statistics :: %{
          total_domains: non_neg_integer(),
          total_hosts: non_neg_integer(),
          total_services: non_neg_integer(),
          cloud_providers: [atom()],
          geographic_distribution: map(),
          technology_stack: map()
        }

  defstruct [
    :current_map,
    :historical_maps,
    :change_tracking,
    :monitoring_targets,
    :alert_thresholds
  ]

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a comprehensive perimeter map for an organization.
  """
  @spec map_perimeter(String.t(), keyword()) :: {:ok, perimeter_map()} | {:error, term()}
  def map_perimeter(organization, opts \\ []) do
    GenServer.call(__MODULE__, {:map_perimeter, organization, opts}, 600_000)
  end

  @doc """
  Get the current perimeter map for an organization.
  """
  @spec get_current_map(String.t()) :: {:ok, perimeter_map()} | {:error, :not_found}
  def get_current_map(organization) do
    GenServer.call(__MODULE__, {:get_map, organization}, 5_000)
  end

  @doc """
  Compare two perimeter maps to identify changes.
  """
  @spec compare_maps(perimeter_map(), perimeter_map()) :: {:ok, map()} | {:error, term()}
  def compare_maps(old_map, new_map) do
    GenServer.call(__MODULE__, {:compare, old_map, new_map}, 5_000)
  end

  @doc """
  Export perimeter map in various formats.
  """
  @spec export_map(perimeter_map(), atom()) :: {:ok, binary()} | {:error, term()}
  def export_map(perimeter_map, format \\ :json) do
    GenServer.call(__MODULE__, {:export, perimeter_map, format}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      current_map: %{},
      historical_maps: [],
      change_tracking: %{},
      monitoring_targets: Keyword.get(opts, :targets, []),
      alert_thresholds: build_alert_thresholds(opts)
    }

    Logger.info("Perimeter Mapper initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:map_perimeter, organization, opts}, _from, state) do
    case create_perimeter_map(organization, opts) do
      {:ok, perimeter_map} ->
        updated_state = update_state_with_map(state, organization, perimeter_map)
        {:reply, {:ok, perimeter_map}, updated_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_map, organization}, _from, state) do
    case Map.get(state.current_map, organization) do
      nil -> {:reply, {:error, :not_found}, state}
      map -> {:reply, {:ok, map}, state}
    end
  end

  @impl true
  def handle_call({:compare, old_map, new_map}, _from, state) do
    comparison = perform_map_comparison(old_map, new_map)
    {:reply, {:ok, comparison}, state}
  end

  @impl true
  def handle_call({:export, perimeter_map, format}, _from, state) do
    exported = export_map_format(perimeter_map, format)
    {:reply, {:ok, exported}, state}
  end

  # Private Functions - Map Creation

  defp create_perimeter_map(organization, opts) do
    with {:ok, discovery_data} <- perform_discovery(organization, opts) do
      asset_inventory = build_asset_inventory(discovery_data)
      network_topology = build_network_topology(asset_inventory)
      service_matrix = build_service_matrix(discovery_data)
      risk_map = build_risk_heatmap(discovery_data, asset_inventory)
      statistics = calculate_statistics(asset_inventory, service_matrix)

      {:ok,
       %{
         organization: organization,
         discovery_date: DateTime.utc_now() |> DateTime.truncate(:second),
         assets: asset_inventory,
         topology: network_topology,
         services: service_matrix,
         risk_map: risk_map,
         statistics: statistics
       }}
    end
  end

  defp perform_discovery(organization, opts) do
    # Extract base domain from organization
    domain = extract_domain(organization)

    # Run comprehensive discovery
    with {:ok, discovery_result} <- Methodology.discover(domain, opts),
         {:ok, cloud_assets} <- CloudDetector.detect_cloud_assets(domain),
         {:ok, additional_domains} <- PassiveDNS.find_associated_domains(domain) do
      {:ok,
       %{
         primary_discovery: discovery_result,
         cloud_assets: cloud_assets,
         associated_domains: additional_domains,
         metadata: %{
           scan_type: Keyword.get(opts, :scan_type, :standard),
           discovery_date: DateTime.utc_now()
         }
       }}
    end
  end

  defp build_asset_inventory(discovery_data) do
    %{
      domains: extract_domain_assets(discovery_data),
      hosts: extract_host_assets(discovery_data),
      cloud_resources: extract_cloud_assets(discovery_data),
      certificates: extract_certificate_assets(discovery_data),
      total_count: calculate_total_assets(discovery_data)
    }
  end

  defp extract_domain_assets(discovery_data) do
    primary = discovery_data.primary_discovery
    associated = discovery_data.associated_domains

    ([primary.target] ++ associated)
    |> Enum.map(fn domain ->
      %{
        domain: domain,
        subdomains: get_subdomains(primary, domain),
        dns_records: get_dns_records(primary, domain),
        registrar: get_registrar(primary, domain),
        expiration: get_expiration(primary, domain)
      }
    end)
  end

  defp extract_host_assets(discovery_data) do
    discovery_data.primary_discovery.services
    |> Enum.group_by(& &1.host)
    |> Enum.map(fn {host, services} ->
      %{
        hostname: host,
        ip_address: resolve_ip(host),
        open_ports: Enum.map(services, & &1.port),
        services: services,
        os: detect_os_from_services(services),
        location: geolocate_ip(resolve_ip(host))
      }
    end)
  end

  defp extract_cloud_assets(discovery_data) do
    discovery_data.cloud_assets.assets
    |> Enum.map(fn asset ->
      %{
        provider: asset.provider,
        service: asset.service,
        region: asset.region,
        public: check_public_access(asset),
        resource_id: asset.hostname
      }
    end)
  end

  defp extract_certificate_assets(discovery_data) do
    certs = get_in(discovery_data, [:primary_discovery, :passive_findings, :certificates])

    case certs do
      nil ->
        []

      {:ok, %{certificates: cert_list}} ->
        cert_list
        |> Enum.map(fn cert ->
          %{
            subject: cert.common_name,
            issuer: cert.issuer,
            san: cert.san,
            expiration: cert.not_after,
            is_wildcard: String.starts_with?(cert.common_name, "*.")
          }
        end)

      _ ->
        []
    end
  end

  # Private Functions - Network Topology

  defp build_network_topology(asset_inventory) do
    nodes = build_topology_nodes(asset_inventory)
    edges = build_topology_edges(asset_inventory)
    clusters = identify_clusters(nodes, edges)
    central_nodes = identify_central_nodes(nodes, edges)

    %{
      nodes: nodes,
      edges: edges,
      clusters: clusters,
      central_nodes: central_nodes
    }
  end

  defp build_topology_nodes(inventory) do
    domain_nodes =
      inventory.domains
      |> Enum.map(fn domain ->
        %{
          id: "domain:#{domain.domain}",
          type: :domain,
          label: domain.domain,
          metadata: %{
            subdomains: length(domain.subdomains),
            registrar: domain.registrar
          }
        }
      end)

    host_nodes =
      inventory.hosts
      |> Enum.map(fn host ->
        %{
          id: "host:#{host.hostname}",
          type: :host,
          label: host.hostname,
          metadata: %{
            ip: host.ip_address,
            ports: length(host.open_ports),
            os: host.os
          }
        }
      end)

    cloud_nodes =
      inventory.cloud_resources
      |> Enum.map(fn resource ->
        %{
          id: "cloud:#{resource.resource_id}",
          type: :cloud,
          label: "#{resource.provider}:#{resource.service}",
          metadata: %{
            provider: resource.provider,
            region: resource.region,
            public: resource.public
          }
        }
      end)

    domain_nodes ++ host_nodes ++ cloud_nodes
  end

  defp build_topology_edges(inventory) do
    # Domain to subdomain relationships
    domain_edges =
      inventory.domains
      |> Enum.flat_map(fn domain ->
        domain.subdomains
        |> Enum.map(fn subdomain ->
          %{
            source: "domain:#{domain.domain}",
            target: "host:#{subdomain}",
            relationship: :subdomain_of,
            weight: 1.0
          }
        end)
      end)

    # Host to cloud relationships
    cloud_edges =
      inventory.cloud_resources
      |> Enum.map(fn resource ->
        %{
          source: "cloud:#{resource.resource_id}",
          target: "domain:#{extract_base_domain(resource.resource_id)}",
          relationship: :hosted_on,
          weight: 0.8
        }
      end)

    domain_edges ++ cloud_edges
  end

  defp identify_clusters(nodes, edges) do
    # Simple clustering based on connectivity
    node_map = nodes |> Map.new(fn n -> {n.id, n} end)

    connected_components = find_connected_components(node_map, edges)

    connected_components
    |> Enum.with_index()
    |> Enum.map(fn {component, index} ->
      %{
        id: "cluster_#{index}",
        nodes: component,
        type: determine_cluster_type(component, node_map),
        risk_level: assess_cluster_risk(component, node_map)
      }
    end)
  end

  defp find_connected_components(node_map, edges) do
    # Build adjacency list
    adjacency =
      edges
      |> Enum.reduce(%{}, fn edge, acc ->
        acc
        |> Map.update(edge.source, [edge.target], &[edge.target | &1])
        |> Map.update(edge.target, [edge.source], &[edge.source | &1])
      end)

    # DFS to find components
    visited = MapSet.new()
    nodes = Map.keys(node_map)

    nodes
    |> Enum.reduce({[], visited}, fn node, {components, visited} ->
      if MapSet.member?(visited, node) do
        {components, visited}
      else
        component = dfs_component(node, adjacency, MapSet.new(), visited)
        {[MapSet.to_list(component) | components], MapSet.union(visited, component)}
      end
    end)
    |> elem(0)
  end

  defp dfs_component(node, adjacency, component, visited) do
    if MapSet.member?(visited, node) do
      component
    else
      component = MapSet.put(component, node)
      visited = MapSet.put(visited, node)

      neighbors = Map.get(adjacency, node, [])

      Enum.reduce(neighbors, component, fn neighbor, acc ->
        dfs_component(neighbor, adjacency, acc, visited)
      end)
    end
  end

  defp determine_cluster_type(nodes, node_map) do
    types =
      nodes
      |> Enum.map(fn id -> Map.get(node_map, id) end)
      |> Enum.map(& &1.type)
      |> Enum.frequencies()

    cond do
      Map.get(types, :cloud, 0) > length(nodes) / 2 -> :cloud_infrastructure
      Map.get(types, :host, 0) > length(nodes) / 2 -> :server_cluster
      true -> :mixed_infrastructure
    end
  end

  defp assess_cluster_risk(nodes, _node_map) do
    # Simplified risk assessment based on cluster size
    case length(nodes) do
      n when n > 10 -> :high
      n when n > 5 -> :medium
      _ -> :low
    end
  end

  defp identify_central_nodes(_nodes, edges) do
    # Find nodes with most connections (simplified centrality)
    edges
    |> Enum.flat_map(fn edge -> [edge.source, edge.target] end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> -count end)
    |> Enum.take(5)
    |> Enum.map(fn {node, _} -> node end)
  end

  # Private Functions - Service Matrix

  defp build_service_matrix(discovery_data) do
    services = discovery_data.primary_discovery.services

    by_service =
      services
      |> Enum.group_by(& &1.service)
      |> Map.new(fn {service, instances} ->
        {service,
         %{
           count: length(instances),
           hosts: Enum.map(instances, & &1.host) |> Enum.uniq(),
           ports: Enum.map(instances, & &1.port) |> Enum.uniq()
         }}
      end)

    by_host =
      services
      |> Enum.group_by(& &1.host)
      |> Map.new(fn {host, host_services} ->
        {host, Enum.map(host_services, &{&1.service, &1.port})}
      end)

    by_port =
      services
      |> Enum.group_by(& &1.port)
      |> Map.new(fn {port, port_services} ->
        {port,
         %{
           services: port_services |> Enum.map(& &1.service) |> Enum.uniq(),
           hosts: port_services |> Enum.map(& &1.host) |> Enum.uniq()
         }}
      end)

    critical_services = identify_critical_services(services)

    %{
      by_service: by_service,
      by_host: by_host,
      by_port: by_port,
      critical_services: critical_services
    }
  end

  defp identify_critical_services(services) do
    critical_ports = [22, 23, 3389, 445, 3306, 5432, 6379, 27_017]

    services
    |> Enum.filter(&(&1.port in critical_ports))
    |> Enum.map(fn service ->
      %{
        service: service.service,
        host: service.host,
        port: service.port,
        criticality: determine_criticality(service)
      }
    end)
  end

  defp determine_criticality(service) do
    cond do
      service.port in [22, 3389] -> :remote_access
      service.port in [3306, 5432, 27_017] -> :database
      service.port == 445 -> :file_sharing
      true -> :other
    end
  end

  # Private Functions - Risk Heatmap

  defp build_risk_heatmap(discovery_data, asset_inventory) do
    zones = identify_risk_zones(asset_inventory)
    zones_with_risk = calculate_zone_risks(zones, discovery_data)
    overall_score = calculate_overall_risk(zones_with_risk)
    critical_findings = extract_critical_findings(discovery_data)
    recommendations = generate_recommendations(zones_with_risk, critical_findings)

    %{
      zones: zones_with_risk,
      overall_score: overall_score,
      critical_findings: critical_findings,
      recommendations: recommendations
    }
  end

  defp identify_risk_zones(asset_inventory) do
    # Group assets into risk zones
    [
      %{
        zone_id: "public_cloud",
        assets: extract_zone_assets(asset_inventory, :cloud),
        risk_score: 0.0,
        vulnerabilities: [],
        exposure_level: :unknown
      },
      %{
        zone_id: "web_services",
        assets: extract_zone_assets(asset_inventory, :web),
        risk_score: 0.0,
        vulnerabilities: [],
        exposure_level: :unknown
      },
      %{
        zone_id: "administrative",
        assets: extract_zone_assets(asset_inventory, :admin),
        risk_score: 0.0,
        vulnerabilities: [],
        exposure_level: :unknown
      }
    ]
  end

  defp extract_zone_assets(inventory, :cloud) do
    inventory.cloud_resources
    |> Enum.map(& &1.resource_id)
  end

  defp extract_zone_assets(inventory, :web) do
    inventory.hosts
    |> Enum.filter(fn host ->
      80 in host.open_ports or 443 in host.open_ports
    end)
    |> Enum.map(& &1.hostname)
  end

  defp extract_zone_assets(inventory, :admin) do
    inventory.hosts
    |> Enum.filter(fn host ->
      22 in host.open_ports or 3389 in host.open_ports
    end)
    |> Enum.map(& &1.hostname)
  end

  defp calculate_zone_risks(zones, discovery_data) do
    attack_surface = discovery_data.primary_discovery.attack_surface

    zones
    |> Enum.map(fn zone ->
      vulnerabilities = get_zone_vulnerabilities(zone, discovery_data)
      risk_score = calculate_zone_risk_score(zone, vulnerabilities, attack_surface)
      exposure_level = determine_exposure_level(risk_score)

      %{zone | vulnerabilities: vulnerabilities, risk_score: risk_score, exposure_level: exposure_level}
    end)
  end

  defp get_zone_vulnerabilities(zone, discovery_data) do
    # Extract vulnerabilities for assets in this zone
    case zone.zone_id do
      "public_cloud" ->
        extract_cloud_vulnerabilities(discovery_data)

      "web_services" ->
        extract_web_vulnerabilities(discovery_data)

      "administrative" ->
        extract_admin_vulnerabilities(discovery_data)

      _ ->
        []
    end
  end

  defp extract_cloud_vulnerabilities(discovery_data) do
    storage_buckets = discovery_data.cloud_assets.storage_buckets

    storage_buckets
    |> Enum.filter(& &1.public)
    |> Enum.map(fn bucket ->
      %{
        type: :public_storage,
        severity: :high,
        description: "Public cloud storage bucket: #{bucket.name}",
        asset: bucket.url
      }
    end)
  end

  defp extract_web_vulnerabilities(discovery_data) do
    discovery_data.primary_discovery.services
    |> Enum.filter(&(&1.port in [80, 443]))
    |> Enum.flat_map(& &1.vulnerabilities)
    |> Enum.map(fn vuln ->
      %{
        type: :web_vulnerability,
        severity: :medium,
        description: vuln,
        asset: "web_service"
      }
    end)
  end

  defp extract_admin_vulnerabilities(discovery_data) do
    discovery_data.primary_discovery.services
    |> Enum.filter(&(&1.port in [22, 3389]))
    |> Enum.map(fn service ->
      %{
        type: :exposed_admin,
        severity: :critical,
        description: "Exposed administrative service: #{service.service}",
        asset: service.host
      }
    end)
  end

  defp calculate_zone_risk_score(zone, vulnerabilities, _attack_surface) do
    base_score =
      case zone.zone_id do
        "administrative" -> 30.0
        "public_cloud" -> 20.0
        "web_services" -> 15.0
        _ -> 10.0
      end

    vuln_score =
      vulnerabilities
      |> Enum.map(fn vuln ->
        case vuln.severity do
          :critical -> 25.0
          :high -> 15.0
          :medium -> 8.0
          :low -> 3.0
        end
      end)
      |> Enum.sum()

    min(100.0, base_score + vuln_score)
  end

  defp determine_exposure_level(score) when score >= 75.0, do: :critical
  defp determine_exposure_level(score) when score >= 50.0, do: :high
  defp determine_exposure_level(score) when score >= 25.0, do: :medium
  defp determine_exposure_level(_), do: :low

  defp calculate_overall_risk(zones) do
    total = zones |> Enum.map(& &1.risk_score) |> Enum.sum()
    avg = total / max(length(zones), 1)
    Float.round(avg, 2)
  end

  defp extract_critical_findings(discovery_data) do
    services = discovery_data.primary_discovery.services

    critical_services =
      services
      |> Enum.filter(&(&1.port in [22, 23, 3389, 3306, 5432]))
      |> Enum.map(fn service ->
        %{
          type: :critical_service_exposed,
          service: service.service,
          host: service.host,
          port: service.port
        }
      end)

    public_storage =
      discovery_data.cloud_assets.storage_buckets
      |> Enum.filter(& &1.public)
      |> Enum.map(fn bucket ->
        %{
          type: :public_cloud_storage,
          provider: bucket.provider,
          name: bucket.name,
          url: bucket.url
        }
      end)

    critical_services ++ public_storage
  end

  # Private Functions - Statistics

  defp calculate_statistics(asset_inventory, service_matrix) do
    %{
      total_domains: length(asset_inventory.domains),
      total_hosts: length(asset_inventory.hosts),
      total_services: count_total_services(service_matrix),
      cloud_providers: extract_cloud_providers(asset_inventory),
      geographic_distribution: calculate_geo_distribution(asset_inventory),
      technology_stack: extract_technology_stack(service_matrix)
    }
  end

  defp count_total_services(service_matrix) do
    service_matrix.by_service
    |> Map.values()
    |> Enum.map(& &1.count)
    |> Enum.sum()
  end

  defp extract_cloud_providers(inventory) do
    inventory.cloud_resources
    |> Enum.map(& &1.provider)
    |> Enum.uniq()
  end

  defp calculate_geo_distribution(inventory) do
    inventory.hosts
    |> Enum.map(& &1.location)
    |> Enum.reject(&is_nil/1)
    |> Enum.group_by(& &1.country)
    |> Map.new(fn {country, locations} ->
      {country, length(locations)}
    end)
  end

  defp extract_technology_stack(service_matrix) do
    service_matrix.by_service
    |> Enum.map(fn {service, data} ->
      {categorize_service(service), data.count}
    end)
    |> Enum.group_by(fn {category, _} -> category end, fn {_, count} -> count end)
    |> Map.new(fn {category, counts} ->
      {category, Enum.sum(counts)}
    end)
  end

  defp categorize_service(service) do
    cond do
      service in ["HTTP", "HTTPS"] -> :web
      service in ["SSH", "RDP", "Telnet"] -> :remote_access
      service in ["MySQL", "PostgreSQL", "MongoDB", "Redis"] -> :database
      service in ["FTP", "SMB"] -> :file_transfer
      service in ["SMTP", "POP3", "IMAP"] -> :email
      true -> :other
    end
  end

  # Private Functions - Map Comparison

  defp perform_map_comparison(old_map, new_map) do
    %{
      new_assets: find_new_assets(old_map.assets, new_map.assets),
      removed_assets: find_removed_assets(old_map.assets, new_map.assets),
      new_services: find_new_services(old_map.services, new_map.services),
      removed_services: find_removed_services(old_map.services, new_map.services),
      risk_change: new_map.risk_map.overall_score - old_map.risk_map.overall_score,
      timeline: %{
        old_date: old_map.discovery_date,
        new_date: new_map.discovery_date,
        days_between:
          Date.diff(
            DateTime.to_date(new_map.discovery_date),
            DateTime.to_date(old_map.discovery_date)
          )
      }
    }
  end

  defp find_new_assets(old_assets, new_assets) do
    old_hosts = MapSet.new(old_assets.hosts, & &1.hostname)
    new_hosts = MapSet.new(new_assets.hosts, & &1.hostname)

    MapSet.difference(new_hosts, old_hosts) |> MapSet.to_list()
  end

  defp find_removed_assets(old_assets, new_assets) do
    old_hosts = MapSet.new(old_assets.hosts, & &1.hostname)
    new_hosts = MapSet.new(new_assets.hosts, & &1.hostname)

    MapSet.difference(old_hosts, new_hosts) |> MapSet.to_list()
  end

  defp find_new_services(old_services, new_services) do
    old_set = MapSet.new(Map.keys(old_services.by_service))
    new_set = MapSet.new(Map.keys(new_services.by_service))

    MapSet.difference(new_set, old_set) |> MapSet.to_list()
  end

  defp find_removed_services(old_services, new_services) do
    old_set = MapSet.new(Map.keys(old_services.by_service))
    new_set = MapSet.new(Map.keys(new_services.by_service))

    MapSet.difference(old_set, new_set) |> MapSet.to_list()
  end

  # Private Functions - Export

  defp export_map_format(perimeter_map, :json) do
    Jason.encode!(perimeter_map, pretty: true)
  end

  defp export_map_format(perimeter_map, :csv) do
    # Export assets as CSV
    headers = ["Type", "Identifier", "Details"]

    rows =
      perimeter_map.assets.hosts
      |> Enum.map(fn host ->
        ["host", host.hostname, "Ports: #{Enum.join(host.open_ports, ",")}"]
      end)

    # CSV module not available - return simple format
    [headers | rows]
    |> Enum.map_join("\n", &Enum.join(&1, ","))
  end

  defp export_map_format(perimeter_map, :graphviz) do
    # Export topology as DOT format
    nodes =
      perimeter_map.topology.nodes
      |> Enum.map_join("\n", fn node ->
        "  \"#{node.id}\" [label=\"#{node.label}\"];"
      end)

    edges =
      perimeter_map.topology.edges
      |> Enum.map_join("\n", fn edge ->
        "  \"#{edge.source}\" -> \"#{edge.target}\" [label=\"#{edge.relationship}\"];"
      end)

    """
    digraph PerimeterMap {
    #{nodes}

    #{edges}
    }
    """
  end

  defp export_map_format(_perimeter_map, _format) do
    "{}"
  end

  # Private Functions - State Management

  defp update_state_with_map(state, organization, perimeter_map) do
    # Update current map
    current_map = Map.put(state.current_map, organization, perimeter_map)

    # Add to history
    historical =
      [{organization, perimeter_map} | state.historical_maps]
      # Keep last 10 maps
      |> Enum.take(10)

    # Track changes
    changes =
      if old_map = Map.get(state.current_map, organization) do
        perform_map_comparison(old_map, perimeter_map)
      else
        %{}
      end

    %{
      state
      | current_map: current_map,
        historical_maps: historical,
        change_tracking: Map.put(state.change_tracking, organization, changes)
    }
  end

  defp build_alert_thresholds(opts) do
    %{
      new_critical_service: Keyword.get(opts, :critical_threshold, 1),
      risk_increase: Keyword.get(opts, :risk_threshold, 20.0),
      new_public_storage: Keyword.get(opts, :storage_threshold, 1)
    }
  end

  # Private Functions - Utility

  defp extract_domain(organization) do
    # Simple extraction - in production would be more sophisticated
    organization
    |> String.downcase()
    |> String.replace(" ", "")
    |> Kernel.<>(".com")
  end

  defp extract_base_domain(hostname) do
    parts = String.split(hostname, ".")

    case length(parts) do
      n when n >= 2 -> Enum.slice(parts, -2..-1) |> Enum.join(".")
      _ -> hostname
    end
  end

  defp get_subdomains(discovery, _domain) do
    get_in(discovery, [:passive_findings, :subdomains]) || []
  end

  defp get_dns_records(_discovery, _domain) do
    # Would extract from discovery data
    []
  end

  defp calculate_total_assets(discovery_data) do
    primary = discovery_data.primary_discovery
    hosts = Map.get(primary, :services, [])
    subdomains = get_in(primary, [:passive_findings, :subdomains]) || []
    certificates = get_in(primary, [:passive_findings, :certificates]) || []
    associated = Map.get(discovery_data, :associated_domains, [])

    length(hosts) + length(subdomains) + length(certificates) + length(associated)
  end

  defp get_registrar(discovery, _domain) do
    get_in(discovery, [:passive_findings, :whois_data, :registrar])
  end

  defp get_expiration(discovery, _domain) do
    get_in(discovery, [:passive_findings, :whois_data, :expiration_date])
  end

  defp resolve_ip(hostname) do
    case :inet.gethostbyname(String.to_charlist(hostname)) do
      {:ok, {:hostent, _, _, _, _, [ip | _]}} ->
        ip |> Tuple.to_list() |> Enum.join(".")

      _ ->
        nil
    end
  end

  defp detect_os_from_services(services) do
    ports = services |> Enum.map(& &1.port)

    cond do
      3389 in ports -> "Windows"
      22 in ports and 3389 not in ports -> "Linux/Unix"
      true -> "Unknown"
    end
  end

  defp geolocate_ip(nil), do: nil

  defp geolocate_ip(_ip) do
    # In production, use GeoIP database
    %{
      country: "US",
      city: "Unknown",
      latitude: 0.0,
      longitude: 0.0
    }
  end

  defp check_public_access(_asset) do
    # In production, actually check if resource is publicly accessible
    :rand.uniform() > 0.7
  end

  defp generate_recommendations(zones, critical_findings) do
    base_recommendations = [
      "Implement continuous perimeter monitoring",
      "Regularly audit cloud storage permissions",
      "Minimize exposed administrative services"
    ]

    zone_recommendations =
      zones
      |> Enum.filter(&(&1.exposure_level in [:critical, :high]))
      |> Enum.map(fn zone ->
        "Address #{zone.exposure_level} risk in #{zone.zone_id} zone"
      end)

    critical_recommendations =
      if Enum.empty?(critical_findings) do
        []
      else
        ["URGENT: Address #{length(critical_findings)} critical findings immediately"]
      end

    critical_recommendations ++ zone_recommendations ++ base_recommendations
  end
end

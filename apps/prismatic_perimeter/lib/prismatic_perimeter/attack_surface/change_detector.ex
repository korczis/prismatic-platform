defmodule PrismaticPerimeter.AttackSurface.ChangeDetector do
  @moduledoc """
  Detects changes between attack surface snapshots.

  Compares old and new attack surface data to identify:
  - New assets (domains, IPs, certificates)
  - Removed assets
  - Modified configurations
  - New services/ports
  - Expiring certificates
  - New vulnerabilities

  ## Change Types

  | Type | Severity | Description |
  |------|----------|-------------|
  | `:new_domain` | medium | New subdomain discovered |
  | `:removed_domain` | low | Domain no longer resolves |
  | `:new_ip` | medium | New IP address associated |
  | `:new_port` | high | New open port detected |
  | `:new_service` | high | New service running |
  | `:cert_expiring` | high | Certificate expiring soon |
  | `:cert_expired` | critical | Certificate has expired |
  | `:new_vulnerability` | varies | New vulnerability identified |
  | `:cloud_misconfiguration` | high | Cloud security issue |

  ## Example

      changes = ChangeDetector.detect(old_surface, new_surface)
      # => [
      #   %{type: :new_domain, asset: "api.example.com", severity: :medium},
      #   %{type: :new_port, asset: "1.2.3.4:8080", severity: :high}
      # ]
  """

  require Logger

  @type change :: %{
          type: atom(),
          severity: :minimal | :low | :medium | :high | :critical,
          asset: String.t(),
          details: map(),
          detected_at: DateTime.t()
        }

  @type surface :: map()

  @cert_expiry_warning_days 30
  @cert_expiry_critical_days 7

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Detects all changes between two attack surface snapshots.
  """
  @spec detect(surface(), surface()) :: [change()]
  @doc """
  Executes detect.

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.detect(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.detect(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.detect(arg_3, arg_3)
    result
  """
  def detect(old_surface, new_surface) when is_map(old_surface) and is_map(new_surface) do
    timestamp = DateTime.utc_now()

    []
    |> detect_domain_changes(old_surface, new_surface, timestamp)
    |> detect_ip_changes(old_surface, new_surface, timestamp)
    |> detect_port_changes(old_surface, new_surface, timestamp)
    |> detect_certificate_changes(old_surface, new_surface, timestamp)
    |> detect_vulnerability_changes(old_surface, new_surface, timestamp)
    |> detect_cloud_changes(old_surface, new_surface, timestamp)
    |> Enum.sort_by(&severity_order(&1.severity), :desc)
  end

  def detect(nil, _new_surface), do: []
  def detect(_old_surface, nil), do: []

  @doc """
  Calculates a summary of changes by severity.
  """
  @spec summarize([change()]) :: map()
  @doc """
  Executes summarize.

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.summarize(arg_1)
    result

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.summarize(arg_2)
    result

    iex> PrismaticPerimeter.AttackSurface.ChangeDetector.summarize(arg_3)
    result
  """
  def summarize(changes) do
    %{
      total: length(changes),
      by_severity:
        Enum.reduce(changes, %{}, fn change, acc ->
          Map.update(acc, change.severity, 1, &(&1 + 1))
        end),
      by_type:
        Enum.reduce(changes, %{}, fn change, acc ->
          Map.update(acc, change.type, 1, &(&1 + 1))
        end),
      critical_count: Enum.count(changes, &(&1.severity == :critical)),
      high_count: Enum.count(changes, &(&1.severity == :high))
    }
  end

  # ============================================================================
  # Domain Changes
  # ============================================================================

  defp detect_domain_changes(changes, old, new, timestamp) do
    old_domains = get_all_domains(old)
    new_domains = get_all_domains(new)

    new_additions = MapSet.difference(new_domains, old_domains)
    removed = MapSet.difference(old_domains, new_domains)

    new_domain_changes =
      Enum.map(new_additions, fn domain ->
        %{
          type: :new_domain,
          severity: :medium,
          asset: domain,
          details: %{action: :added},
          detected_at: timestamp
        }
      end)

    removed_domain_changes =
      Enum.map(removed, fn domain ->
        %{
          type: :removed_domain,
          severity: :low,
          asset: domain,
          details: %{action: :removed},
          detected_at: timestamp
        }
      end)

    changes ++ new_domain_changes ++ removed_domain_changes
  end

  defp get_all_domains(%{assets: %{domains: domains, subdomains: subdomains}}) do
    MapSet.new(List.wrap(domains) ++ List.wrap(subdomains))
  end

  defp get_all_domains(_), do: MapSet.new()

  # ============================================================================
  # IP Changes
  # ============================================================================

  defp detect_ip_changes(changes, old, new, timestamp) do
    old_ips = get_ips(old)
    new_ips = get_ips(new)

    new_additions = MapSet.difference(new_ips, old_ips)
    removed = MapSet.difference(old_ips, new_ips)

    new_ip_changes =
      Enum.map(new_additions, fn ip ->
        %{
          type: :new_ip,
          severity: :medium,
          asset: ip,
          details: %{action: :added},
          detected_at: timestamp
        }
      end)

    removed_ip_changes =
      Enum.map(removed, fn ip ->
        %{
          type: :removed_ip,
          severity: :low,
          asset: ip,
          details: %{action: :removed},
          detected_at: timestamp
        }
      end)

    changes ++ new_ip_changes ++ removed_ip_changes
  end

  defp get_ips(%{assets: %{ips: ips}}), do: MapSet.new(List.wrap(ips))
  defp get_ips(_), do: MapSet.new()

  # ============================================================================
  # Port/Service Changes
  # ============================================================================

  defp detect_port_changes(changes, old, new, timestamp) do
    old_services = get_services(old)
    new_services = get_services(new)

    new_additions = MapSet.difference(new_services, old_services)
    removed = MapSet.difference(old_services, new_services)

    new_port_changes =
      Enum.map(new_additions, fn service ->
        severity = calculate_service_severity(service)

        %{
          type: :new_service,
          severity: severity,
          asset: format_service(service),
          details: %{action: :added, service: service},
          detected_at: timestamp
        }
      end)

    removed_port_changes =
      Enum.map(removed, fn service ->
        %{
          type: :removed_service,
          severity: :low,
          asset: format_service(service),
          details: %{action: :removed, service: service},
          detected_at: timestamp
        }
      end)

    changes ++ new_port_changes ++ removed_port_changes
  end

  defp get_services(%{services: services}) when is_list(services) do
    MapSet.new(services, fn s ->
      {Map.get(s, :host), Map.get(s, :port), Map.get(s, :protocol)}
    end)
  end

  defp get_services(_), do: MapSet.new()

  defp format_service({host, port, protocol}) do
    "#{host}:#{port}/#{protocol}"
  end

  defp calculate_service_severity({_host, port, _protocol}) do
    # High-risk ports
    high_risk_ports = [22, 23, 3389, 445, 135, 139, 21, 5432, 3306, 27017, 6379]
    critical_ports = [23, 135, 139]

    cond do
      port in critical_ports -> :critical
      port in high_risk_ports -> :high
      true -> :medium
    end
  end

  # ============================================================================
  # Certificate Changes
  # ============================================================================

  defp detect_certificate_changes(changes, old, new, timestamp) do
    new_certs = get_certificates(new)

    expiry_changes =
      Enum.flat_map(new_certs, fn cert ->
        check_certificate_expiry(cert, timestamp)
      end)

    old_certs = get_certificates(old)
    new_cert_ids = MapSet.new(new_certs, & &1.subject)
    old_cert_ids = MapSet.new(old_certs, & &1.subject)

    new_additions = MapSet.difference(new_cert_ids, old_cert_ids)

    new_cert_changes =
      Enum.map(new_additions, fn subject ->
        %{
          type: :new_certificate,
          severity: :low,
          asset: subject,
          details: %{action: :added},
          detected_at: timestamp
        }
      end)

    changes ++ expiry_changes ++ new_cert_changes
  end

  defp get_certificates(%{assets: %{certificates: certs}}) when is_list(certs), do: certs
  defp get_certificates(_), do: []

  defp check_certificate_expiry(%{subject: subject, expiration: expiration}, timestamp)
       when is_struct(expiration, Date) do
    days_until_expiry = Date.diff(expiration, Date.utc_today())

    cond do
      days_until_expiry <= 0 ->
        [
          %{
            type: :cert_expired,
            severity: :critical,
            asset: subject,
            details: %{expiration: expiration, days_expired: abs(days_until_expiry)},
            detected_at: timestamp
          }
        ]

      days_until_expiry <= @cert_expiry_critical_days ->
        [
          %{
            type: :cert_expiring,
            severity: :critical,
            asset: subject,
            details: %{expiration: expiration, days_remaining: days_until_expiry},
            detected_at: timestamp
          }
        ]

      days_until_expiry <= @cert_expiry_warning_days ->
        [
          %{
            type: :cert_expiring,
            severity: :high,
            asset: subject,
            details: %{expiration: expiration, days_remaining: days_until_expiry},
            detected_at: timestamp
          }
        ]

      true ->
        []
    end
  end

  defp check_certificate_expiry(_, _), do: []

  # ============================================================================
  # Vulnerability Changes
  # ============================================================================

  defp detect_vulnerability_changes(changes, old, new, timestamp) do
    old_vulns = get_vulnerabilities(old)
    new_vulns = get_vulnerabilities(new)

    old_vuln_ids = MapSet.new(old_vulns, & &1.id)
    new_vuln_ids = MapSet.new(new_vulns, & &1.id)

    new_additions = MapSet.difference(new_vuln_ids, old_vuln_ids)

    new_vuln_changes =
      new_vulns
      |> Enum.filter(&(&1.id in new_additions))
      |> Enum.map(fn vuln ->
        %{
          type: :new_vulnerability,
          severity: vuln_to_severity(vuln),
          asset: vuln.affected_asset,
          details: %{
            vuln_id: vuln.id,
            cvss: Map.get(vuln, :cvss),
            description: Map.get(vuln, :description)
          },
          detected_at: timestamp
        }
      end)

    changes ++ new_vuln_changes
  end

  defp get_vulnerabilities(%{vulnerabilities: vulns}) when is_list(vulns), do: vulns
  defp get_vulnerabilities(_), do: []

  defp vuln_to_severity(%{cvss: cvss}) when is_number(cvss) do
    cond do
      cvss >= 9.0 -> :critical
      cvss >= 7.0 -> :high
      cvss >= 4.0 -> :medium
      cvss >= 0.1 -> :low
      true -> :minimal
    end
  end

  defp vuln_to_severity(_), do: :medium

  # ============================================================================
  # Cloud Changes
  # ============================================================================

  defp detect_cloud_changes(changes, old, new, timestamp) do
    old_resources = get_cloud_resources(old)
    new_resources = get_cloud_resources(new)

    old_resource_ids = MapSet.new(old_resources, & &1.resource_id)
    new_resource_ids = MapSet.new(new_resources, & &1.resource_id)

    new_additions = MapSet.difference(new_resource_ids, old_resource_ids)

    new_cloud_changes =
      new_resources
      |> Enum.filter(&(&1.resource_id in new_additions))
      |> Enum.map(fn resource ->
        severity = if resource.public, do: :high, else: :medium

        %{
          type: :new_cloud_resource,
          severity: severity,
          asset: "#{resource.provider}/#{resource.service}",
          details: %{
            resource_id: resource.resource_id,
            provider: resource.provider,
            public: resource.public
          },
          detected_at: timestamp
        }
      end)

    # Check for misconfigurations in new resources
    misconfig_changes =
      new_resources
      |> Enum.filter(&is_misconfigured?/1)
      |> Enum.map(fn resource ->
        %{
          type: :cloud_misconfiguration,
          severity: :high,
          asset: "#{resource.provider}/#{resource.resource_id}",
          details: %{
            misconfigurations: resource.misconfigurations
          },
          detected_at: timestamp
        }
      end)

    changes ++ new_cloud_changes ++ misconfig_changes
  end

  defp get_cloud_resources(%{assets: %{cloud_resources: resources}}) when is_list(resources) do
    resources
  end

  defp get_cloud_resources(_), do: []

  defp is_misconfigured?(%{misconfigurations: misconfigs}) when is_list(misconfigs) do
    match?([_ | _], misconfigs)
  end

  defp is_misconfigured?(_), do: false

  # ============================================================================
  # Helpers
  # ============================================================================

  defp severity_order(:critical), do: 5
  defp severity_order(:high), do: 4
  defp severity_order(:medium), do: 3
  defp severity_order(:low), do: 2
  defp severity_order(:minimal), do: 1
  defp severity_order(_), do: 0
end
